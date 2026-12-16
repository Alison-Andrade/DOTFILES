from pathlib import Path
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import display_mode


def monitor(name, id, disabled=False, mirror="none", scale=1, x=0, y=0):
    return {"name": name, "id": id, "disabled": disabled, "mirrorOf": mirror, "scale": scale,
            "x": x, "y": y}


LAPTOP = monitor("eDP-1", 0)
HDMI = monitor("HDMI-A-1", 1, x=1920)
# Desktop as Hyprland numbers it: the right-hand HDMI screen got id 0.
DESKTOP = [monitor("HDMI-A-1", 0, x=1920), monitor("DP-1", 1)]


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

    def test_desktop_uses_leftmost_output_as_primary_and_ignores_fallback(self):
        status = display_mode.status([monitor("FALLBACK", 9), monitor("DP-2", 2, x=1920), monitor("DP-1", 1)])
        self.assertEqual((status["primary"], status["externals"]), ("DP-1", ["DP-2"]))

    def test_desktop_primary_follows_position_not_id(self):
        status = display_mode.status(DESKTOP)
        self.assertEqual((status["primary"], status["externals"]), ("DP-1", ["HDMI-A-1"]))


class Commands(unittest.TestCase):
    def test_extend_is_the_config_layout_itself(self):
        self.assertEqual(display_mode.build_lua("extend", [LAPTOP, HDMI]), "")

    def test_duplicate_mirrors_the_primary_screen(self):
        lua = display_mode.build_lua("duplicate", DESKTOP)
        self.assertEqual(lua, 'hl.monitor({ output = "HDMI-A-1", disabled = false, mode = "preferred", '
                              'position = "auto", scale = 1, mirror = "DP-1" })')

    def test_internal_only_turns_externals_off(self):
        self.assertEqual(display_mode.build_lua("internal", [LAPTOP, HDMI, monitor("DP-1", 2, x=3840)]),
                         'hl.monitor({ output = "HDMI-A-1", disabled = true })\n'
                         'hl.monitor({ output = "DP-1", disabled = true })')

    def test_external_only_turns_primary_off(self):
        self.assertEqual(display_mode.build_lua("external", DESKTOP),
                         'hl.monitor({ output = "DP-1", disabled = true })')

    def test_never_rewrites_mode_or_position_of_screens_left_on(self):
        for mode in ("internal", "external", "extend"):
            with self.subTest(mode=mode):
                lua = display_mode.build_lua(mode, DESKTOP)
                self.assertNotIn("preferred", lua)
                self.assertNotIn("position", lua)

    def test_refuses_modes_that_need_a_missing_external_screen(self):
        for mode in ("duplicate", "extend", "external"):
            with self.subTest(mode=mode), self.assertRaises(ValueError):
                display_mode.build_lua(mode, [LAPTOP])
        self.assertEqual(display_mode.build_lua("internal", [LAPTOP]), "")

    def test_rejects_unknown_mode_and_unsafe_names(self):
        with self.assertRaises(ValueError):
            display_mode.build_lua("projector", [LAPTOP, HDMI])
        with self.assertRaises(ValueError):
            display_mode.build_lua("extend", [LAPTOP, monitor('x" }) os.execute("id', 1)])


class Recovery(unittest.TestCase):
    def test_needs_recovery_when_every_screen_is_off(self):
        self.assertTrue(display_mode.needs_recovery([monitor("eDP-1", 0, disabled=True), monitor("FALLBACK", 5)]))

    def test_no_recovery_while_another_screen_is_on(self):
        self.assertFalse(display_mode.needs_recovery([monitor("eDP-1", 0, disabled=True), HDMI]))
        self.assertFalse(display_mode.needs_recovery([LAPTOP]))


class Apply(unittest.TestCase):
    def run_main(self, argv, monitors):
        with patch.object(display_mode, "query_monitors", return_value=monitors), \
             patch.object(display_mode.time, "sleep"), \
             patch.object(display_mode.subprocess, "run") as run, \
             patch("sys.stdout"):
            run.return_value.returncode = 0
            run.return_value.stdout = "ok"
            run.return_value.stderr = ""
            code = display_mode.main(argv)
        return code, [c.args[0][1:] for c in run.call_args_list]

    def test_reloads_config_before_switching_a_screen_off(self):
        code, calls = self.run_main(["display_mode.py", "apply", "external"], DESKTOP)
        self.assertEqual(code, 0)
        self.assertEqual(calls, [["reload"], ["eval", 'hl.monitor({ output = "DP-1", disabled = true })']])

    def test_extend_only_reloads_config(self):
        self.assertEqual(self.run_main(["display_mode.py", "apply", "extend"], DESKTOP)[1], [["reload"]])

    def test_recover_reloads_only_when_every_screen_is_off(self):
        self.assertEqual(self.run_main(["display_mode.py", "recover"], DESKTOP)[1], [])
        off = [monitor("DP-1", 1, disabled=True)]
        self.assertEqual(self.run_main(["display_mode.py", "recover"], off)[1], [["reload"]])

    def test_main_reports_errors_without_traceback(self):
        with patch.object(display_mode, "query_monitors", return_value=[LAPTOP]), \
             patch.object(display_mode.subprocess, "run") as run, \
             patch("sys.stderr") as stderr:
            self.assertEqual(display_mode.main(["display_mode.py", "apply", "extend"]), 1)
        run.assert_not_called()
        self.assertIn("Nenhuma tela externa", "".join(c.args[0] for c in stderr.write.call_args_list))


if __name__ == "__main__":
    unittest.main()
