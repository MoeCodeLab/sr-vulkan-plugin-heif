# sr-vulkan-plugin-heif

Optional runtime HEIF/HEIC decoder plugin for [`sr-vulkan`](https://github.com/moecodelab/sr-ncnn-vulkan).

## Why a Separate Plugin Package?

- `sr-vulkan` stays **100% MIT-licensed**, lightweight, and free of HEVC codec binaries.
- `sr-vulkan-plugin-heif` bundles **dynamically linked** `libheif` (`v1.21.2`) + `libde265` (`v1.0.19`) shared libraries (**decoder only**, no GPL `x265` encoder) under **LGPL-3.0**, shipped as a Python-version-independent platform wheel (`py3-none-<platform>`).
- Once installed alongside `sr-vulkan`, `sr-vulkan` automatically discovers and loads this plugin on `import sr_vulkan` — enabling `probe()`, `decodeRaw()`, `convert()`, `process()`, `add()`, and `AnimDecoder` for `.heic` / `.heif` images with zero extra code.

## Usage

```bash
pip install sr-vulkan sr-vulkan-plugin-heif
```

```python
import sr_vulkan

print("HEIF plugin ready:", sr_vulkan.hasHeifPlugin())
print("libheif version:", sr_vulkan.getHeifVersion())

with open("photo.heic", "rb") as f:
    data = f.read()

print(sr_vulkan.probe(data))
res = sr_vulkan.convert(data, "png")
```

## Build From Source

```bash
git submodule update --init --recursive
```

- **Windows**: `pwsh -File build.ps1`
- **Linux**: `bash build.sh`
- **macOS (Universal2)**: `bash build_mac.sh`

## License & Compliance

- The Python wrapper and build scripts in this repository are licensed under the **MIT License**.
- Prebuilt wheels distribute unmodified, dynamically linked `libheif` and `libde265` shared libraries under **GNU LGPL v3.0**. See [`THIRD_PARTY_LICENSES/NOTICE.md`](THIRD_PARTY_LICENSES/NOTICE.md) and [`THIRD_PARTY_LICENSES/LGPL-3.0.txt`](THIRD_PARTY_LICENSES/LGPL-3.0.txt).
- End users may replace the shared libraries under `sr_vulkan_plugin_heif/_libs/` or point `sr-vulkan` to a custom library via `SR_VULKAN_HEIF_LIB` / `sr_vulkan.registerHeifLibrary(path)`.
