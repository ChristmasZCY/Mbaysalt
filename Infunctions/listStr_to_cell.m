function varargout = listStr_to_cell(str, index)
    %       Convert str of python list format to matlab cell
    % =================================================================================================================
    % Parameters:
    %       str: str of python list format   || required: True || type: string || example: "['key1','key2','key3']"
    %       index: index of cell             || required: False|| type: int    || example: 1
    % =================================================================================================================
    % Returns:
    %       varargout:
    %         nargin == 1:
    %           cell                  || required: False|| type: cell   || example: {'key1','key2','key3'}
    %         nargin == 2:
    %           value                 || required: False|| type: string || example: 'key1'
    %           cell                  || required: False|| type: cell   || example: {'key1','key2','key3'}
    % =================================================================================================================
    % Throws:
    %       InvalidSyntax for unbalanced quotes or delimiters. An invalid index raises an indexing error.
    % =================================================================================================================
    % Updates:
    %       2026-12-03: Validate quotes and delimiters before splitting list items.
    % =================================================================================================================
    % Examples:
    %       C = listStr_to_cell(str)
    %       [value, C] = listStr_to_cell(str,1)
    % =================================================================================================================

    openers = '[({'; % 按位置与右括号一一对应。
    closers = '])}'; % 各类括号的闭合符。
    quoteStarts = [openers, ',;']; % 允许开启引号的前一个非空白字符。
    quoteEnds = [',;', closers]; % 允许紧跟闭合引号的非空白字符。
    quotes = '''"'; % 支持的单引号和双引号。

    [str, whitespace] = strip_conf_whitespace(convertStringsToChars(str));
    if ~startsWith(str, '[')
        error('listStr_to_cell:InvalidSyntax', '配置列表括号不匹配');
    end
    expected = repmat(' ', 1, numel(str));
    depth = 0;
    quote = '';
    escaped = false;
    afterQuote = false;
    previous = '';
    for i = 1:numel(str)
        ch = str(i);
        if ~isempty(quote)
            if escaped
                escaped = false;
            elseif ch == '\'
                escaped = true;
            elseif ch == quote
                quote = '';
                afterQuote = true;
            end
            continue
        end
        if whitespace(i)
            continue
        end
        if afterQuote && ~any(ch == quoteEnds)
            error('listStr_to_cell:InvalidSyntax', '配置列表引号未闭合');
        end
        afterQuote = false;
        opening = find(openers == ch, 1);
        if any(ch == quotes)
            if ~any(previous == quoteStarts)
                error('listStr_to_cell:InvalidSyntax', '配置列表引号未闭合');
            end
            quote = ch;
        elseif ~isempty(opening)
            depth = depth + 1;
            expected(depth) = closers(opening);
        elseif any(ch == closers)
            if ch ~= expected(depth) || (depth == 1 && i ~= numel(str))
                error('listStr_to_cell:InvalidSyntax', '配置列表括号不匹配');
            end
            depth = depth - 1;
        end
        previous = ch;
    end
    if ~isempty(quote)
        error('listStr_to_cell:InvalidSyntax', '配置列表引号未闭合');
    end
    if depth ~= 0
        error('listStr_to_cell:InvalidSyntax', '配置列表括号不匹配');
    end

    % 与 Alaea 一致，校验后按每个逗号拆分，包含引号和括号内的逗号。
    items = cellfun(@del_quotation, strsplit(str(2:end - 1), ','), 'UniformOutput', false);
    items = items(~cellfun(@isempty, items));
    if nargin > 1
        varargout = {items{index}, items};
    else
        varargout = {items};
    end
end
