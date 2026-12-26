"""Draws the app icon for Android and Windows (needs cairocffi and pillow).

Run it again after a change:  python tool/make_icon.py
"""
import io
import math
import pathlib
import sys

import cairocffi as cairo
from PIL import Image

ROOT = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else pathlib.Path(__file__).parent.parent
SUN, CORAL, PAPER, INK = (246, 185, 59), (232, 96, 76), (243, 241, 231), (20, 39, 44)
TABLE, TABLE_LIGHT = (28, 66, 76), (38, 84, 95)


def rgb(c, color, alpha=1):
    c.set_source_rgba(*(v / 255 for v in color), alpha)


def rounded(c, x, y, w, h, r):
    c.new_sub_path()
    for cx, cy, a in ((x + w - r, y + r, -90), (x + w - r, y + h - r, 0), (x + r, y + h - r, 90), (x + r, y + r, 180)):
        c.arc(cx, cy, r, math.radians(a), math.radians(a + 90))
    c.close_path()


def board(c):
    """Background: a quiet checkered table, on a 1 x 1 square."""
    rgb(c, TABLE)
    c.paint()
    c.save()
    c.translate(0.5, 0.5)
    c.rotate(0.42)
    rgb(c, TABLE_LIGHT)
    for x in range(-3, 3):
        for y in range(-3, 3):
            if (x + y) % 2 == 0:
                c.rectangle(x * 0.31, y * 0.31, 0.31, 0.31)
    c.fill()
    c.restore()


def die(c, x, y, r, turn, face, pip, pips):
    c.save()
    c.translate(x, y)
    c.rotate(turn)
    rgb(c, INK, 0.35)
    rounded(c, -r, -r + r * 0.16, 2 * r, 2 * r, r * 0.42)
    c.fill()
    rgb(c, face)
    rounded(c, -r, -r, 2 * r, 2 * r, r * 0.42)
    c.fill()
    rgb(c, pip)
    for px, py in pips:
        c.arc(px * r * 0.5, py * r * 0.5, r * 0.185, 0, 2 * math.pi)
        c.fill()
    c.restore()


def dice(c, size):
    """Both dice, together about [size] wide, centred on the 1 x 1 square."""
    c.save()
    c.translate(0.5, 0.5)
    c.scale(size, size)
    die(c, -0.17, -0.13, 0.31, -0.28, SUN, INK, [(-1, -1), (0, 0), (1, 1)])
    die(c, 0.2, 0.16, 0.29, 0.3, CORAL, PAPER, [(-1, -1), (1, 1), (-1, 1), (1, -1)])
    c.restore()


def render(px, dice_size, back=True, corner=0.22):
    surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, px, px)
    c = cairo.Context(surface)
    c.scale(px, px)
    if back:
        if corner:
            rounded(c, 0, 0, 1, 1, corner)
            c.clip()
        board(c)
    if dice_size:
        dice(c, dice_size)
    data = io.BytesIO()
    surface.write_to_png(data)
    return Image.open(data).convert("RGBA")


def main():
    res = ROOT / "android/app/src/main/res"
    for name, scale in (("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4)):
        folder = res / f"mipmap-{name}"
        folder.mkdir(parents=True, exist_ok=True)
        render(int(48 * scale), 0.8).save(folder / "ic_launcher.png")
        # Newer Android cuts its own shape out of these two layers and only
        # promises to show the middle 61%.
        full = int(108 * scale)
        render(full, 0.47, back=False).save(folder / "ic_launcher_foreground.png")
        render(full, 0, corner=0).convert("RGB").save(folder / "ic_launcher_background.png")
    folder = res / "mipmap-anydpi-v26"
    folder.mkdir(parents=True, exist_ok=True)
    (folder / "ic_launcher.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@mipmap/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        "</adaptive-icon>\n"
    )
    folder = ROOT / "windows/runner/resources"
    folder.mkdir(parents=True, exist_ok=True)
    sizes = (16, 20, 24, 32, 40, 48, 64, 128, 256)
    images = [render(s, 0.98 if s < 32 else 0.82) for s in sizes]
    images[-1].save(folder / "app_icon.ico", sizes=[(s, s) for s in sizes], append_images=images[:-1])


if __name__ == "__main__":
    main()
