function varargout = read_conf(confin, varargin)
    %       Read configuration file from *.conf file
    % =================================================================================================================
    % Parameter:
    %       confin: configuration file             || required: True || type: char or string  ||  format: *.conf
    %       varargin: (optional input)
    %           varargin{1}: keyToGet              || required: False|| type: char or string  ||  format: 'f2dmFile'
    % =================================================================================================================
    % Returns:
    %       varargout: (optional output)
    %         nargin == 1:
    %           varargout{1}: struct               || required: False|| type: struct          ||  format: struct(1*1)
    %           varargout{2}: struct               || required: False|| type: struct          ||  format: struct(n*1) --> name value
    %           varargout{3}: struct               || required: False|| type: struct          ||  format: struct(1*n) --> line rawLine
    %         nargin == 2:
    %           varargout{1}: value                || required: False|| type: any             ||  format: '/Users/.../f2dmFile.2dm'
    %           varargout{2}: struct               || required: False|| type: struct          ||  format: struct(1*1)
    %           varargout{3}: struct               || required: False|| type: struct          ||  format: struct(n*1) --> name value
    %           varargout{4}: struct               || required: False|| type: struct          ||  format: struct(1*n) --> line rawLine
    % =================================================================================================================
    % Throws:
    %       InvalidLine, DuplicateKey, ReservedKey or MissingKey for invalid records or lookups.
    % =================================================================================================================
    % Updates:
    %       ****-**-**:     Created,                by Christmas;
    %       2024-12-10:     Added key:FILEPATH,     by Christmas;
    %       2026-01-06:     Fixed strfind maybe >1, by Christmas;
    %       2026-11-22:     Safe array parsing,     by Christmas;
    %       2026-11-22:     Fixed digit key values, by Christmas;
    %       2026-11-23:     Unified value rules,     by Christmas;
    %       2026-12-03:     Validate lines, keys, lists and dicts with source locations;
    % =================================================================================================================
    % Examples:
    %       conf = read_conf(confin)
    %       [conf, kv] = read_conf(confin)
    %       Value = read_conf(confin, 'f2dmFile')
    %       [Value, conf, kv] = read_conf(confin, 'f2dmFile')
    %       [conf, kv, locations] = read_conf(confin)
    % =================================================================================================================

    arguments (Input)
        confin % {mustBeFile}
    end

    arguments (Repeating)
        varargin
    end

    commentPrefixes = {'#', '!', '//', ';'}; % 整行注释的起始标记。
    inlineCommentPattern = '"(?:\\.|[^"\\])*"|''(?:\\.|[^''\\])*''|#'; % 跳过带引号的文本，定位外部井号。
    reservedKeys = {'FILEPATH', 'DEFAULT'}; % 读取后自动加入的键。

    fid = fopen(confin, 'r', 'n', 'UTF-8');
    if fid == -1
        error('Cannot open file %s', confin);
    end
    closeFile = onCleanup(@() fclose(fid)); %#ok<NASGU>

    lineNumber = 0;
    keys = {};
    values = {};
    locations = struct('line', {}, 'rawLine', {});
    includeLocations = nargout >= 3 + (nargin > 1);
    firstLines = containers.Map('KeyType', 'char', 'ValueType', 'double');
    invalidKey = '';
    while true
        rawLine = fgetl(fid);
        if ~ischar(rawLine)
            break
        end
        lineNumber = lineNumber + 1;
        if lineNumber == 1
            rawLine = strip(rawLine, char(65279)); % UTF-8 BOM
        end
        line = strip(rawLine);
        if isempty(line) || startsWith(line, commentPrefixes)
            continue
        end

        [positions, markers] = regexp(line, inlineCommentPattern, 'start', 'match');
        comment = find(strcmp(markers, '#'), 1);
        if ~isempty(comment)
            line = strip(line(1:positions(comment) - 1));
        end
        separator = find(line == '=', 1);
        if isempty(separator) || any(ismember(line(1:separator - 1), '{:'))
            head = regexp(line, '^[^\s:]+', 'match', 'once'); % 缺少赋值符时取行首的候选键。
            if isempty(head) || any(ismember(head, '{}='))
                head = '<missing>';
            end
            error('read_conf:InvalidLine', '配置行缺少等号: file=%s, line=%d, key=%s, content=%s', ...
                confin, lineNumber, head, rawLine);
        end

        key = strip(line(1:separator - 1));
        if isempty(key)
            error('read_conf:InvalidLine', '配置行键名为空: file=%s, line=%d, key=<empty>, content=%s', ...
                confin, lineNumber, rawLine);
        end
        if isstrprop(key(1), 'digit')
            key = ['f', key];
        end

        if any(strcmp(key, reservedKeys))
            error('read_conf:ReservedKey', '配置键为保留键: file=%s, line=%d, key=%s, content=%s', ...
                confin, lineNumber, key, rawLine);
        end
        if isKey(firstLines, key)
            error('read_conf:DuplicateKey', '配置键重复: file=%s, line=%d, firstLine=%d, key=%s, content=%s', ...
                confin, lineNumber, firstLines(key), key, rawLine);
        end
        firstLines(key) = lineNumber;
        keys{end + 1} = key; %#ok<AGROW>
        location = struct('line', lineNumber, 'rawLine', rawLine);
        if isempty(invalidKey) && ~isvarname(key) && ~iskeyword(key)
            invalidKey = key;
            invalidLocation = location;
        end
        values{end + 1} = parse_value(strip(line(separator + 1:end)), confin, key, location); %#ok<AGROW>
        if includeLocations
            locations(end + 1) = location; %#ok<AGROW>
        end
    end

    if ~isempty(invalidKey)
        % 保留重复键优先的诊断顺序，避免 cell2struct 回显非法键。
        rawLine = invalidLocation.rawLine;
        error('read_conf:InvalidLine', '配置键无效: file=%s, line=%d, key=%s, content=%s', ...
            confin, invalidLocation.line, invalidKey, rawLine);
    end
    keys{end + 1} = 'FILEPATH';
    values{end + 1} = confin;
    [conf, pairs] = KeyValue2Struct(keys, values);
    conf.DEFAULT = conf;
    if nargin == 1
        varargout = {conf, pairs, locations};
    else
        requestedKey = convertStringsToChars(varargin{1});
        key = requestedKey;
        if ~isempty(key) && isstrprop(key(1), 'digit')
            key = ['f', key];
        end
        if ~isfield(conf, key)
            error('read_conf:MissingKey', '缺少配置项: file=%s, line=EOF, key=%s, content=<missing>', confin, requestedKey);
        end
        varargout = {conf.(key), conf, pairs, locations};
    end
