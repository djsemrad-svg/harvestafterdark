"""Dec 7 (Daniel: the Splintered Club "looks like it was coded instead of illustrated"): a hand-shaded broken
table leg, in the same palette and outline as the Weapons_v14 bat. Writes art/icons/club.png and art/held/club.png."""
import sys, os
from PIL import Image
root = sys.argv[1] if len(sys.argv) > 1 else "."
A = (10, 20, 35, 255)
COL = {"C": (219, 181, 118), "B": (175, 103, 72), "D": (107, 63, 44), "E": (74, 42, 30), "P": (240, 216, 162),
       "W": (186, 176, 156), "G": (118, 110, 98), "N": (139, 147, 175), "R": (160, 88, 52)}
im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
px = {}
# along the club: s = x - y (grip bottom-left, head top-right); across it: q = x + y
JAG = {12: 8, 13: 11, 14: 8, 15: 12, 16: 9, 17: 10, 18: 7}      # where the broken end stops, per row across
for y in range(16):
    for x in range(16):
        s, q = x - y, x + y
        if s < -13: continue
        if s <= -6:      # the grip: a rag wound round, thin
            if 14 <= q <= 16:
                px[(x, y)] = "G" if (s % 3 == 0) else ("W" if q < 16 else "G")
            continue
        lo, hi = (13, 17) if s <= -2 else (12, 18)
        if not (lo <= q <= hi): continue
        if s > JAG[q]: continue
        if s == JAG[q] or s == JAG[q] - 1 and q in (13, 17):
            px[(x, y)] = "P"      # fresh splinters at the broken end
            continue
        px[(x, y)] = {12: "C", 13: "C", 14: "B", 15: "B", 16: "D", 17: "D", 18: "E"}[q]
        if q == 15 and s in (0, 2, 3, 5): px[(x, y)] = "E"      # a crack running up the leg
        if q == 13 and s in (1, 4): px[(x, y)] = "B"
# a bent nail through the head
for (x, y), c in [((11, 8), "N"), ((12, 8), "N"), ((13, 8), "R")]:
    if (x, y) not in px: px[(x, y)] = c
for (x, y), c in px.items():
    im.putpixel((x, y), COL[c] + (255,))
for y in range(16):
    for x in range(16):
        if (x, y) in px: continue
        if any((x + dx, y + dy) in px for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
            im.putpixel((x, y), A)
for d in ("icons", "held"):
    im.save(os.path.join(root, "art", d, "club.png"))
