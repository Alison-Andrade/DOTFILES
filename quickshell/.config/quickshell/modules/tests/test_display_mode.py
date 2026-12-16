from pathlib import Path
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import display_mode


def monitor(name, id, disabled=False, mirror="none", scale=1):
    return {"name": name, "id": id, "disabled": disabled, "mirrorOf": mirror, "scale": scale}


LAPTOP = monitor("eDP-1", 0)
HDMI = monitor("HDMI-A-1", 1)


class Detection(unittest.TestCase):
    def test_laptop_alone_is_internal_only(self):
        self.assertEqual(display_mode.status([LAPTOP]),
                         {"primary": "eDP-1", "externals": [], "mode": "internal"})

    def test_detects_each_mode(self):
        cases = {
            "extend": [LAPTOP, HDMI],
            "duplicate": [LAPTOP, monitor("HDMI-A-1", 1, mirror="0")],
            "internal": [LAPTOP, monitor("HDMI-A-1", 1, disabled=True)],
            "external": [monitor("eDP-1", 0, disabled=True), HDMI],
        }
        for mode, monitors in cases.items():
            with self.subTest(mode=mode):
                self.assertEqual(display_mode.status(monitors)["mode"], mode)

    def test_builtin_panel_is_primary_even_when_listed_later(self):
        status = display_mode.status([monitor("DP-1", 0), monitor("eDP-1", 1)])
        self.assertEqual((status["primary"], status["externals"]), ("eDP-1", ["DP-1"]))

    def test_desktop_uses_first_output_as_primary_and_ignores_fallback(self):
        status = display_mode.status([monitor("FALLBACK", 9), monitor("DP-2", 2), monitor("DP-1", 1)])
        self.assertEqual((status["primary"], status["externals"]), ("DP-1", ["DP-2"]))


class Commands(unittest.TestCase):
    def test_duplicate_mirrors_the_primary_screen(self):
        lua = display_mode.build_lua("duplicate", [LAPTOP, HDMI])
        self.assertIn('output = "eDP-1", disabled = false', lua)
        self.assertIn('output = "HDMI-A-1", disabled = false, mode = "preferred", position = "auto", '
                      'scale = 1, mirror = "eDP-1"', lua)

    def test_extend_clears_a_previous_mirror(self):
        lua = display_mode.build_lua("extend", [LAPTOP, monitor("HDMI-A-1", 1, mirror="0")])
        self.assertIn('output = "HDMI-A-1", disabled = false, mode = "preferred", position = "auto-right", '
                      'scale = 1, mirror = ""', lua)

    def test_internal_turns_external_off_after_enabling_primary(self):
        lines = display_mode.build_lua("internal", [LAPTOP, HDMI]).splitlines()
        self.assertIn('"eDP-1", disabled = false', lines[0])
        self.assertEqual(lines[1], 'hl.monitor({ output = "HDMI-A-1", disabled = true })')

    def test_external_only_turns_primary_off_last(self):
        lines = display_mode.build_lua("external", [LAPTOP, HDMI, monitor("DP-1", 2)]).splitlines()
        self.assertIn('"HDMI-A-1", disabled = false, mode = "preferred", position = "0x0"', lines[0])
        self.assertIn('"DP-1", disabled = false, mode = "preferred", position = "auto-right"', lines[1])
        self.assertEqual(lines[2], 'hl.monitor({ output = "eDP-1", disabled = true })')

    def test_keeps_scale_of_each_screen(self):
        lua = display_mode.build_lua("extend", [monitor("eDP-1", 0, scale=1.25), HDMI])
        self.assertIn('"eDP-1", disabled = false, mode = "preferred", position = "0x0", scale = 1.25', lua)

    def test_refuses_modes_that_need_a_missing_external_screen(self):
        for mode in ("duplicate", "extend", "external"):
            with self.subTest(mode=mode), self.assertRaises(ValueError):
                display_mode.build_lua(mode, [LAPTOP])
        self.assertIn("eDP-1", display_mode.build_lua("internal", [LAPTOP]))

    def test_rejects_unknown_mode_and_unsafe_names(self):
        with self.assertRaises(ValueError):
            display_mode.build_lua("projector", [LAPTOP, HDMI])
        with self.assertRaises(ValueError):
            display_mode.build_lua("extend", [LAPTOP, monitor('x" }) os.execute("id', 1)])


class Recovery(unittest.TestCase):
    def test_reenables_primary_when_every_screen_is_off(self):
        lua = display_mode.recovery_lua([monitor("eDP-1", 0, disabled=True), monitor("FALLBACK", 5)])
        self.assertIn('"eDP-1", disabled = false', lua)

    def test_does_nothing_while_another_screen_is_on(self):
        self.assertIsNone(display_mode.recovery_lua([monitor("eDP-1", 0, disabled=True), HDMI]))
        self.assertIsNone(display_mode.recovery_lua([LAPTOP]))

    def test_main_reports_errors_without_traceback(self):
        with patch.object(display_mode, "query_monitors", return_value=[LAPTOP]), \
             patch.object(display_mode.subprocess, "run") as run, \
             patch("sys.stderr") as stderr:
            self.assertEqual(display_mode.main(["display_mode.py", "apply", "extend"]), 1)
        run.assert_not_called()
        self.assertIn("Nenhuma tela externa", "".join(c.args[0] for c in stderr.write.call_args_list))


if __name__ == "__main__":
    unittest.main()
