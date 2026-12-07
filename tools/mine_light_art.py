"""Dec 7 (Daniel: "change [the glowing crystals] to animated lanterns or torches"). Writes into art/:
- objects/mine_lamp_f0-3.png: LimeZu's animated camping lantern (Modern Exteriors, Animated sheets, Camping_Lantern_1)
  standing on the ground, its painted glow taken off (the game lights it).
- mine/wall_lantern_f0-3.png: the same lantern (Camping_Lantern_2, the yellow one) hanging from an iron arm on the
  rock face.
- mine/wall_torch_f0-3.png: a torch in an iron ring on the rock face, the flame drawn here in four frames with the
  colours of LimeZu's campfire.
Wall pieces are 16 x 32 and drawn bottom-aligned on the wall tile above a floor, like the other mine wall decor."""
import os, sys
from PIL import Image

SRC = sys.argv[1] if len(sys.argv) > 1 else "/home/claude/packs"
OUT = sys.argv[2] if len(sys.argv) > 2 else "art"
AN = os.path.join(SRC, "modernexteriors-win/Modern_Exteriors_16x16/Animated_16x16/Animated_sheets_16x16")
OUTLINE = (24, 20, 26, 255)


def save(im, rel):
    p = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    im.save(p)


def lantern_frames(n):
    """The four frames of a camping lantern, glow removed, cropped to one box for all frames."""
    sheet = Image.open(os.path.join(AN, "Camping_Lantern_%d.png" % n)).convert("RGBA")
    frames = []
    for f in range(4):
        fr = sheet.crop((f * 48, 0, f * 48 + 48, 48))
        px = fr.load()
        for y in range(48):
            for x in range(48):
                if px[x, y][3] < 250: px[x, y] = (0, 0, 0, 0)
        frames.append(fr)
    box = None
    for fr in frames:
        b = fr.getbbox()
        box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
    return [fr.crop(box) for fr in frames]


def outline(im):
    out = im.copy()
    src = im.load(); dst = out.load()
    for y in range(im.height):
        for x in range(im.width):
            if src[x, y][3]: continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                xx, yy = x + dx, y + dy
                if 0 <= xx < im.width and 0 <= yy < im.height and src[xx, yy][3] and src[xx, yy] != OUTLINE[:3] + (255,):
                    dst[x, y] = OUTLINE
                    break
    return out


IRON = (70, 66, 72, 255)
IRON_HI = (112, 106, 112, 255)
WOOD = (110, 68, 40, 255)
WOOD_HI = (150, 98, 58, 255)
WOOD_DK = (78, 46, 28, 255)
F_OUT = (214, 74, 30, 255)
F_MID = (246, 150, 44, 255)
F_IN = (255, 214, 96, 255)
F_CORE = (255, 246, 200, 255)

# flame shapes, rows from the tip down: (left, right) of the outer flame, offsets from x=8
FLAMES = [
    [(0, 0), (-1, 0), (-1, 1), (-2, 1), (-2, 1), (-2, 2), (-1, 1)],
    [(1, 1), (0, 1), (-1, 1), (-1, 1), (-2, 2), (-2, 1), (-1, 1)],
    [(-1, -1), (-1, 0), (-2, 0), (-2, 1), (-2, 1), (-2, 2), (-1, 1)],
    [(0, 0), (0, 1), (-1, 1), (-2, 1), (-1, 2), (-2, 1), (-1, 1)],
]


def torch_frame(f):
    im = Image.new("RGBA", (16, 32), (0, 0, 0, 0))
    p = im.load()
    # the stick, leaning out from the wall a little (bottom at the ring, top under the flame)
    for y in range(17, 27):
        x = 8 if y < 22 else 7
        p[x, y] = WOOD
        p[x + 1, y] = WOOD_DK
        if y < 20: p[x - 1, y] = WOOD_HI
    # the pitch-soaked head
    for y in range(15, 18):
        for x in range(6, 11):
            p[x, y] = (52, 34, 26, 255) if (x + y) % 2 else (66, 44, 30, 255)
    # iron ring and the plate it's bolted to
    for x in range(5, 11): p[x, 23] = IRON
    p[5, 22] = IRON; p[10, 22] = IRON; p[6, 22] = IRON_HI
    for y in range(22, 28): p[4, y] = IRON
    p[4, 24] = IRON_HI
    # the flame
    rows = FLAMES[f]
    top = 15 - len(rows)
    for i, (l, r) in enumerate(rows):
        y = top + i
        for x in range(8 + l, 8 + r + 1):
            p[x, y] = F_OUT
        if i >= 2:
            for x in range(8 + l + 1, 8 + r): p[x, y] = F_MID
        if i >= 3 and r - l >= 3:
            p[8 + (l + r) // 2, y] = F_IN
    p[8, top + len(rows) - 2] = F_CORE
    # sparks now and then
    if f == 1: p[10, top - 2] = F_MID
    if f == 3: p[6, top - 1] = F_OUT
    return outline(im)


def wall_lantern_frame(lt):
    im = Image.new("RGBA", (16, 32), (0, 0, 0, 0))
    p = im.load()
    # plate on the wall and the arm out from it, with a hook
    for y in range(13, 19): p[3, y] = IRON
    p[3, 14] = IRON_HI
    for x in range(3, 11): p[x, 14] = IRON
    for x in range(4, 10): p[x, 13] = IRON_HI if x % 3 == 0 else (0, 0, 0, 0)
    p[10, 15] = IRON
    # the lantern below the hook
    ox = 10 - lt.width // 2
    im.alpha_composite(lt, (ox, 16))
    return outline(im)


def floor_lamp_frame(lt):
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    im.alpha_composite(lt, ((16 - lt.width) // 2, 16 - lt.height - 1))
    return im


def build():
    n = 0
    for f, lt in enumerate(lantern_frames(1)):
        save(floor_lamp_frame(lt), "objects/mine_lamp_f%d.png" % f); n += 1
    for f, lt in enumerate(lantern_frames(2)):
        save(wall_lantern_frame(lt), "mine/wall_lantern_f%d.png" % f); n += 1
    for f in range(4):
        t = Image.new("RGBA", (16, 32), (0, 0, 0, 0))
        t.alpha_composite(torch_frame(f).crop((0, 0, 16, 28)), (0, 4))      # down a little, onto the rock face
        save(t, "mine/wall_torch_f%d.png" % f); n += 1
    # a still copy of each for anything that wants one picture
    for a, b in [("objects/mine_lamp_f0.png", "objects/mine_lamp.png"), ("mine/wall_lantern_f0.png", "mine/wall_lantern.png"),
                 ("mine/wall_torch_f0.png", "mine/wall_torch.png")]:
        save(Image.open(os.path.join(OUT, a)), b); n += 1
    return n


if __name__ == "__main__":
    print("mine lights:", build())
