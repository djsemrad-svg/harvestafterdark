"""The Lantern Post Tavern, rebuilt big (Dec 12, 20:07; Daniel: "i need the bar to be much bigger and WAY more
detailed"). Pieces from LimeZu's Modern Interiors (basement games room, music room, kitchen) and Modern Exteriors
(the beach's ship bar: barrel stools, bottles, glasses, the register, wooden kegs), cut out and kept at their size.
Dec 12, 20:16 (Daniel: "USE LIMEZU FIRST ALWAYS FOR THIS"): every piece is LimeZu's own. The long bar is LimeZu's
modular kitchen counter (wooden top over wooden cabinet fronts) in as many tiles as the room needs; the back bar is
LimeZu's wooden wall shelves with its ship-bar bottles. Nothing here is drawn by hand.

Writes art/objects/:
  tavern_bar_<0-7>     one tile of the bar each: 0 left end, 1-2 plain, 3 right end, 4 glasses, 5 a bottle and a
                       cocktail, 6 the register, 7 a bottle and a lantern
  back_bar_<0-2>       shelves of bottles on the back wall (2 tiles wide)
  bar_stool_<0-1>      the ship bar's barrel stools
  keg, keg_stack       wooden barrels (Camping pier barrels)
  pool_table, cue_rack, arcade_<0-1>, tavern_poster
  piano, piano_bench, drum_kit, mic_stand, amp, guitar_stand, stage_rug
  high_table           a long high table for standing drinkers

Run: python3 -I tools/tavern_art.py <packs folder> <art folder>   (also run by import_packs.py)
"""
import os
import sys
from PIL import Image

T = os.path.join("moderninteriors-win", "1_Interiors", "16x16", "Theme_Sorter_Shadowless")
ME = os.path.join("modernexteriors-win", "Modern_Exteriors_16x16", "Modern_Exteriors_Complete_Singles_16x16")
B, M = "14_Basement", "6_Music_and_sport"

_sheets = {}


