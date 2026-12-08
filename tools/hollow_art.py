"""Dec 7 (Daniel: "a nice, rich nature area" down the river past the bait shack; picked the old-growth grove and the
abandoned summer camp). Writes into art/:
- objects/giant_tree_<season>_<v>.png, v 0-3: LimeZu Modern Zoo's big trees (two tall ones, two broad ones) as
  old-growth giants. Trunks turned a darker bark brown; leaves dulled to sit with the other trees; spring a little
  fresher, autumn turned to gold, orange and rust by how light each leaf pixel is, winter frosted (greyed leaves,
  snow on the top of every clump). Each picture is padded so the trunk's foot is in the middle.
- buildings/hc_aframe.png (+ index.json entry): LimeZu Modern Zoo's A-frame lodge as the camp's cabins, its
  wrench plaque repainted as a little pine.
- icons for the grove's own forage: hen_of_woods, lions_mane, goldenseal, chaga (recoloured from the game's
  chanterelle, field mushroom, wild ginseng and willow bark icons)."""
import colorsys, json, os, sys
from PIL import Image

SRC = sys.argv[1] if len(sys.argv) > 1 else "/home/claude/packs"
OUT = sys.argv[2] if len(sys.argv) > 2 else "art"
ZOO = os.path.join(SRC, "Modern_Zoo", "Modern_Zoo_Complete_Tileset.png")


def save(im, rel):
    p = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    im.save(p)


def component(sheet, box, xr):
    """Only the pixels joined to the lowest one between x xr[0] and xr[1] (the trunk's foot), so overlapping
    neighbours are left out."""
    reg = sheet.crop(box)
    W, H = reg.size
    px = reg.load()
    seed = None
    for y in range(H - 1, -1, -1):
        for x in range(xr[0] - box[0], xr[1] - box[0]):
            if px[x, y][3] > 0: seed = (x + box[0], y + box[1]); break
        if seed: break
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    op = out.load()
    seen = set()
    st = [(seed[0] - box[0], seed[1] - box[1])]
    while st:
        x, y = st.pop()
        if (x, y) in seen or not (0 <= x < W and 0 <= y < H) or px[x, y][3] == 0: continue
        seen.add((x, y))
        op[x, y] = px[x, y]
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                st.append((x + dx, y + dy))
    return out.crop(out.getbbox())


def is_leaf(c):
    r, g, b = c[0] / 255, c[1] / 255, c[2] / 255
    h, l, s = colorsys.rgb_to_hls(r, g, b)
    return 0.22 < h < 0.55 and s > 0.12 and l > 0.12


def is_shade(c):
    """The purple-grey shadow pixels inside the leaves (not the near-black outline)."""
    r, g, b = c[0] / 255, c[1] / 255, c[2] / 255
    h, l, s = colorsys.rgb_to_hls(r, g, b)
    return 0.55 <= h <= 0.85 and l > 0.16 and s > 0.06


def is_bark(c):
    r, g, b = c[0] / 255, c[1] / 255, c[2] / 255
    h, l, s = colorsys.rgb_to_hls(r, g, b)
    return (h < 0.14 or h > 0.9) and l > 0.35 and s > 0.08


BARK = [(58, 38, 30), (84, 56, 40), (110, 76, 52), (138, 100, 70)]


def lum(c):
    return (c[0] * 299 + c[1] * 587 + c[2] * 114) / 255000


def season_pass(im, season):
    out = im.copy()
    px = out.load()
    W, H = out.size
    src = im.load()
    for y in range(H):
        for x in range(W):
            c = px[x, y]
            if c[3] == 0: continue
            if is_bark(c):
                k = min(3, int(lum(c) * 4.2))
                px[x, y] = BARK[max(0, k - 1)] + (255,)
                continue
            shade = is_shade(c)
            if not is_leaf(c) and not shade: continue
            r, g, b = c[0] / 255, c[1] / 255, c[2] / 255
            h, l, s = colorsys.rgb_to_hls(r, g, b)
            if shade: h, s, l = 0.36, 0.32, l * 0.85      # leaf shadow: a deep green before the season
            if season == "summer":
                h, s = 0.30 + (h - 0.30) * 0.5, s * 0.8
            elif season == "spring":
                h, l, s = 0.27 + (h - 0.30) * 0.4, min(1, l * 1.12), s * 0.85
            elif season == "autumn":
                # gold, orange and rust by lightness, with a little left green in the shade
                h = 0.03 + l * 0.16
                s = min(1, s * 1.4 + 0.15)
                l = min(1, l * 1.1)
            elif season == "winter":
                h, s, l = 0.38, s * 0.25, l * 0.95
            nr, ng, nb = colorsys.hls_to_rgb(h, l, s)
            px[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), 255)
    if season == "winter":
        snow = out.copy()
        sp = snow.load()
        for y in range(1, H):
            for x in range(W):
                if is_leaf(src[x, y]) and (src[x, y - 1][3] == 0 or not is_leaf(src[x, y - 1])):
                    sp[x, y] = (236, 240, 246, 255)
                    if y + 1 < H and is_leaf(src[x, y + 1]) and (x + y) % 3: sp[x, y + 1] = (214, 222, 232, 255)
        out = snow
    return out


def centred(im):
    """Pad so the trunk's foot (the lowest rows) is in the middle of the picture."""
    W, H = im.size
    px = im.load()
    xs = [x for y in range(H - 6, H) for x in range(W) if px[x, y][3] > 0]
    mid = (min(xs) + max(xs)) / 2.0
    left, right = mid, W - mid
    half = int(max(left, right) + 0.5)
    out = Image.new("RGBA", (half * 2, H), (0, 0, 0, 0))
    out.alpha_composite(im, (int(half - mid + 0.5), 0))
    return out


