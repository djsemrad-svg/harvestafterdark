"""Dec 7: tall grass (Daniel: "now that we have tall grass sounds, can we add tall grass into the game?").
LimeZu Modern Farm's tall grass tufts (Grass_Tufts_Flowers 2, 3, 6, 7), dulled a little like the other LimeZu art,
in four seasons: spring and summer green, autumn straw gold, winter dry and pale with frost on the tips.
One tuft alone read as a small weed, so each clump layers three of them (back pair, then one in front, a little
lower) on a 20 x 20 canvas, a shade lighter and yellower than the ground so it stands out.
Writes art/objects/tall_grass_<season>_<v>.png (drawn bottom-centred on its tile)."""
import colorsys, os, sys
from PIL import Image

PACKS = sys.argv[1] if len(sys.argv) > 1 else "/home/claude/packs"
OUT = sys.argv[2] if len(sys.argv) > 2 else "art"
SRC = os.path.join(PACKS, "Modern_Farm/16x16/Single_Files_16x16/Props_and_Buildings_16x16")
PICK = [2, 3, 6, 7]

def season_tone(im, season):
    out = im.copy()
    px = out.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0: continue
            h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
            if season in ("spring", "summer"):
                h = 0.25 + (h - 0.36) * 0.5; s = min(1.0, s * 1.08 + 0.04); l = min(1.0, l * 1.1 + 0.02)
                if season == "summer": h -= 0.015; l *= 0.95
            elif season == "autumn":
                h = 0.115 + (h - 0.33) * 0.3; s = min(1.0, s * 0.9 + 0.1); l = min(1.0, l * 1.12 + 0.04)
            else:
                h = 0.09; s *= 0.25; l = min(1.0, l * 1.05 + 0.08)
            rr, gg, bb = colorsys.hls_to_rgb(h % 1.0, max(0, min(1, l)), max(0, min(1, s)))
            px[x, y] = (int(rr * 255), int(gg * 255), int(bb * 255), a)
    if season == "winter":
        # frost on the topmost pixel of each blade column
        for x in range(0, im.width, 3):
            for y in range(im.height):
                if px[x, y][3] > 0:
                    px[x, y] = (232, 238, 244, 255)
                    break
    return out

def build():
    os.makedirs(os.path.join(OUT, "objects"), exist_ok=True)
    n = 0
    tufts = [Image.open(os.path.join(SRC, "Grass_Tufts_Flowers_%d.png" % k)).convert("RGBA") for k in PICK]
    for v in range(4):
        clump = Image.new("RGBA", (20, 20), (0, 0, 0, 0))
        a, b, c = tufts[v], tufts[(v + 1) % 4], tufts[(v + 2) % 4]
        clump.alpha_composite(a, (0, 3))
        clump.alpha_composite(b.transpose(Image.FLIP_LEFT_RIGHT), (5, 2))
        dark = Image.eval(c, lambda x: x)      # front tuft a touch lighter, so the clump has depth
        clump.alpha_composite(dark, (2, 5))
        clump = clump.crop((0, 0, 20, 20))
        for season in ("spring", "summer", "autumn", "winter"):
            season_tone(clump, season).save(os.path.join(OUT, "objects", "tall_grass_%s_%d.png" % (season, v)))
            n += 1
    return n

if __name__ == "__main__":
    print("tall grass pictures:", build())
