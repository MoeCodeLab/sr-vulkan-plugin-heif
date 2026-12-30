#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/cmake/native.sh"

build_heif_universal2
minimum="${MACOSX_DEPLOYMENT_TARGET:-11.0}"
publish_heif_python "$root/build/native/macos-universal2/stage" macos \
    "${PLAT_NAME:-macosx_${minimum//./_}_universal2}"