def trees():
    z = Image.open(ZOO).convert("RGBA")
    srcs = [
        z.crop((9, 3572, 112, 3728)),
        z.crop((121, 3572, 224, 3728)),
        component(z, (160, 3312, 392, 3426), (200, 300)),
        component(z, (340, 3296, 512, 3426), (390, 470)),
    ]
    n = 0
    for v, im in enumerate(srcs):
        im = centred(im.crop(im.getbbox()))
        for season in ["spring", "summer", "autumn", "winter"]:
            save(season_pass(im, season), "objects/giant_tree_%s_%d.png" % (season, v)); n += 1
    save(season_pass(centred(srcs[0].crop(srcs[0].getbbox())), "summer"), "objects/giant_tree.png"); n += 1
    return n


def aframe():
    z = Image.open(ZOO).convert("RGBA")
    im = z.crop((2, 2697, 90, 2819))
    px = im.load()
    # the wrench plaque becomes a little pine
    bg = px[42, 67]
    for y in range(64, 73):
        for x in range(40, 51):
            if px[x, y][3] and abs(px[x, y][0] - 230) < 40 and px[x, y][1] > 180: px[x, y] = bg
    pine = [(45, 65), (44, 66), (45, 66), (46, 66), (43, 67), (44, 67), (45, 67), (46, 67), (47, 67),
            (44, 68), (45, 68), (46, 68), (43, 69), (44, 69), (45, 69), (46, 69), (47, 69)]
    for x, y in pine: px[x, y] = (96, 150, 92, 255)
    px[45, 70] = (110, 76, 52, 255); px[45, 71] = (110, 76, 52, 255)
    save(im, "buildings/hc_aframe.png")
    p = os.path.join(OUT, "buildings", "index.json")
    idx = json.load(open(p))
    idx["hc_aframe"] = {"door": 45, "h": im.height, "w": im.width}
    json.dump(idx, open(p, "w"), indent=1, sort_keys=True)
    return 1


def office():
    """Dec 8: the Camp Office is the Ranger Station's mobile home with its own name board (CAMP OFFICE)."""
    src = os.path.join(OUT, "buildings", "d_ranger.png")
    if not os.path.exists(src): return 0
    im = Image.open(src).convert("RGBA")
    save(im, "buildings/hc_office.png")
    p = os.path.join(OUT, "buildings", "index.json")
    idx = json.load(open(p))
    m = dict(idx.get("d_ranger", {"door": 42, "h": im.height, "w": im.width}))
    m["sign_y"] = 42
    idx["hc_office"] = m
    json.dump(idx, open(p, "w"), indent=1, sort_keys=True)
    return 1


def recolour(src, dst, hue, sat, light=1.0):
    im = Image.open(os.path.join(OUT, "icons", src)).convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if c[3] == 0: continue
            h, l, s = colorsys.rgb_to_hls(c[0] / 255, c[1] / 255, c[2] / 255)
            if l < 0.12: continue      # keep the outline
            r, g, b = colorsys.hls_to_rgb(hue, min(1, l * light), min(1, s * 0.3 + sat))
            px[x, y] = (int(r * 255), int(g * 255), int(b * 255), c[3])
    save(im, "icons/" + dst)


CAMP = os.path.join(SRC, "modernexteriors-win/Modern_Exteriors_16x16/ME_Theme_Sorter_16x16/11_Camping_Singles_16x16",
                    "ME_Singles_Camping_16x16_%s.png")


def dull(im, sat=0.85, val=0.95):
    out = im.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            c = px[x, y]
            if c[3] == 0: continue
            h, s, v = colorsys.rgb_to_hsv(c[0] / 255, c[1] / 255, c[2] / 255)
            r, g, b = colorsys.hsv_to_rgb(h, s * sat, v * val)
            px[x, y] = (int(r * 255), int(g * 255), int(b * 255), c[3])
    return out


def camp_props():
    """The summer camp's things from LimeZu's camping set: the "Camping" arch, canvas lean-tos, picnic tables, a
    barbecue, log benches, a stump with an axe in it."""
    n = 0
    for name, src in [("camp_arch", "Signboard_1"), ("camp_tarp_0", "Tent_4"), ("camp_tarp_1", "Tent_5"), ("camp_tarp_2", "Tent_6"),
                      ("camp_picnic_0", "Benched_Table_1"), ("camp_picnic_1", "Benched_Table_2"), ("camp_bbq", "Barbecue_1"),
                      ("camp_log_bench", "Cut_Wood_Bench_1"), ("camp_axe_stump", "Stump_2")]:
        im = Image.open(CAMP % src).convert("RGBA")
        im = im.crop(im.getbbox())
        save(dull(im), "objects/%s.png" % name); n += 1
    return n


def icons():
    recolour("chanterelle.png", "hen_of_woods.png", 0.08, 0.18, 0.9)
    recolour("field_mushroom.png", "lions_mane.png", 0.12, 0.08, 1.15)
    recolour("wild_ginseng.png", "goldenseal.png", 0.14, 0.55, 1.05)
    recolour("truffle.png", "chaga.png", 0.07, 0.4, 0.75)
    return 4


if __name__ == "__main__":
    print("cedar hollow:", trees() + aframe() + office() + icons() + camp_props())
