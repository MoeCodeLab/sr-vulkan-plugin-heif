#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT_DIR"

PYTHON_BIN="${PYTHON_BIN:-python3}"
DEPLOY_TARGET="${MACOSX_DEPLOYMENT_TARGET:-11.0}"

build_arch() {
    local arch="$1"
    local bdir="$ROOT_DIR/build_mac_${arch}"
    local stage="$ROOT_DIR/build_mac_stage_${arch}"
    mkdir -p "$bdir" "$stage"
    cmake -S "$ROOT_DIR" -B "$bdir" \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_OSX_ARCHITECTURES="$arch" \
        -DCMAKE_OSX_DEPLOYMENT_TARGET="$DEPLOY_TARGET" \
        -DSR_HEIF_STAGE_DIR="$stage"
    cmake --build "$bdir" --config Release -j"$(sysctl -n hw.ncpu 2>/dev/null || echo 4)"
}

build_arch arm64
build_arch x86_64

FINAL_STAGE="$ROOT_DIR/sr_vulkan_plugin_heif/_libs"
rm -rf "$FINAL_STAGE"
mkdir -p "$FINAL_STAGE"

for f in "$ROOT_DIR/build_mac_stage_arm64"/*.dylib; do
    base="$(basename "$f")"
    lipo -create \
        "$ROOT_DIR/build_mac_stage_arm64/$base" \
        "$ROOT_DIR/build_mac_stage_x86_64/$base" \
        -output "$FINAL_STAGE/$base"
done

SR_HEIF_SKIP_CMAKE=1 "$PYTHON_BIN" setup.py bdist_wheel --plat-name macosx_11_0_universal2
ls -lh dist/*.whl
