#!/usr/bin/env python3
"""Dec 14 (Daniel: "add the limezu palette to these portraits"): recolour art/faces/*.png with the colours of LimeZu's
Portrait Generator (art/portraits/). Colours only: no pixel moves. Outlines become LimeZu's slate.
The faces as they came from Daniel's zip are kept in art_orig/faces/; this always converts from those, so it can be run
again. To undo: copy art_orig/faces/*.png back over art/faces/.
Usage: python3 tools/face_palette.py
"""
import collections, glob, math, os, shutil
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FACES = os.path.join(ROOT, "art", "faces")
ORIG = os.path.join(ROOT, "art_orig", "faces")
OUTLINE = (0x35, 0x35, 0x56)      # LimeZu's slate


def lab(c):
    def lin(v):
        v /= 255.0
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
    r, g, b = (lin(v) for v in c)
    f = lambda t: t ** (1 / 3) if t > 0.008856 else 7.787 * t + 16 / 116
    x = f((0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047)
    y = f(0.2126 * r + 0.7152 * g + 0.0722 * b)
    z = f((0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883)
    return (116 * y - 16, 500 * (x - y), 200 * (y - z))


def limezu_palette():
    seen = collections.Counter()
    for f in glob.glob(os.path.join(ROOT, "art", "portraits", "*", "*.png")):
        for n, p in Image.open(f).convert("RGBA").getcolors(1 << 20):
            if p[3] == 255: seen[p[:3]] += n
    return [(c, lab(c)) for c, n in seen.items() if n >= 20]


def main():
    os.makedirs(ORIG, exist_ok=True)
    pal = limezu_palette()
    cache = {}

    def swap(c):
        if c not in cache:
            L, a, b = lab(c)
            if L < 17:
                cache[c] = OUTLINE
            else:
                cache[c] = min(pal, key=lambda q: (q[1][0] - L) ** 2 + 1.4 * ((q[1][1] - a) ** 2 + (q[1][2] - b) ** 2))[0]
        return cache[c]

    files = sorted(glob.glob(os.path.join(FACES, "*.png")))
    for f in files:
        keep = os.path.join(ORIG, os.path.basename(f))
        if not os.path.exists(keep): shutil.copy2(f, keep)
        im = Image.open(keep).convert("RGBA")
        data = list(im.getdata())
        # the zip's faces use many almost-equal shades; join them first so they don't split into speckles
        reps, join = [], {}
        for c, _ in collections.Counter(p[:3] for p in data if p[3]).most_common():
            v = lab(c)
            near = min(reps, key=lambda r: math.dist(v, r[1]), default=None)
            if near and math.dist(v, near[1]) < 7: join[c] = near[0]
            else: reps.append((c, v)); join[c] = c
        im.putdata([swap(join[p[:3]]) + (p[3],) if p[3] else p for p in data])
        im.save(f)
    print(len(files), "faces recoloured;", len(cache), "colours became", len(set(cache.values())))


main()
