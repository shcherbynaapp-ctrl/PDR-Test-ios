#!/usr/bin/env python3
"""Makes the framed App Store screenshots (iPhone 6.9", 1320x2868).

For every App Store language in appstore/screenshots/headlines.json it takes
the raw simulator screens, draws a phone around each one on a blue gradient and
writes the headline above it: first line white, second line yellow.

If appstore/screenshots/template.jpg exists (1320x2868, a phone whose screen is
pure green #00FF00), the app screen is put into that green area instead: scaled
to cover it without stretching (at most a few pixels are cut at the edges) and
masked by the green, so the template's rounded corners stay. The headline goes
into the band above the phone. Without a template a phone is drawn.

Usage: compose_screenshots.py RAW_DIR OUT_DIR [locale ...]
  RAW_DIR/<ui language>/<n>_<scene>.png   raw screens from the simulator
  OUT_DIR/<locale>/<n>.png               result
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
SIZE = (1320, 2868)
TOP = (47, 107, 255)       # #2F6BFF
BOTTOM = (10, 37, 120)     # #0A2578
WHITE = (255, 255, 255)
YELLOW = (255, 201, 60)    # #FFC93C

INTER = "/usr/share/fonts/opentype/inter/InterDisplay-Bold.otf"
NOTO = "/usr/share/fonts/truetype/noto/NotoSans{}-Bold.ttf"
CJK = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"
# script -> (font file, index inside a .ttc, right-to-left)
FONTS = {
    "latin": (INTER, 0, False),
    "cjk-jp": (CJK, 0, False), "cjk-kr": (CJK, 1, False), "cjk-sc": (CJK, 2, False), "cjk-tc": (CJK, 3, False),
    "arabic": (NOTO.format("Arabic"), 0, True), "hebrew": (NOTO.format("Hebrew"), 0, True),
    "thai": (NOTO.format("Thai"), 0, False), "devanagari": (NOTO.format("Devanagari"), 0, False),
    "bengali": (NOTO.format("Bengali"), 0, False), "gujarati": (NOTO.format("Gujarati"), 0, False),
    "kannada": (NOTO.format("Kannada"), 0, False), "malayalam": (NOTO.format("Malayalam"), 0, False),
    "gurmukhi": (NOTO.format("Gurmukhi"), 0, False), "tamil": (NOTO.format("Tamil"), 0, False),
    "telugu": (NOTO.format("Telugu"), 0, False),
    # Ubuntu's Noto Sans Oriya places some vowel signs wrongly; Lohit Odia shapes them right.
    "oriya": ("/usr/share/fonts/truetype/lohit-oriya/Lohit-Odia.ttf", 0, False),
}
_glyphs = {}


def has_glyph(path, index, ch):
    if (path, index) not in _glyphs:
        from fontTools.ttLib import TTFont
        _glyphs[(path, index)] = set(TTFont(path, fontNumber=index).getBestCmap())
    return ord(ch) in _glyphs[(path, index)]


def pieces(line, script):
    """Splits a line into runs that use the script's font or Inter (for Latin words
    like "iPhone" inside other scripts). Spaces and punctuation stay with the run
    before them."""
    path, index, _ = FONTS[script]
    out = []
    for ch in line:
        own = has_glyph(path, index, ch) if script != "latin" else True
        if not ch.isalnum() and out:
            out[-1][1] += ch
            continue
        if out and out[-1][0] == own:
            out[-1][1] += ch
        else:
            out.append([own, ch])
    return out


def draw_line(text, script, size):
    """Renders one headline line as a white mask (L image) at the given font size."""
    path, index, rtl = FONTS[script]
    runs = []
    for own, chunk in pieces(text, script):
        font = ImageFont.truetype(path if own else INTER, size, index=index if own else 0)
        direction = "rtl" if (rtl and own) else "ltr"
        box = font.getbbox(chunk, direction=direction)
        runs.append((chunk, font, direction, box))
    if rtl:
        runs.reverse()
    ascent = max(f.getmetrics()[0] for _, f, _, _ in runs)
    descent = max(f.getmetrics()[1] for _, f, _, _ in runs)
    width = sum(b[2] for _, _, _, b in runs)
    pad = size // 2
    img = Image.new("L", (int(width) + 2 * pad, ascent + descent + 2 * pad), 0)
    d = ImageDraw.Draw(img)
    x = pad
    for chunk, font, direction, box in runs:
        d.text((x, pad + ascent - font.getmetrics()[0]), chunk, font=font, fill=255, direction=direction)
        x += box[2]
    bbox = img.getbbox()
    return img.crop(bbox) if bbox else img



def background():
    W, H = SIZE
    t = np.linspace(0, 1, H)[:, None, None]
    grad = np.array(TOP) * (1 - t) + np.array(BOTTOM) * t
    img = Image.fromarray(np.repeat(grad, W, axis=1).astype("uint8"), "RGB")
    d = ImageDraw.Draw(img, "RGBA")
    # A soft road line in the lower half, like the app icon.
    d.polygon([(W / 2 - 30, H * 0.42), (W / 2 + 30, H * 0.42), (W / 2 + 520, H), (W / 2 - 520, H)],
              fill=(8, 24, 80, 70))
    return img


def headline(canvas, title, script, area_bottom):
    """Draws the 1–2 line headline centred in the band above the phone."""
    W = canvas.width
    lines = title.split("|")
    max_w, max_h = W * 0.88, area_bottom * 0.78
    size = 124
    while True:
        masks = [draw_line(l, script, size) for l in lines]
        gap = int(size * 0.26)
        total = sum(m.height for m in masks) + gap * (len(masks) - 1)
        if (max(m.width for m in masks) <= max_w and total <= max_h) or size <= 52:
            break
        size -= 4
    y = int((area_bottom - total) / 2)
    for i, m in enumerate(masks):
        x = (W - m.width) // 2
        shadow = Image.new("L", canvas.size, 0)
        shadow.paste(m, (x, y + 8))
        canvas.paste(Image.new("RGB", canvas.size, (5, 18, 60)), (0, 0), shadow.filter(ImageFilter.GaussianBlur(10)).point(lambda v: v * 0.45))
        canvas.paste(Image.new("RGB", m.size, WHITE if i == 0 else YELLOW), (x, y), m)
        y += m.height + gap


def phone(canvas, ui, top):
    """Draws a phone with the screen at `top` and returns nothing."""
    W, H = SIZE
    pw = int(W * 0.74)
    bezel = 26
    sw = pw - 2 * bezel
    k = sw / ui.width
    sh = round(ui.height * k)
    ph = sh + 2 * bezel
    x0 = (W - pw) // 2
    shadow = Image.new("L", SIZE, 0)
    ImageDraw.Draw(shadow).rounded_rectangle((x0, top + 30, x0 + pw, top + ph + 30), radius=130, fill=150)
    canvas.paste(Image.new("RGB", SIZE, (3, 10, 40)), (0, 0), shadow.filter(ImageFilter.GaussianBlur(40)))
    d = ImageDraw.Draw(canvas)
    d.rounded_rectangle((x0, top, x0 + pw, top + ph), radius=130, fill=(18, 20, 28))
    d.rounded_rectangle((x0 + 4, top + 4, x0 + pw - 4, top + ph - 4), radius=126, outline=(70, 76, 96), width=3)
    screen = ui.convert("RGB").resize((sw, sh), Image.LANCZOS)
    mask = Image.new("L", (sw, sh), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, sw, sh), radius=106, fill=255)
    canvas.paste(screen, (x0 + bezel, top + bezel), mask)


TEMPLATE = os.path.join(ROOT, "appstore", "screenshots", "template.jpg")
_template = None


def template():
    """The template image and the mask and box of its green screen, or None."""
    global _template
    if _template is None and os.path.exists(TEMPLATE):
        img = Image.open(TEMPLATE).convert("RGB").resize(SIZE, Image.LANCZOS)
        a = np.asarray(img).astype(int)
        r, g, b = a[..., 0], a[..., 1], a[..., 2]
        # How green a pixel is: 255 inside the screen, fading at its anti-aliased edge.
        green = np.clip((g - np.maximum(r, b) - 60) * 2.5, 0, 255).astype("uint8")
        mask = Image.fromarray(green, "L").filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1))
        box = Image.fromarray((green > 128).astype("uint8") * 255, "L").getbbox()
        _template = (img, mask, box)
    return _template


def compose_template(ui, title, script, tpl):
    img, mask, box = tpl
    out = img.copy()
    x0, y0, x1, y1 = box
    bw, bh = x1 - x0, y1 - y0
    if y1 >= SIZE[1] - 2:
        # The phone runs off the bottom edge: fill the screen width and show the
        # app from its top; the part below the edge is cut, as on the phone.
        k = bw / ui.width
    else:
        k = max(bw / ui.width, bh / ui.height)
    sw, sh = round(ui.width * k), round(ui.height * k)
    screen = ui.convert("RGB").resize((sw, sh), Image.LANCZOS)
    cx = (sw - bw) // 2
    cy = 0 if y1 >= SIZE[1] - 2 else (sh - bh) // 2
    layer = Image.new("RGB", SIZE)
    layer.paste(screen.crop((cx, cy, cx + bw, cy + bh)), (x0, y0))
    out.paste(layer, (0, 0), mask)
    headline(out, title, script, y0 - 60)
    return out


def compose(ui, title, script):
    tpl = template()
    if tpl:
        return compose_template(ui, title, script, tpl)
    W, H = SIZE
    out = background()
    top = int(H * 0.225)
    phone(out, ui, top)
    headline(out, title, script, top - 30)
    return out


def main():
    raw, dest = sys.argv[1], sys.argv[2]
    only = set(sys.argv[3:])
    cfg = json.load(open(os.path.join(ROOT, "appstore", "screenshots", "headlines.json"), encoding="utf-8"))
    scenes = cfg["scenes"]
    made = 0
    for s in cfg["sets"]:
        code = s["codes"][0]
        if only and code not in only:
            continue
        os.makedirs(os.path.join(dest, code), exist_ok=True)
        for n, (scene, title) in enumerate(zip(scenes, s["titles"]), 1):
            src = os.path.join(raw, s.get("ui", "uk"), f"{n}_{scene}.png")
            if not os.path.exists(src):
                src = os.path.join(raw, "uk", f"{n}_{scene}.png")
            compose(Image.open(src), title, s["font"]).save(os.path.join(dest, code, f"{n}.png"))
            made += 1
        print(f"✓ {code}")
    print(f"{made} screenshots in {dest}")


if __name__ == "__main__":
    main()
