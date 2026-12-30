# sr-vulkan-plugin-heif

简体中文 | [English](https://github.com/MoeCodeLab/sr-vulkan-plugin-heif/blob/main/README_EN.md)

[`sr-vulkan`](https://github.com/MoeCodeLab/sr-ncnn-vulkan) 的可选运行时 **HEIF / HEIC** 解码插件。

---

## 为什么拆分独立插件包？

- **独立的 HEVC 解码组件**。同平台、同架构的 [sr-vulkan](https://github.com/MoeCodeLab/sr-ncnn-vulkan) Standard 和 Full 共用一份插件。主库不捆绑 HEVC 解码库。
- **动态链接**。插件提供 libheif 1.21.2 和 libde265 1.0.19，启用 HEVC 解码，关闭 x265 等编码器。使用和分发时请查阅文末的许可与专利说明。
- **跨 Python 版本复用**。Windows、Linux、macOS 和 Android 的 wheel 使用 `py3-none-<平台>` 标签，适用于 Python 3.8 及以上版本。
- **零配置自动发现**：与 `sr-vulkan` 安装在同一环境后，`import sr_vulkan` 会自动发现并注册本插件，无缝启用 `.heic` / `.heif` 的 `probe()`、`decodeRaw()`、`convert()`、`process()`、`add()` 与 `AnimDecoder` 支持（含 8/10/12-bit、透明通道、几何旋转裁剪与 ICC 色彩配置）。

---

## C / C++ / Flutter 原生构建

先执行 `git submodule update --init --recursive`。原生构建需要 CMake 3.16.3 或更高版本和支持 C++20 的编译器，无需安装 Python。脚本将 ZIP 输出到 `dist/capi/`，集成时请同时使用包内 `lib/` 的两个库，并随应用分发对应的 `licenses/` 许可文件。

| 目标平台 | 构建命令 | 包内 `lib/` 的内容 |
| --- | --- | --- |
| Windows x64 / ARM64（Visual Studio） | `.\build_capi_win.ps1` | `heif.dll`、`libde265.dll` |
| Linux x86_64 / aarch64 | `bash build_capi_linux.sh` | `libheif.so.1`、`libde265.so.0` |
| macOS 11+ Universal2 | `bash build_capi_mac.sh` | `libheif.1.dylib`、`libde265.0.dylib` |
| Android API 24+（NDK + Ninja） | `.\build_capi_android.ps1` 或 `bash build_capi_android.sh` | 每个 ABI 的 `libheif.so`、`libde265.so` |
| iOS 13+（Xcode） | `bash build_capi_ios.sh` | `heif.xcframework`、`de265.xcframework` |

Windows 的 `build_capi_win.ps1` 和 `build_python_win.ps1` 默认使用 `-Arch x64`，可选 `-Arch arm64` 或 `-Arch all`。交叉编译需要安装 MSVC v143 ARM64/ARM64EC 生成工具和 Windows SDK。宿主 Python 仅负责打包。两个插件 DLL 和主库必须匹配同一架构。

Linux 默认按宿主架构构建，交叉编译时同时指定 `TARGET_ARCH=aarch64` 和 `TOOLCHAIN_FILE`。Android 默认构建 `arm64-v8a`，先设置 `ANDROID_NDK_HOME`。以下命令可构建多个 ABI。若还需要 Android Python wheel，PowerShell 增加 `-Wheel`，Bash 设置 `BUILD_WHEEL=1`，并在宿主机安装 Python、setuptools 和 wheel。wheel 输出到 `dist/`。

```powershell
.\build_capi_android.ps1 -Abi arm64-v8a,armeabi-v7a,x86_64
```

```bash
ANDROID_ABIS="arm64-v8a armeabi-v7a x86_64" bash build_capi_android.sh
```

### 加载插件

主库需启用 `SR_ENABLE_HEIF_PLUGIN=ON`。当前原生构建脚本默认启用该加载入口，旧版移动端主库可能需要重新编译。

- **桌面端**。Windows 将两份 DLL 放到程序目录，Linux 将两个共享库与 `libsr_vulkan_c.so` 放在同一目录，macOS 放入应用的 Frameworks 目录。也可在解码前调用 `sr_c_register_heif_library(path)`，传入 heif 库的 UTF-8 绝对路径。
- **Android**。将两个文件放入 `android/src/main/jniLibs/<abi>/`，也可用 `-FlutterJniLibsDir` 或 `FLUTTER_JNILIBS_DIR` 指定 jniLibs 目录，构建后自动复制。
- **iOS**。两个动态 XCFramework 均包含真机 arm64 和模拟器 arm64/x86_64，请在 Xcode 中将两者设为 Embed & Sign。应用加载内嵌的 `heif.framework/heif`。
- **Flutter**。各平台文件位置见 [Flutter 接入说明](https://github.com/MoeCodeLab/sr-ncnn-vulkan/blob/main/packages/sr_vulkan_flutter/README.md)。用 `await worker.hasHeifPlugin()` 或 C/C++ 的 `sr_c_has_heif_plugin()` 检查解码库是否可用，功能位只表示主库支持加载插件。

### 使用解压后的桌面 SDK 与插件验收

```bash
cmake -S tests -B build/consumer -DSR_SDK=/path/to/sdk -DHEIF_PLUGIN=/path/to/plugin -DCMAKE_BUILD_TYPE=Release
cmake --build build/consumer --config Release
(cd build/consumer && ctest -C Release --output-on-failure)
```

---

## 安装与使用

### 1. 安装

```bash
pip install sr-vulkan sr-vulkan-plugin-heif
```

### 2. 自动发现使用（推荐）

安装后无需额外代码，直接导入 `sr_vulkan` 即可解码 `.heic` / `.heif`：

```python
import sr_vulkan as sr

print("HEIF 插件就绪:", sr.hasHeifPlugin())
print("libheif 版本:", sr.getHeifVersion())

with open("photo.heic", "rb") as f:
    data = f.read()

# 1. 零像素头信息探测
info = sr.probe(data)
print(info["format"], info["width"], info["height"], info["hasAlpha"], info["bitDepth"])

# 2. 解码为裸像素（支持 rgb / rgba / bgra / auto / auto_bgra，自动应用 ICC -> sRGB）
raw = sr.decodeRaw(data, maxWidth=1024, pixelFormat="bgra")

# 3. 同步转码为 PNG / WebP / JXL / TIFF 等格式（format="" 默认回退为 "png"）
res = sr.convert(data, "png")
if res and res["errorCode"] == "ok":
    with open("photo.png", "wb") as out:
        out.write(res["data"])
```

> **说明**：本插件仅提供 HEIF/HEIC **解码**能力；显式要求导出 `"heic"` / `"heif"` 时 `sr_vulkan` 会返回 `errorCode="unsupported"`；当未安装本插件（且系统无 `libheif`）时，读取 `.heic` 同样会返回 `errorCode="unsupported"` 并附带安装提示。

### 3. 手动注册与自定义库路径

如需替换或指定自定义编译的 `libheif` 动态库，可通过以下任意方式覆盖：

1. **环境变量**：在导入 `sr_vulkan` 前设置 `SR_VULKAN_HEIF_LIB=/path/to/libheif.so.1`（或 `heif.dll` / `libheif.1.dylib`）。
2. **显式注册 API**：
   ```python
   import sr_vulkan as sr
   import sr_vulkan_plugin_heif as heif_plugin

   # 使用插件内置库显式注册
   heif_plugin.register()

   # 或指向任意 ABI 兼容的自定义 libheif 动态库
   sr.registerHeifLibrary("/custom/path/to/libheif.so.1")
   ```
3. **系统库兜底**：未安装本插件时，`sr_vulkan` 也会自动尝试加载系统默认路径下的 `libheif`（如 Linux `apt install libheif1` 或 macOS `brew install libheif`）。

---

## Python API 速查

| 函数 | 说明 |
| :--- | :--- |
| `get_library_dir() -> Path` | 返回内置动态库目录（`sr_vulkan_plugin_heif/_libs`） |
| `get_library_path() -> str \| None` | 返回内置 `libheif` 动态库绝对路径（`heif.dll` / `libheif.so.1` / `libheif.1.dylib`） |
| `list_libraries() -> list[Path]` | 列出包内所有共享库文件（`libheif` 与 `libde265`） |
| `register() -> bool` | 向已导入的 `sr_vulkan` 显式注册内置 `libheif` 动态库 |
| `get_hook_dirs() -> list[str]` | 返回 PyInstaller hook 目录路径 |

---

## PyInstaller 打包支持

本包通过 `entry_points` 注册了 `pyinstaller40` hook（[hook-sr_vulkan_plugin_heif.py](https://github.com/MoeCodeLab/sr-vulkan-plugin-heif/blob/main/sr_vulkan_plugin_heif/hook-sr_vulkan_plugin_heif.py)），使用 PyInstaller 打包桌面客户端（如 PySide6 / Qt 应用）时会自动收集 `_libs/*` 动态库与 `licenses/*` 协议文件，无需手写 `.spec` 规则。

---

## 从源码编译与测试

### 环境要求
- Git、CMake >= 3.16.3、C/C++ 编译器（Windows MSVC / Linux GCC or Clang / macOS Xcode Clang）、Python >= 3.8（含 `setuptools`、`wheel`）。

### 拉取子模块

```bash
git clone https://github.com/MoeCodeLab/sr-vulkan-plugin-heif.git
cd sr-vulkan-plugin-heif
git submodule update --init --recursive
```

### 一键构建 Python 包

`build_python_*` 与主仓库使用相同的构建流程，先编译两个动态库，生成可直接导入的 `sr-vulkan-plugin-heif-v1.0.0-<目标>/` 目录，再通过 `setup2.py` 将 wheel 输出到 `dist/`。插件由 Python 在运行时加载动态库，因此使用 `py3-none-<平台>` 标签，无需目标平台的 Python 头文件。构建过程不会覆盖源码包内的 `_libs/`。

| 目标平台 | 命令 | 默认 wheel 平台标签 |
| --- | --- | --- |
| Windows x64 / ARM64 | `.\build_python_win.ps1` | `win_amd64` / `win_arm64` |
| Linux x86_64 / aarch64 | `bash build_python_linux.sh` | glibc 本机编译使用 `manylinux_<glibc>_<架构>`，其他情况使用 `linux_<架构>` |
| macOS Universal2 | `bash build_python_mac.sh` | `macosx_11_0_universal2` |
| Android（Windows 宿主机） | `.\build_python_android.ps1 -Abi arm64-v8a` | `android_24_arm64_v8a` |
| Android（Linux / macOS 宿主机） | `ANDROID_ABI=arm64-v8a bash build_python_android.sh` | `android_24_arm64_v8a` |

- 默认构建 wheel，设置 `BUILD_WHEEL=OFF` 或传入 `-BuildWheel:$false` 可只生成目录，不调用 Python。通用环境变量为 `PYTHON_BIN`、`PLAT_NAME`、`JOBS`。PowerShell 也支持 `-PythonBin`、`-PlatName`、`-Jobs`、`-Clean`。
- Linux 支持 `TARGET_ARCH`、`TOOLCHAIN_FILE`、`BUILD_DIR`、`CC` 和 `CXX`，默认编译器为 clang 和 clang++。交叉编译时可通过 `PLAT_NAME` 指定目标环境的兼容标签。
- Android 需要 NDK 和 Ninja，使用 `ANDROID_NDK_HOME`、`ANDROID_ABI`、`ANDROID_API`、`ANDROID_STL`，或传入 `-AndroidNdk`、`-Abi`、`-ApiLevel`、`-Stl`。默认 `c++_shared` 需要宿主应用提供 `libc++_shared.so`。如需独立运行，可选择 `c++_static`。
- 仅重新打包时，将 `SR_HEIF_PACKAGE_DIR` 指向包含 `sr_vulkan_plugin_heif/` 的成品目录，运行 `python -B setup2.py bdist_wheel --plat-name=win_amd64`，按目标平台替换标签。未指定目录时默认使用源码树中的现有库。`setup.py` 仍可从源码构建。
- 旧命令 `build.ps1`、`build.sh`、`build_mac.sh` 保留为对应 Python 脚本的转发入口。包括 iOS 在内的原生 ZIP 继续使用 `build_capi_*`。

### 运行端到端测试

确保 `sr_vulkan` 已安装或在 `PYTHONPATH` 中：

```bash
python -B -m unittest discover -s tests -p "test_heif_plugin.py" -v
```

---

## 许可证、源码溯源与专利说明

- **本仓库胶水代码与构建脚本**：采用 [MIT License](https://github.com/MoeCodeLab/sr-vulkan-plugin-heif/blob/main/LICENSE)。
- **随预编译 wheel 分发的第三方动态库**：采用 **GNU LGPL v3.0**（详见 [THIRD_PARTY_LICENSES/NOTICE.md](https://github.com/MoeCodeLab/sr-vulkan-plugin-heif/blob/main/THIRD_PARTY_LICENSES/NOTICE.md) 与 [THIRD_PARTY_LICENSES/LGPL-3.0.txt](https://github.com/MoeCodeLab/sr-vulkan-plugin-heif/blob/main/THIRD_PARTY_LICENSES/LGPL-3.0.txt)）：

| 组件 | 锁定版本 | 许可证 | 上游仓库 |
| :--- | :--- | :--- | :--- |
| `libheif` | `v1.21.2` | GNU LGPL v3.0 | https://github.com/strukturag/libheif |
| `libde265` | `v1.0.19` | GNU LGPL v3.0 | https://github.com/strukturag/libde265 |

- **LGPL-3.0 替换权利**：`libheif` 与 `libde265` 在 Python wheel 中以独立动态库形式存放于 `sr_vulkan_plugin_heif/_libs/`，终端用户可自由替换为自行编译的 ABI 兼容版本，或通过 `SR_VULKAN_HEIF_LIB` / `sr_vulkan.registerHeifLibrary()` 指定路径。
- **HEVC 专利提示**：HEVC (H.265) 解码在部分司法管辖区可能涉及第三方专利；本插件与 `sr-vulkan` 主包分离分发，便于个人与商业集成方按需独立评估合规要求。
