#!/usr/bin/env python3
"""Dec 8 (Daniel: the trade bin "looks coded"): the trade crate is LimeZu Modern Farm's animated wooden crate
(Wooden_Crate_1, 2 tiles wide). Its sheet is 20 frames of 32x48: the lid lifts over frames 0-10 and settles back
over 11-19. The game shows frame 0 shut and plays frames 0-7 when you open it (the lid comes up part way), then
back down when you're done.
Writes objects/shipping_box.png (shut) and objects/shipping_box_f0-7.png, dulled a little like the other packs.
Usage: python3 tools/ship_crate_art.py <packs folder> <art folder>
"""
import os, sys
from PIL import Image, ImageEnhance

SRC, OUT = sys.argv[1], sys.argv[2]
SHEET = os.path.join(SRC, "Modern_Farm", "16x16", "Animated_16x16", "Animated_sheets_16x16", "Wooden_Crate_1_16x16.png")
OPEN_FRAMES = 8


def dull(im, sat=0.88, val=0.96):
    a = im.split()[-1]
    rgb = ImageEnhance.Brightness(ImageEnhance.Color(im.convert("RGB")).enhance(sat)).enhance(val)
    rgb.putalpha(a)
    return rgb


def main():
    if not os.path.isfile(SHEET):
        print("ship crate: sheet not found, skipped")
        return
    sh = Image.open(SHEET).convert("RGBA")
    frames = [sh.crop((i * 32, 0, i * 32 + 32, 48)) for i in range(OPEN_FRAMES)]
    # one box round every frame, so the crate doesn't shift as the lid lifts; bottom stays on the ground
    boxes = [f.getbbox() for f in frames]
    x0 = min(b[0] for b in boxes); y0 = min(b[1] for b in boxes)
    x1 = max(b[2] for b in boxes); y1 = max(b[3] for b in boxes)
    os.makedirs(os.path.join(OUT, "objects"), exist_ok=True)
    for i, f in enumerate(frames):
        dull(f.crop((x0, y0, x1, y1))).save(os.path.join(OUT, "objects", "shipping_box_f%d.png" % i))
    shut = frames[0].crop(frames[0].getbbox())
    dull(shut).save(os.path.join(OUT, "objects", "shipping_box.png"))
    print("ship crate: %d frames, %dx%d" % (OPEN_FRAMES, x1 - x0, y1 - y0))


main()
