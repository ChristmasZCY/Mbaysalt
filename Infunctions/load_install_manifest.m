function manifest = load_install_manifest(file)
    %       Read and validate an Mbaysalt installation manifest.
    % =================================================================================================================
    % Parameters:
    %       file: JSON manifest path || required: True || type: text || example: "Configurefiles/INSTALL.json"
    % =================================================================================================================
    % Returns:
    %       manifest: validated installation settings || type: struct || format: packages, git, down, improve, supplement
    % =================================================================================================================
    % Throws:
    %       File read or validation errors. Validation errors report file, line, field and raw text.
    % =================================================================================================================
    % Updates:
    %       2026-12-03: Require all formal package entries, including disabled packages.
    % =================================================================================================================
    % Examples:
    %       manifest = load_install_manifest("Configurefiles/INSTALL.json");
    % =================================================================================================================

    source = fileread(file, 'Encoding', 'UTF-8');
    if startsWith(source, char(65279))
        source = source(2:end);
    end
    stringPattern = '"(?:\\(?:["\\/bfnrt]|u[0-9a-fA-F]{4})|[^"\\\x00-\x1f])*"'; % JSON 字符串及其合法转义。
    numberPattern = '-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?'; % JSON 十进制数，约束前导零及小数位。
    % 非空白字符也单独匹配，确保非法字符不会被跳过。
    [offsets, ends, tokens] = regexp(source, [stringPattern, '|', numberPattern, '|true|false|null|[^ \t\r\n]'], ...
        'start', 'end', 'match');
    offsets(end + 1) = numel(source) + 1;
    ends(end + 1) = numel(source);
    tokens{end + 1} = '';
    [newlines, newlineEnds] = regexp(source, '\r\n|\n|\r');
    locations = containers.Map('KeyType', 'char', 'ValueType', 'any');
    members = containers.Map('KeyType', 'char', 'ValueType', 'any');
    cursor = 1;
    scan_value('$', 1);
    if ~isempty(tokens{cursor})
        invalid_json('$');
    end
    manifest = jsondecode(source);

    require_fields('$', {'packages', 'git', 'down', 'improve'}, {'@@comments', 'supplement'});
    if isKey(members, '$.@@comments')
        for key = members('$.@@comments')
            require_kind(['$.@@comments.', key{1}], '"');
        end
    elseif isKey(locations, '$.@@comments')
        require_kind('$.@@comments', '{');
    end

    require_fields('$.packages', {'gitclone', 'download', 'modules', 'builtin'}, {});
    for group = {'modules', 'builtin'}
        groupPath = ['$.packages.', group{1}];
        require_fields(groupPath, {'PATH'}, {});
        require_text_list([groupPath, '.PATH']);
    end

    common = {'INSTALL', 'SETPATH', 'PATH'}; % 安装与注册路径独立开关，取消注册也需要包路径。
    % 正式安装清单支持的包名，与 Configurefiles/INSTALL.json 对应。禁用的包也须声明。
    packageNames.gitclone = {'matFigure', 'matFVCOM', 'matNC', 'matWRF', 'HYCOM2FVCOM', ...
        'WRF2FVCOM', 'OceanData', 'FVCOM_NML', 'Course', 'nctoolbox', 'cdt', 'vtkToolbox', ...
        'TMDToolbox_v2_5', 'TMDToolbox_v3_0', 'kmz2struct', 'inpolygons_pkg', 'JSONLab', ...
        'OceanMesh2D', 'ann_wrapper', 'ZoomPlot', 'htool', 'export_fig', 'plot_google_map', ...
        'genpath2', 'irfu_matlab', 'WW3_tools', 'funcsign', 'kml_toolbox', 'MATLAB_PLOT_CHEAT_SHEET', ...
        'matlabPlotCheatsheet', 'visualization_cheat_sheet', 'googleearthtoolbox', 'mitgcm_toolbox', ...
        'ParforProgMon', 'ocean_data_tools', 'gcmfaces', 'RPSstuff', 'kriging', 'variogramfit', ...
        'topotoolbox', 'MESH2D', 'ipi4d', 'inpoly', 'FVCOMToolbox_v2', 'matlab_schemer', 'freezeColors', 'yaml'};
    packageNames.download = {'m_map', 't_tide', 'gshhs', 'etopo1', 'ETOPO1_Bed_g_gmt4', ...
        'ETOPO1_Ice_g_gmt4', 'seawater', 'GSW', 'WindRose', 'mexcdf', 'DHIMIKE', 'dace', 'UTide', 'Mesh2d'};
    for group = {'gitclone', 'download'}
        groupName = group{1};
        groupPath = ['$.packages.', groupName];
        require_fields(groupPath, packageNames.(groupName), {});
        for name = members(groupPath)
            entryPath = [groupPath, '.', name{1}];
            package = manifest.packages.(groupName).(name{1});
            installKeys = {'URL', 'CHECK'}; % 实际安装时使用的来源与存在性检查。
            defaults = struct('URL', '', 'CHECK', {{}});
            textKeys = {'PATH', 'URL'}; % 各包共有的文本字段。
            if strcmp(groupName, 'gitclone')
                installKeys = [installKeys, {'DEPTH', 'BRANCH'}];
                textKeys = [textKeys, {'BRANCH'}];
                defaults.DEPTH = 0; % 完整 Git 历史，单位为提交数；只供禁用的条目补齐结构。
                defaults.BRANCH = '';
            else
                installKeys = [installKeys, {'LOCALFILE'}];
                if strcmp(name{1}, 'Mesh2d')
                    installKeys = [installKeys, {'VERSION'}]; % Mesh2d 的解压路径包含版本。
                end
                downloadText = {'LOCALFILE', 'VERSION', 'INDEX', 'MANUAL', 'MATHWORKS'}; % 缓存路径、版本及参考链接。
                if strcmp(name{1}, 'mexcdf')
                    downloadText = [downloadText, {'URL_1', 'LOCALFILE_1', 'VERSION_1', 'SVN'}]; % 备用来源资料。
                    defaults.CHECK_1 = {};
                end
                for key = downloadText
                    defaults.(key{1}) = '';
                end
                textKeys = [textKeys, downloadText];
            end
            require_fields(entryPath, common, fieldnames(defaults)');
            require_kind([entryPath, '.INSTALL'], 'tf');
            require_kind([entryPath, '.SETPATH'], 'tf');
            install = package.INSTALL && package.SETPATH;
            if install
                for key = installKeys(~ismember(installKeys, members(entryPath)))
                    require_present([entryPath, '.', key{1}]);
                end
            end

            for key = textKeys
                field = [entryPath, '.', key{1}];
                if isKey(locations, field)
                    require_kind(field, '"');
                    if install && ismember(key{1}, installKeys) && isempty(strtrim(package.(key{1})))
                        report('Mbaysalt:InvalidManifestField', field, locations(field), '启用安装时需要非空配置');
                    end
                end
            end
            if isfield(package, 'CHECK')
                require_check([entryPath, '.CHECK'], package.CHECK, ~install);
            end
            if isfield(package, 'DEPTH')
                require_integer([entryPath, '.DEPTH'], package.DEPTH, -1); % Git 深度：-1 与 0 代表完整历史。
            end
            if isfield(package, 'CHECK_1')
                require_check([entryPath, '.CHECK_1'], package.CHECK_1, true);
            end
            for key = setdiff(fieldnames(defaults)', members(entryPath), 'stable')
                package.(key{1}) = defaults.(key{1});
            end
            manifest.packages.(groupName).(name{1}) = package;
        end
    end

    gitOverrides = {'path', 'mirror', 'username', 'password'}; % Git 路径、镜像和凭据覆盖，默认不覆盖。
    gitNotes = {'method_1', 'method_2'}; % Git 方法的可选说明字段。
    require_fields('$.git', {'method'}, [gitOverrides, gitNotes]);
    for key = members('$.git')
        require_kind(['$.git.', key{1}], '"');
    end
    for key = setdiff(gitOverrides, members('$.git'), 'stable')
        manifest.git.(key{1}) = '';
    end
    if ~any(strcmpi(manifest.git.method, {'AUTO', 'CMD', 'MATLAB'}))
        report('Mbaysalt:InvalidGitMethod', '$.git.method', locations('$.git.method'), 'git.method 应为 AUTO、CMD 或 MATLAB');
    end
    if strcmpi(manifest.git.method, 'MATLAB') && isMATLABReleaseOlderThan("R2023b")
        report('Mbaysalt:InvalidGitMethod', '$.git.method', locations('$.git.method'), '原生 Git 需要 MATLAB R2023b 或更新版本');
    end

    require_fields('$.down', {'thread'}, {});
    require_integer('$.down.thread', manifest.down.thread, 1); % 下载并发数，单位：线程。

    % 正式改进开关和需要单独声明补充文件的改进项。
    improvements = {'t_tide', 'setup_nctoolbox_java', 'matFVCOM', 'mexcdf', 'm_gshhs', ...
        'm_etopo2', 'ann_wrapper', 'DHIMIKE', 'irfu_matlab', 'matFigure', 'tmd_v2_5_parpool', 'cftime', 'cdt'};
    require_fields('$.improve', improvements, {});
    for name = improvements
        require_kind(['$.improve.', name{1}], 'tf');
    end
    if isKey(locations, '$.supplement')
        require_fields('$.supplement', {}, {'matFVCOM', 'matFigure', 'matWRF', 'cdt'});
        for name = members('$.supplement')
            entryPath = ['$.supplement.', name{1}];
            require_fields(entryPath, {'PATH_IN', 'PATH_OUT', 'FILES'}, {});
            require_kind([entryPath, '.PATH_IN'], '"');
            require_kind([entryPath, '.PATH_OUT'], '"');
            require_text_list([entryPath, '.FILES']);
        end
    else
        manifest.supplement = struct();
    end
    for name = {'matFVCOM', 'matFigure', 'cdt'}
        dependency = ['$.supplement.', name{1}];
        if manifest.improve.(name{1}) && ~isKey(locations, dependency)
            require_present(dependency);
        end
    end

    function scan_value(field, keyIndex)
        % 扫描一个 JSON 值，保存原始键、键位置和首个值标记。重复键在 jsondecode 改名之前报错。
        valueIndex = cursor;
        token = tokens{cursor};
        locations(field) = [keyIndex, valueIndex];
        if strcmp(token, '{')
            cursor = cursor + 1;
            names = {};
            if ~strcmp(tokens{cursor}, '}')
                while true
                    keyIndex = cursor;
                    if isempty(tokens{cursor}) || tokens{cursor}(1) ~= '"' || numel(tokens{cursor}) < 2
                        invalid_json(field);
                    end
                    rawKey = jsondecode(tokens{cursor});
                    child = [field, '.', rawKey];
                    cursor = cursor + 1;
                    if ~strcmp(tokens{cursor}, ':')
                        invalid_json(child);
                    end
                    cursor = cursor + 1;
                    if ismember(rawKey, names)
                        first = locations(child);
                        report('Mbaysalt:DuplicateManifestField', child, [keyIndex, cursor], ...
                            sprintf('配置字段重复，首次出现行号=%d', line_number(first(1))));
                    end
                    if ~isvarname(rawKey) && ~strcmp(child, '$.@@comments')
                        report('Mbaysalt:UnknownManifestField', child, [keyIndex, cursor], '未知配置字段');
                    end
                    names{end + 1} = rawKey; %#ok<AGROW>
                    scan_value(child, keyIndex);
                    if ~strcmp(tokens{cursor}, ',')
                        break
                    end
                    cursor = cursor + 1;
                end
            end
            members(field) = names;
            if ~strcmp(tokens{cursor}, '}')
                invalid_json(field);
            end
        elseif strcmp(token, '[')
            cursor = cursor + 1;
            index = 1;
            if ~strcmp(tokens{cursor}, ']')
                while true
                    scan_value(sprintf('%s[%d]', field, index), cursor);
                    index = index + 1;
                    if ~strcmp(tokens{cursor}, ',')
                        break
                    end
                    cursor = cursor + 1;
                end
            end
            if ~strcmp(tokens{cursor}, ']')
                invalid_json(field);
            end
        elseif isempty(token) || ~(any(strcmp(token, {'true', 'false', 'null'})) ...
                || (token(1) == '"' && numel(token) >= 2) ...
                || ~isempty(regexp(token, ['^', numberPattern, '$'], 'once')))
            invalid_json(field);
        end
        cursor = cursor + 1;
    end

    function require_fields(field, required, optional)
        % 校验对象的必需和允许字段。field 为完整 JSON 路径。
        require_kind(field, '{');
        names = members(field);
        unknownNames = setdiff(names, [required, optional], 'stable');
        if ~isempty(unknownNames)
            child = [field, '.', unknownNames{1}];
            report('Mbaysalt:UnknownManifestField', child, locations(child), '未知配置字段');
        end
        missingNames = setdiff(required, names, 'stable');
        if ~isempty(missingNames)
            require_present([field, '.', missingNames{1}]);
        end
    end

    function require_present(field)
        % 参数 field 为缺失字段的完整路径。无返回值，抛出 MissingManifestField 并定位最近存在的对象。
        parent = field;
        while ~isKey(locations, parent)
            parent = parent(1:find(parent == '.', 1, 'last') - 1);
        end
        report('Mbaysalt:MissingManifestField', field, locations(parent), '缺少配置字段');
    end

    function require_kind(field, initials)
        % 按 JSON 值的首字符校验种类，区分 []、{}、"" 与 null。
        location = locations(field);
        if ~any(tokens{location(2)}(1) == initials)
            report('Mbaysalt:InvalidManifestField', field, location, '配置字段类型错误');
        end
    end

    function require_text_list(field)
        % 校验路径列表，允许显式 []，元素必须为字符串。
        require_kind(field, '[');
        index = 1;
        item = sprintf('%s[%d]', field, index);
        while isKey(locations, item)
            require_kind(item, '"');
            index = index + 1;
            item = sprintf('%s[%d]', field, index);
        end
    end

    function require_check(field, value, allowEmpty)
        % 参数 field 定位 JSON 字段；value 是校验内容；allowEmpty 允许停用或备用检查为空。
        % 无返回值；非字符串列表或非法的 exist 目标、查询类型与返回码报 InvalidManifestField。
        require_text_list(field);
        if allowEmpty && isempty(value)
            return
        end
        if numel(value) ~= 3 || isempty(value{1}) ...
                || ~ismember(value{2}, {'var', 'builtin', 'class', 'dir', 'file'}) ...
                || ~ismember(str2double(value{3}), [0, 1, 2, 3, 4, 5, 6, 7, 8])
            report('Mbaysalt:InvalidManifestField', field, locations(field), 'CHECK 应包含目标、查询类型和 exist 返回码');
        end
    end

    function require_integer(field, value, minimum)
        % 校验清单中有下限的整数，拒绝隐式空值与逻辑值。
        if ~(isnumeric(value) && isscalar(value) && isfinite(value) && value >= minimum && fix(value) == value)
            report('Mbaysalt:InvalidManifestField', field, locations(field), '配置字段整数值超出范围');
        end
    end

    function invalid_json(field)
        % 报告第一个不符合 JSON 语法的位置。
        report('Mbaysalt:InvalidManifestJSON', field, [cursor, cursor], 'JSON 语法错误');
    end

    function line = line_number(tokenIndex)
        % 将源文本字符位置转换成从 1 开始的行号。
        line = 1 + nnz(newlines < offsets(tokenIndex));
    end

    function report(id, field, location, message)
        % id、field、location 和 message 为错误标识、字段、记号位置及原因。
        % 无返回值；抛出包含字段路径和物理原行的配置异常。
        line = line_number(location(1));
        boundaries = [0, newlineEnds];
        stops = [newlines, numel(source) + 1];
        rawLine = source(boundaries(line) + 1:stops(line) - 1);
        if isempty(rawLine) && isempty(tokens{location(1)})
            rawLine = '<EOF>';
        end
        error(id, '%s: file=%s, line=%d, key=%s, content=%s', message, file, line, field, rawLine);
    end
end
