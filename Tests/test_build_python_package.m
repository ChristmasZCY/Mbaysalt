function test_build_python_package()
    %       Check that the Python build entry validates its own manifest before dependency analysis.
    % =================================================================================================================
    % Parameters:
    %       None.
    % =================================================================================================================
    % Returns:
    %       None.
    % =================================================================================================================
    % Throws:
    %       An assertion if the build reports the wrong error.
    % =================================================================================================================
    % Updates:
    %       2026-12-03: Use a manifest with every formal package entry.
    % =================================================================================================================
    % Examples:
    %       test_build_python_package();
    % =================================================================================================================

    tests = fileparts(mfilename('fullpath'));
    addpath(fullfile(fileparts(tests), 'Scripts'));
    manifest = fullfile(tests, 'fixtures', 'build-python-package.json');
    verify_error(manifest, 'invalid', 'build_python_package:InvalidTarget', "Target must be");
    verify_error(manifest, 'ctf', 'makedepends:FileNotFound', "missing-fixture-entry.m");

    copy = [tempname, '.json'];
    config = jsondecode(fileread(manifest));
    config.packages.gitclone.nctoolbox = rmfield(config.packages.gitclone.nctoolbox, 'SETPATH');
    writelines(jsonencode(config, 'PrettyPrint', true), copy);
    cleanup = onCleanup(@() delete(copy)); %#ok<NASGU>
    verify_error(copy, 'ctf', 'Mbaysalt:MissingManifestField', ...
        ["file=" + string(copy), "key=$.packages.gitclone.nctoolbox.SETPATH"]);
end

function verify_error(manifest, target, identifier, fragments)
    % 对比安装清单 manifest 和构建目标 target 的入口错误标识及定位片段。
    try
        build_python_package('missing-fixture-entry.m', 'Target', target, 'ManifestFile', manifest);
    catch exception
        assert(strcmp(exception.identifier, identifier), 'Expected %s, got %s: %s', ...
            identifier, exception.identifier, exception.message);
        for fragment = fragments
            assert(contains(exception.message, fragment), 'Missing diagnostic fragment: %s', fragment);
        end
        return
    end
    error('test_build_python_package:ExpectedError', 'Expected %s was not raised.', identifier);
end
