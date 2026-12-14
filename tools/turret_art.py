#!/usr/bin/env python3
"""Builds the turning turret pictures, art/objects/<turret>_scan.png (Dec 14).
16 directions across (0 = east, 4 = south, 8 = west, 12 = north) by 3 rows: loaded, loaded (second frame),
empty or unpowered. Frames are 40 wide; the middle of the stand is at x 23. The arc pylon does not turn: its
columns are the frames of its sparks.
Run: python3 -I tools/turret_art.py <folder with the unzipped packs> <the art folder> [yellow]
This file holds the model renderer and the nail turret; turret_art_more.py holds the other five.
Nail turret: LimeZu camera tripod legs (Modern Interiors TV studio). Drawn here: the gun, in the colours of our
own art/held/nail_gun.png (tools/ranged_art.py), its sensor box, wire and magazine, the car battery, shadow."""
import os, sys, math
from collections import Counter
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
PACKS, ART = sys.argv[1], sys.argv[2]
TV = PACKS + "/Modern_Interiors/Modern_Interiors_RPG_Maker_Version/RPG_MAKER_MV/Interiors/Theme_Sorter_MV/Television_and_Film_Studio_01.png"

def load(path):
    im = Image.open(path).convert("RGBA")
    return im.resize((im.width // 3, im.height // 3), Image.NEAREST)

def solid(p):
    q = p.copy()
    px = q.load()
    for y in range(q.height):
        for x in range(q.width):
            if px[x, y][3] < 200: px[x, y] = (0, 0, 0, 0)
    return q

def tight(p):
    return p.crop(p.getchannel("A").getbbox())

cam = solid(load(TV).crop((32, 42, 48, 63)))
legs = tight(cam.crop((0, 11, 16, 21)))
for y in range(2): legs.putpixel((legs.width - 1, y), (0, 0, 0, 0))

W, CX, PY = 40, 23, 18      # frame width, middle of the stand, height the gun turns at
OUTL = (57, 56, 78)
# the nail gun's own colours
TOP, MID, LOW = (220, 72, 34), (236, 144, 49), (168, 52, 40)
if "yellow" in sys.argv[3:]:
    TOP, MID, LOW = (214, 150, 30), (246, 196, 52), (160, 108, 32)
SHINE = (250, 222, 150)
CAP, CAP_D, CAP_L = (70, 70, 94), (48, 48, 65), (112, 108, 114)
GRIP, GRIP_L = (32, 43, 67), (58, 58, 80)
TAPE, TAPE_D = (184, 176, 172), (129, 120, 124)
CASE_T, CASE_S, CASE_E = (224, 228, 238), (170, 178, 200), (130, 140, 168)
RED = (236, 44, 44)

def model():
    """The turning part, as points (forward, right, up, colour, part), a fifth of a pixel apart."""
    pts = []
    def rng(a, b, step=0.2):
        n = max(1, int(round((b - a) / step)))
        return [a + (b - a) * i / n for i in range(n + 1)]
    def block(x0, x1, y0, y1, z0, z1, colour, part):
        for x in rng(x0, x1):
            for y in rng(y0, y1):
                for z in rng(z0, z1):
                    if x in (x0, x1) or y in (y0, y1) or z in (z0, z1):
                        pts.append((x, y, z, colour(x, y, z) if callable(colour) else colour, part))
    def tube(x0, x1, rad, zc, colour, part):
        wide = rad * 1.25      # a little wider than tall, so it still reads when it points at you or away
        for x in rng(x0, x1):
            for y in rng(-wide, wide):
                for z in rng(-rad, rad):
                    if (y / 1.25) ** 2 + z * z <= rad * rad + 0.3:
                        pts.append((x, y, zc + z, colour(x, y, z), part))
    def body(x, y, z):
        if z < -1.4: return LOW
        if z > 1.4 and -6.5 < x < 1 and y * y < 1.6: return SHINE if -5 < x < -1.5 and abs(y) < 0.7 else MID
        return MID if z > -0.2 else TOP
    tube(-7.5, 5.5, 2.8, 6.0, body, "body")
    tube(-9.2, -7.5, 2.4, 6.0, lambda x, y, z: CAP_L if z > 1 else CAP, "rear")
    tube(5.5, 8.0, 2.2, 6.0, lambda x, y, z: TAPE if z > 1.2 else CAP_L if z > -0.8 else CAP, "nose")
    block(8.0, 13.0, -0.7, 0.7, 4.0, 5.4, lambda x, y, z: TAPE if x > 12.0 else CAP_L if z > 5.0 else CAP, "muzzle")
    block(4.6, 7.4, -0.8, 0.8, -2.8, 4.0, lambda x, y, z: CAP_L if 5.5 < x < 6.5 and -1.6 < z < 2.6 else CAP_D, "mag")
    block(-3.6, -1.4, -0.9, 0.9, 0.0, 3.6, GRIP, "grip")
    block(-4.4, -0.6, -1.5, 1.5, -0.4, 1.0, lambda x, y, z: TAPE if z > 0.2 else TAPE_D, "tape")
    block(-3.8, 0.8, -2.3, 2.3, 9.2, 12.2, lambda x, y, z: CASE_T if z > 11.8 else CASE_E if x in (-3.4, 0.8) else CASE_S, "sensor")
    block(1.2, 2.2, -1.2, 1.2, 9.8, 11.8, CAP_D, "lens")
    block(2.2, 2.6, -0.5, 0.5, 10.3, 11.3, RED, "eye")
    block(-2.6, -0.4, -0.9, 0.9, -2.2, -0.2, GRIP_L, "stem")      # the head of the stand
    for i in range(81):      # the wire, from the box down the back to the stand
        t = i / 80
        pts.append((-4.2 - 6.6 * math.sin(math.pi * t) + 1.0 * t, 0.0, 10.5 - 9.5 * t, (32, 30, 40), "wire"))
    return pts

MODEL = model()
PARTS_WITH_EDGE = {"sensor", "lens", "mag", "nose", "rear", "gun", "limb", "reel", "tank", "drum", "motor", "handle", "shroud"}

def turned(th, model=None, PY=PY, H=32):
    """A model turned to face th and seen from the front and above, as an outlined 40 x H picture."""
    c, s = math.cos(th), math.sin(th)
    N = 4
    best = {}
    for x, y, z, colour, part in (MODEL if model is None else model):
        wx = x * c - y * s
        wy = x * s + y * c
        sx = int((CX + 0.5 + wx) * N)
        sy = int((PY - z + wy * 0.5) * N)
        d = wy + z * 0.5
        if part in ("wire", "eye", "flame"): d += 0.6
        got = best.get((sx, sy))
        if got is None or d > got[0]: best[(sx, sy)] = (d, colour, part)
    pix = {}
    for py in range(H):
        for px in range(W):
            hits = [best[(px * N + i, py * N + j)] for i in range(N) for j in range(N) if (px * N + i, py * N + j) in best]
            thin = [h for h in hits if h[2] in ("wire", "eye", "flame")]
            if thin and len(thin) >= 2:
                pix[(px, py)] = thin[0]
            elif len(hits) >= N * N * 0.45:
                key = Counter((h[1], h[2]) for h in hits).most_common(1)[0][0]
                pix[(px, py)] = (sum(h[0] for h in hits) / len(hits), key[0], key[1])
    im = Image.new("RGBA", (W, H))
    for (px, py), (d, colour, part) in pix.items():
        # a dark edge where a nearer part passes in front of this one
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            o = pix.get((px + dx, py + dy))
            if o and o[2] != part and o[2] in PARTS_WITH_EDGE and o[0] > d + 1.0 and part not in ("eye", "wire"):
                colour = OUTL
                break
        im.putpixel((px, py), colour + (255,))
    out = im.copy()
    for (px, py) in pix:
        if pix[(px, py)][2] in ("wire", "flame"): continue
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            X, Y = px + dx, py + dy
            if 0 <= X < W and 0 <= Y < H and (X, Y) not in pix:
                out.putpixel((X, Y), OUTL + (255,))
    return out

def car_battery():
    """A car battery seen from the front and a little above: lid, two terminals, case with a label."""
    b = Image.new("RGBA", (11, 10))
    d = ImageDraw.Draw(b)
    d.rectangle([0, 2, 10, 9], fill=OUTL + (255,))
    d.rectangle([1, 3, 9, 4], fill=CAP_L + (255,))          # the lid
    d.rectangle([1, 5, 9, 8], fill=CAP + (255,))            # the case
    d.line([1, 8, 9, 8], fill=CAP_D + (255,))
    d.rectangle([2, 6, 8, 7], fill=(236, 190, 60, 255))     # the label
    d.line([4, 6, 6, 6], fill=(250, 222, 150, 255))
    for x, col in ((2, RED), (7, TAPE)):                    # the terminals: red, and bare metal
        d.rectangle([x - 1, 0, x + 2, 3], fill=OUTL + (255,))
        d.rectangle([x, 1, x + 1, 2], fill=col + (255,))
    return b

def cable(cv, a, b, colour):
    """One lead from a terminal up to the head of the stand, sagging a little."""
    k = ((a[0] + b[0]) / 2, min(a[1], b[1]) - 1)
    for i in range(41):
        t = i / 40
        p = tuple(round((1 - t) ** 2 * a[j] + 2 * t * (1 - t) * k[j] + t * t * b[j]) for j in (0, 1))
        cv.putpixel(p, colour + (255,))

BATTERY_AT = (2, 21)

def frame(gun):
    cv = Image.new("RGBA", (W, 32))
    ImageDraw.Draw(cv).ellipse([CX - 8, 27, CX + 8, 31], fill=(40, 30, 50, 70))
    cv.alpha_composite(legs, (CX - legs.width // 2, 30 - legs.height))
    bx, by = BATTERY_AT
    ImageDraw.Draw(cv).ellipse([bx - 1, by + 8, bx + 12, by + 10], fill=(40, 30, 50, 70))
    cv.alpha_composite(car_battery(), BATTERY_AT)
    cable(cv, (bx + 8, by + 1), (CX - 2, by + 3), OUTL)      # the black lead, low
    cable(cv, (bx + 3, by), (CX - 1, PY + 1), RED)           # the red one, up to the head of the stand
    cv.alpha_composite(gun)
    return cv

def nail_sheet():
    sheet = Image.new("RGBA", (16 * W, 32 * 3))
    for i in range(16):
        f = frame(turned(i * math.pi / 8))
        for row in range(3): sheet.alpha_composite(f, (i * W, row * 32))
    return sheet

exec(open(HERE + "/turret_art_more.py").read())
