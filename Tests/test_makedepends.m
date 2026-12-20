function test_makedepends()
    % 无输入输出。验证依赖复制、包目录和符号链接的实际目标边界，失败时抛出断言。
    repoRoot = fileparts(fileparts(mfilename('fullpath')));
    addpath(fullfile(repoRoot, 'Infunctions'));
    addpath(fullfile(repoRoot, 'Exfunctions', 'matFVCOM'));

    depDir = string(tempname);
    cleanup = onCleanup(@() cleanup_dir(depDir)); %#ok<NASGU>

    packageFile = fullfile(repoRoot, 'Exfunctions', 'funcsign', 'data', ...
        'testlib3', '+sch', 'myfun.m');
    classFile = fullfile(repoRoot, 'Exfunctions', 'funcsign', 'data', ...
        'testlib3', '+sch', '@Student', 'Student.m');

    [files, ~, entryFiles] = makedepends( ...
        {'calc_weather_front.m', 'calc_sound_speed.m', packageFile, classFile}, ...
        'depDir', depDir, 'sourceRoot', repoRoot);

    assert(numel(entryFiles) == 4);
    assert(any(endsWith(string(files), fullfile('Infunctions', 'calc_weather_front.m'))));
    assert(isfile(fullfile(depDir, 'Infunctions', 'calc_weather_front.m')));
    assert(isfile(fullfile(depDir, 'Exfunctions', 'funcsign', 'data', ...
        'testlib3', '+sch', 'myfun.m')));
    assert(isfile(fullfile(depDir, 'Exfunctions', 'funcsign', 'data', ...
        'testlib3', '+sch', '@Student', 'Student.m')));

    if ~ispc && ~isMATLABReleaseOlderThan("R2024b")
        source = fullfile(depDir, 'source');
        mkdir(source);
        entry = fullfile(source, 'sample.m');
        writelines(["function x = sample()"; "x = 1;"; "end"], entry);
        alias = fullfile(depDir, 'alias');
        createSymbolicLink(alias, source);
        [~, ~, actual] = makedepends(fullfile(alias, 'sample.m'), 'depDir', '');
        assert(endsWith(actual, fullfile('source', 'sample.m')));
        try
            makedepends(entry, 'sourceRoot', source, 'depDir', alias, 'overwrite', true);
            error('test:ExpectedError', 'Alias of source root accepted as output.');
        catch problem
            assert(strcmp(problem.identifier, 'makedepends:InvalidOutput'));
        end
    end
end

function cleanup_dir(directory)
    if isfolder(directory)
        rmdir(directory, 's');
    end
end
