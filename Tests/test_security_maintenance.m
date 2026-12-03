function test_security_maintenance()
    %       Exercise installer, FVCOM and maintenance regressions in a temporary directory.
    % =================================================================================================================
    % Parameters:
    %       None.
    % =================================================================================================================
    % Returns:
    %       None.
    % =================================================================================================================
    % Throws:
    %       An assertion or an underlying error when a regression fails.
    % =================================================================================================================
    % Updates:
    %       2026-12-03: Cover method-specific FVCOM settings and complete installer manifests.
    % =================================================================================================================
    % Examples:
    %       test_security_maintenance();
    % =================================================================================================================

    root = fileparts(fileparts(mfilename('fullpath')));
    before = pwd;
    savedPath = path;
    work = tempname;
    mkdir(work);
    restore = onCleanup(@() finish(before, savedPath, work)); %#ok<NASGU>
    cd(work);
    addpath(root, fullfile(root, 'Infunctions'), fullfile(root, 'Exfunctions', 'matFVCOM'), fullfile(root, 'Examples'));
    test_config();
    test_read_conf(@assert_error);
    test_postprocess_config(root);
    test_progress();
    printed = evalc('osprint(''literal $HOME and 100% "quoted"'', "second line")');
    assert(contains(printed, ' ---> literal $HOME and 100% "quoted"'));
    assert(contains(printed, ' ---> second line'));
    assert(numel(regexp(printed, ' ---> ')) == 2);
    test_manifest();
    test_install_manifest(@assert_error);
    test_links(root);
    test_stations(root);
    test_clone(root);
end

