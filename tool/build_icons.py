"""Draws the app icon: a road from a finished stop to the parcel's next one.

Run with Pillow installed: python tool/build_icons.py
"""

import json
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
ACCENT = (196, 60, 23, 255)
PAPER = (246, 244, 238, 255)


def draw(size: int, *, ground: bool = True, scale: float = 1.0, round_ground: bool = False):
    """Renders at four times the size, because Pillow does not smooth edges."""
    side = size * 4
    image = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    canvas = ImageDraw.Draw(image)
    if ground:
        radius = side * 0.22 if round_ground else 0
        canvas.rounded_rectangle((0, 0, side - 1, side - 1), radius, fill=ACCENT)

    def at(x: float, y: float) -> tuple[float, float]:
        return tuple(side * (0.5 + (value - 0.5) * scale) for value in (x, y))

    def disc(x: float, y: float, radius: float, fill) -> None:
        cx, cy = at(x, y)
        r = side * radius * scale
        canvas.ellipse((cx - r, cy - r, cx + r, cy + r), fill=fill)

    width = round(side * 0.075 * scale)
    canvas.line((at(0.27, 0.70), at(0.55, 0.70)), PAPER, width)
    canvas.line((at(0.70, 0.55), at(0.70, 0.32)), PAPER, width)
    left, top = at(0.40, 0.40)
    right, bottom = at(0.70, 0.70)
    half = width / 2
    canvas.arc((left - half, top - half, right + half, bottom + half), 0, 90, PAPER, width)
    disc(0.27, 0.70, 0.075, PAPER)
    disc(0.70, 0.31, 0.135, PAPER)
    disc(0.70, 0.31, 0.055, ACCENT if ground else (0, 0, 0, 0))
    return image.resize((size, size), Image.Resampling.LANCZOS)


def main() -> None:
    android = ROOT / "android/app/src/main/res"
    for density, factor in {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}.items():
        folder = android / f"mipmap-{density}"
        draw(round(48 * factor), round_ground=True).save(folder / "ic_launcher.png")
        # Launchers crop an adaptive icon to its inner two thirds.
        foreground = draw(round(108 * factor), ground=False, scale=0.62)
        foreground.save(folder / "ic_launcher_foreground.png")

    ios = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    for entry in json.loads((ios / "Contents.json").read_text())["images"]:
        points = float(entry["size"].split("x")[0])
        pixels = round(points * int(entry["scale"].rstrip("x")))
        # The App Store refuses icons with an alpha channel.
        draw(pixels).convert("RGB").save(ios / entry["filename"])


if __name__ == "__main__":
    main()
