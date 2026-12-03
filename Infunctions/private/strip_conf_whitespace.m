function [text, whitespace] = strip_conf_whitespace(text)
    %       Trim configuration whitespace from both ends of a character row.
    % =================================================================================================================
    % Parameters:
    %       text: configuration text || required: True || type: char row || example: ' value '
    % =================================================================================================================
    % Returns:
    %       text: trimmed text                 || type: char    || example: 'value'
    %       whitespace: internal whitespace   || type: logical || format: mask aligned with text
    % =================================================================================================================
    % Updates:
    %       2026-12-03: Use the same whitespace rules for lists and quoted values.
    % =================================================================================================================
    % Examples:
    %       [text, whitespace] = strip_conf_whitespace(' a b ');
    % =================================================================================================================

    extraSpaces = char([133, 160, 8199, 8239]); % Python 识别的换行、无断行空格和数字空格。
    whitespace = isspace(text) | ismember(text, extraSpaces);
    bounds = find(~whitespace);
    if isempty(bounds)
        text = '';
        whitespace = false(1, 0);
    else
        text = text(bounds(1):bounds(end));
        whitespace = whitespace(bounds(1):bounds(end));
    end
end
