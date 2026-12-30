#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/cmake/native.sh"

host="$(uname -m)"
case "${TARGET_ARCH:-$host}" in
    x86_64|amd64) arch=x86_64; target=ubuntu ;;
    aarch64|arm64) arch=aarch64; target=linux-aarch64 ;;
    *) echo "TARGET_ARCH must be x86_64 or aarch64" >&2; exit 1 ;;
esac
dir="${BUILD_DIR:-$root/build/python/linux-$arch}"
if [ -n "${TOOLCHAIN_FILE:-}" ]; then
    build_heif_dir "$dir" -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN_FILE"
else
    case "$host" in arm64) host=aarch64 ;; amd64) host=x86_64 ;; esac
    if [ "$host" != "$arch" ]; then
        echo "Cross-building $arch requires TOOLCHAIN_FILE." >&2
        exit 1
    fi
    build_heif_dir "$dir" -DCMAKE_C_COMPILER="${CC:-clang}" -DCMAKE_CXX_COMPILER="${CXX:-clang++}"
fi

plat="${PLAT_NAME:-linux_$arch}"
# A cross toolchain may have a different libc from the host.
if [ -z "${PLAT_NAME:-}" ] && [ -z "${TOOLCHAIN_FILE:-}" ]; then
    libc="$(getconf GNU_LIBC_VERSION 2>/dev/null || true)"
    if [[ "$libc" =~ ^glibc[[:space:]]+([0-9]+)\.([0-9]+)$ ]]; then
        plat="manylinux_${BASH_REMATCH[1]}_${BASH_REMATCH[2]}_$arch"
    fi
fi
publish_heif_python "$dir/stage" "$target" "$plat"
