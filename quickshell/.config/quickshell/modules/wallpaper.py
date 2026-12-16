"""Apply a wallpaper and persist the fallback used by hyprpaper at login."""

import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tempfile


def updated_config(text, image):
    # Hyprlang represents a literal # as ##.
    image = str(image).replace("#", "##")
    updated = False

    def update_block(match):
        nonlocal updated
        start, body, end = match.groups()
        monitor = re.search(r"^[ \t]*monitor[ \t]*=([^\n]*)", body, re.M)
        if monitor and monitor.group(1).split("#", 1)[0].strip():
            return match.group(0)
        body, count = re.subn(r"^([ \t]*path[ \t]*=)[^\n]*", lambda m: m[1] + " " + image, body, flags=re.M)
        if not count:
            body += "    path = " + image + "\n"
        updated = True
        return start + body + end

    result = re.sub(r"^([ \t]*wallpaper[ \t]*\{[ \t]*\n)(.*?)(^[ \t]*\})",
                    update_block, text, flags=re.M | re.S)
    if not updated:
        result = result.rstrip() + "\n\nwallpaper {\n    monitor =\n    path = " + image + "\n    fit_mode = cover\n}\n"
    return result


def apply_wallpaper(image, config):
    image = Path(image).expanduser().absolute()
    if not image.is_file() or "\n" in str(image) or "\r" in str(image):
        raise ValueError("Imagem indisponível ou caminho inválido.")
    config = Path(config).expanduser().resolve()
    original = config.read_text() if config.exists() else ""
    contents = updated_config(original, image)
    config.parent.mkdir(parents=True, exist_ok=True)

    # Prepare the complete file before changing the current wallpaper.
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=config.parent, delete=False) as file:
            temporary = Path(file.name)
            file.write(contents)
            file.flush()
            os.fsync(file.fileno())
        if config.exists():
            temporary.chmod(stat.S_IMODE(config.stat().st_mode))
            backup = config.with_name(config.name + ".quickshell.bak")
            if not backup.exists():
                shutil.copy2(config, backup)
        subprocess.run(["hyprctl", "hyprpaper", "wallpaper", "," + str(image)],
                       check=True, capture_output=True, text=True, timeout=10)
        os.replace(temporary, config)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)


def main():
    config_home = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
    try:
        apply_wallpaper(sys.argv[1], config_home / "hypr/hyprpaper.conf")
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        print("Não foi possível aplicar e salvar o wallpaper: " + str(error), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
