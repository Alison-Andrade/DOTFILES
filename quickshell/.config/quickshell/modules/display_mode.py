"""Switch how Hyprland uses an external display (projector), like Windows' Super+P.

Usage:
    display_mode.py status          prints the detected outputs and current mode as JSON
    display_mode.py apply <mode>    applies internal | duplicate | extend | external
    display_mode.py recover         reloads the config layout if no screen is left on

Every mode starts from the layout in the Hyprland config (`hyprctl reload`), so the
resolution, refresh rate, position and VRR set there are kept. Then screens are only
switched off or mirrored with `hyprctl eval`; that lasts until the next config reload.
"""

import json
import re
import subprocess
import sys
import time

MODES = ("internal", "duplicate", "extend", "external")
INTERNAL_PREFIXES = ("eDP", "LVDS", "DSI")
# Hyprland creates this output when every real screen is gone.
IGNORED_OUTPUTS = {"FALLBACK"}
VALID_NAME = re.compile(r"^[A-Za-z0-9_.:-]+$")


def query_monitors():
    result = subprocess.run(["hyprctl", "monitors", "all", "-j"],
                            check=True, capture_output=True, text=True, timeout=10)
    return json.loads(result.stdout)


def classify(monitors):
    """Return (primary, externals): the built-in screen and every other output."""
    # A desktop has no built-in panel: the leftmost, then topmost output plays its role.
    monitors = sorted((m for m in monitors if m["name"] not in IGNORED_OUTPUTS),
                      key=lambda m: (m.get("x", 0), m.get("y", 0), m["id"]))
    if not monitors:
        return None, []
    primary = next((m for m in monitors if m["name"].startswith(INTERNAL_PREFIXES)), monitors[0])
    return primary, [m for m in monitors if m is not primary]


def is_mirroring(monitor):
    return str(monitor.get("mirrorOf", "none")) not in ("none", "", "-1")


def current_mode(primary, externals):
    if primary is None or not externals:
        return "internal"
    if primary["disabled"]:
        return "external"
    if all(m["disabled"] for m in externals):
        return "internal"
    if any(is_mirroring(m) for m in externals if not m["disabled"]):
        return "duplicate"
    return "extend"


def status(monitors):
    primary, externals = classify(monitors)
    return {
        "primary": primary["name"] if primary else None,
        "externals": [m["name"] for m in externals],
        "mode": current_mode(primary, externals),
    }


def lua_string(value):
    if not VALID_NAME.match(value):
        raise ValueError("Nome de saída inesperado: " + repr(value))
    return '"' + value + '"'


def mirror(monitor, source):
    return ('hl.monitor({ output = %s, disabled = false, mode = "preferred", position = "auto", '
            'scale = 1, mirror = %s })' % (lua_string(monitor["name"]), lua_string(source["name"])))


def disable(monitor):
    return "hl.monitor({ output = %s, disabled = true })" % lua_string(monitor["name"])


def build_lua(mode, monitors):
    """Lua for `hyprctl eval`, run on top of the freshly reloaded config layout.

    "extend" is that layout itself, so it needs nothing. Returns "" in that case."""
    if mode not in MODES:
        raise ValueError("Modo desconhecido: " + mode)
    primary, externals = classify(monitors)
    if primary is None:
        raise ValueError("Nenhuma tela encontrada.")
    for monitor in [primary] + externals:
        lua_string(monitor["name"])  # refuse odd output names even when nothing is emitted
    if mode != "internal" and not externals:
        raise ValueError("Nenhuma tela externa conectada.")

    if mode == "internal":
        calls = [disable(m) for m in externals]
    elif mode == "duplicate":
        calls = [mirror(m, primary) for m in externals]
    elif mode == "external":
        calls = [disable(primary)]
    else:
        calls = []
    return "\n".join(calls)


def needs_recovery(monitors):
    """True when no screen is left on (e.g. the projector left while in "external" mode)."""
    primary, externals = classify(monitors)
    return primary is not None and all(m["disabled"] for m in [primary] + externals)


def hyprctl(*args):
    result = subprocess.run(["hyprctl", *args], capture_output=True, text=True, timeout=10)
    if result.returncode != 0 or result.stdout.strip() not in ("", "ok"):
        raise RuntimeError((result.stdout + result.stderr).strip() or "hyprctl falhou")


def reload_config():
    hyprctl("reload")
    time.sleep(0.5)  # let the monitor rules settle before reading the layout again


def apply(mode):
    # Validate against the current screens first, so a bad request changes nothing.
    build_lua(mode, query_monitors())
    reload_config()
    lua = build_lua(mode, query_monitors())
    if lua:
        hyprctl("eval", lua)


def main(argv):
    try:
        if len(argv) == 2 and argv[1] == "status":
            pass
        elif len(argv) == 3 and argv[1] == "apply":
            apply(argv[2])
        elif len(argv) == 2 and argv[1] == "recover":
            if needs_recovery(query_monitors()):
                reload_config()
        else:
            print(__doc__.strip(), file=sys.stderr)
            return 2
        print(json.dumps(status(query_monitors())))
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        print("Não foi possível alterar o modo de projeção: " + str(error), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
