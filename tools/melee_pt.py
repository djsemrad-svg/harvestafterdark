"""Melee weapons redone (Dec 2, Daniel's list of bad weapon pictures). Run alone:
python3 tools/melee_pt.py <packs> <out folder>   (writes <out>/<weapon id>.png, one 16x16 picture per weapon)
or from import_packs.py (SRC, OUT, save given), which writes art/icons/<id>.png and art/held/<id>.png.

Pixeltiers' Modern RPG pack ("weapons and tools") has the best modern melee weapons in Daniel's packs: knives,
cleaver, baseball bat, golf club, hockey stick, tonfa, hammer, shovel, sledgehammer, red-headed axe, nail bat and a
chainsaw. Those are used as they are, or recoloured for the better versions. The item pack's three-tine pitchfork
(item 181) replaces the bident. No pack has a machete, katana, crowbar, lead pipe or rough club in a modern style,
so those are drawn here in Pixeltiers' own palette and outline, so they sit with the rest.

Every picture has the handle at the bottom left and the tip at the top right (Pixeltiers draws them the other way,
so its pictures are mirrored). The same picture is the inventory icon and the picture held in the hand: the swing
finds the grip and the angle to the tip (Art.held_axis)."""
import colorsys
import os
import sys
from PIL import Image

if "SRC" not in globals():
    SRC, OUT = sys.argv[1], sys.argv[2]
    save = None

PT = os.path.join(SRC, "Pixeltiers_Modern_RPG", "weapons and tools")
IP = os.path.join(SRC, "Item_Pack_16x16")

O = (10, 20, 35, 255)                       # Pixeltiers' outline
C = {
    "W": (255, 255, 255), "L": (206, 199, 183), "M": (160, 147, 141), "S": (110, 106, 112), "D": (70, 70, 80),
    "K": (51, 57, 65), "k": (26, 38, 55), "b": (175, 103, 72), "d": (107, 63, 44), "y": (219, 181, 118),
    "r": (180, 32, 42), "R": (136, 0, 38), "g": (232, 192, 80), "G": (150, 110, 40), "c": (200, 122, 64),
    "C": (140, 80, 40), "u": (120, 150, 200), "U": (70, 95, 150), "p": (90, 70, 110), "P": (50, 40, 66),
    "B": (139, 147, 175), "T": (68, 94, 92), "F": (177, 190, 232), "n": (50, 43, 40), "N": (66, 57, 52),
    "x": (140, 97, 85), "w": (133, 76, 48), "O": (223, 62, 35), "Y": (232, 196, 60), "Z": (160, 120, 30),
    "Q": (150, 196, 226), "q": (104, 150, 196), "j": (196, 226, 246), "z": (150, 70, 40), "Z2": (0, 0, 0),
    "e": (140, 200, 255), "t": (40, 40, 44), "h": (70, 56, 52), "H": (44, 36, 36), "m": (170, 160, 150),
}


def pt(name):
    return Image.open(os.path.join(PT, name + ".png")).convert("RGBA").transpose(Image.FLIP_LEFT_RIGHT)


def recolour(im, fn):
    im = im.copy()
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if not a or (r, g, b) == O[:3]:
                continue
            h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
            out = fn(h, l, s, x, y, (r, g, b))
            if out is None:
                continue
            if len(out) == 3 and isinstance(out[0], int):
                px[x, y] = (*out, a)
                continue
            h, l, s = out
            r2, g2, b2 = colorsys.hls_to_rgb(h % 1.0, max(0, min(1, l)), max(0, min(1, s)))
            px[x, y] = (int(r2 * 255), int(g2 * 255), int(b2 * 255), a)
    return im


