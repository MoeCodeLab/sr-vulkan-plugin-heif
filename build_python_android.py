"""Compatibility entry point for repacking an existing Android C API build."""
import argparse
import os
from pathlib import Path
import subprocess
import sys


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("abi", choices=["arm64-v8a", "armeabi-v7a", "x86_64", "x86"])
    parser.add_argument("api", type=int)
    args = parser.parse_args()
    root = Path(__file__).resolve().parent
    target = "android-" + args.abi
    stage = root / "build" / "native" / target / "stage"
    platform = "android_{}_{}".format(args.api, args.abi.replace("-", "_"))
    subprocess.check_call([
        os.environ.get("CMAKE_EXECUTABLE") or "cmake", "-DSTAGE=" + str(stage),
        "-DTARGET_NAME=" + target, "-DPYTHON_BIN=" + sys.executable,
        "-DBUILD_WHEEL=ON", "-DPLAT_NAME=" + platform,
        "-P", str(root / "cmake" / "package_python.cmake"),
    ])


if __name__ == "__main__":
    main()
