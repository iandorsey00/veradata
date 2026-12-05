#!/bin/bash
# Reproduce the verified Linux development setup without uploading any project data.
set -euo pipefail

cd "$(dirname "$0")/.."
if [[ "$(uname -s)" != Linux ]]; then
    printf 'This setup is for Linux. For native Apple tests see docs/cloud-development.md.\n' >&2
    exit 1
fi

swift_version=6.2.3
swift_archive=swift-6.2.3-RELEASE-debian12.tar.gz
swift_url="https://download.swift.org/swift-6.2.3-release/debian12/swift-6.2.3-RELEASE/$swift_archive"
# SHA-256 of the official archive, verified against the Swift 6.x release signature.
swift_digest=d47b7416f68e75b3b8ed538c939dc6e5a9e9a8de2d605389661d2ef31e75b772
# The sibling directory keeps toolchains separate from the public repository.
tools_dir="${VERADATA_CLOUD_TOOLS_DIR:-$(dirname "$PWD")/swift-tools}"
toolchain="$tools_dir/$swift_version"

if [[ ! -x "$toolchain/usr/bin/swift" ]]; then
    # Reuse an exact externally installed release when available.
    if command -v swift >/dev/null && swift --version | grep -q "Swift version $swift_version "; then
        printf 'Using installed Swift %s.\n' "$swift_version"
    else
        if [[ "$(uname -m)" != x86_64 ]] || ! grep -Eq '^ID=debian$' /etc/os-release ||
            ! grep -Eq '^VERSION_ID="?(12|13)"?$' /etc/os-release; then
            printf 'Automatic Swift setup supports x86_64 Debian 12/13. Install Swift %s from swift.org and put it on PATH instead.\n' "$swift_version" >&2
            exit 1
        fi
        if [[ -e "$toolchain" ]]; then
            printf 'Incomplete toolchain exists at %s; inspect it before retrying.\n' "$toolchain" >&2
            exit 1
        fi
        mkdir -p "$tools_dir"
        staging="$(mktemp -d "$tools_dir/.swift-download.XXXXXX")"
        trap 'rm -rf -- "$staging"' EXIT
        curl --fail --location --retry 2 --show-error --output "$staging/$swift_archive" "$swift_url"
        if ! printf '%s  %s\n' "$swift_digest" "$staging/$swift_archive" | sha256sum --check --status; then
            printf 'Swift archive checksum mismatch; refusing to extract.\n' >&2
            exit 1
        fi
        mkdir "$staging/toolchain"
        tar -xzf "$staging/$swift_archive" --strip-components=1 -C "$staging/toolchain"
        "$staging/toolchain/usr/bin/swift" --version
        mv "$staging/toolchain" "$toolchain"
    fi
fi

if [[ -x "$toolchain/usr/bin/swift" ]]; then
    export PATH="$toolchain/usr/bin:$PATH"
fi
swift --version
if ! swift --version | grep -q "Swift version $swift_version "; then
    printf 'Expected Swift %s for the verified cloud baseline.\n' "$swift_version" >&2
    exit 1
fi

# A project-local Python environment avoids global installs and home-directory writes.
if [[ ! -x .venv/bin/python ]]; then
    python3 -m venv .venv
fi
.venv/bin/python -m pip install --disable-pip-version-check --no-cache-dir -r scripts/requirements-cloud.txt
.venv/bin/python scripts/check-cloud.py
# Never resolve a different dependency graph silently during baseline verification.
./scripts/test-portable.sh --force-resolved-versions --jobs 4 "$@"
printf '\nVeraData cloud setup and validation complete. Apple-native tests remain separate.\n'
