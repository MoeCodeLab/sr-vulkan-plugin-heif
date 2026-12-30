"""Package an existing HEIF runtime without compiling native code.

Example: python setup2.py bdist_wheel --plat-name=win_amd64
SR_HEIF_PACKAGE_DIR selects an isolated, previously staged package.
"""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def main():
    root = Path(__file__).resolve().parent
    source = Path(os.environ.get("SR_HEIF_PACKAGE_DIR") or root)
    module = "sr_vulkan_plugin_heif"
    package = source / module
    pairs = (
        ("heif.dll", "libde265.dll"),
        ("libheif.so.1", "libde265.so.0"),
        ("libheif.1.dylib", "libde265.0.dylib"),
        ("libheif.so", "libde265.so"),
    )
    matches = [pair for pair in pairs if all((package / "_libs" / f).is_file() for f in pair)]
    if len(matches) != 1:
        raise SystemExit(f"Expected one libheif/libde265 pair under {package / '_libs'}")
    for file in ("LGPL-3.0.txt", "NOTICE.md"):
        if not (package / "licenses" / file).is_file():
            raise SystemExit(f"Missing license file: {file}")

    # Build from a clean tree, including when several ABIs share the same checkout.
    with tempfile.TemporaryDirectory(prefix="heif-wheel-") as temp:
        work = Path(temp)
        for file in ("setup.py", "pyproject.toml", "README.md", "LICENSE"):
            shutil.copy2(root / file, work)
        dest = work / module
        (dest / "_libs").mkdir(parents=True)
        for pattern in ("*.py", "*.pyi", "py.typed"):
            for file in package.glob(pattern):
                shutil.copy2(file, dest)
        for file in matches[0]:
            shutil.copy2(package / "_libs" / file, dest / "_libs")
        shutil.copytree(package / "licenses", dest / "licenses")
        # Resolve the output before changing directories so a relative -d is
        # never lost when the temporary build tree is removed.
        parser = argparse.ArgumentParser(add_help=False, allow_abbrev=False)
        parser.add_argument("-d", "--dist-dir", type=Path, default=root / "dist")
        options, args = parser.parse_known_args()
        if "bdist_wheel" in args:
            args.extend(["--dist-dir", str(options.dist_dir.resolve())])
        subprocess.check_call(
            [sys.executable, "-B", "setup.py", *args], cwd=work,
            env=dict(os.environ, SR_HEIF_PREBUILT_ONLY="1"),
        )


if __name__ == "__main__":
    main()
