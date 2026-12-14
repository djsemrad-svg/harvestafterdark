"""The LimeZu sweep (Dec 12, 19:03, Daniel: "look at every single coded asset in the game [and] replace it with
something that is in a limezu pack ... A NEW RULE: IF LIMEZU HAS IT, USE IT").

Each entry below swaps a picture that was drawn in code (or came from another pack) for LimeZu's own. The game
picks them up by name (art/objects/<type>.png wins over the code drawing; joined pieces are <type>_c<mask>.png).

Run: python3 -I tools/limezu_sweep.py <packs folder> <art folder>   (also run by import_packs.py, near the end)
"""
import os
import sys
import time
from PIL import Image

START = time.time()

ME = os.path.join("modernexteriors-win", "Modern_Exteriors_16x16", "Modern_Exteriors_Complete_Singles_16x16")
MF = os.path.join("Modern_Farm_v1_3", "16x16", "Single_Files_16x16", "Props_and_Buildings_16x16")

# type: (folder, file)  copied as art/objects/<type>.png
SINGLES = {
    # the Sealed Locker at Halvorsen and the army camp: the army locker from the Military Base set
    "loot_vault": (ME, "23_MIlitary_Base_16x16_Hangar_Locker.png"),
    # the road sign knocked flat: the Military Base's ruined sign
    "toppled_sign": (ME, "23_MIlitary_Base_16x16_Dormitory_Sign_Ruined.png"),
    # armour stand: the tailor's mannequin from Modern Farm
    "armor_stand": (MF, "Tailor_Man_Mannequin_16x16.png"),
    # the Twin Oaks scarecrow and the placeable well: Modern Farm's own
    "scarecrow_old": (MF, "Scarecrow_16x16.png"),
    "well": (MF, "Well_Usable_No_Handle_16x16.png"),
    # Ada's range: the lowered target on its stand; the paper silhouette (shoot it) and the wooden dummy
    # (one of the townsfolk: don't) that flip up, drawn by the game from these
    "fest_target": (ME, "23_MIlitary_Base_16x16_Target_Down_Vers_1.png"),
    "range_paper": (ME, "23_MIlitary_Base_16x16_Target_1_Vers_1.png"),
    "range_wood": (ME, "23_MIlitary_Base_16x16_Target_1_Vers_2.png"),
}


def worn(im, k=0.82):
    """A little weathered: duller and a touch darker, like the other pieces that have stood out in the open."""
    out = im.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a:
                l = (r + g + b) / 3
                px[x, y] = (int((r * 0.7 + l * 0.3) * k), int((g * 0.7 + l * 0.3) * k), int((b * 0.7 + l * 0.3) * k), a)
    return out


def joined(H, V):
    """16 joining pieces (mask 1 west, 2 east, 4 north, 8 south) from a straight piece across and one down."""
    pieces = {}
    for nb in range(16):
        c = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        w, e, n, s = nb & 1, nb & 2, nb & 4, nb & 8
        vx = (16 - V.width) // 2
        if n and s:
            c.alpha_composite(V, (vx, 0))
        elif n:
            c.alpha_composite(V.crop((0, 0, V.width, 10)), (vx, 0))
        elif s:
            c.alpha_composite(V.crop((0, 6, V.width, 16)), (vx, 6))
        if w:
            c.alpha_composite(H.crop((0, 0, 8, 16)), (0, 0))
        if e:
            c.alpha_composite(H.crop((8, 0, 16, 16)), (8, 0))
        if not (w or e or n or s):
            c.alpha_composite(H, (0, 0))
        pieces[nb] = c
    return pieces


CP = "ME_Singles_City_Props_16x16_"
CA = "ME_Singles_Camping_16x16_"
GA = "ME_Singles_Garden_16x16_"
SUB = "ME_Singles_Subway_and_Train_Station_16x16_"
MIL = "23_MIlitary_Base_16x16_"

# Part 2: things that were from other packs, now LimeZu (type_v: file; v as the game picks it)
VARIANTS = {
    # rusty drums and the odd painted one
    "barrel": [CP + "Barrel_5", CP + "Barrel_1", CP + "Barrel_6", CP + "Barrel_2"],
    # a standing cone, a red one, one knocked over, another standing
    "traffic_cone": [CP + "Cone_3", CP + "Cone_6", CP + "Cone_4", CP + "Cone_3"],
    # stacked tyres (Military Base) and a single one on its side
    "tire_stack": [MIL + "Tires_Pile_1", MIL + "Tires_Pile_2", CA + "Tire_2", MIL + "Tires_Pile_1"],
    # bin bags: LimeZu's plastic bags, one with bottles in it
    "trash_bags": [SUB + "Plastic_Bag_1", SUB + "Plastic_Bag_3", SUB + "Plastic_Bag_Bottles", SUB + "Plastic_Bag_2"],
}
# many looks (the game picks one of these by where it stands: Art.MANY_LOOKS)
MANY = {
    "twig": [CA + "Tree_Dead_Stick_%d" % i for i in range(1, 13)],
    "dead_tree": [CA + "Tree_Dead_%d" % i for i in (1, 5, 9, 13, 17, 21, 25, 27)],
    "rock_field": [CA + "Rock_%d" % i for i in range(1, 10)],
}
SINGLE2 = {
    "suitcase": SUB + "Black_Baggage",
    "stump": CA + "Stump_1",
}
# bushes by season: big round garden bushes in summer, flowering ones in spring, turned in autumn, snow in winter
BUSH = {"summer": [GA + "Bush_18", GA + "Bush_20", GA + "Bush_5", GA + "Bush_1"],
        "spring": [GA + "Bush_19", GA + "Bush_21", GA + "Bush_3", GA + "Bush_1"]}


