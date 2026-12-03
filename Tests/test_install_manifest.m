function test_install_manifest(assertError)
    %       Check manifest package names and diagnostics in the test directory.
    % =================================================================================================================
    % Parameters:
    %       assertError: assert an error and its source details || required: True || type: function handle || example: @assert_error
    % =================================================================================================================
    % Returns:
    %       None.
    % =================================================================================================================
    % Throws:
    %       An assertion if a manifest diagnostic differs from the expected result.
    % =================================================================================================================
    % Updates:
    %       2026-12-03: Cover missing and unknown package entries.
    % =================================================================================================================
    % Examples:
    %       test_install_manifest(@assert_error);
    % =================================================================================================================

    fixture = fullfile(fileparts(mfilename('fullpath')), 'fixtures', 'build-python-package.json');
    config = load_install_manifest(fixture);
    assert(isequal(config.supplement, struct()));
    assert(isempty(config.git.path) && isempty(config.git.mirror));
    metadata = config.packages.download.mexcdf;
    assert(isempty(metadata.INDEX) && isempty(metadata.MANUAL) && isempty(metadata.MATHWORKS));
    assert(isempty(metadata.SVN) && isempty(metadata.URL_1) && isequal(metadata.CHECK_1, {}));

    invalid = config;
    invalid.packages.download.mexcdf.MANUAL = false;
    writelines(jsonencode(invalid, 'PrettyPrint', true), 'optional-type.json');
    assertError(@() load_install_manifest('optional-type.json'), 'Mbaysalt:InvalidManifestField', ...
        ["key=$.packages.download.mexcdf.MANUAL", '"MANUAL": false'], false);
    for group = {'gitclone', 'download'}
        groupName = group{1};
        names = fieldnames(config.packages.(groupName));
        name = names{1};
        missing = config;
        missing.packages.(groupName) = rmfield(missing.packages.(groupName), name);
        writelines(jsonencode(missing, 'PrettyPrint', true), 'package-keys.json');
        assertError(@() load_install_manifest('package-keys.json'), 'Mbaysalt:MissingManifestField', ...
            ["file=package-keys.json", "key=$.packages." + groupName + "." + name], false);

        unknown = config;
        unknown.packages.(groupName).extra = config.packages.(groupName).(name);
        writelines(jsonencode(unknown, 'PrettyPrint', true), 'package-keys.json');
        assertError(@() load_install_manifest('package-keys.json'), 'Mbaysalt:UnknownManifestField', ...
            ["file=package-keys.json", "key=$.packages." + groupName + ".extra", '"extra": {'], false);
    end

    secret = "fixture-private-value";
    for example = [
            "https://fixture-user:" + secret + "@example.invalid/path";
            'https:\/\/fixture-user\u003a' + secret + '\u0040example.invalid/path';
            "//fixture-user:" + secret + "@example.invalid/path";
            "fixture-user:" + secret + "@example.invalid";
            "api?%74oken=" + secret + "&view=full";
            'api\u003fx-amz-%73ignature\u003d' + secret;
            "api#%73ig=" + secret;
            "api %73ig=" + secret + ";%74oken=" + secret].'
        key = '"' + example + '"';
        field = string(jsondecode(key));
        diagnostic = "file=credential-key.json, line=2, key=$." + field + ", content=";
        raw = "  " + key + ": 1";
        writelines(["{"; raw; "}"], 'credential-key.json');
        assertError(@() load_install_manifest('credential-key.json'), 'Mbaysalt:UnknownManifestField', ...
            "未知配置字段: " + diagnostic + raw, true);
        raw = "  " + key + " 1";
        writelines(["{"; raw; "}"], 'credential-key.json');
        assertError(@() load_install_manifest('credential-key.json'), 'Mbaysalt:InvalidManifestJSON', ...
            "JSON 语法错误: " + diagnostic + raw, true);
    end

    raw = '    "pass\u0077ord": "' + secret + '"';
    writelines(["{"; '  "git": {'; '    "password": "first",'; raw; "  }"; "}"], 'credential-key.json');
    assertError(@() load_install_manifest('credential-key.json'), 'Mbaysalt:DuplicateManifestField', ...
        "配置字段重复，首次出现行号=3: file=credential-key.json, line=4, key=$.git.password, content=" + raw, true);

    writelines("{", 'credential-key.json');
    assertError(@() load_install_manifest('credential-key.json'), 'Mbaysalt:InvalidManifestJSON', ...
        "JSON 语法错误: file=credential-key.json, line=2, key=$, content=<EOF>", true);
end
