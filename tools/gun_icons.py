"""Gun menu pictures that match the guns in your hands (Dec 2, Daniel: the turned and shrunk menu pictures looked
distorted). Run from import_packs.py after starbound_guns.py (SRC, OUT, save given), or alone:
python3 tools/gun_icons.py <packs> <art folder>

The menu picture is now the held picture itself, lying flat, never turned or shrunk:
- guns up to 16 wide sit in a 16 x 16 picture, like the other items;
- guns 17 or 18 wide lose the last pixel or two of barrel to fit 16;
- the big handguns in HALF go in a 32 x 32 picture like the long guns, so they show at half size;
- longer guns sit in a 32 x 32 picture (cut to 32 at the barrel end if longer). Menus draw every item picture in the
  same square, so these show at exactly half size: still crisp, just finer pixels.
The flare gun is Pixeltiers' orange flare pistol (the old one looked like a homemade shotgun)."""
import json
import os
import sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
if "SRC" not in globals():
    SRC, OUT = sys.argv[1], sys.argv[2]
    save = None


def _save(im, rel):
    if save is not None:
        save(im, rel)
    else:
        p = os.path.join(OUT, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        im.save(p)


def gun_ids():
    s = open(os.path.join(HERE, "..", "scripts", "autoload", "gear_db.gd")).read()
    a = s.index("const WEAPONS := ") + len("const WEAPONS := ")
    weapons, _ = json.JSONDecoder().raw_decode(s[a:])
    return [w["id"] for w in weapons if w.get("category") == "Firearm" or w["id"] in ("flare_gun", "cinderheart")]


# big handguns that looked too large at full size in the menu (Daniel, Dec 2): shown at half size like the long guns
HALF = ("flare_gun", "revolver_357", "dead_mans_hand", "shock_trooper_smg")


def menu_picture(held, gid=""):
    im = held.crop(held.getbbox())
    if im.width <= 18 and im.height <= 16 and gid not in HALF:
        im = im.crop((0, 0, min(16, im.width), im.height))      # the barrel end is on the right
        size = 16
    else:
        im = im.crop((0, 0, min(32, im.width), im.height))
        size = 32
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.alpha_composite(im, ((size - im.width) // 2, (size - im.height) // 2))
    return out


# the flare gun
flare = os.path.join(SRC, "Pixeltiers_Modern_RPG", "guns and ammunition", "flaregun.png")
if os.path.isfile(flare):
    fg = Image.open(flare).convert("RGBA")
    fg = fg.crop(fg.getbbox())
    _save(fg, "held/flare_gun.png")
    ip = os.path.join(OUT, "held", "index.json")
    meta = json.load(open(ip)) if os.path.isfile(ip) else {}
    meta["flare_gun"] = {"grip": [2, 8], "fore": None, "muzzle": [15, 3]}
    with open(ip, "w") as fh:
        json.dump(meta, fh, indent=1)

n = 0
for gid in gun_ids():
    hp = os.path.join(OUT, "held", gid + ".png")
    if not os.path.isfile(hp):
        continue
    _save(menu_picture(Image.open(hp).convert("RGBA"), gid), "icons/%s.png" % gid)
    n += 1
print("gun menu pictures:", n)
