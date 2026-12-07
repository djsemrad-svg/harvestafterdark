"""Dec 7 (Daniel: "actually just do it now"): the LimeZu character pieces that weren't in the game yet.
Run last by import_packs.py (after sit_rows.py), or alone: python3 tools/char_extras.py <packs> <art>.

Every part sheet in art/characters/mi/ has 9 rows of 16 x 32 cells: still, idle, walk, hit, punch, stab, hurt,
pick up, sit (generator rows 0, 1, 2, 13, 14, 15, 19, 9, 4).
1. Modern Exteriors add-ons: outfit 45 (Postman with his hat), accessories 24 Pumpkin Head and 25 Black Cylinder,
   bodies 10_Ghost_Green and 10_Ghost_White (picked in the creator as two extra skin swatches).
2. Modern Farm farmer outfits, styles 50 Braces, 51 Dungarees, 52 Laborer, 53 Vest (colours as the pack has them).
   Their sheets have the still, idle and walk rows in the same place as the generator's (checked: same cells), but
   only farm work after that. The other six rows are borrowed from the generator outfit with the closest shape
   (alpha overlap over the still, idle and walk rows) and recoloured by position: each of its colours becomes the
   farm outfit's colour at the same pixels in those rows, so a punch or a sit shows the same clothes.
3. Modern Interiors kids: bodies kid_1-4, eyes kid_1-6, hair kid_<style>_<colour>, outfits kid_1-7 (frog and tiger
   pajamas need no hair). Kid sheets only have still, idle and walk: the other rows repeat idle, and MiChars draws
   children with idle and walk only. Kept out of the character creator and the random townsfolk.
"""
import json, os, sys
from collections import Counter
from PIL import Image

