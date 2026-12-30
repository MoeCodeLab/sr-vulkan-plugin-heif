import os
import pathlib
import platform
import shutil
import subprocess
import sys

import setuptools
from setuptools.command.build_py import build_py

try:
    from setuptools.command.bdist_wheel import bdist_wheel as _bdist_wheel
except ImportError:
    try:
        from wheel.bdist_wheel import bdist_wheel as _bdist_wheel
    except ImportError:
        _bdist_wheel = None

VERSION = "1.0.0"
ROOT_DIR = pathlib.Path(__file__).resolve().parent
LIBS_DIR = ROOT_DIR / "sr_vulkan_plugin_heif" / "_libs"
LICENSES_DIR = ROOT_DIR / "sr_vulkan_plugin_heif" / "licenses"


def _find_cmake() -> str:
    env_cmake = os.environ.get("CMAKE_EXECUTABLE")
    if env_cmake and os.path.exists(env_cmake):
        return env_cmake
    found = shutil.which("cmake")
    if found:
        return found
    if sys.platform == "win32":
        vs_candidates = [
            r"C:\Program Files\Microsoft Visual Studio\2022\Professional\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe",
            r"C:\Program Files\Microsoft Visual Studio\2022\Community\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe",
            r"C:\Program Files\Microsoft Visual Studio\2022\Enterprise\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe",
            r"C:\Program Files\Microsoft Visual Studio\2022\BuildTools\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe",
            r"C:\Program Files\CMake\bin\cmake.exe",
        ]
        for cand in vs_candidates:
            if os.path.exists(cand):
                return cand
    raise RuntimeError("cmake executable not found. Install CMake or set CMAKE_EXECUTABLE.")


def _has_staged_libs() -> bool:
    if not LIBS_DIR.is_dir():
        return False
    exts = (".dll",) if sys.platform == "win32" else (".dylib",) if sys.platform == "darwin" else (".so",)
    for p in LIBS_DIR.iterdir():
        name = p.name.lower()
        if any(ext in name for ext in exts) and "heif" in name:
            return True
    return False


def _build_native_libs() -> None:
    if os.environ.get("SR_HEIF_PREBUILT_ONLY") == "1":
        return
    if os.environ.get("SR_HEIF_SKIP_CMAKE") == "1" and _has_staged_libs():
        return

    cmake = _find_cmake()
    build_dir = ROOT_DIR / "build" / f"cmake-{sys.platform}-{platform.machine().lower()}"
    build_dir.mkdir(parents=True, exist_ok=True)

    config = "Release"
    cmake_args = [
        cmake,
        "-S", str(ROOT_DIR),
        "-B", str(build_dir),
        f"-DCMAKE_BUILD_TYPE={config}",
        f"-DSR_HEIF_STAGE_DIR={LIBS_DIR}",
        f"-DSR_HEIF_LICENSE_STAGE_DIR={LICENSES_DIR}",
    ]
    osx_arch = os.environ.get("CMAKE_OSX_ARCHITECTURES")
    if sys.platform == "darwin" and osx_arch:
        cmake_args.append(f"-DCMAKE_OSX_ARCHITECTURES={osx_arch}")

    subprocess.check_call(cmake_args)
    subprocess.check_call([cmake, "--build", str(build_dir), "--config", config, "-j"])


class BuildPyWithNativeLibs(build_py):
    def run(self):
        _build_native_libs()
        # Refresh cached data_files so newly staged _libs/* and licenses/* are always picked up.
        if "data_files" in self.__dict__:
            del self.__dict__["data_files"]
        super().run()


cmdclass = {"build_py": BuildPyWithNativeLibs}

if _bdist_wheel is not None:
    class PlatformPurePy3Wheel(_bdist_wheel):
        """Emit Python-version-independent platform wheels (py3-none-<platform>)."""

        def finalize_options(self):
            super().finalize_options()
            self.root_is_pure = False

        def get_tag(self):
            _, _, plat = super().get_tag()
            return "py3", "none", plat

    cmdclass["bdist_wheel"] = PlatformPurePy3Wheel


class BinaryDistribution(setuptools.Distribution):
    """Force wheel placement into platlib (wheel root) for native shared libraries."""

    def has_ext_modules(self):
        return True


readme_path = ROOT_DIR / "README.md"
long_description = readme_path.read_text(encoding="utf-8") if readme_path.exists() else ""

setuptools.setup(
    name="sr-vulkan-plugin-heif",
    version=VERSION,
    author="mengnitj",
    license="LGPL-3.0-or-later",
    description="Optional HEIF/HEIC runtime decoder plugin (libheif + libde265) for sr-vulkan.",
    long_description=long_description,
    long_description_content_type="text/markdown",
    url="https://github.com/MoeCodeLab/sr-vulkan-plugin-heif",
    packages=["sr_vulkan_plugin_heif"],
    include_package_data=False,
    package_data={
        "sr_vulkan_plugin_heif": [
            "py.typed",
            "_libs/*",
            "licenses/*",
        ]
    },
    python_requires=">=3.8",
    install_requires=[],
    entry_points={
        "pyinstaller40": [
            "hook-dirs = sr_vulkan_plugin_heif:get_hook_dirs",
        ]
    },
    distclass=BinaryDistribution,
    cmdclass=cmdclass,
    classifiers=[
        "Operating System :: OS Independent",
        "Programming Language :: Python :: 3",
        "License :: OSI Approved :: GNU Lesser General Public License v3 or later (LGPLv3+)",
        "Topic :: Multimedia :: Graphics",
    ],
)
