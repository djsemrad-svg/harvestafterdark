"""Street details from LimeZu's Modern Exteriors (Dec 12, 19:45; Daniel: "we need more detailing in the streets").

art/street/manhole.png      the round iron manhole cover (City Props Manhole_1)
art/street/drain.png        the small storm drain grate set in the gutter (City Props Manhole_5)
art/street/crack_<n>.png    road cracks (Subway and Train Station Crack_2-6)

Run: python3 -I tools/street_art.py <packs folder> <art folder>   (also run by import_packs.py)
"""
import os
import sys
from PIL import Image

ME = os.path.join("modernexteriors-win", "Modern_Exteriors_16x16", "Modern_Exteriors_Complete_Singles_16x16")


def trimmed(im):
    bb = im.getbbox()
    return im.crop(bb) if bb else im


def build(packs, art):
    out = os.path.join(art, "street")
    os.makedirs(out, exist_ok=True)

    def load(name):
        return Image.open(os.path.join(packs, ME, name + ".png")).convert("RGBA")

    trimmed(load("ME_Singles_City_Props_16x16_Manhole_1")).save(os.path.join(out, "manhole.png"))
    trimmed(load("ME_Singles_City_Props_16x16_Manhole_5")).save(os.path.join(out, "drain.png"))
    for i, n in enumerate(range(2, 7)):
        im = trimmed(load("ME_Singles_Subway_and_Train_Station_16x16_Crack_%d" % n))
        # the cracks are drawn for a pale station floor: darken them to read on asphalt
        px = im.load()
        for y in range(im.height):
            for x in range(im.width):
                r, g, b, a = px[x, y]
                if a:
                    px[x, y] = (int(r * 0.45), int(g * 0.45), int(b * 0.5), int(a * 0.8))
        im.save(os.path.join(out, "crack_%d.png" % i))
    print("street_art: manhole, drain, 5 cracks")


if __name__ == "__main__":
    build(sys.argv[1], sys.argv[2])
