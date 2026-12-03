function run_all_tests()
    %       Load local test dependencies, run the regressions and restore the MATLAB path.
    % =================================================================================================================
    % Parameters:
    %       None.
    % =================================================================================================================
    % Returns:
    %       None.
    % =================================================================================================================
    % Throws:
    %       run_all_tests:Failed lists failed cases.
    % =================================================================================================================
    % Updates:
    %       2026-12-03: Use an independent manifest to load already installed dependencies.
    % =================================================================================================================
    % Examples:
    %       addpath('Tests'); run_all_tests
    % =================================================================================================================

    testDir = fileparts(mfilename('fullpath'));
    originalPath = path;
    pathCleanup = onCleanup(@() path(originalPath)); %#ok<NASGU>
    restoredefaultpath;
    addpath(testDir);

    failed = strings(0);
    failed = run_case(failed, 'ST_Mbaysalt', @() install_test_dependencies(testDir));
    files = dir(fullfile(testDir, 'test_*.m'));
    % 配置诊断用例由 test_security_maintenance 统一运行。
    files = files(~ismember({files.name}, {'test_install_manifest.m', 'test_read_conf.m'}));
    for k = 1:numel(files)
        name = erase(files(k).name, '.m');
        failed = run_case(failed, name, str2func(name));
    end
    assert(isempty(failed), 'run_all_tests:Failed', 'Failed: %s', strjoin(failed, ', '));
end

function failed = run_case(failed, name, fun)
    % RUN_CASE 运行单个用例并打印 PASS/FAIL。
    % Inputs: failed 已失败的用例名 (string)，name 用例名，fun 无参函数句柄。
    % Outputs: failed 追加本用例名（若失败）。
    try
        fun();
        fprintf('PASS %s\n', name);
    catch exception
        fprintf(2, 'FAIL %s: %s\n', name, exception.message);
        failed(end + 1) = string(name);
    end
end

function install_test_dependencies(testDir)
    % 使用独立夹具加载已安装依赖，初始化由 ST_Mbaysalt 按偏好记录判断。
    % testDir 为 Tests 目录绝对路径。依赖不可用时抛出 MissingDependency。
    repoRoot = fileparts(testDir);
    testConfig = fullfile(testDir, 'fixtures', 'install-test-dependencies.json');
    addpath(repoRoot);
    ST_Mbaysalt('noclone', testConfig);
    for name = {'f_load_grid', 'hs_signfunc', 'TMD', 'tmd_harp', 'sw_dens', 't_tide'}
        assert(exist(name{1}, 'file') == 2, 'run_all_tests:MissingDependency', '找不到本地测试依赖 %s', name{1});
    end
end