def outline(im):
    """A 1 px Pixeltiers outline round everything drawn."""
    px = im.load()
    add = []
    for y in range(16):
        for x in range(16):
            if px[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < 16 and 0 <= ny < 16 and px[nx, ny][3] and px[nx, ny] != O:
                    add.append((x, y))
                    break
    for p in add:
        px[p] = O
    return im


def diag(segs, start=(13, 1)):
    """A diagonal weapon, tip at the top right. Each step down one row and one column to the left; segs are
    (steps, colours across the width from the cutting edge on the left to the back on the right, shift)."""
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = im.load()
    x0, y0 = start
    t = 0
    for steps, cols, shift in segs:
        for _ in range(steps):
            y = y0 + t
            base = x0 - t + shift
            w = len(cols)
            for i, ch in enumerate(cols):
                x = base - (w // 2) + i
                if ch != "." and 0 <= x < 16 and 0 <= y < 16:
                    px[x, y] = (*C[ch], 255)
            t += 1
    return im


def put(im, pts, ch):
    px = im.load()
    for x, y in pts:
        if 0 <= x < 16 and 0 <= y < 16:
            px[x, y] = (*C[ch], 255) if ch != "o" else O
    return im


# ---------------------------------------------------------------- drawn in Pixeltiers' style
def grid(rows, swap=None):
    """A picture drawn by hand: one letter per pixel (see C), "." is empty. swap changes letters (for versions)."""
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = im.load()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch == ".":
                continue
            ch = (swap or {}).get(ch, ch)
            px[x, y] = (*C[ch], 255)
    return outline(im)


MACHETE = [
    "................",
    ".............WL.",
    "............WLM.",
    "...........WLLM.",
    "..........WLLMS.",
    ".........WLLMS..",
    "........WLLMS...",
    ".......WLLMS....",
    "......WLMS......",
    ".....MS.........",
    "....hH..........",
    "...mH...........",
    "..hH............",
    ".HH.............",
]
MACHETE_SERRATED = [
    "................",
    ".............WL.",
    "............WLM.",
    "...........WLLM.",
    "...........LLMS.",
    ".........WLLMS..",
    ".........LLMS...",
    ".......WLLMS....",
    ".......LMS......",
    ".....MS.........",
    "....hH..........",
    "...mH...........",
    "..hH............",
    ".HH.............",
]
KATANA = [
    "...............W",
    "..............WM",
    ".............WM.",
    "............WM..",
    "...........WM...",
    "..........WM....",
    ".........WM.....",
    "........WM......",
    "........M.......",
    "......GG........",
    ".....GKWG.......",
    ".....KWK........",
    "....KWK.........",
    "...KWK..........",
    "..kk............",
    "................",
]
PIPE = [
    "................",
    "...........LMS..",
    "..........WLMSS.",
    "..........DLMSD.",
    ".........WLMSD..",
    "........WLMS....",
    ".......WLMS.....",
    "......WLMS......",
    ".....WLMS.......",
    "....WLMS........",
    "...DLMSD........",
    "..WLMSSD........",
    "..LLMSS.........",
    "...MS...........",
]
CLUB = [
    "...........y.y..",
    ".........y.yby..",
    "..........ybbd..",
    ".........ybbd...",
    "........ybbd....",
    ".......ybCd.....",
    "......ybbd......",
    ".....ybbd.......",
    "....ybbd........",
    "...ybCd.........",
    "..ybbd..........",
    "..ybd...........",
    ".ybd............",
    ".bd.............",
]


def machete(swap=None, serrated=False):
    """A long, wide blade that widens toward the clipped tip; no guard; a dark handle with a rivet."""
    return grid(MACHETE_SERRATED if serrated else MACHETE, swap)


def katana(swap=None, cracks=None):
    """A long thin blade, a round guard (tsuba), and a handle wrapped in a criss-cross pattern."""
    im = grid(KATANA, swap)
    if cracks:      # gold lines across a dark blade (Kintsugi)
        put(im, cracks, "g")
    return im


def crowbar(shaft=("r", "R"), claw="S"):
    """The classic red crowbar: a straight bar, a hooked claw at the top that curls back, a flat chisel end."""
    im = diag([(10, list(shaft), 0), (2, [claw, claw], 0)], start=(11, 3))
    put(im, [(12, 2), (13, 2), (14, 3), (14, 4), (13, 5)], claw)        # the hook curling over
    put(im, [(12, 3), (13, 3), (13, 4)], shaft[0])
    put(im, [(12, 1)], shaft[1])
    return outline(im)


def pipe(rust=True, wire=False):
    """A thick length of steel pipe with a wider threaded fitting at each end, cut square."""
    im = grid(PIPE, {"W": "L", "L": "M", "M": "S", "S": "D", "D": "K"})
    if rust:
        put(im, [(9, 6), (6, 9), (7, 9)], "C")
    if wire:      # copper wire wound round it, and a spark at the end
        put(im, [(10, 5), (9, 6), (8, 7), (7, 8), (6, 9)], "c")
        put(im, [(9, 5), (7, 7), (5, 9)], "C")
        put(im, [(14, 0), (15, 1), (13, 0)], "e")
        im = outline(im)
    return im


def rough_club():
    """A broken length of plank: pale wood with grain, a knot, and splinters standing up from the snapped end."""
    return grid(CLUB)


# ---------------------------------------------------------------- recolours of Pixeltiers pictures
def steel_to(hue, sat, light=1.0):
    """Turns the grey steel parts (low saturation, light) toward a colour."""
    def fn(h, l, s, x, y, rgb):
        if s < 0.18 and l > 0.45:
            return (hue, l * light, sat)
        return None
    return fn


def wood_dark(h, l, s, x, y, rgb):
    if 0.02 < h < 0.15 and s > 0.2:
        return (h, l * 0.6, s * 0.8)
    return None


# ---------------------------------------------------------------- drawn along the weapon's own length
def along(fn, flip=True):
    """Draws a diagonal weapon in Pixeltiers' layout (head at the top left, handle running to the bottom right):
    u = x + y counts along the weapon from the head (0) to the handle end (about 28), v = x - y counts across it
    (minus is the lower left side, plus the upper right). fn(u, v) gives a colour letter or None. Then outlined and,
    like the pack's pictures, mirrored so the head is at the top right."""
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = im.load()
    for y in range(1, 15):
        for x in range(1, 15):
            ch = fn(x + y, x - y)
            if ch:
                px[x, y] = (*C[ch], 255)
    im = outline(im)
    return im.transpose(Image.FLIP_LEFT_RIGHT) if flip else im


def handle(u, v, a=10, b=28, cols=("n", "N", "x")):
    if a <= u <= b and -1 <= v <= 1:
        return cols[v + 1]
    return None


def splitting_maul(u, v):
    """A long yellow handle with a black grip, and a heavy head: a flat striking face on one side and a thick
    wedge that narrows to a bright edge on the other."""
    if 6 <= u <= 11:
        if -2 <= v <= 6:                               # the hammer side, flat face at the end
            if v == 6: return "F"
            return "F" if u == 6 else ("T" if u == 11 else "B")
        if -6 <= v <= -3:                              # the wedge, narrowing to its edge
            half = {-3: 3, -4: 2, -5: 1, -6: 0}[v]
            if abs(u - 8.5) <= half + 0.5:
                return "W" if v <= -5 else ("L" if u <= 8 else "M")
    if 22 <= u <= 28 and -1 <= v <= 1:
        return ("k", "K", "D")[v + 1]
    return handle(u, v, 12, 28, ("Z", "Y", "y"))


def ice_axe(u, v):
    """A climber's ice axe: a straight blue shaft with a steel spike at the foot, and a steel head with a long thin
    pick curving down on one side and a flat, wide adze on the other."""
    if 10 <= u <= 25 and v in (0, 1):
        if 19 <= u <= 23: return "k" if v else "K"     # rubber grip
        return "U" if v else "u"
    if 26 <= u <= 28 and v in (0, 1):
        return "L" if v == 0 else ("M" if u < 28 else None)
    if 6 <= u <= 9 and -1 <= v <= 2:                    # where the head meets the shaft
        return "W" if u == 6 else ("M" if u == 9 else "L")
    if v <= -2:                                         # the pick, drooping toward the handle as it goes out
        mid = 7 + max(0, (-v - 3)) * 0.6
        if abs(u - mid) <= 1.0 and v >= -8:
            return "W" if u < mid else "M"
    if 3 <= v <= 5:                                     # the adze, flaring wider at its end
        half = {3: 1, 4: 2, 5: 2}[v]
        if abs(u - 7.5) <= half + 0.5:
            return "L" if v < 5 else "W"
    return None


def tire_iron(u, v):
    """An L-shaped lug wrench: a long black bar with a flat prying end, bent at the top into a short arm that ends
    in a six-sided socket."""
    if 12 <= u <= 27 and v in (0, 1):
        if u >= 26: return "L" if v == 0 else "M"       # the flat prying end
        return "B" if v == 0 else "T"
    if 10 <= u <= 11 and -4 <= v <= 1:                  # the short arm, at a right angle
        return "F" if u == 10 else "T"
    if 8 <= u <= 13 and -8 <= v <= -5:                  # the socket
        if 10 <= u <= 11 and -7 <= v <= -6:
            return "k"
        return "L" if u <= 9 else "S"
    return None


def pipe_wrench(u, v):
    """A pipe wrench: a long red handle, a knurled adjusting ring, and a steel head with two toothed jaws
    opening to one side."""
    if 12 <= u <= 27 and -1 <= v <= 1:
        return ("R", "r", "O")[v + 1]
    if 10 <= u <= 11 and -2 <= v <= 2:                  # the knurled ring
        return "D" if (u + v) % 2 else "M"
    if 3 <= u <= 9 and -1 <= v <= 1:                    # the body of the head
        return ("S", "M", "L")[v + 1]
    if 2 <= u <= 5 and 2 <= v <= 5:                     # the hook jaw, across the top
        return "S" if u == 5 else ("W" if u == 2 else "L")
    if 7 <= u <= 9 and 2 <= v <= 4:                     # the lower jaw, teeth facing the hook
        return "S" if u == 7 else ("M" if u == 9 else "L")
    return None


RING = {(1, 1), (1, -1), (-1, 1), (-1, -1), (2, 0), (-2, 0), (0, 2), (0, -2)}


def bayonet(u, v):
    """A bayonet: a long narrow blade, a crossguard with a ring on one side (it slips over a rifle's muzzle), and a
    short black handle."""
    if 3 <= u <= 16 and v in (0, 1):
        return "W" if v == 0 else "M"
    if u == 2 and v == 0:
        return "W"
    if (u - 17, v - 5) in RING:                         # the muzzle ring
        return "L" if u - v < 12 else "S"
    if 17 <= u <= 18 and -3 <= v <= 3:                  # the crossguard
        return "L" if u == 17 else "S"
    if 19 <= u <= 25 and -1 <= v <= 1:
        return ("k", "K", "D")[v + 1] if u % 3 else "t"
    if 26 <= u <= 27 and -1 <= v <= 1:
        return "M"
    return None


CHUNK_R = {6: 2, 7: 3, 8: 3, 9: 4, 10: 4, 11: 4, 12: 3, 13: 3, 14: 1}      # a round lump
CHUNK_GAPS = {(6, 2), (9, -4), (13, 3), (14, -1), (11, 4)}


def rebar_club(u, v):
    """A length of rusty ribbed rebar with a lump of broken concrete still stuck on the end, and tape on the grip."""
    r = CHUNK_R.get(u)
    if r is not None and abs(v) <= r and (u, v) not in CHUNK_GAPS:
        if (u * 7 + v * 3) % 7 == 0: return "D"         # pits in the concrete
        light = (u - 10) * 0.8 + v * 0.6               # lit from the top left
        return "L" if light < -1.5 else ("M" if light < 1.8 else "S")
    if 3 <= u <= 5 and v in (0, 1):                     # the bar sticking out of the far side
        return "z"
    if 15 <= u <= 28 and v in (0, 1):
        if u >= 23: return "M" if v == 0 else "S"      # tape
        if u % 3 == 0: return "c" if v == 0 else "C"   # the ribs
        return "C" if v == 0 else "z"
    return None


def riot_shield():
    """A clear police riot shield seen from the front: a tall rounded rectangle with a dark frame, a lighter
    window at the top, a dark band with a white stripe, and a shine across it."""
    rows = [
        "....kkkkkkkk....",
        "...kjjjjjjjjk...",
        "..kjjjQjjjjjjk..",
        "..kjjQjjjjjjjk..",
        "..kQQqQQQQQQQk..",
        "..kQqQQQQQQQQk..",
        "..kqQQQQQQQQQk..",
        "..kQQQQQQQQQQk..",
        "..kkkkkkkkkkkk..",
        "..kkWWkWWkWWkk..",
        "..kkkkkkkkkkkk..",
        "..kQQQQQQQQQQk..",
        "..kQQQQQQQqQQk..",
        "..kQQQQQQqQQQk..",
        "...kQQQQQQQQk...",
        "....kkkkkkkk....",
    ]
    return grid(rows)


def pt_raw(name):
    return Image.open(os.path.join(PT, name + ".png")).convert("RGBA")


def weighted_bat():
    """The bat in dark walnut, black grip tape further up the handle, and a steel weight ring where the handle
    meets the barrel."""
    im = recolour(pt_raw("sportsequipment_003"), lambda h, l, s_, x, y, rgb: {
        (175, 103, 72): (120, 70, 48), (107, 63, 44): (70, 40, 30), (219, 181, 118): (176, 124, 82)}.get(rgb))
    px = im.load()
    for y in range(9, 11):
        for x in range(16):
            if px[x, y][3] and px[x, y][:3] != O[:3]:
                px[x, y] = (*C["K"], 255) if (x + y) % 2 else (*C["k"], 255)
    for x in range(16):
        if px[x, 8][3] and px[x, 8][:3] != O[:3]:
            px[x, 8] = (*C["L"], 255) if x % 2 else (*C["M"], 255)
    return im.transpose(Image.FLIP_LEFT_RIGHT)


def barbed_bat():
    """The bat with barbed wire wound round the barrel: dark wire across it, and barbs sticking out each side."""
    im = pt_raw("sportsequipment_003")
    px = im.load()
    for k in (5, 8, 11, 14):
        line = [(x, k - x) for x in range(16) if 0 <= k - x < 16 and px[x, k - x][3] and k - x <= 8]
        if not line:
            continue
        for (x, y) in line:
            if px[x, y][:3] != O[:3]:
                px[x, y] = (*C["D"], 255)
        (x0, y0), (x1, y1) = line[0], line[-1]
        for bx, by in ((x0 - 1, y0 + 1), (x1 + 1, y1 - 1)):
            if 0 <= bx < 16 and 0 <= by < 16 and not px[bx, by][3]:
                px[bx, by] = (*C["L"], 255)
    return im.transpose(Image.FLIP_LEFT_RIGHT)


def reinforced_sledge():
    """The sledgehammer with a darker head held by two steel straps, and a steel collar where the handle goes in."""
    im = pt_raw("tool_003")
    px = im.load()
    for y in range(8):
        for x in range(10):
            r, g, b, a = px[x, y]
            if not a or (r, g, b) == O[:3]:
                continue
            if x - y in (-2, 3):
                px[x, y] = (*C["k"], 255)
            elif x - y in (-1, 4):
                px[x, y] = (*C["L"], 255)
            else:
                px[x, y] = (int(r * 0.72), int(g * 0.72), int(b * 0.78), a)
    for (x, y) in ((7, 8), (8, 8), (9, 8), (8, 9), (9, 9), (10, 9)):
        if px[x, y][3] and px[x, y][:3] != O[:3]:
            px[x, y] = (*C["M"], 255) if (x + y) % 2 else (*C["L"], 255)
    return im.transpose(Image.FLIP_LEFT_RIGHT)


def build():
    out = {}
    out["combat_knife"] = pt("knife_001")
    out["honed_combat_knife"] = recolour(pt("knife_001"), steel_to(0.58, 0.35, 1.05))
    out["machete"] = machete()
    out["tempered_machete"] = machete({"L": "e", "M": "u", "S": "U"})
    out["serrated_machete"] = machete(serrated=True)
    out["katana"] = katana()
    out["tempered_katana"] = katana({"W": "e", "M": "u", "G": "U"})
    out["shadowstep_katana"] = katana({"W": "p", "M": "P", "G": "k", "K": "P", "k": "t"})
    out["kintsugi"] = katana({"W": "S", "M": "t", "G": "g", "W2": "g"}, cracks=[(12, 3), (10, 5), (11, 5)])
    out["fire_axe"] = pt("tool_007")
    out["heavy_fire_axe"] = recolour(pt("tool_007"), lambda h, l, s, x, y, rgb: (h, l * 0.8, s) if s > 0.4 else None)
    out["baseball_bat"] = pt("sportsequipment_003")
    out["weighted_baseball_bat"] = weighted_bat()
    out["barbed_wire_bat"] = barbed_bat()
    out["golf_club"] = pt("sportsequipment_005").transpose(Image.FLIP_LEFT_RIGHT)   # handle at the left, for the hand
    out["nail_bat"] = pt("weapon_005")
    out["tire_iron"] = along(tire_iron)
    out["pipe_wrench"] = along(pipe_wrench)
    out["splitting_maul"] = along(splitting_maul)
    out["ice_axe"] = along(ice_axe)
    out["bayonet"] = along(bayonet)
    out["rebar_club"] = along(rebar_club)
    out["riot_shield"] = riot_shield()
    out["brute_force"] = recolour(pt("weapon_002"), lambda h, l, s, x, y, rgb: ((0.0, l * 0.75, 0.7) if x + (15 - y) < 13 or y > 10 else (0.6, l * 0.62, 0.1)))
    out["police_baton"] = pt("weapon_003")
    out["crowbar"] = crowbar()
    out["reinforced_crowbar"] = crowbar(("K", "k"), claw="M")
    out["lead_pipe"] = pipe()
    out["live_wire_pipe"] = pipe(rust=False, wire=True)
    out["shovel"] = pt("tool_002")
    out["grave_digger"] = recolour(pt("tool_002"), lambda h, l, s, x, y, rgb: (0.75, l * 0.55, 0.18) if s < 0.25 else (h, l * 0.5, s * 0.6))
    out["sledgehammer"] = pt("tool_003")
    out["reinforced_sledgehammer"] = reinforced_sledge()
    out["chainsaw"] = pt("chainsaw")
    out["redline"] = recolour(pt("chainsaw"), lambda h, l, s, x, y, rgb: (0.99, l * 0.85, 0.75) if (0.05 < h < 0.15 and s > 0.4) or (s > 0.3 and h > 0.85) else None)
    out["pitchfork"] = Image.open(os.path.join(IP, "item181.png")).convert("RGBA")
    out["club"] = rough_club()
    return out


def held_only():
    """Weapons whose menu picture stays, but whose picture in the hand becomes that same picture (mirrored where
    the handle would otherwise be on the right)."""
    I = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "icons")
    o = {}
    for wid in ("hockey_stick", "brass_knuckles"):
        o[wid] = Image.open(os.path.join(I, wid + ".png")).convert("RGBA")
    o["garden_rake"] = Image.open(os.path.join(I, "garden_rake.png")).convert("RGBA").transpose(Image.FLIP_LEFT_RIGHT)
    return o


if __name__ == "__main__" or save is not None:
    pics = build()
    for wid, im in pics.items():
        if save is not None:
            save(im, "icons/%s.png" % wid)
            save(im, "held/%s.png" % wid)
        else:
            os.makedirs(OUT, exist_ok=True)
            im.save(os.path.join(OUT, wid + ".png"))
    for wid, im in held_only().items():
        if save is not None:
            save(im, "held/%s.png" % wid)
        else:
            im.save(os.path.join(OUT, wid + "_held.png"))
    print("melee pictures:", len(pics))
