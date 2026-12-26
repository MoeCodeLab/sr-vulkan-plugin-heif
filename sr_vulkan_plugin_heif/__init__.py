"""Optional HEIF/HEIC runtime decoder plugin (libheif + libde265) for sr-vulkan."""

from pathlib import Path
import sys
from typing import List, Optional

__version__ = "1.0.0"

__all__ = [
    "__version__",
    "get_library_dir",
    "get_library_path",
    "list_libraries",
    "register",
    "get_hook_dirs",
]


def get_library_dir() -> Path:
    """Return the directory containing bundled libheif and libde265 shared libraries."""
    return (Path(__file__).resolve().parent / "_libs").resolve()


def list_libraries() -> List[Path]:
    """Return all shared library files bundled in this plugin package."""
    lib_dir = get_library_dir()
    if not lib_dir.is_dir():
        return []
    return sorted(p for p in lib_dir.iterdir() if p.is_file())


def get_library_path() -> Optional[str]:
    """Return the absolute path to the bundled libheif shared library, or None if unavailable."""
    lib_dir = get_library_dir()
    if not lib_dir.is_dir():
        return None

    if sys.platform == "win32":
        candidates = ["heif.dll", "libheif.dll"]
    elif sys.platform == "darwin":
        candidates = ["libheif.1.dylib", "libheif.dylib"]
    else:
        candidates = ["libheif.so.1", "libheif.so"]

    for name in candidates:
        cand = lib_dir / name
        if cand.is_file():
            return str(cand)

    # Fallback glob for versioned filenames
    for p in sorted(lib_dir.iterdir()):
        if not p.is_file():
            continue
        lower = p.name.lower()
        if "heif" in lower and (lower.endswith(".dll") or lower.endswith(".dylib") or ".so" in lower):
            return str(p)
    return None


def register() -> bool:
    """Explicitly register the bundled libheif library with an already-imported sr_vulkan module."""
    lib_path = get_library_path()
    if not lib_path:
        return False
    import sr_vulkan

    if hasattr(sr_vulkan, "registerHeifLibrary"):
        return bool(sr_vulkan.registerHeifLibrary(lib_path))
    return False


def get_hook_dirs() -> List[str]:
    """Return PyInstaller hook directory for automatic bundling of _libs/ and licenses/."""
    return [str(Path(__file__).resolve().parent)]
