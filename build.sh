#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT_DIR"

PYTHON_BIN="${PYTHON_BIN:-python3}"
BUILD_DIR="$ROOT_DIR/build_linux"
mkdir -p "$BUILD_DIR"

cmake -S "$ROOT_DIR" -B "$BUILD_DIR" -DCMAKE_BUILD_TYPE=Release
cmake --build "$BUILD_DIR" --config Release -j"$(nproc 2>/dev/null || echo 4)"

SR_HEIF_SKIP_CMAKE=1 "$PYTHON_BIN" setup.py bdist_wheel
ls -lh dist/*.whl
