#!/usr/bin/env python3
"""Draws stand-in app screens (1320x2868) so the screenshot layout can be checked
on a pull request without a Mac. Usage: fake_screens.py OUT_DIR"""
import json
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
scenes = json.load(open(os.path.join(ROOT, "appstore", "screenshots", "headlines.json"), encoding="utf-8"))["scenes"]
out = os.path.join(sys.argv[1], "uk")
os.makedirs(out, exist_ok=True)
for n, scene in enumerate(scenes, 1):
    im = Image.new("RGB", (1320, 2868), (242, 242, 247))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((60, 300, 1260, 900), 60, fill=(255, 255, 255))
    d.ellipse((360, 1100, 960, 1700), outline=(36, 99, 235), width=14)   # a circle shows any stretching
    d.rounded_rectangle((60, 2560, 1260, 2760), 50, fill=(36, 99, 235))
    im.save(os.path.join(out, f"{n}_{scene}.png"))
