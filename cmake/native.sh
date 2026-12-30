# Sourced by the POSIX native builds.
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
jobs="${JOBS:-$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)}"

build_heif_runtime() {
    build_heif_dir "$root/build/native/$1" "${@:2}"
}

build_heif_dir() {
    local dir="$1"
    shift
    cmake -S "$root" -B "$dir" -DSR_HEIF_NATIVE=ON -DCMAKE_BUILD_TYPE=Release "$@"
    cmake --build "$dir" --config Release -j "$jobs"
}

package_heif_runtime() {
    cmake -DPLATFORM="$1" -DSTAGE="$2" -P "$root/cmake/package.cmake"
}

build_heif_universal2() {
    local base="$root/build/native"
    local stage="$base/macos-universal2/stage" arch name
    for arch in arm64 x86_64; do
        build_heif_runtime "macos-$arch" -DCMAKE_OSX_ARCHITECTURES="$arch" \
            -DCMAKE_OSX_DEPLOYMENT_TARGET="${MACOSX_DEPLOYMENT_TARGET:-11.0}"
    done
    mkdir -p "$stage/lib"
    cp -R "$base/macos-arm64/stage/licenses" "$stage/"
    for name in libheif.1.dylib libde265.0.dylib; do
        lipo -create "$base/macos-arm64/stage/lib/$name" "$base/macos-x86_64/stage/lib/$name" \
            -output "$stage/lib/$name"
        lipo "$stage/lib/$name" -verify_arch arm64 x86_64
    done
    otool -L "$stage/lib/libheif.1.dylib" | grep -F '@rpath/libde265.0.dylib'
}

publish_heif_python() {
    cmake -DSTAGE="$1" -DTARGET_NAME="$2" -DPLAT_NAME="$3" \
        -DPYTHON_BIN="${PYTHON_BIN:-python3}" -DBUILD_WHEEL="${BUILD_WHEEL:-ON}" \
        -P "$root/cmake/package_python.cmake"
}
