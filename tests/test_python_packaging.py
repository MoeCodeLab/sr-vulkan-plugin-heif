"""Exercise wheel staging with fixtures, without invoking a compiler."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
import zipfile


class TestPythonPackaging(unittest.TestCase):
    def test_isolated_prebuilt_wheels(self):
        root = Path(__file__).resolve().parents[1]
        name = "sr_vulkan_plugin_heif"
        with tempfile.TemporaryDirectory() as tmp:
            work = Path(tmp)
            for tag, libs in (
                ("win_amd64", ("heif.dll", "libde265.dll")),
                ("android_24_arm64_v8a", ("libheif.so", "libde265.so")),
            ):
                stage = work / tag
                pkg = stage / name
                (pkg / "_libs").mkdir(parents=True)
                (pkg / "licenses").mkdir()
                (pkg / "__init__.py").write_text("", encoding="utf-8")
                for lib in (*libs, "unrelated.so"):
                    (pkg / "_libs" / lib).write_bytes(lib.encode())
                for file in ("LGPL-3.0.txt", "NOTICE.md"):
                    (pkg / "licenses" / file).write_text("fixture", encoding="utf-8")

                subprocess.run(
                    [sys.executable, "-B", str(root / "setup2.py"), "bdist_wheel",
                     "--plat-name", tag, "--dist-dir", "wheel output"],
                    cwd=work, check=True, stdout=subprocess.DEVNULL,
                    env=dict(os.environ, SR_HEIF_PACKAGE_DIR=str(stage),
                             CMAKE_EXECUTABLE="must-not-run-cmake"),
                )
                wheels = list((work / "wheel output").glob(f"*-py3-none-{tag}.whl"))
                self.assertEqual(len(wheels), 1)
                with zipfile.ZipFile(wheels[0]) as wheel:
                    self.assertEqual(
                        {p for p in wheel.namelist() if "/_libs/" in p},
                        {f"{name}/_libs/{lib}" for lib in libs},
                    )
                    self.assertIn(f"{name}/licenses/NOTICE.md", wheel.namelist())


if __name__ == "__main__":
    unittest.main()
