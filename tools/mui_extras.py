"""The rest of the Modern User Interface pack (Dec 1, Daniel: "I want everything from the Modern UI to be implemented").

Cuts the pieces mui_ui.py doesn't: coins, ticks and crosses, mood faces, hearts, backpacks, small symbols (help,
gift, star, bulb, clock, book, lightning, person...), the "new" pip, the animated trash can, and the gamepad sheet's
button glyphs and controller picture. Saved to art/ui/ (and art/ui_slate/ for the few that differ by theme).
Run by import_packs.py after mui_ui.py (it passes SRC, OUT and save), or on its own:
    python3 -I tools/mui_extras.py <unzipped packs folder> art
"""
import os
import sys

from PIL import Image

if "SRC" not in globals():
    SRC, OUT = sys.argv[1], sys.argv[2]

    def save(im, rel):
        p = os.path.join(OUT, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        im.save(p)

BASE = os.path.join(SRC, "modernuserinterface-win", "16x16")
n = 0


def trim(im):
    bb = im.getbbox()
    return im.crop(bb) if bb else im


def put(im, rel):
    global n
    save(im, rel)
    n += 1


if os.path.isdir(BASE):
    s1 = Image.open(os.path.join(BASE, "Modern_UI_Style_1.png")).convert("RGBA")
    cut = lambda x, y, w=16, h=16: trim(s1.crop((x, y, x + w, y + h)))
    # symbols and pictures (same on both style sheets)
    PIECES = {
        "sym_help": (128, 0), "sym_gift": (144, 0), "sym_gift_red": (160, 0), "sym_bulb": (192, 0), "sym_box": (208, 0),
        "sym_star": (176, 16), "sym_person": (144, 128), "sym_phone": (128, 128),
        "sym_hourglass": (128, 160), "sym_brain": (144, 160), "sym_bolt": (160, 160), "sym_heart": (176, 160), "sym_drumstick": (192, 160),
        "sym_magnifier": (208, 144), "sym_clock": (224, 64), "sym_clock_small": (224, 80),
        "heart_empty": (192, 128), "heart_small": (176, 144),
        "mood_good": (144, 208), "mood_ok": (160, 208), "mood_bad": (176, 208), "mood_sad": (192, 208),
        "cross": (160, 352), "check": (160, 368), "cross_small": (176, 352), "check_small": (176, 368),
        "coin": (208, 368), "coin_s": (208, 384), "coin_c": (208, 400),
    }
    for name, (x, y) in PIECES.items():
        put(cut(x, y), "ui/%s.png" % name)
    put(cut(144, 384, 32, 32), "ui/coin_big.png")
    put(cut(208, 160, 32, 16), "ui/heart_big.png")
    put(cut(128, 176, 24, 32), "ui/sym_book.png")
    put(cut(160, 176, 24, 32), "ui/sym_gear.png")
    # backpacks: grey, teal, green, then steel, brown, red (pack sizes 24 to 48 and beyond)
    for i, (x, y) in enumerate([(132, 64), (164, 64), (196, 64), (132, 96), (164, 96), (196, 96)]):
        put(cut(x, y, 28, 32), "ui/pack_%d.png" % i)
    # the "new" pip: a small red "!"
    put(cut(352, 224, 16, 20), "ui/pip.png")
    # the animated trash can (9 frames): orange for warm, lavender for slate; saved as one strip
    for theme, gif in (("ui", 2), ("ui_slate", 6)):
        g = Image.open(os.path.join(BASE, "Animated", "Modern_UI_Button_Trash_%d.gif" % gif))
        frames = []
        for i in range(g.n_frames):
            g.seek(i)
            frames.append(g.convert("RGBA").copy())
        strip = Image.new("RGBA", (16 * len(frames), 16))
        for i, f in enumerate(frames):
            strip.alpha_composite(f, (16 * i, 0))
        put(strip, "%s/trash_anim.png" % theme)
    # gamepad: Xbox-style face buttons, start / back, the d-pad and a stick, and the controller itself
    gp = Image.open(os.path.join(BASE, "Modern_UI_Gamepad.png")).convert("RGBA")
    gcut = lambda x, y, w=16, h=16: trim(gp.crop((x, y, x + w, y + h)))
    for name, (x, y) in {"pad_a": (0, 208), "pad_b": (0, 176), "pad_x": (0, 192), "pad_y": (0, 224),
                         "pad_start": (48, 48), "pad_back": (32, 48), "pad_stick": (0, 240), "pad_bumper": (0, 80), "pad_trigger": (16, 80)}.items():
        put(gcut(x, y), "ui/%s.png" % name)
    put(gcut(0, 48, 32, 32), "ui/pad_dpad.png")
    put(gcut(144, 8, 224, 152), "ui/pad_controller.png")
print("modern ui extras: %d pieces" % n)
