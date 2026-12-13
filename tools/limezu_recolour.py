#!/usr/bin/env python3
"""Dec 8 (Daniel: "do it"): recolour every picture in the game that isn't LimeZu toward LimeZu's style
(tools/limezu_style.py: slate outlines, a selective outline on lit edges, no black, cool shadows, warm highlights,
LimeZu's teal-green for leaves and its grass green for the ground, muted but not washed out). Colours only: no pixel
moves.

Which pictures: chosen by known source, not guessed, except the icon folders, where LimeZu's slate outline is the
fingerprint (an icon whose edge is less than 15% LimeZu slate is not LimeZu); crop and seed icons (LimeZu Modern Farm)
are always left alone. The mine walls and stone cliffs are LimeZu art recoloured on purpose and are left alone.

The untouched originals are kept in art_orig/ (Godot ignores it: .gdignore), so this can be run again any time,
also after tools/import_packs.py rebuilds art/: a picture that changed since it was converted is taken as a new
original. art_orig/manifest.json lists what was converted.
Usage: python3 tools/limezu_recolour.py [art folder]      (--list: only print what would be converted)
"""
import glob, hashlib, json, os, re, shutil, sys
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import limezu_style as LS

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith("--") else os.path.join(ROOT, "art")
ORIG = os.path.join(ROOT, "art_orig")
LIST_ONLY = "--list" in sys.argv

OBJECTS = ["arc_pylon", "barrel", "bucket_sprinkler", "bush", "chest", "crab_pot", "crystal", "dead_tree", "display_case",
           "drip_array", "flame_turret", "flower_patch", "ham_radio", "ladder_down", "large_chest", "metal_gate",
           "mine_big_chest", "mine_cart", "mine_legendary_chest", "mine_loot_box", "museum_desk", "mushroom_log",
           "nail_turret", "nest_box", "ore_rock", "police_tape", "post_radio", "reinforced_wall", "rock", "rock2",
           "rock_ancient", "rock_crumbling", "rock_living", "rock_lower", "rock_upper", "salvage_wall", "shotgun_turret",
           "stolen_goods", "stump", "tanning_rack", "tire_stack", "traffic_cone", "trash_bags", "twig", "watchtower",
           "wind_turbine", "wood_gate", "worm_bin"]
MINE = ["broken_ore_cart", "crystal_scatter", "dirt_clods", "dirt_mound", "dirt_pile", "floor_cracked", "floor_gravel",
        "mine_support_gate", "mushrooms", "old_mine_sign", "pebbles", "puddle", "salt_stones", "small_fungi", "still_pool",
        "timber_support", "wall_lichen", "wall_water_seep", "water_edge_mine", "web_patch"]
CRITTERS = ["butterfly", "crow", "flyer", "rabbit", "rat", "squirrel", "pigeon"]
TILES = ["grass_", "dirt_", "soil_", "mfloor", "water_rock", "water_lily", "water_log", "water_reeds"]
TERRAIN = ["boulder", "steps_boulder"]
SLATES = [(0x3a, 0x3a, 0x50), (0x46, 0x46, 0x5e), (0x56, 0x59, 0x72), (0x6c, 0x6e, 0x85)]


def stem_starts(name, prefixes):
    return any(name == p or name.startswith(p + "_") or (p.endswith("_") and name.startswith(p)) for p in prefixes)


