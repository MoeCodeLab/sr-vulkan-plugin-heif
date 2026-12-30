# sr-vulkan-plugin-heif

[简体中文](https://github.com/MoeCodeLab/sr-vulkan-plugin-heif/blob/main/README.md) | English

Optional runtime **HEIF / HEIC** decoder plugin for [`sr-vulkan`](https://github.com/MoeCodeLab/sr-ncnn-vulkan).

---

## Why a Separate Plugin Package?

- **Optional HEVC decoder**. Both Standard and Full builds of [sr-vulkan](https://github.com/MoeCodeLab/sr-ncnn-vulkan) use the same runtime for a given platform and architecture. The core does not bundle the HEVC libraries.
- **Separate shared libraries**. The runtime ships libheif 1.21.2 and libde265 1.0.19 with HEVC decoding enabled. It excludes x265 and other encoders. See the license and patent notices below.
- **Python wheels** use the `py3-none-<platform>` tag for Python 3.8+ on Windows, Linux, macOS and Android.
- **Zero-Config Auto-Discovery**: Once installed alongside `sr-vulkan`, `import sr_vulkan` automatically detects and registers the bundled `libheif` shared library, enabling `.heic` / `.heif` decoding across `probe()`, `decodeRaw()`, `convert()`, `process()`, `add()`, and `AnimDecoder` (with 8/10/12-bit depth, alpha channel, `irot`/`imir`/`clap` transforms, and embedded ICC profiles).

---

## Native builds for C, C++ and Flutter

Run `git submodule update --init --recursive` first. Use CMake 3.16.3 or later and a C++20 compiler. Native builds do not require Python. Each script writes a runtime ZIP to `dist/capi/`. Keep the two libraries in `lib/` together and distribute the corresponding `licenses/` files.

| Target | Build command | Contents of `lib/` |
| --- | --- | --- |
| Windows x64 / ARM64 (Visual Studio) | `.\build_capi_win.ps1` | `heif.dll`, `libde265.dll` |
| Linux x86_64 or aarch64 | `bash build_capi_linux.sh` | `libheif.so.1`, `libde265.so.0` |
| macOS 11+ Universal2 | `bash build_capi_mac.sh` | `libheif.1.dylib`, `libde265.0.dylib` |
| Android API 24+ (NDK + Ninja) | `.\build_capi_android.ps1` or `bash build_capi_android.sh` | `libheif.so`, `libde265.so` per ABI |
| iOS 13+ (Xcode) | `bash build_capi_ios.sh` | `heif.xcframework`, `de265.xcframework` |

Windows scripts default to `-Arch x64`. Use `-Arch arm64` for native Windows on Arm, or `-Arch all` for both. Install MSVC v143 ARM64/ARM64EC build tools and a Windows SDK in Visual Studio Installer. The host Python packages the target DLLs without loading them. Keep both plugin DLLs and the sr-vulkan runtime on the same architecture.

Linux builds for the host by default. To cross-compile, set `TARGET_ARCH=aarch64` and `TOOLCHAIN_FILE`. Android defaults to `arm64-v8a`. Set `ANDROID_NDK_HOME` and use the following commands for multiple ABIs. Add `-Wheel` or set `BUILD_WHEEL=1` to also create Android Python wheels under `dist/` using the host Python, setuptools and wheel.

```powershell
.\build_capi_android.ps1 -Abi arm64-v8a,armeabi-v7a,x86_64
```

```bash
ANDROID_ABIS="arm64-v8a armeabi-v7a x86_64" bash build_capi_android.sh
```

### Loading the runtime

Use an sr-vulkan build with `SR_ENABLE_HEIF_PLUGIN=ON`. Both current native profiles enable the loader by default. Rebuild older mobile binaries if needed.

- **Desktop**. Place the two libraries beside the executable on Windows, beside `libsr_vulkan_c.so` on Linux, or in the app's Frameworks directory on macOS. You can call `sr_c_register_heif_library(path)` with an absolute UTF-8 path to the heif library before decoding.
- **Android**. Put both files in `android/src/main/jniLibs/<abi>/`. The scripts accept `-FlutterJniLibsDir` or `FLUTTER_JNILIBS_DIR` to copy them to the specified jniLibs directory.
- **iOS**. Embed and sign both dynamic frameworks in Xcode. Each XCFramework includes the arm64 device library and an arm64/x86_64 simulator library. The app loads the embedded `heif.framework/heif` binary.
- **Flutter**. Follow the [platform file layout](https://github.com/MoeCodeLab/sr-ncnn-vulkan/blob/main/packages/sr_vulkan_flutter/README.md). Check `await worker.hasHeifPlugin()` or `sr_c_has_heif_plugin()` in C/C++ to verify availability. The feature bit only reports whether the loader was built.

### Test the extracted desktop archives

```bash
cmake -S tests -B build/consumer -DSR_SDK=/path/to/sdk -DHEIF_PLUGIN=/path/to/plugin -DCMAKE_BUILD_TYPE=Release
cmake --build build/consumer --config Release
(cd build/consumer && ctest -C Release --output-on-failure)
```

---

## Installation & Usage

### 1. Install

```bash
pip install sr-vulkan sr-vulkan-plugin-heif
```

### 2. Automatic Discovery (Recommended)

No extra setup is required — just import `sr_vulkan`:

```python
import sr_vulkan as sr

print("HEIF plugin ready:", sr.hasHeifPlugin())
print("libheif version:", sr.getHeifVersion())

with open("photo.heic", "rb") as f:
    data = f.read()

# 1. Zero-pixel header probe
info = sr.probe(data)
print(info["format"], info["width"], info["height"], info["hasAlpha"], info["bitDepth"])

# 2. Decode to raw pixels (rgb / rgba / bgra / auto / auto_bgra, with automatic ICC -> sRGB)
raw = sr.decodeRaw(data, maxWidth=1024, pixelFormat="bgra")

# 3. Convert synchronously to PNG / WebP / JXL / TIFF, etc. (format="" defaults to "png")
res = sr.convert(data, "png")
if res and res["errorCode"] == "ok":
    with open("photo.png", "wb") as out:
        out.write(res["data"])
```

> **Note**: This plugin provides **decoding only**. Requesting `"heic"` / `"heif"` as an output format returns `errorCode="unsupported"`. When neither this plugin nor a system `libheif` is present, probing or decoding a `.heic` file cleanly returns `errorCode="unsupported"` with an actionable message.

### 3. Manual Registration & Custom Library Override

You can override the loaded `libheif` shared library via:

1. **Environment variable**: Set `SR_VULKAN_HEIF_LIB=/path/to/libheif.so.1` (or `heif.dll` / `libheif.1.dylib`) before importing `sr_vulkan`.
2. **Explicit registration API**:
   ```python
   import sr_vulkan as sr
   import sr_vulkan_plugin_heif as heif_plugin

   # Register the bundled library explicitly
   heif_plugin.register()

   # Or point to any ABI-compatible custom libheif shared library
   sr.registerHeifLibrary("/custom/path/to/libheif.so.1")
   ```
3. **System fallback**: Without this plugin installed, `sr_vulkan` also checks standard system `libheif` paths (e.g. `apt install libheif1` on Linux or `brew install libheif` on macOS).

---

## Python API Reference

| Function | Description |
| :--- | :--- |
| `get_library_dir() -> Path` | Return the directory holding bundled shared libraries (`sr_vulkan_plugin_heif/_libs`). |
| `get_library_path() -> str \| None` | Return the absolute path to the bundled `libheif` library (`heif.dll` / `libheif.so.1` / `libheif.1.dylib`). |
| `list_libraries() -> list[Path]` | List all shared library files shipped in the package (`libheif` and `libde265`). |
| `register() -> bool` | Explicitly register the bundled `libheif` library with an imported `sr_vulkan` module. |
| `get_hook_dirs() -> list[str]` | Return the PyInstaller hook directory path. |

---

## PyInstaller Support

A `pyinstaller40` entry point ([hook-sr_vulkan_plugin_heif.py](https://github.com/MoeCodeLab/sr-vulkan-plugin-heif/blob/main/sr_vulkan_plugin_heif/hook-sr_vulkan_plugin_heif.py)) is registered automatically so PyInstaller bundles `_libs/*` and `licenses/*` into frozen desktop apps (e.g. PySide6 / Qt) with zero extra `.spec` configuration.

---

## Build from Source & Testing

### Prerequisites
- Git, CMake >= 3.16.3, C/C++ toolchain (MSVC on Windows, GCC/Clang on Linux, Xcode Clang on macOS), Python >= 3.8 (`setuptools`, `wheel`).

### Clone & Submodules

```bash
git clone https://github.com/MoeCodeLab/sr-vulkan-plugin-heif.git
cd sr-vulkan-plugin-heif
git submodule update --init --recursive
```

### Build Python packages

The `build_python_*` scripts follow the host project's workflow. They compile both libraries, stage a clean, importable `sr-vulkan-plugin-heif-v1.0.0-<target>/` directory and run `setup2.py` to write the wheel to `dist/`. The Python wrappers load the libraries at runtime, so wheels use `py3-none-<platform>` and require no target Python headers. The scripts leave the source package's `_libs/` untouched.

| Target | Command | Default wheel platform |
| --- | --- | --- |
| Windows x64 / ARM64 | `.\build_python_win.ps1` | `win_amd64` / `win_arm64` |
| Linux x86_64 or aarch64 | `bash build_python_linux.sh` | `manylinux_<glibc>_<arch>` on native glibc hosts, otherwise `linux_<arch>` |
| macOS Universal2 | `bash build_python_mac.sh` | `macosx_11_0_universal2` |
| Android, Windows host | `.\build_python_android.ps1 -Abi arm64-v8a` | `android_24_arm64_v8a` |
| Android, Linux or macOS host | `ANDROID_ABI=arm64-v8a bash build_python_android.sh` | `android_24_arm64_v8a` |

- `BUILD_WHEEL=OFF` or `-BuildWheel:$false` stages the package without starting Python. Wheels are enabled by default. Set `PYTHON_BIN`, `PLAT_NAME` or `JOBS` to override defaults. PowerShell also accepts `-PythonBin`, `-PlatName`, `-Jobs` and `-Clean`.
- Linux supports `TARGET_ARCH`, `TOOLCHAIN_FILE`, `BUILD_DIR`, `CC` and `CXX`. The default compilers are clang and clang++. For cross compilation set `PLAT_NAME` to the target compatibility tag when known.
- Android requires the NDK and Ninja. Use `ANDROID_NDK_HOME`, `ANDROID_ABI`, `ANDROID_API` and `ANDROID_STL`, or `-AndroidNdk`, `-Abi`, `-ApiLevel` and `-Stl`. The default `c++_shared` expects the host app to supply `libc++_shared.so`. Select `c++_static` for a standalone runtime.
- To repack existing libraries, set `SR_HEIF_PACKAGE_DIR` to the staged directory containing `sr_vulkan_plugin_heif/` and run `python -B setup2.py bdist_wheel --plat-name=win_amd64` with the appropriate platform tag. The default input is the source tree. `setup.py` still supports builds from source.
- Legacy `build.ps1`, `build.sh` and `build_mac.sh` forward to the corresponding Python scripts. Use `build_capi_*` for native ZIPs, including iOS.

### Run End-to-End Tests

With `sr_vulkan` installed or on `PYTHONPATH`:

```bash
python -B -m unittest discover -s tests -p "test_heif_plugin.py" -v
```

---

## License, Source Attribution & Patent Notice

- **Wrapper & build scripts in this repository**: [MIT License](https://github.com/MoeCodeLab/sr-vulkan-plugin-heif/blob/main/LICENSE).
- **Bundled third-party shared libraries in prebuilt wheels**: **GNU LGPL v3.0** (see [THIRD_PARTY_LICENSES/NOTICE.md](https://github.com/MoeCodeLab/sr-vulkan-plugin-heif/blob/main/THIRD_PARTY_LICENSES/NOTICE.md) and [THIRD_PARTY_LICENSES/LGPL-3.0.txt](https://github.com/MoeCodeLab/sr-vulkan-plugin-heif/blob/main/THIRD_PARTY_LICENSES/LGPL-3.0.txt)):

| Component | Pinned Tag | License | Upstream Repository |
| :--- | :--- | :--- | :--- |
| `libheif` | `v1.21.2` | GNU LGPL v3.0 | https://github.com/strukturag/libheif |
| `libde265` | `v1.0.19` | GNU LGPL v3.0 | https://github.com/strukturag/libde265 |

- **LGPL-3.0 Relinking / Replacement**: `libheif` and `libde265` are distributed in Python wheels as separate shared libraries under `sr_vulkan_plugin_heif/_libs/`. End users may freely replace them with ABI-compatible builds or override the path via `SR_VULKAN_HEIF_LIB` / `sr_vulkan.registerHeifLibrary()`.
- **HEVC Patent Notice**: HEVC / H.265 decoding may be covered by third-party patents in certain jurisdictions. Keeping this decoder in an optional package lets users and commercial integrators manage patent compliance independently of `sr-vulkan`.
