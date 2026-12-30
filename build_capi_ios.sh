#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/cmake/native.sh"

base="$root/build/native"
minimum="${IOS_DEPLOYMENT_TARGET:-13.0}"
# Configure each architecture separately so the decoder selects the right SIMD.
for slice in iphoneos-arm64 iphonesimulator-arm64 iphonesimulator-x86_64; do
    sdk="${slice%-*}"
    arch="${slice##*-}"
    build_heif_runtime "$slice" -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT="$sdk" \
        -DCMAKE_OSX_ARCHITECTURES="$arch" -DCMAKE_OSX_DEPLOYMENT_TARGET="$minimum"
done

device="$base/iphoneos-arm64/stage"
sim="$base/iphonesimulator-arm64/stage"
sim_x64="$base/iphonesimulator-x86_64/stage"
# A fresh output directory keeps xcodebuild from overwriting an existing framework.
stage="$(mktemp -d "$base/ios.XXXXXX")"
mkdir -p "$stage/lib" "$stage/sim" "$stage/device"
cp -R "$device/licenses" "$stage/"
for name in de265 heif; do
    framework="$name.framework"
    cp -R "$device/lib/$framework" "$stage/device/"
    cp -R "$sim/lib/$framework" "$stage/sim/"
    lipo -create "$sim/lib/$framework/$name" "$sim_x64/lib/$framework/$name" \
        -output "$stage/sim/$framework/$name"
    for kind in device sim; do
        path="$stage/$kind/$framework"
        platform=iPhoneOS
        if [ "$kind" = sim ]; then platform=iPhoneSimulator; fi
        # The pinned upstream projects use slashes in their default bundle IDs.
        plutil -replace CFBundleIdentifier -string "com.moecodelab.srvulkan.$name" "$path/Info.plist"
        plutil -replace MinimumOSVersion -string "$minimum" "$path/Info.plist"
        # de265 leaves the short version empty. Take the released version from each framework.
        version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$path/Info.plist")"
        plutil -replace CFBundleShortVersionString -string "$version" "$path/Info.plist"
        plutil -replace CFBundleSupportedPlatforms -json "[\"$platform\"]" "$path/Info.plist"
        plutil -lint "$path/Info.plist"
        strip -x "$path/$name"
        chmod -R u+rwX,go+rX "$path"
        codesign --force --sign - --timestamp=none "$path"
        codesign --verify --strict --all-architectures "$path"
        otool -D "$path/$name" | grep -F "@rpath/$framework/$name"
        if [ "$name" = heif ]; then
            otool -L "$path/$name" | grep -F '@rpath/de265.framework/de265'
        fi
    done
    xcodebuild -create-xcframework -framework "$stage/device/$framework" \
        -framework "$stage/sim/$framework" -output "$stage/lib/$name.xcframework"
done
package_heif_runtime ios "$stage"
