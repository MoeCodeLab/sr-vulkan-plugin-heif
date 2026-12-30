#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/cmake/native.sh"

build_heif_universal2
package_heif_runtime macos-universal2 "$root/build/native/macos-universal2/stage"
