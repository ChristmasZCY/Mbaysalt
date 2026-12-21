function set_proxy(TF, options)
    %       Save MATLAB Web proxy preferences for the current user.
    % =================================================================================================================
    % Parameters:
    %           TF:       whether to use proxy            || required: False || type: bool   || default: true
    %           host:     proxy host                      || required: False || type: text   || default: '127.0.0.1'
    %           port:     proxy port                      || required: False || type: text   || default: '7890'
    %
    % =================================================================================================================
    % Returns:
    %       None
    % =================================================================================================================
    % Throws:
    %       Invalid host or port, or an error saving MATLAB Web settings.
    % =================================================================================================================
    % Updates:
    %       2024-02-09:     Created, by Christmas;
    % =================================================================================================================
    % Examples:
    %       set_proxy(true);
    %       set_proxy(false);
    %       set_proxy(true, 'host', '127.0.0.1');
    %       set_proxy(true, 'port', '7890');
    %       set_proxy(true, 'host', '127.0.0.1', 'port', '7890');
    % =================================================================================================================

    arguments
        TF (1,1) logical = true
        options.host (1,1) string {mustBeNonzeroLengthText} = "127.0.0.1"
        options.port (1,1) string = "7890"
    end

    web = settings().matlab.web;
    if TF
        validateattributes(str2double(options.port), {'numeric'}, {'integer', '>=', 1, '<=', 65535}, mfilename, 'port');
        web.ProxyHost.PersonalValue = char(options.host);
        web.ProxyPort.PersonalValue = char(options.port);
    end
    web.UseProxy.PersonalValue = TF;
end
