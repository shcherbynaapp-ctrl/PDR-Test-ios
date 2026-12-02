#!/usr/bin/env python3
"""Makes one small JPEG per language (its 5 screenshots side by side) for a quick look.

Usage: preview_sheets.py SHOTS_DIR OUT_DIR
"""
import os
import sys

from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
os.makedirs(dst, exist_ok=True)
for code in sorted(os.listdir(src)):
    files = sorted(f for f in os.listdir(os.path.join(src, code)) if f.endswith(".png"))
    tiles = [Image.open(os.path.join(src, code, f)).convert("RGB").resize((330, 717), Image.LANCZOS) for f in files]
    sheet = Image.new("RGB", (330 * len(tiles), 717))
    for i, t in enumerate(tiles):
        sheet.paste(t, (330 * i, 0))
    sheet.save(os.path.join(dst, f"{code}.jpg"), quality=80)
print(f"{len(os.listdir(dst))} preview sheets in {dst}")