end

function value = parse_value(value, file, key, location)
    % 转换值文本并返回对应类型。列表或字典格式错误会报告 file、key 和原行 location。
    value = del_quotation(value);

    if isempty(value)
        value = [];
    elseif strcmpi(value, '.True.') % 不区分大小写
        value = true;
    elseif strcmpi(value, '.False.')
        value = false;
    elseif startsWith(value, '[')

        [array, ok] = parse_conf_array(value);

        if ok
            value = array;
        else
            try
                value = listStr_to_cell(value);
            catch problem
                if ~strcmp(problem.identifier, 'listStr_to_cell:InvalidSyntax')
                    rethrow(problem);
                end
                error('read_conf:InvalidLine', '%s: file=%s, line=%d, key=%s, content=%s', ...
                    problem.message, file, location.line, key, location.rawLine);
            end
        end

    elseif startsWith(value, '{')
        value = json_to_struct(value, [], file, key, location);
    elseif is_conf_number(value)
        value = str2double(value);
    end

end

function [result, ok] = parse_conf_array(source)
    % Parse a bracketed numeric array without executing code: + - * / ^, parentheses,
    % unary signs, colon ranges, nested [], ';' rows and constants pi Inf true false;
    % anything else returns ok = false.
    number = '(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?'; % 数组中的无符号十进制数，可带指数。
    identifier = '[A-Za-z_]\w*'; % 待识别的常量名。
    pattern = [number '|' identifier '|\S']; % 匹配数值、标识符或单个非空白字符。
    [first, last, tokens] = regexp(source, pattern, 'start', 'end', 'match');
    tokens{end + 1} = ''; % End marker for lookahead.
    pos = 2; % read_conf already recognized the opening bracket.
    max_depth = 64; % [, ( 与一元符号共用的最大嵌套层数，单位：层；超出按解析失败处理。
    depth = 1; % 嵌套深度，外层 [ 计为第 1 层。
    ok = false;
    result = [];
    try
        result = matrix();
        if pos ~= numel(tokens)
            invalid();
        end
        ok = true;
    catch ME
        if ~strcmp(ME.identifier, 'parse_conf_array:Invalid')
            rethrow(ME)
        end
    end

    function out = matrix()
        % Read rows up to the matching closing bracket; preserve MATLAB concatenation.
        rows = {};
        blocks = {};
        while ~strcmp(tokens{pos}, ']')
            if strcmp(tokens{pos}, '[')
                pos = pos + 1;
                depth = depth + 1;
                if depth > max_depth
                    invalid();
                end
                block = matrix();
                depth = depth - 1;
            else
                block = expression(0, true);
                if strcmp(tokens{pos}, ':')
                    pos = pos + 1;
                    second = expression(0, true);
                    if strcmp(tokens{pos}, ':')
                        pos = pos + 1;
                        block = colon_operand(block):colon_operand(second):colon_operand(expression(0, true));
                    else
                        block = colon_operand(block):colon_operand(second);
                    end
                end
            end
            blocks{end + 1} = block; %#ok<AGROW>
            switch tokens{pos}
                case ';'
                    rows{end + 1} = join_blocks(blocks, 2); %#ok<AGROW>
                    blocks = {};
                    pos = pos + 1;
                case ','
                    pos = pos + 1;
                case ']'
                    break
                otherwise
                    if pos == numel(tokens) || first(pos) == last(pos - 1) + 1
                        invalid();
                    end
            end
        end
        require(']');
        if ~isempty(blocks)
            rows{end + 1} = join_blocks(blocks, 2);
        end
        out = join_blocks(rows, 1);
    end

    function out = join_blocks(parts, dimension)
        % Concatenate numeric cells along dimension 1 (rows) or 2 (columns).
        if isempty(parts)
            out = [];
        else
            try
                out = cat(dimension, parts{:});
            catch
                invalid();
            end
        end
    end

    function out = expression(minimum, inRow)
        % Parse scalar arithmetic with precedence levels 1 (sum) to 4 (power).
        token = tokens{pos};
        pos = pos + 1;
        if strcmp(token, '(')
            depth = depth + 1;
            if depth > max_depth
                invalid();
            end
            out = expression(0, false);
            require(')');
            depth = depth - 1;
        elseif any(strcmp(token, {'+', '-'}))
            depth = depth + 1;
            if depth > max_depth
                invalid();
            end
            out = expression(3, inRow); % Unary signs bind below exponentiation.
            depth = depth - 1;
            if strcmp(token, '-')
                out = -out;
            end
        else
            if strcmp(token, 'pi')
                out = pi;
            elseif strcmp(token, 'Inf')
                out = Inf;
            elseif strcmp(token, 'NaN')
                out = NaN;
            elseif strcmp(token, 'true')
                out = 1;
            elseif strcmp(token, 'false')
                out = 0;
            elseif isempty(token) || isempty(regexp(token, ['^' number '$'], 'once'))
                invalid();
            else
                out = str2double(token);
            end
        end
        while true
            op = tokens{pos};
            switch op
                case {'+', '-'}
                    % In an array [1 -2] contains two values, [1 - 2] contains one.
                    if inRow && first(pos) > last(pos - 1) + 1 && pos < numel(first) && first(pos + 1) == last(pos) + 1
                        return
                    end
                    level = 1;
                case {'*', '/'}
                    level = 2;
                case '^'
                    level = 4;
                otherwise
                    return
            end
            if level < minimum
                return
            end
            pos = pos + 1;
            rhs = expression(level + 1, inRow);
            switch op
                case '+'
                    out = out + rhs;
                case '-'
                    out = out - rhs;
                case '*'
                    out = out * rhs;
                case '/'
                    out = out / rhs;
                case '^'
                    out = out ^ rhs;
                    if ~isreal(out)
                        invalid();
                    end
            end
        end
    end

    function require(expected)
        % Consume one required delimiter, raising the internal parse error on mismatch.
        if ~strcmp(tokens{pos}, expected)
            invalid();
        end
        pos = pos + 1;
    end

    function s = colon_operand(v)
        % MATLAB colon uses the first element of array operands and requires finite scalars.
        if isempty(v) || ~isnumeric(v)
            invalid();
        end
        s = v(1);
        if ~isreal(s) || ~isfinite(s)
            invalid();
        end
    end

    function invalid()
        error('parse_conf_array:Invalid', 'Unsupported array syntax.');
    end
end

function tf = is_conf_number(value)
    % Local scalar-number check for read_conf values; shared is_number.m is unchanged.
    numberPattern = '^[+-]?([0-9]+\.?[0-9]*|\.[0-9]+)([eE][+-]?[0-9]+)?$'; % 可带符号和指数的十进制标量。
    specialPattern = '^[+-]?(nan|inf)$'; % 可带符号的特殊数值。
    tf = ~isempty(regexp(value, numberPattern, 'once')) || ~isempty(regexp(value, specialPattern, 'once', 'ignorecase'));
end
