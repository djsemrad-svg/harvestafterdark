"""Dec 7 (Daniel: "Do we have better assets for weeds (limezu) and ... a better menu icon for Fiber? Right now it
looks a lot like broccoli. I want it to look more like something that could be turned into rope").
- Weeds: LimeZu's garden and camping sprouts (Modern Exteriors singles), replacing the outlined Pixel Crawler
  plants: v0 bushy clump, v1 leafy clump, v2 clover, v3 a small sprout. Spring as drawn, summer a little deeper,
  autumn turned to olive and ochre. Writes art/objects/weeds_<season>_<v>.png.
- Fiber: a tied bundle of dried plant strands, drawn here (no pack has one): icons/fiber.png."""
import colorsys, os, sys
from PIL import Image

PACKS = sys.argv[1] if len(sys.argv) > 1 else "/home/claude/packs"
OUT = sys.argv[2] if len(sys.argv) > 2 else "art"
ME = os.path.join(PACKS, "modernexteriors-win/Modern_Exteriors_16x16/Modern_Exteriors_Complete_Singles_16x16")
WEEDS = ["ME_Singles_Garden_16x16_Big_Sprout_7.png", "ME_Singles_Garden_16x16_Big_Sprout_6.png",
         "ME_Singles_Garden_16x16_Big_Sprout_1.png", "ME_Singles_Camping_16x16_Sprout_2.png"]

def tone(im, season):
    out = im.copy(); px = out.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0: continue
            h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
            s *= 0.88      # dulled a little like the other LimeZu art
            if season == "summer": l *= 0.92; h -= 0.01
            elif season == "autumn":
                if 0.15 < h < 0.5: h = 0.11 + (h - 0.33) * 0.35; s = min(1.0, s * 0.85 + 0.08); l = min(1.0, l * 1.05)
            rr, gg, bb = colorsys.hls_to_rgb(h % 1.0, max(0, min(1, l)), max(0, min(1, s)))
            px[x, y] = (int(rr * 255), int(gg * 255), int(bb * 255), a)
    return out

def fiber_icon():
    """An upright sheaf: pale dried strands fanning out at the top and bottom, tied with twine in the middle."""
    pal = {"o": (64, 50, 32, 255), "a": (232, 222, 160, 255), "b": (204, 196, 124, 255), "c": (170, 168, 96, 255),
           "t": (150, 104, 58, 255), "u": (108, 74, 42, 255)}
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = im.load()
    strands = [(-2, "c"), (-1, "a"), (0, "b"), (1, "a"), (2, "c")]
    for off, col in strands:
        for y in range(1, 15):
            if y <= 7: f = (7 - y) / 6.0          # top half: 0 at the tie, 1 at the top
            else: f = (y - 8) / 6.0                 # bottom half
            x = 7.5 + off * (0.55 + f * (1.25 if y <= 7 else 0.95))
            xi = int(round(x))
            if (y == 1 or y == 14) and off in (-2, 2): continue      # ragged ends
            if y == 2 and off == 0: continue
            px[xi, y] = pal[col]
    for x in range(4, 12):
        for y in (7, 8):
            if px[x, y][3] > 0 or (x in (5, 10)):
                px[x, y] = pal["t" if y == 7 else "u"]
    src = im.copy(); sp = src.load()
    for y in range(16):
        for x in range(16):
            if sp[x, y][3] == 0 and any(0 <= x + dx < 16 and 0 <= y + dy < 16 and sp[x + dx, y + dy][3] > 0
                                        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                px[x, y] = pal["o"]
    return im

def build():
    os.makedirs(os.path.join(OUT, "objects"), exist_ok=True)
    os.makedirs(os.path.join(OUT, "icons"), exist_ok=True)
    for v, f in enumerate(WEEDS):
        im = Image.open(os.path.join(ME, f)).convert("RGBA")
        bb = im.getbbox()
        im = im.crop((0, 0, 16, bb[3]))      # sit on the tile's bottom edge
        for season in ("spring", "summer", "autumn"):
            tone(im, season).save(os.path.join(OUT, "objects", "weeds_%s_%d.png" % (season, v)))
    fiber_icon().save(os.path.join(OUT, "icons", "fiber.png"))

if __name__ == "__main__":
    build(); print("weeds and fiber done")