def slate_share(im):
    im = im.convert("RGBA"); W, H = im.size; px = im.load(); n = s = 0
    for y in range(H):
        for x in range(W):
            c = px[x, y]
            if c[3] < 128: continue
            if any(not (0 <= x + a < W and 0 <= y + b < H) or px[x + a, y + b][3] < 128 for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                n += 1
                if any(abs(c[0] - t[0]) + abs(c[1] - t[1]) + abs(c[2] - t[2]) <= 30 and c[2] > c[0] + 6 for t in SLATES): s += 1
    return s / n if n else 1.0


def crop_names():
    names = set()
    for f in glob.glob(os.path.join(ART, "crops", "*.png")):
        b = os.path.basename(f)[:-4]
        names.add(re.sub(r"_\d+$", "", b))
    return names


def targets(source_of):
    """[(relative path, kind)], kind "sprite" or "tile". source_of(rel) gives the original picture to judge."""
    out = []
    # Dec 12: pictures tools/limezu_swap.py put in are LimeZu's own: never recoloured
    sw = os.path.join(os.path.dirname(os.path.abspath(__file__)), "limezu_swap.json")
    skip = set(json.load(open(sw)).get("written", [])) if os.path.exists(sw) else set()
    sw2 = os.path.join(os.path.dirname(os.path.abspath(__file__)), "limezu_sweep.json")      # and tools/limezu_sweep.py's
    if os.path.exists(sw2): skip |= set(json.load(open(sw2)).get("written", []))
    sw3 = os.path.join(os.path.dirname(os.path.abspath(__file__)), "winter_plants.json")      # and the winter plants
    if os.path.exists(sw3): skip |= set(json.load(open(sw3)).get("written", []))
    def add(d, prefixes, kind="sprite"):
        # a known non-LimeZu kind, and (sprites) not slate-outlined, since some kinds mix LimeZu and other variants
        for f in sorted(glob.glob(os.path.join(ART, d, "*.png"))):
            rel = os.path.join(d, os.path.basename(f))
            if rel in skip: continue
            if not stem_starts(os.path.basename(f)[:-4], prefixes): continue
            if kind == "sprite" and slate_share(Image.open(source_of(rel))) >= 0.15: continue
            out.append((rel, kind))
    # Dec 12: lz* trees are LimeZu's own (tools/limezu_trees.py)
    for f in sorted(glob.glob(os.path.join(ART, "trees", "*.png"))):
        if not os.path.basename(f).startswith("lz"): out.append((os.path.join("trees", os.path.basename(f)), "sprite"))
    add("objects", OBJECTS); add("mine", MINE); add("critters", CRITTERS); add("terrain", TERRAIN)
    add("tiles", TILES, "tile")
    crops = crop_names()
    for d in ["icons", "held"]:
        for f in sorted(glob.glob(os.path.join(ART, d, "*.png"))):
            rel = os.path.join(d, os.path.basename(f)); b = os.path.basename(f)[:-4]
            if b in crops or b.replace("_seeds", "").replace("_seed", "") in crops or b.endswith("_seed") or b.endswith("_seeds"): continue
            if slate_share(Image.open(source_of(rel))) < 0.15: out.append((rel, "sprite"))
    return out


def sha(path):
    return hashlib.sha1(open(path, "rb").read()).hexdigest()


def main():
    os.makedirs(ORIG, exist_ok=True)
    open(os.path.join(ORIG, ".gdignore"), "a").close()
    mpath = os.path.join(ORIG, "manifest.json")
    manifest = json.load(open(mpath)) if os.path.exists(mpath) else {}
    def source_of(rel):
        cur = os.path.join(ART, rel); kept = os.path.join(ORIG, rel)
        # converted by us before and unchanged since: the kept original is the source; otherwise the current file is
        if rel in manifest and os.path.exists(kept) and os.path.exists(cur) and sha(cur) == manifest[rel]: return kept
        return cur
    todo = targets(source_of)
    if LIST_ONLY:
        for rel, kind in todo: print(kind, rel)
        print(len(todo), "pictures")
        return
    done = 0
    for rel, kind in todo:
        cur = os.path.join(ART, rel); kept = os.path.join(ORIG, rel)
        src = source_of(rel)
        if src == cur:      # a fresh original: keep it
            os.makedirs(os.path.dirname(kept), exist_ok=True)
            shutil.copy2(cur, kept)
        im = Image.open(kept)
        deep = rel.startswith(("mine/", "objects/ore_rock_", "objects/rock_", "objects/mine_"))
        res = LS.convert_tile(im) if kind == "tile" else LS.convert(im, deep)
        res.save(cur)
        manifest[rel] = sha(cur)
        done += 1
    json.dump(manifest, open(mpath, "w"), indent=0, sort_keys=True)
    print("limezu recolour: %d pictures" % done)


if __name__ == "__main__":
    main()
