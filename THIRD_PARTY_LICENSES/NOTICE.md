# Third-Party Licenses & Source Attribution

Prebuilt wheels and native runtime archives of `sr-vulkan-plugin-heif` bundle the following third-party shared libraries for **HEIF/HEIC decoding only** (no GPL encoders such as `x265` are included):

| Component | Version / Tag | License | Upstream Source Repository |
| :--- | :--- | :--- | :--- |
| **libheif** | `v1.21.2` | GNU LGPL v3.0 | https://github.com/strukturag/libheif |
| **libde265** | `v1.0.19` | GNU LGPL v3.0 | https://github.com/strukturag/libde265 |

## LGPL-3.0 Compliance & Library Replacement

- Both `libheif` and `libde265` are built and distributed strictly as **separate dynamically linked shared libraries** (`heif.dll` / `libde265.dll` on Windows, `libheif.so.1` / `libde265.so.0` on Linux, `libheif.1.dylib` / `libde265.0.dylib` on macOS) inside `sr_vulkan_plugin_heif/_libs/` for Python wheels. Native ZIPs contain separate libraries in `lib/`. Android uses `libheif.so` and `libde265.so`. iOS uses two dynamic XCFrameworks, `heif.xcframework` and `de265.xcframework`, embedded and signed by the application.
- Desktop applications can select an ABI-compatible library via `SR_VULKAN_HEIF_LIB` or `sr_c_register_heif_library(path)`. Mobile distributions may require rebuilding and signing the app to replace embedded libraries. Review LGPL source, replacement and installation-information obligations for your distribution.
- Corresponding unmodified source code is pinned as git submodules in this repository (`third_party/libheif` and `third_party/libde265`) and is publicly available from the upstream repositories listed above.
- The full text of the GNU Lesser General Public License v3.0 is included in `LGPL-3.0.txt` (distributed inside the wheel under `sr_vulkan_plugin_heif/licenses/LGPL-3.0.txt`).

## Patent Notice

HEVC / H.265 decoding may be subject to third-party patents in certain jurisdictions. This optional plugin is distributed separately from `sr-vulkan` so users and commercial integrators can evaluate and manage any applicable patent licensing independently.
