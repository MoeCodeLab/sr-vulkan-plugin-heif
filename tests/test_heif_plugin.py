"""End-to-end verification for sr-vulkan-plugin-heif with sr-vulkan."""

from pathlib import Path
import sys
import unittest


class TestHeifPlugin(unittest.TestCase):
    def test_plugin_exports_and_libraries(self):
        import sr_vulkan_plugin_heif as plugin

        lib_dir = plugin.get_library_dir()
        self.assertTrue(lib_dir.is_dir(), f"Missing _libs directory: {lib_dir}")

        libs = plugin.list_libraries()
        names = [p.name.lower() for p in libs]
        self.assertTrue(any("heif" in n for n in names), f"Missing libheif in {names}")
        self.assertTrue(any("de265" in n for n in names), f"Missing libde265 in {names}")

        lib_path = plugin.get_library_path()
        self.assertIsNotNone(lib_path)
        self.assertTrue(Path(lib_path).is_file(), f"Missing libheif binary: {lib_path}")

        lic_dir = Path(plugin.__file__).resolve().parent / "licenses"
        self.assertTrue((lic_dir / "LGPL-3.0.txt").is_file(), "Missing LGPL-3.0.txt in package")
        self.assertTrue((lic_dir / "NOTICE.md").is_file(), "Missing NOTICE.md in package")

    def test_sr_vulkan_heic_probe_decode_convert(self):
        import sr_vulkan
        import sr_vulkan_plugin_heif as plugin

        # Ensure registered (auto-discovered on import, or explicit register)
        if not sr_vulkan.hasHeifPlugin():
            self.assertTrue(plugin.register(), f"register() failed: {sr_vulkan.getLastError()}")

        self.assertTrue(sr_vulkan.hasHeifPlugin())
        ver = sr_vulkan.getHeifVersion()
        self.assertTrue(ver.startswith("1."), f"Unexpected libheif version: {ver!r}")

        repo_root = Path(__file__).resolve().parent.parent
        sample = repo_root / "third_party" / "libheif" / "examples" / "example.heic"
        if not sample.is_file():
            self.skipTest(f"Sample HEIC not found: {sample}")

        data = sample.read_bytes()

        # 1. probe()
        pr = sr_vulkan.probe(data)
        self.assertEqual(pr["errorCode"], "ok", f"probe failed: {pr}")
        self.assertEqual(pr["format"], "heic")
        self.assertGreater(pr["width"], 0)
        self.assertGreater(pr["height"], 0)
        self.assertFalse(pr["isAnimated"])
        self.assertEqual(pr["frameCount"], 1)

        # 2. decodeRaw()
        raw = sr_vulkan.decodeRaw(data, maxWidth=256, pixelFormat="rgb")
        self.assertEqual(raw["errorCode"], "ok", f"decodeRaw failed: {raw}")
        self.assertEqual(raw["format"], "heic")
        self.assertEqual(raw["width"], 256)
        self.assertIsNotNone(raw["data"])
        self.assertEqual(len(raw["data"]), raw["width"] * raw["height"] * 3)

        # 3. convert() to PNG (explicit and default "")
        conv_png = sr_vulkan.convert(data, "png", width=128, height=128)
        self.assertEqual(conv_png["errorCode"], "ok", f"convert to png failed: {conv_png}")
        self.assertEqual(conv_png["format"], "png")
        self.assertEqual(conv_png["inFormat"], "heic")
        self.assertEqual((conv_png["outWidth"], conv_png["outHeight"]), (128, 128))
        self.assertTrue(conv_png["data"].startswith(b"\x89PNG\r\n\x1a\n"))

        conv_default = sr_vulkan.convert(data, "", width=64, height=64)
        self.assertEqual(conv_default["errorCode"], "ok")
        self.assertEqual(conv_default["format"], "png")

        # 4. Explicit save to heic must report unsupported (decoder-only plugin)
        conv_heic = sr_vulkan.convert(conv_png["data"], "heic")
        self.assertIsNone(conv_heic["data"])
        self.assertEqual(conv_heic["errorCode"], "unsupported")

        # 5. AnimDecoder static fallback
        with sr_vulkan.AnimDecoder(data, maxWidth=128) as dec:
            self.assertTrue(dec.isValid, f"AnimDecoder failed: {dec.error}")
            self.assertEqual(dec.format, "heic")
            frame = dec.nextFrame()
            self.assertIsNotNone(frame)
            self.assertEqual(frame["width"], 128)
            self.assertIsNone(dec.nextFrame())


if __name__ == "__main__":
    unittest.main(verbosity=2)
