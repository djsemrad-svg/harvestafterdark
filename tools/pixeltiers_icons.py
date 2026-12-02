# Dec 2: item icons from Pixeltiers' 16x16 "Modern RPG" pack (Update 4), unzipped as <packs>/Pixeltiers_Modern_RPG/.
# tools/pixeltiers_map.json (made by pixeltiers_match.py) lists item id -> pack file; each is copied to
# art/icons/<id>.png as it is (the pack is already 16x16 with the same dark outline). Run last by import_packs.py,
# or on its own:  python3 tools/pixeltiers_icons.py <packs dir> <art dir>
import json, os, sys, shutil
try:
    SRC
except NameError:
    SRC, OUT = sys.argv[1], sys.argv[2]
HERE = os.path.dirname(os.path.abspath(__file__))
PACK = os.path.join(SRC, "Pixeltiers_Modern_RPG")
if os.path.isdir(PACK):
    m = json.load(open(os.path.join(HERE, "pixeltiers_map.json")))
    n = 0
    for iid, f in m.items():
        p = os.path.join(PACK, f)
        if os.path.exists(p):
            os.makedirs(os.path.join(OUT, "icons"), exist_ok=True)
            shutil.copyfile(p, os.path.join(OUT, "icons", iid + ".png"))
            n += 1
    # the Hawaiian shirt is drawn white with brownish flowers, which reads as a dirty tee: make it a bright teal
    # shirt with pink and yellow flowers (Daniel, Dec 2)
    RECOLOUR = {"hawaiian_shirt": {(255, 255, 255): (64, 196, 196), (219, 206, 163): (38, 140, 150), (142, 82, 82): (240, 84, 136), (162, 142, 119): (250, 210, 70)}}
    from PIL import Image
    for iid, cmap in RECOLOUR.items():
        fp = os.path.join(OUT, "icons", iid + ".png")
        if not os.path.exists(fp): continue
        im = Image.open(fp).convert("RGBA")
        px = im.load()
        for y in range(im.size[1]):
            for x in range(im.size[0]):
                r, g, b, a = px[x, y]
                if a and (r, g, b) in cmap: px[x, y] = cmap[(r, g, b)] + (a,)
        im.save(fp)
    print("pixeltiers icons:", n)
else:
    print("pixeltiers icons: pack not found, skipped")
