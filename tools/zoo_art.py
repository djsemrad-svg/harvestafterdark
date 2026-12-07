"""LimeZu Modern Zoo (Dec 6, Daniel: "see if they can add more visual flair"). Only the pieces that suit a town
holding out after the outbreak; the zoo animals, ticket booths, balloons and signs are left out.

Run by import_packs.py with SRC (the packs folder) and OUT (art/). The pack is <packs>/Modern_Zoo/.
Makes:
  objects/palisade_c<mask>.png      Dry Creek's log wall (3 tiles tall); an end beside a gap is a gate post
  objects/log_wall_c<mask>.png      the log wall you can build (2 tiles tall), and log_wall.png for its icon
  objects/dead_tree_<v>.png         bare, bleached trees (v 0-3)
  objects/rock_cave_<v>.png         mossy rock caves (v 0-1), rock_slabs.png
  objects/outhouse_<v>.png          wooden outhouses (v 0-1)
  objects/hay_feeder_<v>.png, hay_trough.png, hay_heap_<v>.png
  objects/jeep_wreck.png, jeep_wreck_end_<v>.png   rusted safari jeeps (side; front and back)
  critters/fox_<0-7>.png (walk), fox_s<0-7>.png (asleep), raccoon / skunk / badger / beaver / otter _0 and _1
Every piece is dulled a little, like the other LimeZu packs, to sit in the game's colours.
"""
import os, random
from PIL import Image

try:
    SRC, OUT
except NameError:
    import sys
    SRC, OUT = sys.argv[1], sys.argv[2]

PACK = os.path.join(SRC, "Modern_Zoo")
if not os.path.isdir(PACK):
    print("zoo_art: no Modern_Zoo pack, skipped")
