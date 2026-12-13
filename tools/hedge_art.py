"""LimeZu hedge walls (Modern Exteriors, Garden "Grass_Wall_1"), joined by mask like the fences, for the lantern
maze (Dec 12, Daniel: "I know limezu has actual hedges and stuff that we can use, lets do that instead of these
orange sections").

objects/maze_hedge_c<mask>.png, mask 1 west, 2 east, 4 north, 8 south = the sides that join another piece of hedge.
Built from LimeZu's pieces: the leafy top (piece 30) everywhere; its scalloped top edge (23) where nothing joins to the
north, the scalloped left (1) and right (3) sides where nothing joins west or east, and the dark front face of the
hedge (26) where nothing joins to the south, with its rounded bottom corners (7, 5) where a side is open too.

Run: python3 -I tools/hedge_art.py <packs folder> <art folder>   (also run by import_packs.py)
"""
import os
import sys
from PIL import Image


def piece(d, n):
    return Image.open(os.path.join(d, "ME_Singles_Garden_16x16_Grass_Wall_1_%d.png" % n)).convert("RGBA")


def build(packs, art):
    d = os.path.join(packs, "modernexteriors-win", "Modern_Exteriors_16x16", "Modern_Exteriors_Complete_Singles_16x16")
    if not os.path.isdir(d):
        print("hedge_art: no Modern Exteriors singles")
        return
    fill, top, left, right, front = piece(d, 30), piece(d, 23), piece(d, 1), piece(d, 3), piece(d, 26)
    bl, br = piece(d, 7), piece(d, 5)
    for mask in range(16):
        w, e, n, s = mask & 1, mask & 2, mask & 4, mask & 8
        im = fill.copy()
        if not n:
            im.paste(top.crop((0, 0, 16, 4)), (0, 0))
        if not s:
            im.paste(front.crop((0, 8, 16, 16)), (0, 8))
        if not w:
            col = left.crop((0, 0, 3, 16))
            im.paste(col.crop((0, 0 if not n else 4, 3, 16 if s else 8)), (0, 0 if not n else 4))
            if not s:
                im.paste(bl.crop((0, 8, 4, 16)), (0, 8))
        if not e:
            col = right.crop((13, 0, 16, 16))
            im.paste(col.crop((0, 0 if not n else 4, 3, 16 if s else 8)), (13, 0 if not n else 4))
            if not s:
                im.paste(br.crop((12, 8, 16, 16)), (12, 8))
        if not n and not w:
            im.paste(left.crop((0, 0, 4, 4)), (0, 0))
        if not n and not e:
            im.paste(right.crop((12, 0, 16, 4)), (12, 0))
        im.save(os.path.join(art, "objects", "maze_hedge_c%d.png" % mask))
    piece(d, 14).save(os.path.join(art, "objects", "maze_hedge.png"))
    print("hedge_art: 16 joined hedge pieces")


if __name__ == "__main__":
    build(sys.argv[1], sys.argv[2])
