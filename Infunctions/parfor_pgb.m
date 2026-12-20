classdef parfor_pgb < handle
    %       parfor progress bar
    % =================================================================================================================
    % Parameter:
    %       N:  num of parfor                   || required: True || type: double       || example: 50
    %       varargin:   (optional)
    %           LineN:  nextline print or not   || required: False|| type: namevalue    || example: 'LineN',false
    % =================================================================================================================
    % Returns:
    %       None
    % =================================================================================================================
    % Update:
    %       2024-12-20:     Created,                     by Christmas;
    %       2026-11-22:     Unique ipcfile per instance, by Christmas;
    %       2026-11-22:     Fixed iterate default,       by Christmas;
    % =================================================================================================================
    % Example:
    %       clm
    %       hbar = parfor_pgb(100,'LineN',true);
    %       parfor i=1:100
    %           pause(rand);
    %           if mod(i,5) == 0
    %               hbar.iterate(5);   % update progress by one iteration
    %           end
    %       end
    %       hbar.close
    % =================================================================================================================

    properties
        N; % 总迭代次数
        Nnum = 0; % 迭代次数
        widthBar = 50; % 宽度
        percent = 0; % 0.99
        LineN = true;
    end

    properties (SetAccess = private)
        ipcfile % Workers for this instance append to the same, exclusively created file.
    end

    methods

        function obj = parfor_pgb(N, varargin)
            % 输入为迭代次数 N 和可选 LineN，返回进度条。无法独占临时目录或创建文件时抛出异常。
            varargin = read_varargin(varargin, {'LineN'}, {obj.LineN});
            obj.LineN = LineN;
            obj.N = N;
            % mkdir 遇到已存在的目录也返回成功，同时返回消息，不能复用该目录。
            folder = tempname;
            [created, message] = mkdir(folder);
            if ~created || ~isempty(message)
                error('parfor_pgb:CreateDirectory', 'Cannot create %s: %s', folder, message);
            end
            obj.ipcfile = fullfile(folder, 'parfor_pgb.txt');
            [fid, message] = fopen(obj.ipcfile, 'w');
            if fid == -1
                rmdir(folder);
                error('parfor_pgb:CreateFile', 'Cannot create %s: %s', obj.ipcfile, message);
            end
            fclose(fid);
            disp(['[>', repmat(' ', 1, obj.widthBar), ']   0.0%']);
        end

        function iterate(obj, num)

            if nargin < 2
                num = 1; % default
            end

            fid = fopen(obj.ipcfile, "a+");
            fprintf(fid, '%d\n', num);
            fclose(fid);

            fid = fopen(obj.ipcfile, 'r');
            obj.Nnum = max(obj.Nnum, sum(fscanf(fid, '%d')));
            obj.percent = obj.Nnum / obj.N;
            obj.percent = max(0, min(1, obj.percent));
            fclose(fid);
            perc = sprintf('% 6.1f%%', obj.percent * 100);

            if obj.LineN
                txt = sprintf('[%s>%s]%s', repmat('=', 1, round(obj.percent * obj.widthBar)), repmat(' ', 1, obj.widthBar - round(obj.percent * obj.widthBar)), perc);
            else
                txt = sprintf('%s[%s>%s]%s', [repmat(char(8), 1, (obj.widthBar + 12))], repmat('=', 1, round(obj.percent * obj.widthBar)), repmat(' ', 1, obj.widthBar - round(obj.percent * obj.widthBar)), perc);
            end

            disp(txt);

        end

        function close(obj)
            % 清理当前实例的进度文件和空目录，无返回值。目录非空时保留内容并报告错误。
            if isfile(obj.ipcfile)
                delete(obj.ipcfile);
                rmdir(fileparts(obj.ipcfile));
            end
            w = obj.widthBar;
            disp(['[', repmat('=', 1, w + 1), '] 100.0%']);
        end

    end

end
