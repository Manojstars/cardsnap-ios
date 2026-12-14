#!/usr/bin/env python3
"""Generates the 1024x1024 app icon (ink-navy card + amber scan corners).

Pure standard library (zlib + struct PNG encoder) so CI needs no pip installs:
GitHub's macOS Python is externally managed (PEP 668) and rejects pip installs.
Run once before building locally; CI runs it automatically.
The PNG is generated, not committed (snapshot pushes are UTF-8 only)."""
import struct
import zlib
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "CardSnap/Assets.xcassets/AppIcon.appiconset/icon-1024.png"
W = H = 1024

INK = (16, 23, 38)
PAPER = (250, 248, 242)
GREY = (150, 160, 175)
AMBER = (190, 130, 30)
CORNER = (240, 170, 60)

pixels = bytearray(W * H * 3)


def set_px(x, y, rgb):
    if 0 <= x < W and 0 <= y < H:
        i = (y * W + x) * 3
        pixels[i:i + 3] = bytes(rgb)


def fill_rect(x0, y0, x1, y1, rgb):
    for y in range(y0, y1):
        for x in range(x0, x1):
            set_px(x, y, rgb)


def fill_rounded_rect(x0, y0, x1, y1, r, rgb):
    for y in range(y0, y1):
        for x in range(x0, x1):
            cx = min(max(x, x0 + r), x1 - r - 1)
            cy = min(max(y, y0 + r), y1 - r - 1)
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                set_px(x, y, rgb)


def thick_line(x0, y0, x1, y1, width, rgb):
    half = width // 2
    if x0 == x1:
        fill_rect(x0 - half, min(y0, y1), x0 + half, max(y0, y1), rgb)
    else:
        fill_rect(min(x0, x1), y0 - half, max(x0, x1), y0 + half, rgb)


# Background + card
fill_rect(0, 0, W, H, INK)
fill_rounded_rect(180, 300, 844, 724, 48, PAPER)
fill_rounded_rect(240, 380, 560, 430, 12, INK)
fill_rounded_rect(240, 470, 700, 505, 10, GREY)
fill_rounded_rect(240, 535, 640, 568, 10, GREY)
fill_rounded_rect(240, 600, 480, 632, 10, AMBER)
# Scan corners
for x, y, dx, dy in [(120, 240, 1, 1), (904, 240, -1, 1), (120, 784, 1, -1), (904, 784, -1, -1)]:
    thick_line(x, y, x + dx * 140, y, 28, CORNER)
    thick_line(x, y, x, y + dy * 140, 28, CORNER)


def chunk(tag, data):
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)


raw = b"".join(b"\x00" + bytes(pixels[y * W * 3:(y + 1) * W * 3]) for y in range(H))
png = (b"\x89PNG\r\n\x1a\n"
       + chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 2, 0, 0, 0))
       + chunk(b"IDAT", zlib.compress(raw, 9))
       + chunk(b"IEND", b""))

OUT.parent.mkdir(parents=True, exist_ok=True)
OUT.write_bytes(png)
print(f"icon written: {OUT} ({len(png)} bytes)")