def build(packs, art):
    out = os.path.join(art, "objects")

    def sheet(name):
        if name not in _sheets:
            _sheets[name] = Image.open(os.path.join(packs, T, name + "_Shadowless.png")).convert("RGBA")
        return _sheets[name]

    def trim(im):
        b = im.getbbox()
        return im.crop(b) if b else im

    def cell(name, x, y, w=1, h=1):
        return trim(sheet(name).crop((x * 16, y * 16, (x + w) * 16, (y + h) * 16)))

    def pick(name, px, py):
        im = sheet(name)
        w, h = im.size
        a = im.load()
        if a[px, py][3] == 0:
            px, py = min(((x, y) for x in range(max(0, px - 12), min(w, px + 13)) for y in range(max(0, py - 12), min(h, py + 13)) if a[x, y][3] > 0),
                         key=lambda q: (q[0] - px) ** 2 + (q[1] - py) ** 2)
        seen = {(px, py)}
        todo = [(px, py)]
        while todo:
            x, y = todo.pop()
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    q = (x + dx, y + dy)
                    if q in seen or not (0 <= q[0] < w and 0 <= q[1] < h) or a[q][3] == 0:
                        continue
                    seen.add(q)
                    todo.append(q)
        xs = [q[0] for q in seen]
        ys = [q[1] for q in seen]
        o = Image.new("RGBA", (max(xs) - min(xs) + 1, max(ys) - min(ys) + 1), (0, 0, 0, 0))
        for q in seen:
            o.putpixel((q[0] - min(xs), q[1] - min(ys)), a[q])
        return o

    def P(name, cx, cy, ox=8, oy=8):
        return pick(name, cx * 16 + ox, cy * 16 + oy)

    def me(name):
        return trim(Image.open(os.path.join(packs, ME, name + ".png")).convert("RGBA"))

    def save(im, name):
        im.save(os.path.join(out, name + ".png"))

    # ---- the long bar, assembled from LimeZu's own modular kitchen pieces (Modern Interiors, Kitchen): the
    # orange wooden counter top (row 1, a left end, a middle and a right end) over the matching wooden cabinet
    # fronts (row 7: an end, doors, drawers, plain, the other end). On top, LimeZu's bar things from the Modern
    # Exteriors ship bar: glasses, a cocktail, bottles, its register, and a camping lantern.
    K = "12_Kitchen"
    ks = sheet(K)
    tops = [ks.crop((9 * 16 + i * 16, 16 + 6, 9 * 16 + (i + 1) * 16, 32)) for i in range(3)]       # 16 x 10
    fronts = [ks.crop((c * 16, 7 * 16, (c + 1) * 16, 7 * 16 + 15)) for c in range(3, 8)]           # 16 x 15

    def bar_tile(top, front):
        im = Image.new("RGBA", (16, 25), (0, 0, 0, 0))
        im.alpha_composite(front, (0, 10))
        im.alpha_composite(top, (0, 0))
        return im

    def on_bar(base, item, x, ybottom=6):
        im = base.copy()
        im.alpha_composite(item, (x, max(0, ybottom - item.height + 1)))
        return im

    sb = me("21_Beach_16x16_Ship_Bar_Counter_1")
    glass = me("21_Beach_16x16_Ship_Bar_Glass_Table")
    cocktail = me("21_Beach_16x16_Ship_Bar_Cocktail_1_Table")
    cocktail2 = me("21_Beach_16x16_Ship_Bar_Cocktail_2_Table")
    bottles = [me("21_Beach_16x16_Ship_Bar_Bottle_%d_Table" % i) for i in range(1, 5)]
    register = trim(sb.crop((20, 25, 29, 33)))
    lantern = me("ME_Singles_Camping_16x16_Lantern_1")
    bars = {0: bar_tile(tops[0], fronts[0]), 1: bar_tile(tops[1], fronts[1]), 2: bar_tile(tops[1], fronts[2]),
            3: bar_tile(tops[2], fronts[0].transpose(Image.FLIP_LEFT_RIGHT))}
    plain = bar_tile(tops[1], fronts[3])
    bars[4] = on_bar(on_bar(plain, glass, 2), cocktail, 9)
    bars[5] = on_bar(on_bar(bars[1], bottles[1], 3), cocktail2, 9)
    bars[6] = on_bar(bars[2], register, 3, 6)
    bars[7] = on_bar(on_bar(plain, bottles[0], 1), lantern, 7, 6)
    for v, im in bars.items():
        save(im, "tavern_bar_%d" % v)

    # ---- the back bar: two of LimeZu's wooden wall shelves (Kitchen) with the ship bar's bottles and glasses
    shelf = trim(ks.crop((12 * 16, 11 * 16, 14 * 16, 13 * 16)))

    def back_bar(seed):
        im = Image.new("RGBA", (32, 28), (0, 0, 0, 0))
        for sy in (7, 20):
            im.alpha_composite(shelf, ((32 - shelf.width) // 2, sy))
        k = seed
        for sy in (7, 20):
            x = 3
            while True:
                b = bottles[k % 4] if (k * 7) % 5 else glass
                if x + b.width > 29: break
                im.alpha_composite(b, (x, sy - b.height + 2))
                x += b.width + (1 if k % 3 else 2)
                k += 3 if seed % 2 else 1
        return im

    for v in range(3):
        save(back_bar(v * 5 + 1), "back_bar_%d" % v)

    save(me("21_Beach_16x16_Ship_Bar_Chair_1"), "bar_stool_0")
    save(me("21_Beach_16x16_Ship_Bar_Chair_2"), "bar_stool_1")
    save(me("ME_Singles_Camping_16x16_Pier_Barrel_2"), "keg")
    save(me("ME_Singles_Camping_16x16_Pier_Barrel_4"), "keg_stack")

    # ---- the games corner and the stage (Modern Interiors)
    save(P(B, 5, 26), "pool_table")
    save(P(B, 6, 29), "pool_table_blue")        # Dec 13 (Daniel: more of LimeZu's bar games)
    save(P(B, 1, 13), "ping_pong")
    save(P(B, 4, 42), "pinball")
    save(P(B, 3, 25, 12, 8), "cue_rack")
    save(cell(B, 0, 41, 1, 3), "arcade_0")
    save(cell(B, 1, 41, 1, 3), "arcade_1")
    save(P(B, 8, 14), "high_table")
    save(cell(M, 0, 2, 2, 2), "piano")
    save(P(M, 1, 4), "piano_bench")
    save(cell(M, 0, 18, 3, 2), "drum_kit")
    save(P(M, 8, 16), "mic_stand")
    save(cell(M, 6, 1, 1, 2), "amp")
    save(P(M, 7, 3), "guitar_stand")
    save(cell(M, 0, 24, 2, 1), "stage_rug")

    # ---- Dec 12, 20:22 (cozier): round tables with a candle and what's being had, the tab board (a classroom
    # chalkboard), a corkboard of photos of the people the town has lost, a county map, rugs (all LimeZu)
    CL = "5_Classroom_and_library"
    table = trim(Image.open(os.path.join(art, "objects", "table.png")).convert("RGBA"))
    cs = Image.open(os.path.join(packs, "moderninteriors-win", "3_Animated_objects", "16x16", "spritesheets", "animated_candle.png")).convert("RGBA")
    candle = trim(cs.crop((0, 0, 8, 32)))
    plate = P(K, 1, 23)
    for v, things in enumerate([[(candle, 5), (glass, 1)], [(candle, 3), (plate, 7)], [(glass, 1), (candle, 6), (cocktail, 9)], [(bottles[2], 2), (candle, 7)]]):
        im = Image.new("RGBA", (table.width, table.height + 10), (0, 0, 0, 0))
        im.alpha_composite(table, (0, 10))
        for th, tx in things:
            im.alpha_composite(th, (tx, 10 + 5 - th.height + 1))
        save(im, "tavern_table_%d" % v)
    save(cell(CL, 13, 5, 2, 2), "tab_board")
    save(cell(CL, 0, 6, 2, 1), "memorial_board")
    save(cell(CL, 13, 1, 2, 1), "county_map")
    decor = os.path.join(art, "decor")
    P(K, 2, 27).save(os.path.join(decor, "tavern_rug_blue.png"))
    P(K, 5, 27).save(os.path.join(decor, "tavern_rug_gold.png"))
    cell(B, 0, 16, 3, 3).save(os.path.join(decor, "tavern_rug_pink.png"))

    # ---- on the games-corner wall: a LimeZu sports poster (Music and Sport); LimeZu draws no dartboard
    save(cell(M, 12, 17), "tavern_poster")
    print("tavern art: done")


if __name__ == "__main__":
    build(sys.argv[1], sys.argv[2])