function test_config()
    % Exercise the supported syntax with independent configuration values.
    writelines(["a = [0, 5*2, (3+1)^2, -2^2, 2^-3]"; "b = [0:1/2:1]"; ...
        "c = [[1 -2]; [3 4]]"; "d = ['x,y', 'z']"; "e = [1e-3 +2.5]"; "range = [-1:.2:1]"; "depth = [[0,300]]"; ...
        "f = [temp, salt]"; "g = ['a b', c_1]"; "h = []"; "k = [温度, 盐度]"; "p = [pi, Inf]"; "t = [true, false]"; ...
        "n = [1, NaN]"; "x = [not_supported(2)]"; "q = [1a, b]"; "s = [system('touch pwned.txt')]"; ...
        "1day = 5"; "2d = [1,2]"; "3flag = .True."; ...
        "u = [1:1,4]"; "col = [1;2;3]"; "emptyrange = [1:0]"; "w = /data/path/"; "z = ""'mixed"""; ...
        "empty ="; 'quoted_empty = ""'; "inline = 8 # ignored"; "false_flag = .False."; "s1 = NaN"; "s2 = 1E5"; "s8 = 1."; "sp = 1 2 3"; "flag = .True."; ...
        "dict = {'KK':'sds', 'YY':2}"; "links = {'A':'http://x:8080/p', 'B':'v'}"; ...
        "u1 = ١٢٣"; "ieee = [1/0, -1/0, 0/0, 2^1e300, -2^1e300]"; "cplx = [(-1)^0.5]"; ...
        "bc1 = [1:Inf]"; "bc2 = [0:NaN:1]"; "d1 = {}"; "d2 = {'k':'v'} # comment"; "d3 = {a:'1}b'}"; ...
        "p1 = [(-2)^1026]"; "p2 = [(-2)^1025]"; "p3 = [(-0)^-1]"; "p4 = [(-0)^-2]"; "p5 = [0^-1]"; "p6 = [(-8)^(1/3)]"; ...
        "deep64 = " + repmat('[',1,64) + "1" + repmat(']',1,64); ...
        "deep65 = " + repmat('[',1,65) + "1" + repmat(']',1,65); ...
        "deepB = " + repmat('[',1,3000) + "1" + repmat(']',1,3000); ...
        "deepP = [" + repmat('(',1,3000) + "1" + repmat(')',1,3000) + "]"; ...
        "deepU = [" + repmat('-',1,3000) + "1]"; ...
        "! c1 = 1"; "// c2 = 1"; "; c3 = 1"; "# c4 = 1"], 'test.conf');
    [c, pairs] = read_conf('test.conf');
    assert(isequal(c.a, [0 10 16 -4 0.125]));
    assert(isequal(c.b, [0 0.5 1]) && isequal(c.c, [1 -2; 3 4]));
    assert(isequal(c.range, -1:.2:1) && isequal(c.depth, [0 300]));
    assert(isequal(c.d, {'''x', 'y''', 'z'}) && isequal(c.e, [1e-3 2.5]));
    assert(isequal(c.f, {'temp', 'salt'}) && isequal(c.g, {'a b', 'c_1'}));
    assert(isempty(c.h) && isempty(c.emptyrange) && isequal(c.empty, []) && isequal(c.quoted_empty, []));
    assert(c.inline == 8 && isequal(c.false_flag, false));
    assert(isequal(c.k, {'温度', '盐度'}));
    assert(isequal(c.p, [pi Inf]) && isequal(c.t, [1 0]));
    assert(isequaln(c.n, [1 NaN]) && isequal(c.x, {'not_supported(2)'}) && isequal(c.q, {'1a', 'b'}));
    assert(iscell(c.s) && ~isfile('pwned.txt'));
    assert(c.f1day == 5 && isequal(c.f2d, [1 2]) && isequal(c.f3flag, true));
    assert(isequal(c.u, [1 4]) && isequal(c.col, [1; 2; 3]));
    assert(strcmp(c.w, '/data/path/') && strcmp(c.z, '''mixed'));
    assert(isnan(c.s1) && c.s2 == 100000 && c.s8 == 1);
    assert(strcmp(c.sp, '1 2 3') && isequal(c.flag, true));
    assert(strcmp(c.dict.KK, 'sds') && strcmp(c.dict.YY, '2'));
    assert(strcmp(c.links.A, 'http://x:8080/p') && strcmp(c.links.B, 'v'));
    assert(strcmp(c.FILEPATH, 'test.conf') && isequaln(c.DEFAULT, rmfield(c, 'DEFAULT')));
    [value, cfg, rows] = read_conf('test.conf', '2d');
    assert(isequal(value, read_conf('test.conf', "f2d")) && isequaln(c, cfg) && isequaln(pairs, rows));
    assert(strcmp(pairs(end).name, 'FILEPATH') && ~ismember('DEFAULT', {pairs.name}));
    assert(~isfield(c, 'c1') && ~isfield(c, 'c2') && ~isfield(c, 'c3'));
    assert(strcmp(c.u1, '١٢٣'));
    assert(isequaln(c.ieee, [Inf -Inf NaN Inf -Inf]));
    assert(isequal(c.cplx, {'(-1)^0.5'}) && isequal(c.bc1, {'1:Inf'}) && isequal(c.bc2, {'0:NaN:1'}));
    assert(isempty(fieldnames(c.d1)) && strcmp(c.d2.k, 'v') && numel(fieldnames(c.d2)) == 1);
    assert(strcmp(c.d3.a, '1}b'));
    assert(c.p1 == Inf && c.p2 == -Inf && c.p3 == -Inf && c.p4 == Inf && c.p5 == Inf);
    assert(isequal(c.p6, {'(-8)^(1/3)'}));
    assert(isequal(c.deep64, 1));
    assert(strcmp(c.deep65{1}, repmat('[',1,64) + "1" + repmat(']',1,64)));
    assert(strcmp(c.deepB{1}, repmat('[',1,2999) + "1" + repmat(']',1,2999)));
    assert(strcmp(c.deepP{1}, repmat('(',1,3000) + "1" + repmat(')',1,3000)));
    assert(strcmp(c.deepU{1}, repmat('-',1,3000) + "1"));
    writelines(["# comment"; "A = 1"; ""; " A = 2 # raw"], 'dup.conf');
    assert_error(@() read_conf('dup.conf'), 'read_conf:DuplicateKey', ...
        ["file=dup.conf", "line=4", "firstLine=2", "key=A", "content= A = 2 # raw"]);
    writelines(["2dmFile = one"; "f2dmFile = two"], 'digit.conf');
    assert_error(@() read_conf('digit.conf'), 'read_conf:DuplicateKey', ["key=f2dmFile", "line=2", "firstLine=1"]);

    writelines(["# comment"; ""; "  Broken ordinary-token # raw"], 'invalid.conf');
    assert_error(@() read_conf('invalid.conf'), 'read_conf:InvalidLine', ...
        ["file=invalid.conf", "line=3", "key=Broken", "content=  Broken ordinary-token # raw"]);
    writelines(["# comment"; " = 7"], 'invalid.conf');
    assert_error(@() read_conf('invalid.conf'), 'read_conf:InvalidLine', ...
        ["file=invalid.conf", "line=2", "key=<empty>", "content= = 7"]);
    for field = ["FILEPATH", "DEFAULT"]
        writelines(["! comment"; field + " = handwritten"], 'reserved.conf');
        assert_error(@() read_conf('reserved.conf'), 'read_conf:ReservedKey', ...
            ["file=reserved.conf", "line=2", "key=" + field, field + " = handwritten"]);
    end

    for field = ["db_password", "PaSs-Wd", "my.Pwd", "someToken", "secret", "api-key", "access_token", "Client-Secret", "private_key"]
        raw = field + " = fixture-value # raw comment";
        writelines([field + " = first"; raw], 'secret.conf');
        assert_error(@() read_conf('secret.conf'), 'read_conf:DuplicateKey', ...
            ["line=2", "firstLine=1", "key=" + field + ", content=" + raw]);
    end
    raw = "access token fixture-value";
    writelines(["# comment"; raw], 'secret.conf');
    assert_error(@() read_conf('secret.conf'), 'read_conf:InvalidLine', ...
        ["file=secret.conf", "line=2", "key=access, content=" + raw]);

    raw = "database = {url: https://fixture-user:fixture'password@host/p?authToken=fixture-token}";
    writelines(["database = first"; ''; raw], 'secret.conf');
    assert_error(@() read_conf('secret.conf'), 'read_conf:DuplicateKey', ...
        ["file=secret.conf", "line=3", "key=database, content=" + raw]);
    for param = ["sig", "SIGNATURE", "x-amz-signature", "X_Amz_Signature", ...
            "x-amz-credential", "api-key", "apikey", "AcCeSs_KeY", "key", "K-E-Y", "x-goog-signature"]
        raw = "endpoint = HTTPS://fixture-identity@example.test/path?view=full&" + param + "=fixture-signature";
        writelines(["endpoint = first"; raw], 'secret.conf');
        assert_error(@() read_conf('secret.conf'), 'read_conf:DuplicateKey', ...
            ["file=secret.conf", "line=2", "key=endpoint, content=" + raw]);
    end
    for query = ["?%73ig=", "?x-amz-%73ignature=", "?a=1;sig=", "#access_token=", "#token=", ...
            "?a=1;SIGN=", "?x-amz-%63redential=", "?X-Amz-%53ecurity%2DToken=", "#%69d_token="]
        url = "https://example.test/path" + query + "synthetic-value";
        raw = "endpoint = " + url;
        writelines(["endpoint = first"; raw], 'secret.conf');
        assert_error(@() read_conf('secret.conf'), 'read_conf:DuplicateKey', ...
            ["file=secret.conf", "line=2", "key=endpoint, content=" + raw]);
        raw = "broken # " + url;
        writelines(["# first"; raw], 'secret.conf');
        assert_error(@() read_conf('secret.conf'), 'read_conf:InvalidLine', ...
            ["file=secret.conf", "line=2", "key=broken, content=" + raw]);
    end
    raw = "key = https://example.test/users/a@b?%76iew=full&monkey=banana#anchor";
    writelines(["key = first"; raw], 'ordinary.conf');
    assert_error(@() read_conf('ordinary.conf'), 'read_conf:DuplicateKey', "content=" + raw);

    for body = ["{a:1,,b:2}", "{a:1, ,b:2}", "{a:1,}", "{,}", "{,a:1}"]
        raw = "database = " + body + " # https://fixture-identity@example.test?sig=fixture-signature";
        writelines(["# first"; ""; raw], 'dict.conf');
        assert_error(@() read_conf('dict.conf'), 'json_to_struct:InvalidSyntax', ...
            ["file=dict.conf", "line=3", "key=database.<empty>, content=" + raw]);
    end
    dict = sprintf('{\n    host: first,\n    ,\n    other: last\n}');
    assert_error(@() json_to_struct(dict), 'json_to_struct:InvalidSyntax', ...
        ["file=<text>", "line=3", "key=$.<empty>", "content=    ,"]);
    assert(isempty(fieldnames(json_to_struct(sprintf('{ \n }')))));
    raw = "database = {password: fixture-secret # raw";
    writelines(["# comment"; ''; raw], 'dict.conf');
    assert_error(@() read_conf('dict.conf'), 'json_to_struct:InvalidSyntax', ...
        ["file=dict.conf", "line=3", "key=database, content=" + raw]);
    raw = "database = {access-key=fixture-secret}";
    writelines(["# comment"; ''; raw], 'dict.conf');
    assert_error(@() read_conf('dict.conf'), 'json_to_struct:InvalidSyntax', ...
        ["file=dict.conf", "line=3", "key=database.access-key, content=" + raw]);
    raw = "database = {password fixture-secret}";
    writelines(["# comment"; raw], 'dict.conf');
    assert_error(@() read_conf('dict.conf'), 'json_to_struct:InvalidSyntax', ...
        ["line=2", "key=database.password, content=" + raw]);
    writelines(["# comment"; "database = {: private-value}"], 'dict.conf');
    assert_error(@() read_conf('dict.conf'), 'json_to_struct:InvalidSyntax', ["line=2", "key=database.<empty>"]);
    raw = "database = {host: a, 'host': b, api_key: fixture-secret}";
    writelines(["# comment"; raw], 'dict.conf');
    assert_error(@() read_conf('dict.conf'), 'json_to_struct:DuplicateKey', ...
        ["file=dict.conf", "line=2", "key=database.host, content=" + raw]);
    writelines(["# comment"; "database = {2host: first, f2host: second}"], 'dict.conf');
    assert_error(@() read_conf('dict.conf'), 'json_to_struct:DuplicateKey', ["line=2", "key=database.f2host"]);
    dict = sprintf('{\r\n authToken: first,\r\n  authToken: fixture-secret\r\n}');
    assert_error(@() json_to_struct(dict), 'json_to_struct:DuplicateKey', ...
        ["file=<text>", "line=3", "key=$.authToken, content=  authToken: fixture-secret"]);
    dict = sprintf('{\n  host: first,\n  broken\n}');
    assert_error(@() json_to_struct(dict), 'json_to_struct:InvalidSyntax', ...
        ["file=<text>", "line=3", "key=$.broken", "content=  broken"]);
    assert_error(@() read_conf('test.conf', '4absent'), 'read_conf:MissingKey', ["file=test.conf", "line=EOF", "key=4absent", "content=<missing>"]);
    assert_error(@() KeyValue2Struct({'A'}, {1}, 'absent'), 'KeyValue2Struct:MissingKey', "key=absent");
    assert_error(@() KeyValue2Struct({'A', 'A'}, {1, 2}), 'KeyValue2Struct:DuplicateKey', ...
        ["key=A", "position=2", "firstPosition=1"]);
    assert_error(@() KeyValue2Struct({'2d', "f2d"}, {1, 2}), 'KeyValue2Struct:DuplicateKey', "key=f2d");
    [value, data, rows] = KeyValue2Struct({"2d", 'empty'}, {1, []}, "f2d");
    assert(value == 1 && isequal(data.empty, []) && isequal({rows.name}, {'f2d', 'empty'}));
    writelines([char(65279) 'B = 2'], 'bom.conf');
    b = read_conf('bom.conf');
    assert(isfield(b, 'B') && b.B == 2);
end

function test_postprocess_config(root)
    % 校验公开后处理入口。0 天只运行入口及初始化，测试不读取模型数据。
    addpath(fullfile(root, 'Post_fvcom'), fullfile(root, 'Exfunctions', 'cprintf'));
    originalWarning = warning;
    restoreWarning = onCleanup(@() warning(originalWarning)); %#ok<NASGU>
    fixture = fullfile(root, 'Tests', 'fixtures', 'post-fvcom.conf');
    base = readlines(fixture);
    file = 'post-fvcom.conf';
    run = @() Postprocess_fvcom(file, 'hourly', 20260101, 0);
    weightRow = find(startsWith(base, "WeightFile_Siqi_ESMF ="));
    writelines(base, file);
    assert_error(run, 'Postprocess_fvcom:InvalidConfig', ...
        ["file=" + file, "line=" + weightRow, "key=WeightFile_Siqi_ESMF", "权重文件不存在"]);
    mkdir('existing-directory');
    lines = base;
    lines(weightRow) = "WeightFile_Siqi_ESMF = existing-directory";
    writelines(lines, file);
    assert_error(run, 'Postprocess_fvcom:InvalidConfig', ...
        ["line=" + weightRow, "key=WeightFile_Siqi_ESMF", "不是文件"]);
    Weight_2d = struct(); %#ok<NASGU>
    save('esmf.mat', 'Weight_2d');
    % 复用 MAT 权重时，网格和 NetCDF 权重都可以还未生成。
    writelines([base; "PostprocessDir = output"], file);
    run();
    raw = "Unrecognized = https://fixture-user:fixture-password@host?token=fixture-secret";
    writelines([base; raw], file);
    assert_error(run, 'Postprocess_fvcom:UnknownConfigKey', ...
        ["file=" + file, "line=" + (numel(base) + 1), "key=Unrecognized, content=" + raw]);

    for field = ["GridFile_fvcom", "GridFile_wrf", "WeightFile_Siqi_ESMF", "ESMF_NCweightfile"]
        row = find(startsWith(base, field + " ="));
        for invalid = ["", '""', '[]', '[one, two]', '123', '.TRUE.']
            lines = base;
            lines(row) = field + " = " + invalid;
            writelines(lines, file);
            assert_error(run, 'Postprocess_fvcom:InvalidConfig', ...
                ["file=" + file, "line=" + row, "key=" + field, "content=" + field + " = " + invalid]);
        end
    end

    generated = replace(base, 'Switch_make_weight = .FALSE.', 'Switch_make_weight = .TRUE.');
    writelines("fixture", 'parent-file');
    for field = ["GridFile_fvcom", "GridFile_wrf", "WeightFile_Siqi_ESMF", "ESMF_NCweightfile"]
        row = find(startsWith(base, field + " ="));
        lines = generated;
        lines(row) = field + " = existing-directory";
        writelines(lines, file);
        assert_error(run, 'Postprocess_fvcom:InvalidConfig', ...
            ["line=" + row, "key=" + field, "输出文件路径"]);
        lines(row) = field + " = parent-file/child/weights.nc";
        writelines(lines, file);
        assert_error(run, 'Postprocess_fvcom:InvalidConfig', ...
            ["line=" + row, "key=" + field, "上级路径无效"]);
        generated(row) = field + " = new-output/child/" + extractAfter(base(row), " = ");
    end
    writelines(generated, file);
    run();
    assert(~isfolder('new-output'));

    fvcomRow = find(startsWith(generated, "GridFile_fvcom ="));
    wrfRow = find(startsWith(generated, "GridFile_wrf ="));
    fvcomPath = extractAfter(generated(fvcomRow), " = ");
    equivalentPath = fullfile(string(pwd), 'existing-directory', '..', fvcomPath);
    for duplicatePath = [fvcomPath, equivalentPath]
        lines = generated;
        lines(wrfRow) = "GridFile_wrf = " + duplicatePath;
        writelines(lines, file);
        assert_error(run, 'Postprocess_fvcom:InvalidConfig', ...
            ["file=" + file, "line=" + wrfRow, "key=GridFile_wrf", "Siqi_ESMF 输出网格与权重文件路径不得重复"]);
    end
    assert(~isfolder('new-output'));

    % 用已有夹具独立判断测试卷是否接受大小写别名。
    insensitive = isfile('PARENT-FILE');
    caseOnlyPaths = [fullfile("new-output", "child", "FVCOM.NC"), upper(fvcomPath)];
    for caseOnlyPath = caseOnlyPaths
        lines = generated;
        lines(wrfRow) = "GridFile_wrf = " + caseOnlyPath;
        writelines(lines, file);
        if insensitive
            assert_error(run, 'Postprocess_fvcom:InvalidConfig', ...
                ["line=" + wrfRow, "key=GridFile_wrf", "Siqi_ESMF 输出网格与权重文件路径不得重复"]);
        else
            run();
        end
    end
    assert(~isfolder('new-output') && ~isfolder('NEW-OUTPUT'));

    writelines("fixture", 'existing-grid.nc');
    lines = generated;
    lines(fvcomRow) = "GridFile_fvcom = existing-grid.nc";
    lines(wrfRow) = "GridFile_wrf = EXISTING-GRID.NC";
    writelines(lines, file);
    if insensitive
        assert_error(run, 'Postprocess_fvcom:InvalidConfig', ...
            ["line=" + wrfRow, "key=GridFile_wrf", "Siqi_ESMF 输出网格与权重文件路径不得重复"]);
    else
        run();
    end

    avg = find(startsWith(base, "Avg_depth ="));
    for invalid = ["", "[]", "[0 10 20]", "[0 Inf]", "[0 NaN]", "[10 0]", "[-1 10]", "[a b]"]
        lines = base;
        lines(avg) = "Avg_depth = " + invalid;
        writelines(lines, file);
        assert_error(run, 'Postprocess_fvcom:InvalidConfig', ...
            ["line=" + avg, "key=Avg_depth", "content=Avg_depth = " + invalid]);
    end

    % A disabled output layer can omit its level values and both legacy mask fields.
    layers = ["Depth_std", "Level_sgm", "Avg_depth"];
    layerSwitches = ["Switch_out_std_level", "Switch_out_sgm_level", "Switch_out_avg_level"];
    for i = 1:numel(layers)
        lines = base(~startsWith(base, layers(i) + " ="));
        row = find(startsWith(lines, layerSwitches(i) + " ="));
        lines(row) = layerSwitches(i) + " = .TRUE.";
        writelines(lines, file);
        assert_error(run, 'read_conf:MissingKey', ["line=EOF", "key=" + layers(i), "content=<missing>"]);
        lines(row) = layerSwitches(i) + " = .FALSE.";
        writelines([lines; "# Optional mask paths are omitted."], file);
        if i ~= 3
            run();
        else
            writelines(replace(lines, 'Switch_zeta = .FALSE.', 'Switch_zeta = .TRUE.'), file);
            run();
        end
    end

    esmfFields = ["GridFile_fvcom", "GridFile_wrf", "WeightFile_Siqi_ESMF", "ESMF_exe", ...
        "ESMF_NCweightfile", "ESMF_MKFILE", "ESMF_RegridMethod", "ESMF_ExtrapMethod"];
    for key = esmfFields
        writelines(base(~startsWith(base, key + " =")), file);
        assert_error(run, 'read_conf:MissingKey', ["line=EOF", "key=" + key, "content=<missing>"]);
    end
    esmfRows = false(size(base));
    for key = esmfFields
        esmfRows = esmfRows | startsWith(base, key + " =");
    end
    lines = replace(base(~esmfRows), 'Method_interpn = Siqi_ESMF', 'Method_interpn = Siqi_interp');
    weight = find(startsWith(lines, "# WeightFile_Siqi_interp ="));
    writelines(lines, file);
    assert_error(run, 'read_conf:MissingKey', ["line=EOF", "key=WeightFile_Siqi_interp", "content=<missing>"]);
    lines(weight) = "WeightFile_Siqi_interp =";
    writelines(lines, file);
    assert_error(run, 'Postprocess_fvcom:InvalidConfig', ["line=" + weight, "key=WeightFile_Siqi_interp"]);
    lines(weight) = "WeightFile_Siqi_interp = fixture-weights.mat";
    writelines(lines, file);
    assert_error(run, 'Postprocess_fvcom:InvalidConfig', ["line=" + weight, "权重文件不存在"]);
    save('fixture-weights.mat', 'Weight_2d');
    run();
    lines = replace(lines, 'Switch_make_weight = .FALSE.', 'Switch_make_weight = .TRUE.');
    lines(weight) = "WeightFile_Siqi_interp = new-output/fixture-weights.mat";
    writelines(lines, file);
    run();
end

function test_progress()
    % Independent instances can initialize and close in either order.
    a = parfor_pgb(4);
    ca = onCleanup(@() a.close()); %#ok<NASGU>
    a.iterate(1);
    b = parfor_pgb(2);
    cb = onCleanup(@() b.close()); %#ok<NASGU>
    assert(~strcmp(a.ipcfile, b.ipcfile) && isfile(a.ipcfile));
    b.iterate(1);
    clear cb
    a.iterate(1);
    assert(a.Nnum == 2 && a.percent == 0.5 && ~isfile(b.ipcfile));
    p = parfor_pgb(2);
    p.iterate();
    assert(p.Nnum == 1);
    p.close();
end

function test_manifest()
    % Explicit file selection must take precedence over the working-directory default.
    writelines('{', 'INSTALL.json');
    try
        ST_Mbaysalt('add', 'chosen-missing.json');
        error('test:ExpectedError', 'Missing manifest was accepted.');
    catch problem
        assert(contains(problem.message, 'chosen-missing.json'));
    end
    delete('INSTALL.json');

    fixtures = fullfile(fileparts(mfilename('fullpath')), 'fixtures');
    config = jsondecode(fileread(fullfile(fixtures, 'install-test-dependencies.json')));
    config = rmfield(config, 'x__comments');
    missing = rmfield(config, 'down');
    writelines(jsonencode(missing), 'invalid.json');
    assert_error(@() ST_Mbaysalt('noclone', 'invalid.json'), 'Mbaysalt:MissingManifestField', ...
        ["file=invalid.json", "line=1", "key=$.down"]);

    missing = config;
    missing.packages.download.t_tide = rmfield(missing.packages.download.t_tide, 'MANUAL');
    writelines(jsonencode(missing, 'PrettyPrint', true), 'invalid.json');
    assert_error(@() ST_Mbaysalt('noclone', 'invalid.json'), 'Mbaysalt:MissingManifestField', ...
        ["file=invalid.json", "key=$.packages.download.t_tide.MANUAL"]);

    unknown = config;
    unknown.packages.gitclone.matFVCOM.extra = 'unrecognized-value';
    writelines(jsonencode(unknown, 'PrettyPrint', true), 'invalid.json');
    assert_error(@() ST_Mbaysalt('noclone', 'invalid.json'), 'Mbaysalt:UnknownManifestField', ...
        ["key=$.packages.gitclone.matFVCOM.extra", '"extra": "unrecognized-value"']);

    raw = '    "password": "fixture-value"';
    writelines(["{"; '  "git": {'; '    "password": "first",'; raw; "  }"; "}"], 'invalid.json');
    assert_error(@() ST_Mbaysalt('noclone', 'invalid.json'), 'Mbaysalt:DuplicateManifestField', ...
        ["line=4", "首次出现行号=3", "key=$.git.password, content=" + raw]);

    raw = '    "Client-Secret": "fixture-value"';
    writelines(["{"; '  "git": {'; raw; "  }"; "}"], 'invalid.json');
    assert_error(@() ST_Mbaysalt('noclone', 'invalid.json'), 'Mbaysalt:UnknownManifestField', ...
        ["line=3", "key=$.git.Client-Secret, content=" + raw]);

    raw = '  "git": {"password": ???}';
    writelines(["{"; raw; "}"], 'invalid.json');
    assert_error(@() ST_Mbaysalt('noclone', 'invalid.json'), 'Mbaysalt:InvalidManifestJSON', ...
        ["line=2", "key=$.git.password, content=" + raw]);
    raw = '  "git": {"pass\u0077ord": "fixture-secret", "method": ???}';
    writelines(["{"; raw; "}"], 'invalid.json');
    assert_error(@() ST_Mbaysalt('noclone', 'invalid.json'), 'Mbaysalt:InvalidManifestJSON', ...
        ["line=2", "key=$.git.method, content=" + raw]);

    writelines(["{"; '  "git": {'; '    "method":'; '       ???'; '  }'; '}'], 'invalid.json');
    assert_error(@() ST_Mbaysalt('noclone', 'invalid.json'), 'Mbaysalt:InvalidManifestJSON', ...
        ["file=invalid.json", "line=4", "key=$.git.method", "content=       ???"]);

end

function assert_error(action, identifier, required, exact)
    % 通过公开入口触发错误，并检查标识符和诊断内容。
    % action 无参，required 为必含内容。exact 为 true 时比较完整消息。失败时抛出断言。
    try
        action();
    catch problem
        assert(strcmp(problem.identifier, identifier), 'Expected %s, got %s: %s', identifier, problem.identifier, problem.message);
        if nargin > 3 && exact
            assert(strcmp(problem.message, required), 'Expected diagnostic %s, got %s', required, problem.message);
        else
            for fragment = required
                assert(contains(problem.message, fragment), 'Missing diagnostic fragment: %s', fragment);
            end
        end
        return
    end
    error('test:ExpectedError', 'Expected error %s was not raised.', identifier);
end

function test_links(root)
    % Force the pre-R2024b branch on current MATLAB using a private version stub.
    mkdir('legacy');
    mkdir(fullfile('legacy', 'private'));
    copyfile(fullfile(root, 'Infunctions', 'ln.m'), 'legacy');
    copyfile(fullfile(root, 'Infunctions', 'readlink.m'), 'legacy');
    writelines(["function tf = isMATLABReleaseOlderThan(~)"; "tf = true;"; "end"], ...
        fullfile('legacy','private','isMATLABReleaseOlderThan.m'));
    addpath(fullfile(pwd, 'legacy'), '-begin');
    target = fullfile(pwd, 'file with ''quote''.nc');
    dest = fullfile(pwd, 'alias with ''quote''');
    if ispc
        dest = [dest '.lnk'];
    end
    writelines("first", target);
    ln(target, dest);
    [linked, actual] = readlink(dest);
    assert(linked && java.io.File(actual).getCanonicalFile().equals(java.io.File(target).getCanonicalFile()));
    try
        ln(target, dest);
        error('test:ExpectedError', 'Protected link was replaced.');
    catch problem
        assert(strcmp(problem.identifier, 'ln:Exists'));
    end
    other = fullfile(pwd, 'other file.nc');
    writelines("second", other);
    ln(other, dest, 'O');
    [linked, actual] = readlink(dest);
    assert(linked && java.io.File(actual).getCanonicalFile().equals(java.io.File(other).getCanonicalFile()));
    if ~ispc
        mkdir('relative dir');
        writelines("relative", fullfile('relative dir', 'source.nc'));
        ln('source.nc', fullfile('relative dir', 'link.nc'));
        [linked, actual] = readlink(fullfile('relative dir', 'link.nc'));
        assert(linked && isfile(actual) && endsWith(actual, fullfile('relative dir', 'source.nc')));
    end
    rmpath(fullfile(pwd, 'legacy'));
end

function test_stations(root)
    % Stub the transfer and post-download reader; exercise the actual example offline.
    mkdir('stations');
    stationDir = fullfile(pwd, 'stations');
    cd(stationDir);
    back = onCleanup(@() cd(fileparts(stationDir))); %#ok<NASGU>
    copyfile(fullfile(root, 'Examples', 'Example_read_kml_xml.m'), stationDir);
    mkdir('private');
    writelines(["function websave(file, ~)"; "writelines('<Station/>', file);"; "end"], fullfile('private','websave.m'));
    writelines(["function s = kmz2struct(~)"; "s = struct();"; "end"], fullfile('private','kmz2struct.m'));
    writelines(["function clm()"; "end"], fullfile('private','clm.m'));
    rehash;
    template = '<kml><Folder><NetworkLink><name>%s</name><Link><href>fixture</href></Link></NetworkLink></Folder></kml>';
    writelines(sprintf(template, '青岛 港'), 'stations.xml');
    Example_read_kml_xml;
    assert(isfile('青岛 港.xml'));
    writelines(sprintf(template, '../outside'), 'stations.xml');
    try
        Example_read_kml_xml;
        error('test:ExpectedError', 'Directory traversal accepted.');
    catch problem
        assert(strcmp(problem.identifier, 'Mbaysalt:StationPathEscape') && contains(problem.message, '../outside'));
        assert(~isfile(fullfile('..','outside.xml')));
    end
end

function finish(before, savedPath, work)
    % Restore original directory/path and remove only the test-owned tree.
    cd(before);
    path(savedPath);
    rmdir(work, 's');
end

function test_clone(root)
    % Run a real Git clone against a local transport fixture (POSIX test host).
    % The helper only accepts our synthetic authenticated URL; no network is used.
    if ispc
        return
    end
    here = pwd;
    mkdir('installer');
    cd('installer');
    back = onCleanup(@() cd(here)); %#ok<NASGU>
    copyfile(fullfile(root, 'ST_Mbaysalt.m'), pwd);
    mkdir('Infunctions');
    copyfile(fullfile(root, 'Infunctions', 'load_install_manifest.m'), 'Infunctions');
    mkdir('private');
    writelines(["function yes = ispref(varargin)"; "yes = ~isfile('no-init-pref.flag');"; "end"], fullfile('private','ispref.m'));
    writelines(["function s = getpref(varargin)"; "s = 'DONE';"; "end"], fullfile('private','getpref.m'));
    for name = ["setpref", "rmpref"]
        writelines(["function " + name + "(varargin)"; "error('test:UnexpectedPreferenceWrite', 'Unexpected preference change.');"; ...
            "end"], fullfile('private', name + ".m"));
    end
    mkdir('helpers');
    fixtureURL = 'https://fixture.invalid/team/repo';
    helper = fullfile(pwd,'helpers','git-remote-https');
    writelines(["#!/bin/sh"; ...
        "test ""$2"" = 'https://fixture-user:synthetic%40value@fixture.invalid/team/repo' || exit 3"; ...
        "exec git remote-ext ""$1"" ""git-upload-pack $MBAYSALT_TEST_SEED"""], helper);
    assert(fileattrib(helper,'+x','u'));
    assert(system('git init --bare -q -b fixture seed') == 0);
    vars = {'GIT_EXEC_PATH', 'MBAYSALT_TEST_SEED', 'MBAYSALT_TEST_SOURCE', 'GIT_CONFIG_GLOBAL', 'GIT_CONFIG_NOSYSTEM', 'PATH'};
    previous = cellfun(@getenv,vars,'UniformOutput',false);
    envCleanup = onCleanup(@() restore_env(vars,previous)); %#ok<NASGU>
    setenv('MBAYSALT_TEST_SOURCE', root);
    assert(system('git -C seed fetch -q --depth=1 --no-tags "$MBAYSALT_TEST_SOURCE" HEAD:refs/heads/fixture') == 0);
    setenv('GIT_EXEC_PATH',fullfile(pwd,'helpers'));
    setenv('MBAYSALT_TEST_SEED',fullfile(pwd,'seed'));
    setenv('GIT_CONFIG_GLOBAL','/dev/null');
    setenv('GIT_CONFIG_NOSYSTEM','1');
    cfg = jsondecode(fileread(fullfile(root, 'Tests', 'fixtures', 'install-test-dependencies.json')));
    cfg = rmfield(cfg, 'x__comments');
    cfg.git = struct('method', 'cmd', 'path', '', 'mirror', '', 'username', 'fixture-user', 'password', 'synthetic@value');
    for field = fieldnames(cfg.improve).'
        cfg.improve.(field{1}) = false;
    end
    cfg.supplement = struct();
    for group = {'gitclone', 'download'}
        for name = fieldnames(cfg.packages.(group{1})).'
            cfg.packages.(group{1}).(name{1}).INSTALL = false;
            cfg.packages.(group{1}).(name{1}).SETPATH = false;
        end
    end
    cfg.packages.modules.PATH = {'.'};
    cfg.packages.builtin.PATH = {'.'};
    checkout = 'new checkout';
    pkg = struct('INSTALL',true,'SETPATH',true,'PATH',checkout,'BRANCH','fixture','DEPTH',1,'URL',fixtureURL);
    pkg.CHECK = {'mbaysalt_test_fixture_absent','file','2'};
    cfg.packages.gitclone.matFVCOM = pkg;
    writelines(jsonencode(cfg),'selected.json');
    writelines('{','INSTALL.json');
    rehash;
    printed = evalc("ST_Mbaysalt('add', fullfile(pwd,'selected.json'))");
    assert(contains(printed, 'git clone') && contains(printed, fixtureURL));
    assert(~contains(printed, 'synthetic') && ~contains(printed, 'fixture-user'));
    [status, origin] = system('git -C "new checkout" config --local --get remote.origin.url');
    assert(status == 0 && strcmp(strtrim(origin),fixtureURL));
    assert(~contains(fileread(fullfile(checkout,'.git','config')), 'synthetic'));

    % The destination now exists, so the repeated clone warns and continues.
    lastwarn('');
    ST_Mbaysalt('add', fullfile(pwd,'selected.json'));
    [~, id] = lastwarn;
    assert(strcmp(id, 'Mbaysalt:CloneFailed'));

    % Without an explicit argument the working directory wins, then the packaged default.
    mkdir('working-modules');
    cfg.git.path = fullfile(pwd, 'must-not-prepend');
    systemPath = getenv('PATH');
    cfg.packages.modules.PATH = {'working-modules'};
    writelines(jsonencode(cfg),'INSTALL.json');
    writelines("", 'no-init-pref.flag');
    ST_Mbaysalt('noclone');
    assert(ismember(fullfile(pwd,'working-modules'), strsplit(path,pathsep)));
    delete('INSTALL.json');
    mkdir('Configurefiles');
    mkdir('default-modules');
    cfg.packages.modules.PATH = {'default-modules'};
    writelines(jsonencode(cfg),fullfile('Configurefiles','INSTALL.json'));
    ST_Mbaysalt('noclone');
    assert(ismember(fullfile(pwd,'default-modules'), strsplit(path,pathsep)));
    assert(strcmp(getenv('PATH'), systemPath));

    % An invalid git.method reports its manifest line instead of warning.
    cfg.git.method = 'auto2';
    writelines(jsonencode(cfg),'bad-method.json');
    try
        ST_Mbaysalt('add', fullfile(pwd,'bad-method.json'));
        error('test:ExpectedError', 'Invalid git.method accepted.');
    catch problem
        assert(strcmp(problem.identifier, 'Mbaysalt:InvalidGitMethod') && contains(problem.message, 'auto2'));
    end
end

function restore_env(names, values)
    % Restore fixture environment for subsequent tests.
    for k = 1:numel(names)
        setenv(names{k}, values{k});
    end
end
