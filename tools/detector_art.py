# The metal detector's marked spot (Nov 30): a little red flag on a wire, stuck in a patch of turned earth.
# Drawn here; run last by import_packs.py (needs OUT and save).
from PIL import Image

im = Image.new("RGBA", (16, 20), (0, 0, 0, 0))
px = im.load()
DIRT = [(92, 66, 44, 255), (110, 80, 52, 255), (74, 52, 36, 255)]
OUT_C = (40, 28, 20, 255)
# turned earth, an oval low on the tile
for y in range(13, 19):
    for x in range(2, 14):
        dx = (x - 7.5) / 6.0
        dy = (y - 15.8) / 2.6
        if dx * dx + dy * dy <= 1.0:
            px[x, y] = DIRT[(x * 3 + y * 5) % 3]
for y in range(13, 19):
    for x in range(2, 14):
        if px[x, y][3] and any(not (0 <= x + a < 16 and 0 <= y + b < 20) or px[x + a, y + b][3] == 0 for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
            px[x, y] = OUT_C
# a few pebbles
for x, y in ((5, 15), (10, 16), (8, 17)):
    px[x, y] = (150, 140, 128, 255)
# the wire pole and the flag
for y in range(3, 16):
    px[8, y] = (190, 190, 196, 255)
FLAG = (214, 52, 44, 255)
DARK = (150, 30, 28, 255)
for y in range(3, 8):
    w = 5 - abs(y - 5)
    for x in range(9, 9 + max(1, w + 1)):
        px[x, y] = FLAG if y < 6 else DARK
px[8, 2] = (230, 230, 236, 255)
save(im, "objects/detector_mark.png")
print("detector: 1 picture")
