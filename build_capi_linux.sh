#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/cmake/native.sh"

normalize_arch() {
    case "$1" in
        x86_64|amd64) echo x86_64 ;;
        arm64|aarch64) echo aarch64 ;;
        *) echo "Unsupported architecture: $1" >&2; return 1 ;;
    esac
}
host="$(normalize_arch "$(uname -m)")"
arch="$(normalize_arch "${TARGET_ARCH:-$host}")"
if [ -n "${TOOLCHAIN_FILE:-}" ]; then
    build_heif_runtime "linux-$arch" -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN_FILE"
elif [ "$host" = "$arch" ]; then
    build_heif_runtime "linux-$arch"
else
    echo "Cross-building $arch requires TOOLCHAIN_FILE." >&2
    exit 1
fi
package_heif_runtime "linux-$arch" "$root/build/native/linux-$arch/stage"
