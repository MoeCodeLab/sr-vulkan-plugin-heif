#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/cmake/native.sh"

ndk="${ANDROID_NDK_HOME:-${ANDROID_NDK_ROOT:-${ANDROID_NDK:-}}}"
toolchain="$ndk/build/cmake/android.toolchain.cmake"
if [ ! -f "$toolchain" ]; then
    echo "Set ANDROID_NDK_HOME to the NDK containing android.toolchain.cmake." >&2
    exit 1
fi
abi="${ANDROID_ABI:-arm64-v8a}"
api="${ANDROID_API:-24}"
stl="${ANDROID_STL:-c++_shared}"
case "$abi" in
    arm64-v8a|armeabi-v7a|x86_64|x86) ;;
    *) echo "Invalid ANDROID_ABI: $abi" >&2; exit 1 ;;
esac
dir="${BUILD_DIR:-$root/build_android_${abi}_${api}_$stl}"
build_heif_dir "$dir" -G Ninja -DCMAKE_TOOLCHAIN_FILE="$toolchain" \
    -DANDROID_ABI="$abi" -DANDROID_PLATFORM="android-$api" -DANDROID_STL="$stl"
publish_heif_python "$dir/stage" "android-$abi" "${PLAT_NAME:-android_${api}_${abi//-/_}}"
