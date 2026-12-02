# The ham radio in the farmhouse (Dec 2) and the radio's supply cache. Drawn here in the LimeZu style (dark outline,
# light from the top left); run last by import_packs.py (needs OUT and save), or on its own:
#   python3 tools/radio_art.py art
import os, sys
from PIL import Image

try:
    OUT
except NameError:
    OUT = sys.argv[1] if len(sys.argv) > 1 else "art"
    def save(im, rel):
        p = os.path.join(OUT, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        im.save(p)

W, H = 16, 26
LINE = (38, 30, 26, 255)

def rect(px, x0, y0, x1, y1, c):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            px[x, y] = c

def outline(im):
    """A dark outline round everything drawn, like the pack's furniture."""
    px = im.load()
    w, h = im.size
    edge = []
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 0 and any(0 <= x + a < w and 0 <= y + b < h and px[x + a, y + b][3] and px[x + a, y + b] != LINE
                                        for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                edge.append((x, y))
    for x, y in edge:
        px[x, y] = LINE

def radio_frame(lamp):
    """lamp: None (no news), or the colour of the little light on the front panel."""
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    # the little desk: top, front apron and two legs
    WOOD = [(150, 96, 58, 255), (128, 80, 48, 255), (104, 64, 40, 255), (176, 118, 72, 255)]
    rect(px, 1, 16, 14, 17, WOOD[0])
    rect(px, 1, 16, 14, 16, WOOD[3])            # lit top edge
    rect(px, 1, 18, 14, 19, WOOD[1])
    rect(px, 2, 20, 3, 24, WOOD[2]); rect(px, 12, 20, 13, 24, WOOD[2])
    px[2, 20] = WOOD[1]; px[12, 20] = WOOD[1]
    rect(px, 6, 19, 9, 19, WOOD[2])             # a drawer pull line
    px[7, 18] = (200, 170, 110, 255); px[8, 18] = (200, 170, 110, 255)
    # the radio set: an olive steel case
    CASE = (70, 78, 62, 255); CASE_L = (98, 108, 86, 255); CASE_D = (50, 56, 44, 255)
    rect(px, 2, 7, 12, 15, CASE)
    rect(px, 2, 7, 12, 7, CASE_L); rect(px, 2, 7, 2, 15, CASE_L)
    rect(px, 12, 8, 12, 15, CASE_D); rect(px, 3, 15, 12, 15, CASE_D)
    # front panel
    PANEL = (124, 132, 112, 255)
    rect(px, 3, 9, 11, 14, PANEL)
    # the big tuning dial (cream, with a red needle)
    DIAL = (226, 214, 170, 255); DIAL_D = (186, 172, 128, 255)
    for x, y in ((4, 10), (5, 10), (6, 10), (4, 11), (5, 11), (6, 11), (4, 12), (5, 12), (6, 12)):
        px[x, y] = DIAL
    px[4, 12] = DIAL_D; px[6, 12] = DIAL_D
    px[5, 11] = (196, 52, 40, 255); px[6, 10] = (196, 52, 40, 255)
    # signal meter (amber window) and two knobs
    rect(px, 8, 10, 10, 10, (232, 176, 64, 255))
    px[9, 10] = (60, 40, 20, 255)
    px[8, 12] = (40, 40, 40, 255); px[10, 12] = (40, 40, 40, 255)
    px[8, 13] = (90, 90, 90, 255); px[10, 13] = (90, 90, 90, 255)
    # speaker grille dots
    for x in (4, 6):
        px[x, 14] = CASE_D
    # the news light, top left of the panel
    px[3, 9] = lamp if lamp else (70, 120, 70, 255)
    # the hand microphone on its hook, right of the set
    MIC = (78, 78, 86, 255)
    rect(px, 13, 11, 14, 13, MIC); px[13, 11] = (90, 90, 96, 255)
    px[14, 14] = MIC; px[14, 15] = MIC                 # its curly cord down to the desk
    # the antenna: a thin whip from the top right of the case, a ball on top
    for y in range(1, 7):
        px[11, y] = (176, 180, 186, 255)
    px[11, 0] = (220, 220, 226, 255)
    px[10, 0] = (150, 150, 156, 255)
    outline(im)
    # lights stay bright after the outline
    px = im.load()
    if lamp: px[3, 9] = lamp
    return im

save(radio_frame(None), "objects/ham_radio.png")
save(radio_frame((236, 60, 48, 255)), "objects/ham_radio_news.png")

# the supply cache the radio points you to: the military supply crate with a little red flag tied on
src = os.path.join(OUT, "objects", "supply_crate.png")
if os.path.exists(src):
    base = Image.open(src).convert("RGBA")
    w, h = base.size
    im = Image.new("RGBA", (w, h + 6), (0, 0, 0, 0))
    im.alpha_composite(base, (0, 6))
    px = im.load()
    # find the crate's top row in the middle
    top = next((y for y in range(h + 6) if px[w // 2, y][3]), 6)
    pole_x = w - 4
    for y in range(max(0, top - 6), top + 1):
        px[pole_x, y] = (190, 190, 196, 255)
    for y in range(max(0, top - 6), max(0, top - 6) + 3):
        for x in range(pole_x - 3, pole_x):
            px[x, y] = (214, 52, 44, 255)
    save(im, "objects/radio_cache.png")
print("radio art: ham_radio, ham_radio_news, radio_cache")