def trimmed(im):
    bb = im.getbbox()
    return im.crop(bb) if bb else im


def degrass(im):
    """LimeZu's outdoor pieces stand on a painted tuft of grass; make that a faint shadow so dirt, sand and snow
    show under them too."""
    out = im.copy()
    px = out.load()
    for y in range(int(im.height * 0.45), im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a and g > r + 18 and g > b + 6:
                px[x, y] = (12, 24, 20, 60)
    return out


def autumn(im, k):
    """Leaves turned: greens to orange, rust, gold or brown (k picks which)."""
    import colorsys
    hues = [0.075, 0.03, 0.115, 0.06]
    out = im.copy()
    px = out.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if not a:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if 0.18 < h < 0.5 and s > 0.15:
                nr, ng, nb = colorsys.hsv_to_rgb(hues[k % 4], min(1.0, s * 1.05), v * 0.98)
                px[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), a)
    return out


def build(packs, art):
    out = os.path.join(art, "objects")
    n = 0
    for t, (folder, fn) in SINGLES.items():
        p = os.path.join(packs, folder, fn)
        if not os.path.exists(p):
            print("limezu_sweep: missing", p)
            continue
        im = Image.open(p).convert("RGBA")
        if t == "scarecrow_old":
            im = worn(im, 0.86)
        im = trimmed(im)
        im.save(os.path.join(out, "%s.png" % t))
        n += 1
    # chain_fence (scrapyard, Halvorsen, the army checkpoint): LimeZu's dark iron railing, joined
    H = Image.open(os.path.join(packs, ME, "ME_Singles_Terrains_and_Fences_16x16_Fence_1_1.png")).convert("RGBA")
    V = Image.open(os.path.join(packs, ME, "ME_Singles_Terrains_and_Fences_16x16_Fence_1_4.png")).convert("RGBA")
    V = V.crop(V.getbbox()) if V.getbbox() else V
    if V.height < 16:
        full = Image.new("RGBA", (V.width, 16), (0, 0, 0, 0))
        for y in range(0, 16, V.height):
            full.alpha_composite(V, (0, y))
        V = full
    for nb, im in joined(H, V).items():
        im.save(os.path.join(out, "chain_fence_c%d.png" % nb))
        n += 1
    H.save(os.path.join(out, "chain_fence.png"))

    def load(name):
        return Image.open(os.path.join(packs, ME, name + ".png")).convert("RGBA")

    for t, names in VARIANTS.items():
        for v, nm in enumerate(names):
            trimmed(degrass(load(nm))).save(os.path.join(out, "%s_%d.png" % (t, v)))
            n += 1
    for t, names in MANY.items():
        for v, nm in enumerate(names):
            trimmed(degrass(load(nm))).save(os.path.join(out, "%s_%d.png" % (t, v)))
            n += 1
    for t, nm in SINGLE2.items():
        trimmed(degrass(load(nm))).save(os.path.join(out, "%s.png" % t))
        n += 1
    # a map table (one tile): the army field table, its two ends brought together, with the papers on top
    tb = trimmed(load("23_MIlitary_Base_16x16_Military_Tent_Table"))
    mt = Image.new("RGBA", (16, tb.height), (0, 0, 0, 0))
    mt.alpha_composite(tb.crop((0, 0, 8, tb.height)), (0, 0))
    mt.alpha_composite(tb.crop((tb.width - 8, 0, tb.width, tb.height)), (8, 0))
    pp = trimmed(load("23_MIlitary_Base_16x16_Military_Tent_Table_Paper"))
    top = Image.new("RGBA", (16, max(tb.height, pp.height + 2)), (0, 0, 0, 0))
    top.alpha_composite(mt, (0, top.height - mt.height))
    top.alpha_composite(pp, ((16 - pp.width) // 2, top.height - mt.height - pp.height // 2 + 1))
    top.save(os.path.join(out, "map_table.png"))
    n += 1
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from limezu_trees import snow, dull
    for v in range(4):
        summer = trimmed(load(BUSH["summer"][v]))
        summer.save(os.path.join(out, "bush_summer_%d.png" % v))
        trimmed(load(BUSH["spring"][v])).save(os.path.join(out, "bush_spring_%d.png" % v))
        autumn(summer, v).save(os.path.join(out, "bush_autumn_%d.png" % v))
        snow(dull(autumn(summer, 3), 0.55, 0.8), 3).save(os.path.join(out, "bush_winter_%d.png" % v))      # bare brown twigs under snow
        n += 4
    summer.save(os.path.join(out, "bush.png"))
    # Dec 13: town yard pieces (reference picture 22). Two wheelie bins side by side (green and dark), flower boxes
    # (the Terraced House shrub boxes, one tile cut from each end so two shrubs fit two tiles), a picnic table, a hoop.
    CP2 = "ME_Singles_City_Props_16x16_"
    pairs = [(11, 13), (13, 11), (5, 11), (11, 7)]
    for v, (a, b) in enumerate(pairs):
        A = trimmed(load(CP2 + "Trashbin_%d" % a)); B = trimmed(load(CP2 + "Trashbin_%d" % b))
        im = Image.new("RGBA", (32, max(A.height, B.height)), (0, 0, 0, 0))
        im.alpha_composite(A, (8 - A.width // 2, im.height - A.height)); im.alpha_composite(B, (24 - B.width // 2, im.height - B.height))
        im.save(os.path.join(out, "street_bin_%d.png" % v)); n += 1
    for v, nm in enumerate(["24_Additional_Houses_Terraced_House_Potted_Plant_16x16", "24_Additional_Houses_Terraced_House_Potted_Plant_1_16x16",
                            "24_Additional_Houses_Terraced_House_Potted_Plant_2_16x16", "24_Additional_Houses_Terraced_House_Potted_Plant_16x16"]):
        bx = load(nm); bx = bx.crop(bx.getbbox())
        im = Image.new("RGBA", (32, bx.height), (0, 0, 0, 0))
        im.alpha_composite(bx.crop((0, 0, 16, bx.height)), (0, 0)); im.alpha_composite(bx.crop((bx.width - 16, 0, bx.width, bx.height)), (16, 0))
        im.save(os.path.join(out, "flower_box_%d.png" % v)); n += 1
    for v, k in enumerate([1, 2, 1, 2]):
        trimmed(load("ME_Singles_Camping_16x16_Benched_Table_%d" % k)).save(os.path.join(out, "picnic_table_%d.png" % v)); n += 1
    trimmed(load("ME_Singles_School_16x16_Basketball_Net_1")).save(os.path.join(out, "basketball_net.png")); n += 1
    # supply crates: 16 looks (Spacing.look picks by what's inside): 0-3 army boxes, 4-6 tool boxes, 7-9 first aid, 10-15 crates, boxes, packs
    ML = "23_MIlitary_Base_16x16_Military_Tent_"
    crate_src = [ML + "Box_Small_7", ML + "Box_Small_8", ML + "Box_Small_6", "ME_Singles_Camping_16x16_Pier_Crates_3",
                 "ME_Singles_Worksite_16x16_Tool_Box_1", "ME_Singles_Worksite_16x16_Tool_Box_2", "ME_Singles_Worksite_16x16_Tool_Box_3",
                 ML + "First_Aid_Kit_Green", ML + "First_Aid_Kit_Red", ML + "First_Aid_Kit_Dark_Green",
                 "ME_Singles_Camping_16x16_Pier_Crates_1", "ME_Singles_Camping_16x16_Pier_Crates_2", "ME_Singles_City_Props_16x16_Box_Trash_1",
                 "ME_Singles_City_Props_16x16_Box_Trash_2", "ME_Singles_Camping_16x16_Backpack_1", "ME_Singles_Camping_16x16_Backpack_3"]
    for v, nm in enumerate(crate_src):
        trimmed(load(nm)).save(os.path.join(out, "supply_crate_%d.png" % v)); n += 1
    # LimeZu's own now: tell the recolour tool to leave them be, and take them off its list of converted pictures
    written = sorted("objects/" + f for f in os.listdir(out) if f.endswith(".png") and os.path.getmtime(os.path.join(out, f)) >= START - 1)
    import json
    json.dump({"written": written}, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "limezu_sweep.json"), "w"), indent=0)
    mp = os.path.join(os.path.dirname(art.rstrip("/")) or ".", "art_orig", "manifest.json")
    if os.path.exists(mp):
        man = json.load(open(mp))
        for w in written: man.pop(w, None)
        json.dump(man, open(mp, "w"), indent=0, sort_keys=True)
    print("limezu_sweep: %d pictures" % n)


if __name__ == "__main__":
    build(sys.argv[1], sys.argv[2])
