#!/usr/bin/env python3
"""Generates the 1024x1024 app icon (ink-navy card + amber scan corners).
Run once before building locally; CI runs it automatically.
The PNG is generated, not committed (snapshot pushes are UTF-8 only)."""
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "CardSnap/Assets.xcassets/AppIcon.appiconset/icon-1024.png"

img = Image.new("RGB", (1024, 1024), (16, 23, 38))
d = ImageDraw.Draw(img)
# Card
d.rounded_rectangle([180, 300, 844, 724], radius=48, fill=(250, 248, 242))
d.rounded_rectangle([240, 380, 560, 430], radius=12, fill=(16, 23, 38))
d.rounded_rectangle([240, 470, 700, 505], radius=10, fill=(150, 160, 175))
d.rounded_rectangle([240, 535, 640, 568], radius=10, fill=(150, 160, 175))
d.rounded_rectangle([240, 600, 480, 632], radius=10, fill=(190, 130, 30))
# Scan corners
c, w = (240, 170, 60), 28
for x, y, dx, dy in [(120, 240, 1, 1), (904, 240, -1, 1), (120, 784, 1, -1), (904, 784, -1, -1)]:
    d.line([(x, y), (x + dx * 140, y)], fill=c, width=w)
    d.line([(x, y), (x, y + dy * 140)], fill=c, width=w)

OUT.parent.mkdir(parents=True, exist_ok=True)
img.save(OUT)
print(f"icon written: {OUT}")
