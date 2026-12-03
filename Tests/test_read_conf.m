function test_read_conf(assertError)
    %       Check list, dictionary and configuration diagnostics in the test directory.
    % =================================================================================================================
    % Parameters:
    %       assertError: assert an error and its source details || required: True || type: function handle || example: @assert_error
    % =================================================================================================================
    % Returns:
    %       None.
    % =================================================================================================================
    % Throws:
    %       An assertion if a configuration diagnostic differs from the expected result.
    % =================================================================================================================
    % Updates:
    %       2026-12-03: Exercise configuration parser diagnostics.
    % =================================================================================================================
    % Examples:
    %       test_read_conf(@assert_error);
    % =================================================================================================================

    secret = "fixture-private-value";
    for key = ["https://fixture-user:" + secret + "@example.invalid/path", ...
            '\/\/fixture-user\u003a' + secret + '\u0040example.invalid/path', ...
            "fixture-user:" + secret + "@example.invalid", ...
            "api?%74oken=" + secret + "&view=full", ...
            'api\u003fx-amz-%73ignature\u003d' + secret, ...
            "api#%73ig=" + secret]
        for separator = [": ", " "]
            raw = "db = {""" + key + """" + separator + "1}";
            writelines(["# first"; raw], 'credential-key.conf');
            assertError(@() read_conf('credential-key.conf'), 'json_to_struct:InvalidSyntax', ...
                ["file=credential-key.conf", "line=2", "key=db." + key + ", content=" + raw]);
        end
    end

    for key = ['api?%74oken\u003d' + secret, 'https\u003a\/\/fixture-user\u003a' + secret + '@example.invalid']
        writelines(key + " = 1", 'credential-key.conf');
        assertError(@() read_conf('credential-key.conf'), 'read_conf:InvalidLine', ...
            ["file=credential-key.conf", "line=1", "key=" + key + ", content=" + key + " = 1"]);
        writelines([key + " = 1"; key + " = 2"], 'credential-key.conf');
        assertError(@() read_conf('credential-key.conf'), 'read_conf:DuplicateKey', ...
            ["file=credential-key.conf", "line=2", "firstLine=1", "key=" + key + ", content=" + key + " = 2"]);
        assertError(@() KeyValue2Struct({key, key}, {1, 2}), 'KeyValue2Struct:DuplicateKey', ...
            "key=" + key + ", position=2, firstPosition=1");
        assertError(@() KeyValue2Struct({key}, {1}), 'KeyValue2Struct:InvalidKey', ...
            "key=" + key + ", position=1");
        assertError(@() KeyValue2Struct({'present'}, {1}, key), 'KeyValue2Struct:MissingKey', "key=" + key);
        writelines("present = 1", 'credential-key.conf');
        assertError(@() read_conf('credential-key.conf', key), 'read_conf:MissingKey', ...
            "缺少配置项: file=credential-key.conf, line=EOF, key=" + key + ", content=<missing>", true);
    end

    file = 'list.conf';
    for example = [
            "['missing]", "配置列表引号未闭合";
            '["good"extra]', "配置列表引号未闭合";
            '[word"suffix"]', "配置列表引号未闭合";
            '["end\"]', "配置列表引号未闭合";
            "[a, b", "配置列表括号不匹配";
            "[(]", "配置列表括号不匹配";
            "[{)]", "配置列表括号不匹配";
            "[a] [b]", "配置列表括号不匹配"].'
        list = example(1);
        reason = example(2);
        raw = "  items = " + list + " # inline ";
        writelines(["# first"; ""; raw], file);
        assertError(@() read_conf(file), 'read_conf:InvalidLine', ...
            reason + ": file=" + file + ", line=3, key=items, content=" + raw, true);
        assertError(@() listStr_to_cell(list), 'listStr_to_cell:InvalidSyntax', reason, true);
        assertError(@() listStr_to_cell(list, 1), 'listStr_to_cell:InvalidSyntax', reason, true);
    end
    assertError(@() listStr_to_cell('(value)'), 'listStr_to_cell:InvalidSyntax', "配置列表括号不匹配", true);

    list = "['a b', ""'inside'"", '""inside""', ""a\""b#c"", 'a\'b', (x; ""[{]}""), """", 'x,y', 'z,']";
    expected = {'a b', '''inside''', '"inside"', 'a\"b#c', 'a\''b', '(x; "[{]}")', '''x', 'y''', '''z', ''''};
    writelines(['color = "#3f454a" # inline'; "items = " + list + " # inline"], file);
    config = read_conf(file);
    assert(strcmp(config.color, '#3f454a') && isequal(config.items, expected));
    [item, allItems] = listStr_to_cell("  " + list + "  ", 2);
    assert(isequal(item, expected{2}) && isequal(allItems, expected));

    space = string(char([133, 160, 8199, 8239]));
    list = space + "[" + space + "'" + space + "first" + space + "'" + space + ", second]" + space;
    writelines("items = " + list, file);
    assert(isequal(read_conf(file, 'items'), {'first', 'second'}));
    assert(isequal(listStr_to_cell(list), {'first', 'second'}));
end
