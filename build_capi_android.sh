#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/cmake/native.sh"

ndk="${ANDROID_NDK_HOME:-${ANDROID_NDK_ROOT:-${ANDROID_NDK:-}}}"
toolchain="$ndk/build/cmake/android.toolchain.cmake"
if [ ! -f "$toolchain" ]; then
    echo "Set ANDROID_NDK_HOME to the NDK containing android.toolchain.cmake." >&2
    exit 1
fi
api="${ANDROID_API:-24}"
for abi in ${ANDROID_ABIS:-arm64-v8a}; do
    case "$abi" in
        arm64-v8a|armeabi-v7a|x86_64|x86) ;;
        *) echo "Invalid Android ABI: $abi" >&2; exit 1 ;;
    esac
    build_heif_runtime "android-$abi" -G Ninja -DCMAKE_TOOLCHAIN_FILE="$toolchain" \
        -DANDROID_ABI="$abi" -DANDROID_PLATFORM="android-$api" -DANDROID_STL=c++_static
    stage="$root/build/native/android-$abi/stage"
    package_heif_runtime "android-$abi" "$stage"
    if [ -n "${FLUTTER_JNILIBS_DIR:-}" ]; then
        mkdir -p "$FLUTTER_JNILIBS_DIR/$abi"
        cp "$stage/lib/libheif.so" "$stage/lib/libde265.so" "$FLUTTER_JNILIBS_DIR/$abi/"
    fi
    case "${BUILD_WHEEL:-OFF}" in
        1|ON|on) publish_heif_python "$stage" "android-$abi" "android_${api}_${abi//-/_}" ;;
    esac
done
