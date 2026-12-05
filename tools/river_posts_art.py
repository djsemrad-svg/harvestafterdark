"""Pictures for the town's riverbank guard posts (Dec 5, scripts/world/river_posts.gd): the post fence uses the
wood fence's joined pieces; the floodlight, mounted gun, radio and generator the crafted ones' pictures (sentry
turret, ham radio, generator); all under their own names, so they are fixtures the player can't pick up. Run from import_packs.py (SRC, OUT, save given), or alone:
python3 tools/river_posts_art.py <packs> <art folder>"""
import os
import sys
from PIL import Image

if "SRC" not in globals():
    SRC, OUT = sys.argv[1], sys.argv[2]
    save = None

obj = os.path.join(OUT, "objects")
pairs = [("floodlight.png", "post_floodlight.png"), ("sentry_turret.png", "post_gun.png"), ("ham_radio.png", "post_radio.png"),
         ("generator.png", "post_generator.png")] + [("fence_c%d.png" % n, "post_fence_c%d.png" % n) for n in range(16)]
done = 0
for a, b in pairs:
    p = os.path.join(obj, a)
    if not os.path.isfile(p):
        continue
    im = Image.open(p).convert("RGBA")
    if save is not None:
        save(im, "objects/" + b)
    else:
        im.save(os.path.join(obj, b))
    done += 1
print("river post pictures:", done)
