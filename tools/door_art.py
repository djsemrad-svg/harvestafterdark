"""LimeZu's animated doors for doorways inside buildings (Dec 12, 20:24; Daniel: "i like the wall division in this
image and the animated doors. add this everywhere applicable").

objects/door_h_f<0-4>.png   a door in a wall that runs across (Modern Interiors animated_door_1): shut to open
objects/door_v_f<0-4>.png   a door in a wall that runs up and down (animated_door_vertical_left_1): shut (edge on)
                            to swung open
Run: python3 -I tools/door_art.py <packs folder> <art folder>   (also run by import_packs.py)
"""
import os
import sys
from PIL import Image

A = os.path.join("moderninteriors-win", "3_Animated_objects", "16x16", "spritesheets")


def build(packs, art):
    out = os.path.join(art, "objects")
    h = Image.open(os.path.join(packs, A, "animated_door_1.png")).convert("RGBA")
    for i in range(5):
        h.crop((i * 16, 0, i * 16 + 16, 32)).save(os.path.join(out, "door_h_f%d.png" % i))
    v = Image.open(os.path.join(packs, A, "animated_door_vertical_left_1.png")).convert("RGBA")
    for i in range(5):
        v.crop((i * 32, 0, i * 32 + 32, 48)).save(os.path.join(out, "door_v_f%d.png" % i))
    print("door art: 10 frames")


if __name__ == "__main__":
    build(sys.argv[1], sys.argv[2])
