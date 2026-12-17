"""Make the small previews shown by WallpaperPicker.qml.

Decoding a 4K wallpaper just to show it at 196x128 makes the shell's memory spike and Qt keeps much
of it afterwards. This short-lived process does the decoding instead: it writes each preview to the
cache once and prints a JSON object mapping each wallpaper's file name to its preview.
"""

import hashlib
import json
import os
from pathlib import Path
import sys
import tempfile
import time

from PIL import Image, ImageOps

SIZE = (196, 128)
EXTENSIONS = {".png", ".jpg", ".jpeg", ".webp"}
# Part of every preview's name: change it when SIZE or the output format changes.
VERSION = "1"
STALE_TEMPORARY = 3600


def cache_dir():
    base = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache")
    return base / "quickshell" / "wallpaper-thumbs"


def preview_name(path, info):
    # A changed or replaced wallpaper gets a new name, so a stale preview is never shown.
    key = "\0".join([VERSION, str(path), str(info.st_mtime_ns), str(info.st_size)])
    return hashlib.sha1(key.encode()).hexdigest() + ".jpg"


def make_preview(source, target):
    with Image.open(source) as image:
        # JPEG only: decode at a fraction of the size, far cheaper than decoding and shrinking.
        image.draft("RGB", (SIZE[0] * 2, SIZE[1] * 2))
        image = ImageOps.exif_transpose(image)
        if image.mode != "RGB":
            rgba = image.convert("RGBA")
            image = Image.new("RGB", rgba.size, "black")
            image.paste(rgba, mask=rgba)
        preview = ImageOps.fit(image, SIZE, Image.Resampling.LANCZOS)

    with tempfile.NamedTemporaryFile(dir=target.parent, prefix=".tmp-", suffix=".jpg", delete=False) as file:
        temporary = Path(file.name)
    try:
        preview.save(temporary, "JPEG", quality=85)
        os.replace(temporary, target)
    finally:
        temporary.unlink(missing_ok=True)


def build(folder, cache, log=sys.stderr):
    folder = Path(folder)
    entries = sorted(e for e in folder.iterdir() if e.suffix.lower() in EXTENSIONS and e.is_file())
    cache.mkdir(parents=True, exist_ok=True)

    previews = {}
    for entry in entries:
        target = cache / preview_name(entry.absolute(), entry.stat())
        if not target.exists():
            try:
                make_preview(entry, target)
            except (OSError, ValueError, Image.DecompressionBombError) as error:
                print("Sem miniatura para " + entry.name + ": " + str(error), file=log)
                continue
        previews[entry.name] = str(target)

    # Drop previews of wallpapers that were removed or changed, and leftovers of killed runs.
    keep = {Path(p).name for p in previews.values()}
    now = time.time()
    for file in cache.iterdir():
        if file.name.startswith(".tmp-"):
            if now - file.stat().st_mtime > STALE_TEMPORARY:
                file.unlink(missing_ok=True)
        elif file.suffix == ".jpg" and file.name not in keep:
            file.unlink(missing_ok=True)
    return previews


def main():
    try:
        previews = build(sys.argv[1], cache_dir())
    except (IndexError, OSError) as error:
        print("Não foi possível gerar as miniaturas: " + str(error), file=sys.stderr)
        return 1
    print(json.dumps(previews))
    return 0


if __name__ == "__main__":
    sys.exit(main())
