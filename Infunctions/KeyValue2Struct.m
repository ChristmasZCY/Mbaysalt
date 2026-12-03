function varargout = KeyValue2Struct(key_cell, value_cell, key_searched)
    %       Convert keys and values to struct
    % =================================================================================================================
    % Parameter:
    %       key_cell: key of struct               || required: True || type: cell   || example: {"key1","key2"}
    %       value_cell: value of struct           || required: True || type: cell   || example: {"value1","value2"}
    %       key_searched: searched key            || required: False|| type: text.  || example: "key1"
    % =================================================================================================================
    % Returns:
    %       varargout:
    %         nargin == 2:
    %           struct                            || required: True || type: struct || example: struct('key1','value1','key2','value2')
    %           struct with fields name and value || required: True || type: struct || example: struct('name',{'key1','key2'},'value',{'value1','value2'})'
    %         nargin == 3:
    %           value of key_searched                 || required: False|| type: string || example: "value1"
    %           struct                            || required: True || type: struct || example: struct('key1','value1','key2','value2')
    %           struct with fields name and value || required: True || type: struct || example: struct('name',{'key1','key2'},'value',{'value1','value2'})'
    % =================================================================================================================
    % Throws:
    %       DuplicateKey, InvalidKey or MissingKey. Key positions start at 1.
    % =================================================================================================================
    % Updates:
    %       2026-12-03: Reject invalid, duplicate and missing keys.
    % =================================================================================================================
    % Examples:
    %       Struct = KeyValue2Struct(key_cell,value_cell);
    %       [value1,Struct] = KeyValue2Struct(key_cell,value_cell,'key1');
    %       [a,b,c] = KeyValue2Struct({'a','b'},{1,2},'a');
    % =================================================================================================================

    keys = cellfun(@convertStringsToChars, key_cell(:).', 'UniformOutput', false);
    values = value_cell(:).';
    firstPositions = containers.Map('KeyType', 'char', 'ValueType', 'double');
    for i = 1:numel(keys)
        key = keys{i};
        if ~isempty(key) && isstrprop(key(1), 'digit')
            key = ['f', key];
            keys{i} = key;
        end
        if isKey(firstPositions, key)
            error('KeyValue2Struct:DuplicateKey', '配置键重复: key=%s, position=%d, firstPosition=%d', ...
                key, i, firstPositions(key));
        end
        firstPositions(key) = i;
    end

    try
        data = cell2struct(values, keys, 2);
    catch problem
        if ~strcmp(problem.identifier, 'MATLAB:Cell2Struct:InvalidFieldName')
            rethrow(problem);
        end
        position = find(~cellfun(@isvarname, keys) & ~cellfun(@iskeyword, keys), 1);
        error('KeyValue2Struct:InvalidKey', '配置键无效: key=%s, position=%d', keys{position}, position);
    end
    pairs = cell2struct([keys; values].', {'name', 'value'}, 2);
    if nargin == 2
        varargout = {data, pairs};
    else
        key = convertStringsToChars(key_searched);
        if ~isfield(data, key)
            error('KeyValue2Struct:MissingKey', '缺少配置项: key=%s', key);
        end
        varargout = {data.(key), data, pairs};
    end
end
