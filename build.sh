#!/bin/bash
set -euo pipefail

if [[ ${1-} == --help ]]; then
    printf 'Usage: %s ENTRY.m [ENTRY.m ...]\nBuild the default Python package with MATLAB Compiler SDK.\n' "$0"
    exit 0
fi
if (( $# == 0 )); then
    printf 'Usage: %s ENTRY.m [ENTRY.m ...]\n' "$0" >&2
    exit 2
fi

# MATLAB 通过环境变量读取入口文件，保留文件名中的空格及引号。
for entry in "$@"; do
    if [[ -z "$entry" || "$entry" == *$'\n'* || "$entry" == *$'\r'* ]]; then
        printf 'Each entry must be a nonempty file name on one line.\n' >&2
        exit 2
    fi
done
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
export MBAYSALT_PYTHON_BUILD_ROOT="$root"
export MBAYSALT_PYTHON_BUILD_ENTRIES
MBAYSALT_PYTHON_BUILD_ENTRIES=$(printf '%s\n' "$@")
exec matlab -batch "addpath(fullfile(getenv('MBAYSALT_PYTHON_BUILD_ROOT'), 'Scripts')); build_python_package(splitlines(string(getenv('MBAYSALT_PYTHON_BUILD_ENTRIES'))));"