else:
    def put(im, rel):
        p = os.path.join(OUT, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        im.save(p)

    def dull(im, sat=0.88, val=0.97):
        im = im.convert("RGBA")
        px = im.load()
        for y in range(im.height):
            for x in range(im.width):
                r, g, b, a = px[x, y]
                if a == 0:
                    continue
                l = 0.299 * r + 0.587 * g + 0.114 * b
                px[x, y] = (int((l + (r - l) * sat) * val), int((l + (g - l) * sat) * val), int((l + (b - l) * sat) * val), a)
        return im

    def trim(im):
        bb = im.getbbox()
        return im.crop(bb) if bb else im

    TS = Image.open(os.path.join(PACK, "Modern_Zoo_Complete_Tileset.png")).convert("RGBA")

    def cut(box):
        return trim(TS.crop(box))

    # ---- log walls: one standing log, shortened by taking rows out of its middle (the pack's logs are 5 tiles tall)
    log = TS.crop((16, 80, 32, 160))

    def log_of(h):
        top = 20 if h >= 48 else 16
        im = Image.new("RGBA", (16, h), (0, 0, 0, 0))
        im.alpha_composite(log.crop((0, 0, 16, top)), (0, 0))
        im.alpha_composite(log.crop((0, 80 - (h - top), 16, 80)), (0, top))
        return dull(im)

    pal = log_of(48)
    cap = dull(trim(TS.crop((104, 48, 132, 96))))          # the gate post's lashed cross pieces
    post = Image.new("RGBA", (max(16, cap.width), 48 + 14), (0, 0, 0, 0))
    post.alpha_composite(pal, ((post.width - 16) // 2, 14))
    post.alpha_composite(cap.crop((0, 0, cap.width, min(cap.height, 30))), ((post.width - cap.width) // 2, 0))
    for nb in range(16):
        # every piece is a whole log: a run north to south shows the log tops stacked, as the pack draws it.
        # An end that only joins one way across stands beside a gap: a gate post.
        put(post if nb in (1, 2) else pal, "objects/palisade_c%d.png" % nb)
    wall = log_of(32)
    for nb in range(16):
        put(wall, "objects/log_wall_c%d.png" % nb)
    put(wall, "objects/log_wall.png")
    # its inventory icon: two logs, half size
    small = wall.resize((8, 16), Image.NEAREST)
    icon = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    icon.alpha_composite(small, (0, 0)); icon.alpha_composite(small, (8, 0))
    put(icon, "icons/log_wall.png")

    # ---- dead trees: the plain one, one with an old crate hung from it, one with a tyre swing, a small one
    for v, box in enumerate([(272, 2606, 320, 2690), (320, 2606, 368, 2690), (416, 2606, 464, 2690), (62, 2606, 112, 2660)]):
        put(dull(cut(box), 0.8, 0.96), "objects/dead_tree_%d.png" % v)

    # ---- rock caves and slabs
    put(dull(cut((195, 2316, 338, 2420))), "objects/rock_cave_0.png")
    put(dull(cut((339, 2316, 482, 2424))), "objects/rock_cave_1.png")
    put(dull(cut((222, 2270, 320, 2320))), "objects/rock_slabs.png")

    # ---- outhouses (closed door; heart on the door)
    put(dull(cut((0, 1790, 57, 1873))), "objects/outhouse_0.png")
    put(dull(cut((160, 1790, 217, 1873))), "objects/outhouse_1.png")

    # ---- hay
    put(dull(cut((50, 1606, 95, 1666))), "objects/hay_feeder_0.png")
    put(dull(cut((194, 1624, 238, 1666))), "objects/hay_feeder_1.png")
    put(dull(cut((143, 1714, 194, 1746))), "objects/hay_trough.png")
    for v, box in enumerate([(198, 1662, 234, 1694), (271, 1726, 305, 1762), (54, 1668, 88, 1696)]):
        put(dull(cut(box)), "objects/hay_heap_%d.png" % v)

    # ---- safari jeeps, left to rust: faded and greyed, rust spots on the body, the lamps dead
    def wreck(im, seed):
        im = dull(im, 0.55, 0.86)
        rnd = random.Random(seed)
        px = im.load()
        for y in range(im.height):
            for x in range(im.width):
                r, g, b, a = px[x, y]
                if a == 0:
                    continue
                if r > 170 and g > 140 and b < 90:          # yellow lamps: dark glass
                    px[x, y] = (70, 64, 58, a)
                elif r > 90 and r > b + 20 and rnd.random() < 0.08:
                    px[x, y] = (122, 70, 40, a) if rnd.random() < 0.6 else (96, 54, 32, a)
        return im

    put(wreck(cut((4, 2870, 74, 2946)), 1), "objects/jeep_wreck.png")
    put(wreck(cut((76, 2866, 130, 2946)), 2), "objects/jeep_wreck_end_0.png")
    put(wreck(cut((132, 2866, 190, 2948)), 3), "objects/jeep_wreck_end_1.png")

    # ---- wild animals for Wildlife: side views facing right
    fox = Image.open(os.path.join(PACK, "Animals", "Fox_Complete.png")).convert("RGBA")
    walk = [fox.crop((i * 48, 48, i * 48 + 48, 96)) for i in range(8)]
    sleep = [fox.crop((i * 48, 7 * 48, i * 48 + 48, 8 * 48)) for i in range(8)]

    def no_zzz(f):
        # the pack draws little blue "z"s over the sleeping fox; they'd shrink to a blue smudge
        f = f.copy(); p2 = f.load()
        for y in range(f.height):
            for x in range(f.width):
                r, g, b, a = p2[x, y]
                if a and b > 140 and b > r + 40:
                    p2[x, y] = (0, 0, 0, 0)
        return f
    sleep = [no_zzz(f) for f in sleep]

    # Dec 6 (Daniel: "the animals ... seem too big compared to the human models"): the pack draws them for a zoo
    # where you look at them up close. People here are about 30 px tall, so each animal is shrunk to its real size
    # beside a person (length including the tail), a little larger than life so they still read: fox 24 px, raccoon
    # 19, skunk 16, badger 18, beaver 20, otter 23 (they were 31 to 45).
    WIDTH = {"fox": 24, "raccoon": 19, "skunk": 16, "badger": 18, "beaver": 20, "otter": 23}

    def shrink(im, w):
        """Pixel art made smaller without smearing: each new pixel takes the colour that covers most of its patch
        of the old picture (so a raccoon's mask and a skunk's stripe survive), and a patch that is mostly empty
        stays empty. The pack's own dark outline is put back round the new shape."""
        im = im.convert("RGBA")
        h = max(1, round(im.height * w / im.width))
        px = im.load()
        sx = im.width / float(w); sy = im.height / float(h)
        out = Image.new("RGBA", (w + 2, h + 2), (0, 0, 0, 0))
        op = out.load()
        darkest = None
        for y in range(h):
            for x in range(w):
                x0, x1 = int(x * sx), max(int(x * sx) + 1, int((x + 1) * sx))
                y0, y1 = int(y * sy), max(int(y * sy) + 1, int((y + 1) * sy))
                count, n = {}, 0
                for yy in range(y0, min(y1, im.height)):
                    for xx in range(x0, min(x1, im.width)):
                        c = px[xx, yy]
                        n += 1
                        if c[3] < 128:
                            continue
                        k = (c[0] // 8, c[1] // 8, c[2] // 8)
                        count[k] = count.get(k, 0) + 1
                filled = sum(count.values())
                if filled * 2 < n:
                    continue
                # outline pixels (very dark) count for less inside the shape, so the fill colour wins there
                k = max(count, key=lambda c: count[c] * (0.6 if sum(c) < 12 else 1.0))
                col = (k[0] * 8 + 4, k[1] * 8 + 4, k[2] * 8 + 4, 255)
                op[x + 1, y + 1] = col
                if darkest is None or sum(col[:3]) < sum(darkest[:3]):
                    darkest = col
        line = darkest or (30, 24, 20, 255)
        edge = []
        for y in range(h + 2):
            for x in range(w + 2):
                if op[x, y][3]:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w + 2 and 0 <= ny < h + 2 and op[nx, ny][3] == 255:
                        edge.append((x, y)); break
        for x, y in edge:
            op[x, y] = line
        return trim(out)

    def same_box(frames):
        # one box round all frames, so the animal doesn't jump about between them
        boxes = [f.getbbox() for f in frames if f.getbbox()]
        x0 = min(b[0] for b in boxes); y0 = min(b[1] for b in boxes); x1 = max(b[2] for b in boxes); y1 = max(b[3] for b in boxes)
        return [dull(f.crop((x0, y0, x1, y1))) for f in frames]

    wf = same_box(walk)
    scale_w = WIDTH["fox"] / float(wf[0].width)
    def pad_shrink(frames, w_full):
        # every frame shrunk by the same amount, then set on one canvas at the bottom so it doesn't jump
        outs = [shrink(f, max(4, round(f.width * scale_w))) for f in frames]
        W = max(o.width for o in outs); H = max(o.height for o in outs)
        res = []
        for o in outs:
            c = Image.new("RGBA", (W, H), (0, 0, 0, 0)); c.alpha_composite(o, ((W - o.width) // 2, H - o.height)); res.append(c)
        return res
    for i, f in enumerate(pad_shrink(wf, WIDTH["fox"])):
        put(f, "critters/fox_%d.png" % i)
    for i, f in enumerate(pad_shrink(same_box(sleep), WIDTH["fox"])):
        put(f, "critters/fox_s%d.png" % i)
    for name, kind in [("Raccoon", "raccoon"), ("Skunk", "skunk"), ("Badger", "badger"), ("Beaver", "beaver"), ("River_Otter", "otter")]:
        sh = Image.open(os.path.join(PACK, "Animals", name + ".png")).convert("RGBA")
        fw = sh.width // 4
        still = shrink(dull(trim(sh.crop((0, 0, fw, sh.height)))), WIDTH[kind])
        put(still, "critters/%s_0.png" % kind)
        # moving: the same picture a pixel up, so it bobs as it goes
        bob = Image.new("RGBA", (still.width, still.height + 1), (0, 0, 0, 0))
        bob.alpha_composite(still, (0, 0))
        base = Image.new("RGBA", (still.width, still.height + 1), (0, 0, 0, 0))
        base.alpha_composite(still, (0, 1))
        put(base, "critters/%s_0.png" % kind)
        put(bob, "critters/%s_1.png" % kind)
    print("zoo_art: done")
