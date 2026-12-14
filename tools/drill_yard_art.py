"""Pictures for the wall and sandbags behind the militia drill targets (Dec 13, TownDress.backstop). LimeZu's stone
wall, made one course taller, with chips, cracks and moss drawn on in code; LimeZu's sandbag pile under its own name
(so townsfolk don't treat it as a barricade to repair). Run from import_packs.py, or alone:
python3 tools/drill_yard_art.py <art folder>"""
import os
import sys
from PIL import Image

obj = os.path.join(sys.argv[1], "objects")
CHIP, CRACK = (125, 108, 104, 255), (70, 70, 94, 255)
MOSS, MOSS_LIT = (74, 110, 82, 255), (104, 140, 90, 255)


def taller(im):
    """Repeat the lower courses under the top, so the wall stands higher than a knee."""
    top = im.getbbox()[1]
    face = im.height - 8      # the dressed stones along the foot
    out = Image.new("RGBA", (16, 24), (0, 0, 0, 0))
    foot = im.crop((0, face, 16, im.height))
    step = foot.height - 2      # the courses overlap, so the foot's see-through shadow row doesn't leave a gap
    y0 = 24 - (face - top) - step - foot.height
    out.alpha_composite(foot, (0, y0 + face - top + step))
    out.alpha_composite(foot.crop((0, 0, 16, step)), (0, y0 + face - top))
    out.alpha_composite(im.crop((0, top, 16, face)), (0, y0))
    return out


def weather(im, seed):
    px = im.load()
    solid = [(x, y) for y in range(24) for x in range(1, 15) if px[x, y][3] == 255 and sum(px[x, y][:3]) > 300]
    if not solid:
        return
    def put(x, y, c):
        if 0 <= x < 16 and 0 <= y < 24 and px[x, y][3] == 255:
            px[x, y] = c
    for i in range(4):      # bullet chips: a dark hole with a broken rim
        x, y = solid[(seed * 37 + i * 53) % len(solid)]
        put(x, y, CRACK); put(x + 1, y, CRACK); put(x, y + 1, CHIP); put(x + 1, y + 1, CHIP); put(x - 1, y, CHIP)
    x, y = solid[(seed * 71 + 11) % len(solid)]
    for i in range(8):      # a crack running down
        put(x + (i // 2) * (1 if seed % 2 else -1), y + i, CRACK)
    foot = im.getbbox()[3] - 2
    for x in range(1 + seed % 4, 16, 5):      # moss along the foot
        put(x, foot, MOSS); put(x + 1, foot, MOSS); put(x, foot - 1, MOSS_LIT); put(x + 1, foot - 1, MOSS_LIT); put(x + 1, foot - 2, MOSS)



def nick(im, seed):
    """A bite or two out of the top, so the wall doesn't end in a ruled line."""
    top = im.getbbox()[1]
    x = 2 + seed * 5 % 11
    for dx, dy in [(0, 0), (1, 0), (2, 0), (1, 1)]:
        if im.getpixel((x + dx, top + dy))[3]:
            im.putpixel((x + dx, top + dy), (0, 0, 0, 0))
            im.putpixel((x + dx, top + dy + 1), CRACK)


for mask in range(4):      # the backstop only ever runs east to west
    p = os.path.join(obj, "stone_wall_c%d.png" % mask)
    base = taller(Image.open(p).convert("RGBA"))
    for v in range(4):
        im = base.copy()
        weather(im, mask * 4 + v)
        nick(im, mask + v * 3)
        im.save(os.path.join(obj, "drill_wall_c%d_%d.png" % (mask, v)))
        if v == 0:
            im.save(os.path.join(obj, "drill_wall_c%d.png" % mask))
Image.open(os.path.join(obj, "sandbags.png")).save(os.path.join(obj, "drill_sandbags.png"))
print("drill yard pictures: wall and sandbags")
