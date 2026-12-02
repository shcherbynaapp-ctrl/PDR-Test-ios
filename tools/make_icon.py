#!/usr/bin/env python3
"""Draws the app icon with the exam year. Update the year once a year:

    python3 tools/make_icon.py --year 2027

Needs Pillow and the Inter font (fonts-inter on Ubuntu, or pass --font).
"""
import argparse
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "PDRTest", "Assets.xcassets", "AppIcon.appiconset", "AppIcon.png")
FONTS = ["/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf", "/usr/share/fonts/opentype/inter/Inter-Bold.otf",
         "/System/Library/Fonts/SFNS.ttf"]

S = 1024


def font(path, size):
    return ImageFont.truetype(path, size)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--year", default="2026")
    ap.add_argument("--font", default=next((f for f in FONTS if os.path.exists(f)), None))
    ap.add_argument("--out", default=OUT)
    a = ap.parse_args()

    img = Image.new("RGB", (S, S))
    px = img.load()
    top, bottom = (36, 99, 235), (10, 37, 120)
    for y in range(S):
        t = y / (S - 1)
        c = tuple(round(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        for x in range(S):
            px[x, y] = c
    d = ImageDraw.Draw(img, "RGBA")

    # Road going into the distance.
    road = [(S * 0.5 - 40, S * 0.56), (S * 0.5 + 40, S * 0.56), (S * 0.5 + 330, S), (S * 0.5 - 330, S)]
    d.polygon(road, fill=(8, 24, 80, 255))
    for i, (y0, y1) in enumerate([(0.60, 0.66), (0.71, 0.79), (0.85, 0.96)]):
        w0, w1 = 5 + i * 5, 8 + i * 7
        d.polygon([(S / 2 - w0, S * y0), (S / 2 + w0, S * y0), (S / 2 + w1, S * y1), (S / 2 - w1, S * y1)],
                  fill=(255, 201, 60, 255))

    # Title.
    f_title = font(a.font, 300)
    text = "ПДР"
    box = d.textbbox((0, 0), text, font=f_title)
    w = box[2] - box[0]
    shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).text(((S - w) / 2 - box[0], 120 - box[1] + 12), text, font=f_title, fill=(0, 0, 0, 90))
    img.paste(shadow.filter(ImageFilter.GaussianBlur(14)), (0, 0), shadow.filter(ImageFilter.GaussianBlur(14)))
    d = ImageDraw.Draw(img, "RGBA")
    d.text(((S - w) / 2 - box[0], 120 - box[1]), text, font=f_title, fill=(255, 255, 255, 255))

    # Year badge.
    f_year = font(a.font, 150)
    yb = d.textbbox((0, 0), a.year, font=f_year)
    yw, yh = yb[2] - yb[0], yb[3] - yb[1]
    bw, bh = yw + 110, yh + 70
    bx, by = (S - bw) / 2, 470
    d.rounded_rectangle((bx, by + 10, bx + bw, by + bh + 10), radius=bh / 2, fill=(0, 0, 0, 70))
    d.rounded_rectangle((bx, by, bx + bw, by + bh), radius=bh / 2, fill=(255, 201, 60, 255))
    d.text((bx + (bw - yw) / 2 - yb[0], by + (bh - yh) / 2 - yb[1]), a.year, font=f_year, fill=(10, 37, 120, 255))

    os.makedirs(os.path.dirname(a.out), exist_ok=True)
    img.save(a.out, optimize=True)
    print("icon:", a.out)


if __name__ == "__main__":
    main()
