function [value, data] = json_to_struct(text, key, file, field, location)
    %       Convert a .conf dictionary to a struct.
    % =================================================================================================================
    % Parameters:
    %       text: dictionary text            || required: True  || type: text   || example: "{a:1}"
    %       key: key to look up              || required: False || type: text   || example: "a"
    %       file: source filename            || required: False || type: text   || example: "input.conf"
    %       field: enclosing configuration key || required: False || type: text || example: "options"
    %       location: source line and raw text || required: False || type: struct || format: line, rawLine
    % =================================================================================================================
    % Returns:
    %       value: dictionary or selected text value || type: struct or char || example: struct('a','1')
    %       data: complete dictionary                || type: struct         || example: struct('a','1')
    % =================================================================================================================
    % Throws:
    %       InvalidSyntax or DuplicateKey for malformed dictionary members.
    % =================================================================================================================
    % Updates:
    %       2026-12-03: Validate dictionary members and report source locations.
    % =================================================================================================================
    % Examples:
    %       data = json_to_struct("{a:1}");
    %       [value, data] = json_to_struct("{a:1}", "a");
    % =================================================================================================================

    arguments
        text {mustBeTextScalar}
        key = []
        file {mustBeTextScalar} = '<text>'
        field {mustBeTextScalar} = '$'
        location = []
    end

    quotedKeyPattern = '^(?:"(?:\\.|[^"\\])*"|''(?:\\.|[^''\\])*'')'; % 带成对引号的成员键，支持反斜杠转义。
    bareKeyPattern = '^[''"]?[\w.-]+'; % 缺少冒号时用于诊断的键名前缀。
    colonPattern = '^\s*:'; % 带引号的键之后，只允许空白再接冒号。
    newlinePattern = '\r\n|\n|\r'; % 计算独立字典文本的物理行号。

    source = convertStringsToChars(text);
    text = strip(source);
    opening = regexp(source, '\S', 'once');
    if isempty(text) || text(1) ~= '{'
        report('json_to_struct:InvalidSyntax', field, 1, '配置字典缺少起始左括号');
    end
    if text(end) ~= '}'
        report('json_to_struct:InvalidSyntax', field, numel(source) + 1, '配置字典缺少闭合右括号');
    end
    body = text(2:end - 1);
    separators = 0;
    if ~isempty(strip(body))
        separators = [0, find(body == ','), numel(body) + 1];
    end
    data = struct();
    for i = 1:numel(separators) - 1
        part = body(separators(i) + 1:separators(i + 1) - 1);
        first = regexp(part, '\S', 'once');
        if isempty(first)
            report('json_to_struct:InvalidSyntax', [field, '.<empty>'], opening + separators(i + 1), '配置字典成员为空');
        end
        offset = opening + separators(i) + first;
        item = strip(part);
        quotedKey = regexp(item, quotedKeyPattern, 'match', 'once');
        if isempty(quotedKey)
            colon = find(item == ':', 1);
            if isempty(colon)
                name = regexp(item, bareKeyPattern, 'match', 'once');
                name = regexprep(name, '^[''"]', '');
            else
                name = del_quotation(strip(item(1:colon - 1)));
            end
        else
            name = del_quotation(quotedKey);
            colon = numel(quotedKey) + regexp(item(numel(quotedKey) + 1:end), colonPattern, 'end', 'once');
        end
        if isempty(colon)
            if isempty(name)
                name = '<invalid>';
            end
            report('json_to_struct:InvalidSyntax', [field, '.', name], offset, '配置字典成员缺少冒号');
        end
        if isempty(name)
            report('json_to_struct:InvalidSyntax', [field, '.<empty>'], offset, '配置字典成员键为空');
        end
        original = name;
        if isstrprop(name(1), 'digit')
            name = ['f', name];
        end
        if ~isvarname(name) && ~iskeyword(name)
            report('json_to_struct:InvalidSyntax', [field, '.', original], offset, '配置字典成员键无效');
        end
        if isfield(data, name)
            report('json_to_struct:DuplicateKey', [field, '.', original], offset, '配置字典成员键重复');
        end
        data.(name) = del_quotation(strip(item(colon + 1:end)));
    end

    value = data;
    if nargin >= 2 && ~isequal(key, [])
        key = convertStringsToChars(key);
        if isfield(data, key)
            value = data.(key);
        else
            value = '';
            warning('Key "%s" not found in json string', key);
        end
    end

    function report(id, path, offset, message)
        % 输出 .conf 物理行；直接输入文本时按原始字典中的换行计算位置。
        if isempty(location)
            [first, last] = regexp(source, newlinePattern);
            previous = find(first < offset, 1, 'last');
            following = find(first >= offset, 1);
            start = 1;
            stop = numel(source);
            line = 1;
            if ~isempty(previous)
                start = last(previous) + 1;
                line = previous + 1;
            end
            if ~isempty(following)
                stop = first(following) - 1;
            end
            rawLine = source(start:stop);
        else
            line = location.line;
            rawLine = location.rawLine;
        end
        error(id, '%s: file=%s, line=%d, key=%s, content=%s', message, file, line, path, rawLine);
    end
end
