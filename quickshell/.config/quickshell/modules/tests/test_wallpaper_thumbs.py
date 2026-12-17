from pathlib import Path
import io
import os
import sys
import tempfile
import unittest

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import wallpaper_thumbs as thumbs


class Build(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        root = Path(self.tmp.name)
        self.folder = root / "wallpaper"
        self.cache = root / "cache"
        self.folder.mkdir()
        Image.new("RGB", (3840, 2160), "red").save(self.folder / "big.jpg")
        Image.new("RGBA", (800, 1200), (0, 0, 255, 128)).save(self.folder / "Tall Alpha #1.PNG")
        (self.folder / "notes.txt").write_text("not an image")
        (self.folder / "broken.jpg").write_bytes(b"not a jpeg")

    def tearDown(self):
        self.tmp.cleanup()

    def build(self):
        log = io.StringIO()
        return thumbs.build(self.folder, self.cache, log=log), log.getvalue()

    def test_previews_are_cropped_to_the_grid_size_and_keyed_by_file_name(self):
        previews, log = self.build()
        self.assertEqual(set(previews), {"big.jpg", "Tall Alpha #1.PNG"})
        for path in previews.values():
            with Image.open(path) as image:
                self.assertEqual((image.size, image.mode), (thumbs.SIZE, "RGB"))
        self.assertIn("broken.jpg", log)

    def test_second_run_reuses_previews(self):
        first, _ = self.build()
        stamps = {name: os.stat(path).st_mtime_ns for name, path in first.items()}
        second, _ = self.build()
        self.assertEqual(first, second)
        self.assertEqual(stamps, {name: os.stat(path).st_mtime_ns for name, path in second.items()})

    def test_changed_and_removed_wallpapers_drop_their_old_previews(self):
        first, _ = self.build()
        Image.new("RGB", (640, 480), "green").save(self.folder / "big.jpg")
        os.utime(self.folder / "big.jpg", ns=(1, 1))
        (self.folder / "Tall Alpha #1.PNG").unlink()
        second, _ = self.build()

        self.assertNotEqual(first["big.jpg"], second["big.jpg"])
        self.assertEqual(sorted(p.name for p in self.cache.glob("*.jpg")), [Path(second["big.jpg"]).name])

    def test_leftover_temporary_files_are_removed_only_when_old(self):
        self.cache.mkdir()
        old = self.cache / ".tmp-old.jpg"
        fresh = self.cache / ".tmp-fresh.jpg"
        old.write_bytes(b"")
        fresh.write_bytes(b"")
        os.utime(old, (0, 0))
        self.build()
        self.assertFalse(old.exists())
        self.assertTrue(fresh.exists())

    def test_missing_folder_fails_without_touching_the_cache(self):
        self.build()
        before = sorted(self.cache.iterdir())
        with self.assertRaises(OSError):
            thumbs.build(self.folder / "missing", self.cache)
        self.assertEqual(before, sorted(self.cache.iterdir()))


if __name__ == "__main__":
    unittest.main()
