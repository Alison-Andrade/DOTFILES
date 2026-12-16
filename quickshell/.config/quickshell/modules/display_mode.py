"""Switch how Hyprland uses an external display (projector), like Windows' Super+P.

Usage:
    display_mode.py status          prints the detected outputs and current mode as JSON
    display_mode.py apply <mode>    applies internal | duplicate | extend | external
    display_mode.py recover         re-enables the main screen if no screen is left on

Rules are applied with `hyprctl eval`, so they last until Hyprland reloads its config.
"""

import json
import re
import subprocess
import sys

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
    monitors = sorted((m for m in monitors if m["name"] not in IGNORED_OUTPUTS), key=lambda m: m["id"])
    if not monitors:
        return None, []
    # A desktop has no built-in panel: the first output plays its role.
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


def scale_of(monitor):
    scale = monitor.get("scale") or 1
    return scale if scale > 0 else 1


def enable(monitor, position, mirror=None):
    return ("hl.monitor({ output = %s, disabled = false, mode = \"preferred\", position = \"%s\", "
            "scale = %s, mirror = %s })" % (lua_string(monitor["name"]), position, scale_of(monitor),
                                           lua_string(mirror) if mirror else '""'))


def disable(monitor):
    return "hl.monitor({ output = %s, disabled = true })" % lua_string(monitor["name"])


def build_lua(mode, monitors):
    """Lua for `hyprctl eval`. Screens are switched on before others are switched off."""
    if mode not in MODES:
        raise ValueError("Modo desconhecido: " + mode)
    primary, externals = classify(monitors)
    if primary is None:
        raise ValueError("Nenhuma tela encontrada.")
    if mode != "internal" and not externals:
        raise ValueError("Nenhuma tela externa conectada.")

    if mode == "external":
        calls = [enable(m, "0x0" if i == 0 else "auto-right") for i, m in enumerate(externals)]
        calls.append(disable(primary))
    else:
        calls = [enable(primary, "0x0")]
        for monitor in externals:
            if mode == "internal":
                calls.append(disable(monitor))
            elif mode == "duplicate":
                calls.append(enable(monitor, "auto", mirror=primary["name"]))
            else:
                calls.append(enable(monitor, "auto-right"))
    return "\n".join(calls)


def recovery_lua(monitors):
    """Lua that turns the main screen back on when no screen is left on, else None."""
    primary, externals = classify(monitors)
    if primary is None or not primary["disabled"]:
        return None
    if any(not m["disabled"] for m in externals):
        return None
    return enable(primary, "0x0")


def evaluate(lua):
    result = subprocess.run(["hyprctl", "eval", lua], capture_output=True, text=True, timeout=10)
    if result.returncode != 0:
        raise RuntimeError((result.stdout + result.stderr).strip() or "hyprctl eval falhou")


def main(argv):
    try:
        if len(argv) == 2 and argv[1] == "status":
            pass
        elif len(argv) == 3 and argv[1] == "apply":
            evaluate(build_lua(argv[2], query_monitors()))
        elif len(argv) == 2 and argv[1] == "recover":
            lua = recovery_lua(query_monitors())
            if lua:
                evaluate(lua)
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
