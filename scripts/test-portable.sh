#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
if [[ "$(uname -s)" != Linux ]]; then
    printf 'The portable configuration is for Linux. On macOS, run ./scripts/test.sh.\n' >&2
    exit 1
fi
# setup-cloud.sh installs the pinned toolchain outside the checkout. Reuse it
# on later invocations without requiring a persistent shell PATH change.
if ! command -v swift >/dev/null; then
    tools_dir="${VERADATA_CLOUD_TOOLS_DIR:-$(dirname "$PWD")/swift-tools}"
    if [[ -x "$tools_dir/6.2.3/usr/bin/swift" ]]; then
        export PATH="$tools_dir/6.2.3/usr/bin:$PATH"
    fi
fi
if ! command -v swift >/dev/null; then
    printf 'Install Swift 6.2 or later for Linux and put swift on PATH.\n' >&2
    exit 1
fi
# Avoid relying on a user-level compiler cache in managed cloud environments.
mkdir -p .build/clang-module-cache
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-$PWD/.build/clang-module-cache}"
swift test --disable-xctest --manifest-cache local "$@"