if "SRC" not in globals():
    SRC, OUT = sys.argv[1], sys.argv[2]

    def save(im, rel):
        p = os.path.join(OUT, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        im.save(p)

ROWS = [0, 1, 2, 13, 14, 15, 19, 9, 4]
CG = os.path.join(SRC, "moderninteriors-win", "2_Characters", "Character_Generator")
AD = os.path.join(SRC, "modernexteriors-win", "Modern_Exteriors_16x16", "Character_Generator_Addons_16x16")
FO = os.path.join(SRC, "Modern_Farm", "Farmer_Generator_Pieces", "Character Pieces", "Outfits", "16x16")
MI = os.path.join(OUT, "characters", "mi")


def main_colour(im, col=3):
    fr = im.crop((col * 16, 0, col * 16 + 16, 32))
    c = Counter(p[:3] for p in fr.getdata() if p[3] > 0 and sum(p[:3]) > 175 and p[:3] not in [(70, 70, 94), (58, 58, 80)])
    if not c:
        c = Counter(p[:3] for p in fr.getdata() if p[3] > 0)
    return "#%02x%02x%02x" % c.most_common(1)[0][0] if c else "#000000"


def gen_rows(im):
    out = Image.new("RGBA", (896, 32 * len(ROWS)), (0, 0, 0, 0))
    for i, r in enumerate(ROWS):
        if im.height >= (r + 1) * 32:
            out.alpha_composite(im.crop((0, r * 32, min(896, im.width), r * 32 + 32)), (0, i * 32))
    return out


def lum(c):
    return c[0] * 0.3 + c[1] * 0.59 + c[2] * 0.11


def recolour(donor, target_ref):
    """Map the donor's colours onto the target's: the still, idle and walk rows of both have (almost) the same
    shape, so each donor colour becomes the target colour it most often sits under, pixel for pixel. Colours seen
    only in the action rows take the target colour of the nearest brightness."""
    pairs = {}
    dref = donor.crop((0, 0, target_ref.width, target_ref.height))
    dp, tp = dref.load(), target_ref.load()
    for y in range(target_ref.height):
        for x in range(target_ref.width):
            a, b = dp[x, y], tp[x, y]
            if a[3] > 0 and b[3] > 0:
                pairs.setdefault(a[:3], Counter())[b[:3]] += 1
    tc = sorted({p[:3] for p in target_ref.getdata() if p[3] > 0}, key=lum)
    m = {c: cnt.most_common(1)[0][0] for c, cnt in pairs.items()}
    out = donor.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            p = px[x, y]
            if p[3] == 0: continue
            c = p[:3]
            if c not in m:
                m[c] = min(tc, key=lambda q: abs(lum(q) - lum(c))) if tc else c
            q = m[c]
            px[x, y] = (q[0], q[1], q[2], p[3])
    return out


def alpha_bits(im, rows=3):
    return [1 if p[3] else 0 for p in im.crop((0, 0, 896, rows * 32)).getdata()]


def build():
    if not os.path.isdir(os.path.join(MI, "outfit")):
        return {}
    ip = os.path.join(MI, "index.json")
    index = json.load(open(ip))
    n = Counter()
    # 1. Modern Exteriors add-ons
    if os.path.isdir(AD):
        for part, key, fname in [("outfit", "45_01", "Outfit_Postman_With_Hat_16x16"), ("acc", "24_Pumpkin_Head_01", "Accessory_24_Pumpkin_Head_16x16"),
                                 ("acc", "25_Black_Cylinder_01", "Accessory_25_Black_Cylinder_16x16"), ("body", "10_Ghost_Green", "Body_10_Ghost_Green_16x16"),
                                 ("body", "10_Ghost_White", "Body_10_Ghost_White_16x16")]:
            f = os.path.join(AD, fname + ".png")
            if not os.path.exists(f):
                f = os.path.join(AD, fname.replace("_16x16", "") + ".png")
            if not os.path.exists(f):
                print("missing", fname); continue
            im = gen_rows(Image.open(f).convert("RGBA"))
            save(im, "characters/mi/%s/%s.png" % (part, key))
            index[part][key] = main_colour(im)
            n["addons"] += 1
    # 2. farmer outfits
    if os.path.isdir(FO):
        donors = {}
        for k in index["outfit"]:
            if k[:2].isdigit() and int(k[:2]) < 40:
                donors[k] = Image.open(os.path.join(MI, "outfit", k + ".png")).convert("RGBA")
        donor_bits = {k: alpha_bits(v) for k, v in donors.items()}
        STYLES = {"Braces": "50", "Dungarees": "51", "Laborer": "52", "Vest": "53"}
        counts = Counter()
        for f in sorted(os.listdir(FO)):
            if not f.endswith(".png"): continue
            style = f[len("Outfit_"):-4].split("_")[0]
            if style not in STYLES: continue
            counts[style] += 1
            key = "%s_%02d" % (STYLES[style], counts[style])
            src = Image.open(os.path.join(FO, f)).convert("RGBA")
            sheet = Image.new("RGBA", (896, 32 * len(ROWS)), (0, 0, 0, 0))
            sheet.alpha_composite(src.crop((0, 0, 896, 96)), (0, 0))
            bits = alpha_bits(sheet)
            best, bs = None, -1.0
            for dk, db in donor_bits.items():
                inter = sum(a & b for a, b in zip(bits, db)); uni = sum(a | b for a, b in zip(bits, db))
                s = inter / max(1, uni)
                if s > bs: best, bs = dk, s
            donor = recolour(donors[best], sheet.crop((0, 0, 896, 96)))
            sheet.alpha_composite(donor.crop((0, 96, 896, 32 * len(ROWS))), (0, 96))
            save(sheet, "characters/mi/outfit/%s.png" % key)
            index["outfit"][key] = main_colour(sheet)
            n["farm"] += 1
            print("farm outfit %s (%s) borrows poses from %s (overlap %.2f)" % (key, f, best, bs))
    # 3. kids
    KD = {"body": ("Bodies_kids", "Body_", "_kid"), "eyes": ("Eyes_kids", "Eyes_kids_", ""), "hair": ("Hairstyles_kids", "Hairstyle_kid_", ""),
          "outfit": ("Outfits_kids", "Outfit_kid_", "")}
    for part, (folder, prefix, suffix) in KD.items():
        d = os.path.join(CG, folder, "16x16")
        if not os.path.isdir(d): continue
        for f in sorted(os.listdir(d)):
            if not f.endswith(".png"): continue
            name = f[:-4]
            core = name[len(prefix):] if name.startswith(prefix) else name
            if suffix and core.endswith(suffix): core = core[:-len(suffix)]
            if part == "body" and core.startswith("Body_"): core = core[5:]
            key = "kid_" + core
            src = Image.open(os.path.join(d, f)).convert("RGBA")
            sheet = Image.new("RGBA", (896, 32 * len(ROWS)), (0, 0, 0, 0))
            sheet.alpha_composite(src.crop((0, 0, min(896, src.width), 96)), (0, 0))
            for i in range(3, len(ROWS)):
                sheet.alpha_composite(src.crop((0, 32, min(896, src.width), 64)), (0, i * 32))      # idle for every other row
            save(sheet, "characters/mi/%s/%s.png" % (part, key))
            index[part][key] = main_colour(sheet)
            n["kids"] += 1
    with open(ip, "w") as fh:
        json.dump(index, fh, indent=1, sort_keys=True)
    return dict(n)


if __name__ == "__main__":
    print("character extras:", build())
