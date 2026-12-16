from pathlib import Path
import stat
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import wallpaper


CONFIG = """wallpaper {
    monitor =
    path = /old.jpg
    fit_mode = contain
}

#wallpaper {
#    path = /disabled.jpg
#}

wallpaper {
    monitor = HDMI-A-1
    path = /monitor.jpg
}
splash = false
"""


class PersistentWallpaper(unittest.TestCase):
    def test_updates_fallback_without_changing_other_options(self):
        result = wallpaper.updated_config(CONFIG, "/images/new wallpaper.jpg")
        self.assertIn("path = /images/new wallpaper.jpg", result)
        for preserved in ("fit_mode = contain", "#    path = /disabled.jpg",
                          "path = /monitor.jpg", "splash = false"):
            self.assertIn(preserved, result)
        self.assertNotIn("path = /old.jpg", result)

    def test_adds_fallback_when_only_monitor_specific_wallpaper_exists(self):
        text = "wallpaper {\n    monitor = DP-1\n    path = /monitor.jpg\n}\n"
        result = wallpaper.updated_config(text, "/new.jpg")
        self.assertTrue(result.startswith(text))
        self.assertIn("monitor =\n    path = /new.jpg", result)
        self.assertEqual(result.count("wallpaper {"), 2)

    def test_escapes_comment_characters_in_saved_paths(self):
        self.assertIn("path = /images/wall##1.jpg", wallpaper.updated_config(CONFIG, "/images/wall#1.jpg"))

    def test_save_is_atomic_and_backup_preserves_original(self):
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory)
            image = folder / "image ' with spaces.jpg"
            image.touch()
            config = folder / "hyprpaper.conf"
            config.write_text(CONFIG)
            config.chmod(0o640)
            with patch.object(wallpaper.subprocess, "run") as run:
                wallpaper.apply_wallpaper(image, config)
            self.assertEqual(run.call_args.args[0], ["hyprctl", "hyprpaper", "wallpaper", "," + str(image)])
            self.assertIn("path = " + str(image), config.read_text())
            self.assertEqual(config.with_name(config.name + ".quickshell.bak").read_text(), CONFIG)
            self.assertEqual(stat.S_IMODE(config.stat().st_mode), 0o640)
            with patch.object(wallpaper.subprocess, "run"):
                wallpaper.apply_wallpaper(image, config)
            self.assertEqual(config.with_name(config.name + ".quickshell.bak").read_text(), CONFIG)
            self.assertFalse(list(folder.glob("tmp*")))

    def test_failed_application_keeps_previous_configuration(self):
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory)
            image = folder / "image.jpg"
            image.touch()
            config = folder / "hyprpaper.conf"
            config.write_text(CONFIG)
            with patch.object(wallpaper.subprocess, "run", side_effect=subprocess.CalledProcessError(1, "hyprctl")):
                with self.assertRaises(subprocess.CalledProcessError):
                    wallpaper.apply_wallpaper(image, config)
            self.assertEqual(config.read_text(), CONFIG)
            self.assertFalse(list(folder.glob("tmp*")))

    def test_missing_images_do_not_change_configuration(self):
        with tempfile.TemporaryDirectory() as directory:
            config = Path(directory) / "hyprpaper.conf"
            config.write_text(CONFIG)
            with self.assertRaises(ValueError):
                wallpaper.apply_wallpaper(Path(directory) / "missing.jpg", config)
            self.assertEqual(config.read_text(), CONFIG)


if __name__ == "__main__":
    unittest.main()
