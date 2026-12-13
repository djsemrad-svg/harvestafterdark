"""The LimeZu sweep (Dec 12, 19:03, Daniel: "look at every single coded asset in the game [and] replace it with
something that is in a limezu pack ... A NEW RULE: IF LIMEZU HAS IT, USE IT").

Each entry below swaps a picture that was drawn in code (or came from another pack) for LimeZu's own. The game
picks them up by name (art/objects/<type>.png wins over the code drawing; joined pieces are <type>_c<mask>.png).

Run: python3 -I tools/limezu_sweep.py <packs folder> <art folder>   (also run by import_packs.py, near the end)
"""
import os
import sys
from PIL import Image

ME = os.path.join("modernexteriors-win", "Modern_Exteriors_16x16", "Modern_Exteriors_Complete_Singles_16x16")
MF = os.path.join("Modern_Farm_v1_3", "16x16", "Single_Files_16x16", "Props_and_Buildings_16x16")

# type: (folder, file)  copied as art/objects/<type>.png
SINGLES = {
    # the Sealed Locker at Halvorsen and the army camp: the army locker from the Military Base set
    "loot_vault": (ME, "23_MIlitary_Base_16x16_Military_Tent_Locker_1.png"),
    # a map table: the army field table with papers on it
    "map_table": (ME, "23_MIlitary_Base_16x16_Military_Tent_Table_Paper.png"),
    # the road sign knocked flat: the Military Base's ruined sign
    "toppled_sign": (ME, "23_MIlitary_Base_16x16_Dormitory_Sign_Ruined.png"),
    # armour stand: the tailor's mannequin from Modern Farm
    "armor_stand": (MF, "Tailor_Man_Mannequin_16x16.png"),
    # the Twin Oaks scarecrow and the placeable well: Modern Farm's own
    "scarecrow_old": (MF, "Scarecrow_16x16.png"),
    "well": (MF, "Well_Usable_16x16.png"),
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
    print("limezu_sweep: %d pictures" % n)


if __name__ == "__main__":
    build(sys.argv[1], sys.argv[2])
