# Run from turret_art.py (it shares that file's renderer and helpers). The shotgun, crossbow, flame, sentry
# and arc pylon turrets (Dec 14), adapted from Daniel's reference pictures.
# Our own game art used here: held/pump_shotgun.png, held/assault_rifle.png (both from the "Realistic
# Weapons" sheet, not LimeZu), held/crossbow.png (drawn in code) and objects/pier_barrel_0.png (LimeZu).
# LimeZu pieces from the packs: two tripods (TV studio), the rusty oil drum (tileset 56) and the tire (tileset 22).
# Everything else is drawn here.

MX = PACKS + "/Modern_Exteriors/Modern_Exteriors_RPG_Maker_MV/Tileset_%d_MV.png"
tall_legs = tight(solid(load(TV).crop((83, 26, 97, 41))))       # the spotlight's stand
cross_foot = tight(solid(load(TV).crop((64, 53, 80, 64))))      # the cross shaped foot
drum = tight(solid(load(MX % 56).crop((241, 155, 254, 175))))   # the rusty open oil drum
tire = tight(solid(load(MX % 22).crop((16, 208, 32, 224))))     # a tire lying flat
barrel = Image.open(os.path.join(ART, "objects", "pier_barrel_0.png")).convert("RGBA")

DARK, DARK_D, MET, MET_L = (68, 67, 92), (48, 48, 65), (130, 136, 160), (184, 190, 210)
SILVER, SILVER_L = (170, 178, 200), (224, 228, 238)
RUST, RUST_D, RUST_L = (150, 72, 48), (104, 48, 40), (188, 100, 60)
ORANGE, ORANGE_D = (236, 144, 49), (220, 72, 34)
YEL, YEL_D = (236, 190, 60), (170, 120, 40)
REDT, REDT_D, REDT_L = (196, 48, 48), (132, 34, 46), (240, 100, 80)


def rng(a, b, step=0.2):
    n = max(1, int(round((b - a) / step)))
    return [a + (b - a) * i / n for i in range(n + 1)]


class Model:
    def __init__(self):
        self.pts = []

    def add(self, x, y, z, c, part):
        self.pts.append((x, y, z, c(x, y, z) if callable(c) else c, part))

    def block(self, x0, x1, y0, y1, z0, z1, c, part):
        for x in rng(x0, x1):
            for y in rng(y0, y1):
                for z in rng(z0, z1):
                    if x in (x0, x1) or y in (y0, y1) or z in (z0, z1): self.add(x, y, z, c, part)

    def tube(self, x0, x1, r, zc, c, part, yc=0.0):
        """Lying along the barrel."""
        for x in rng(x0, x1):
            for y in rng(-r, r):
                for z in rng(-r, r):
                    if y * y + z * z <= r * r + 0.2: self.add(x, yc + y, zc + z, c, part)

    def post(self, xc, yc, r, z0, z1, c, part):
        """Standing up."""
        for x in rng(-r, r):
            for y in rng(-r, r):
                if x * x + y * y > r * r + 0.2: continue
                for z in rng(z0, z1): self.add(xc + x, yc + y, z, c, part)

    def disc(self, xc, zc, r, y0, y1, c, part):
        """A wheel whose axle runs across."""
        for x in rng(-r, r):
            for z in rng(-r, r):
                if x * x + z * z > r * r + 0.2: continue
                for y in rng(y0, y1): self.add(xc + x, y, zc + z, c, part)

    def line(self, a, b, c, part, n=90):
        for i in range(n + 1):
            t = i / n
            self.add(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, c, part)

    def extrude(self, pic, pu, pv, thick, part="gun", keep=None, recolour=None):
        """Our own weapon picture given some depth: seen from the side it is that picture."""
        px = pic.load()
        for v in range(pic.height):
            for u in range(pic.width):
                r, g, b, a = px[u, v]
                if a < 200 or (keep and not keep(u, v)): continue
                col = (r, g, b)
                if recolour: col = recolour(u, v, col)
                t = thick(u, v)
                for du in rng(-0.5, 0.5, 0.25):
                    for dz in rng(-0.5, 0.5, 0.25):
                        x, z = u - pu + du, pv - v + dz
                        self.add(x, t, z, col, part)
                        self.add(x, -t, z, col, part)
                        if dz in (-0.5, 0.5) or du in (-0.5, 0.5):
                            for y in rng(-t, t): self.add(x, y, z, col, part)


def held(name):
    return Image.open(os.path.join(ART, "held", name + ".png")).convert("RGBA")


def shadow(cv, rx, H):
    ImageDraw.Draw(cv).ellipse([CX - rx, H - 6, CX + rx, H - 1], fill=(40, 30, 50, 70))


def turning_sheet(H, PY, models, base, over=None, rx=8):
    """models(row) is the part that turns; base(cv) what stands still under it."""
    sheet = Image.new("RGBA", (16 * W, 3 * H))
    cache = {}
    for row in range(3):
        key, m = models(row)
        for i in range(16):
            if (key, i) not in cache: cache[(key, i)] = turned(i * math.pi / 8, m.pts, PY, H)
            cv = Image.new("RGBA", (W, H))
            shadow(cv, rx, H)
            base(cv, H)
            cv.alpha_composite(cache[(key, i)])
            if over: over(cv, H)
            sheet.alpha_composite(cv, (i * W, row * H))
    return sheet


def legs_at(cv, pic, H, dx=0):
    cv.alpha_composite(pic, (CX - pic.width // 2 + dx, H - 2 - pic.height))


# ------------------------------------------------------------ shotgun: our pump shotgun (one barrel) on a tall stand
def shotgun_model():
    m = Model()
    gun = held("pump_shotgun")
    wood = lambda u, v, c: ((168, 101, 43) if c[0] > 80 else (100, 32, 38) if c[0] > 52 else c) if u < 8 else (min(255, c[0] + 20), min(255, c[1] + 20), min(255, c[2] + 26))
    m.extrude(gun, 12, 4, lambda u, v: 1.6, keep=lambda u, v: u < 14, recolour=wood)
    m.tube(2.0, 14.0, 1.3, 2.2, lambda x, y, z: MET_L if z > 3.0 else MET if z > 1.8 else DARK_D, "gun")      # the barrel
    m.tube(2.0, 11.0, 0.9, -0.1, lambda x, y, z: MET if z > 0.2 else DARK_D, "limb")                      # shell tube under it
    m.tube(4.0, 9.0, 1.8, -0.1, lambda x, y, z: DARK_D if int(x) % 2 == 0 else (112, 108, 114), "handle")    # the pump
    m.tube(10.5, 12.0, 1.7, 2.2, (214, 180, 112), "shroud")                                               # tape wrap
    m.tube(13.4, 15.6, 1.6, 2.2, lambda x, y, z: MET_L if z > 3.0 else MET, "nose")                       # muzzle ring
    m.tube(15.2, 16.2, 0.9, 2.2, (20, 18, 24), "eye")                                                     # the bore
    for x in (-3.0, -0.6, 1.8):                                                  # spare shells on both sides
        for side in (-2.3, 2.3):
            m.block(x, x + 1.2, side - 0.4, side + 0.4, -1.8, 0.4, lambda px_, py_, z: (236, 190, 60) if z < -0.9 else (228, 52, 48), "handle")
    m.tube(-7, -3, 1.5, -3.6, lambda x, y, z: MET_L if z > -2.8 else MET, "motor")      # the motor that turns it
    m.block(-2.5, 2.5, -1.8, 1.8, -4.0, -1.6, DARK, "mount")
    m.block(-1.0, 1.0, -0.8, 0.8, -7.0, -4.0, MET, "stem")
    m.block(-7.0, -3.0, -1.6, 1.6, 3.6, 6.2, lambda x, y, z: MET_L if z > 5.8 else MET, "sensor")
    m.block(-3.0, -2.2, -0.8, 0.8, 4.2, 5.6, (255, 190, 60), "lens")
    return m


def shotgun_base(cv, H):
    legs_at(cv, tall_legs, H)
    # the scrap sheet hung on the front of the stand
    d = ImageDraw.Draw(cv)
    y0 = H - 13
    d.polygon([(CX - 3, y0), (CX + 3, y0), (CX + 4, y0 + 6), (CX - 4, y0 + 6)], fill=(150, 146, 156, 255), outline=OUTL + (255,))
    d.line([CX - 2, y0 + 1, CX + 2, y0 + 1], fill=(190, 188, 198, 255))
    for x, y, c in ((-3, 3, RUST), (-2, 3, RUST), (-2, 4, RUST_D), (2, 4, RUST), (2, 5, RUST_D), (3, 5, RUST), (0, 2, OUTL[:3]), (-3, 5, RUST_D)):
        cv.putpixel((CX + x, y0 + y), c + (255,))


# ------------------------------------------------------------ crossbow: a barrel base, the bow lies flat
def crossbow_model(loaded):
    m = Model()
    gun = held("crossbow")
    px = gun.load()
    def keep(u, v): return 6 <= v <= 10 and u <= 25
    def recolour(u, v, c):
        light = c[0] > 190 and c[1] > 140        # the bolt lying on the rail
        if light and u >= 11: return (232, 186, 120) if loaded else (88, 89, 116)
        return c
    m.extrude(gun, 13, 8, lambda u, v: 1.2 if u >= 11 else 1.6, keep=keep, recolour=recolour)
    for y in rng(-10.0, 10.0, 0.15):                       # the two limbs, sweeping back
        x = 11.0 - 6.0 * (y / 10.0) ** 2
        for dx in rng(-0.9, 0.9):
            for dz in rng(-0.8, 0.8, 0.4):
                col = (112, 108, 114) if dz > 0.2 else (68, 67, 92)
                if abs(y) > 8.6: col = (214, 120, 50)
                m.add(x + dx, y, dz + 0.4, col, "limb")
    nock = (-1.0 if loaded else 5.0, 0.0, 1.3)
    for side in (-9.6, 9.6):
        m.line((5.4, side, 0.8), nock, (222, 214, 200), "wire")
    if loaded:
        m.block(11.0, 14.0, -0.5, 0.5, 0.8, 1.6, (224, 228, 238), "head")
    m.disc(-12.0, 0.0, 3.8, -2.0, 2.0, lambda x, y, z: (70, 70, 94) if (x + 12) ** 2 + z ** 2 < 2.0 else ORANGE if z > -1.2 else ORANGE_D, "reel")
    m.line((-12.0, 0.0, 4.2), (8.0, 0.0, 3.4), (48, 48, 65), "wire")      # the drive belt over the top
    m.block(-2.0, 2.0, -2.2, 2.2, -4.5, -2.0, DARK, "mount")
    m.block(-1.2, 1.2, -1.0, 1.0, -7.0, -4.5, MET, "stem")
    return m


def crossbow_base(cv, H):
    cv.alpha_composite(barrel, (CX - barrel.width // 2, H - 1 - barrel.height))
    d = ImageDraw.Draw(cv)
    y = H - 6
    d.line([CX - 5, y, CX + 5, y], fill=YEL + (255,))             # the painted band
    d.line([CX - 5, y + 1, CX + 5, y + 1], fill=YEL_D + (255,))
    top = H - 1 - barrel.height
    d.ellipse([CX - 4, top + 1, CX + 4, top + 5], fill=DARK + (255,), outline=OUTL + (255,))      # turntable


# ------------------------------------------------------------ flame: a burner, two tanks and a red hose
def flame_model(frame_no, loaded):
    m = Model()
    m.block(-4.0, 2.0, -2.0, 2.0, -2.0, 2.0, lambda x, y, z: MET_L if z > 1.6 else MET if x > -1 else DARK, "body")
    m.tube(2.0, 10.0, 1.3, 0.6, lambda x, y, z: MET if z > 1.2 else DARK, "gun")
    m.tube(10.0, 13.5, 2.2, 0.6, lambda x, y, z: (112, 80, 112) if x > 12.6 else MET if z > 1.4 else DARK_D, "nose")
    m.block(2.0, 9.5, -1.1, 1.1, -2.6, -1.2, lambda x, y, z: DARK_D if int(x * 1.0) % 2 == 0 else SILVER, "shroud")
    for side in (-2.9, 2.9):                                                     # the two fuel tanks
        m.post(-7.0, side, 2.2, -3.0, 4.5, lambda x, y, z: REDT_L if y > side + 1.0 and z > 0 else REDT if z > -1.5 else REDT_D, "tank")
        m.post(-7.0, side, 1.0, 4.5, 6.0, SILVER, "nose")
    m.block(-8.0, -6.0, -3.0, 3.0, 0.4, 1.4, YEL, "handle")                       # the strap
    for i in range(61):                                                          # the hose to the burner
        t = i / 60
        x = -7.0 + 9.5 * t
        z = 6.0 - 5.0 * t + 4.0 * math.sin(math.pi * t)
        for dz in (0.0, 0.5):
            m.add(x, 2.6 - 1.4 * t, z + dz, (236, 44, 44), "wire")
    m.line((10.0, 0.0, -1.0), (14.0, 0.0, -0.6), MET_L, "wire")                   # the pilot pipe
    if loaded:
        flick = frame_no % 2
        m.block(14.4, 15.4 + flick, -0.5, 0.5, -0.6, 0.6 + flick, (90, 170, 255), "flame")
        m.block(14.6, 15.0, -0.3, 0.3, -0.3, 0.9 + flick, (255, 196, 70), "flame")
    m.block(-1.2, 1.2, -1.2, 1.2, -5.0, -2.0, MET, "stem")
    return m


def flame_base(cv, H):
    d = ImageDraw.Draw(cv)
    foot = H - 3
    for x in (-8, 8):                                                             # splayed legs with round pads
        d.line([CX + x // 4, H - 11, CX + x, foot], fill=OUTL + (255,), width=3)
        d.line([CX + x // 4, H - 11, CX + x, foot], fill=MET + (255,), width=1)
        d.ellipse([CX + x - 2, foot - 1, CX + x + 2, foot + 1], fill=SILVER + (255,), outline=OUTL + (255,))
    legs_at(cv, cross_foot, H)
    for y in (H - 14, H - 9):                                                     # two stacked plates
        d.rectangle([CX - 5, y, CX + 5, y + 1], fill=SILVER + (255,), outline=OUTL + (255,))
    d.rectangle([CX - 2, H - 13, CX + 2, H - 10], fill=DARK + (255,), outline=OUTL + (255,))


# ------------------------------------------------------------ sentry: our assault rifle on a LimeZu drum
def sentry_model(live):
    m = Model()
    gun = held("assault_rifle")
    def brighter(u, v, c):                       # the same rifle, lifted so it reads against the grass
        if c[0] > c[2] + 25: return (min(255, int(c[0] * 1.35)), min(255, int(c[1] * 1.35)), int(c[2] * 1.1))
        if c[0] + c[1] + c[2] < 260: return (92, 94, 120)
        return (min(255, c[0] + 40), min(255, c[1] + 40), min(255, c[2] + 46))
    m.extrude(gun, 11, 3, lambda u, v: 1.1 if u >= 18 else 1.4, keep=lambda u, v: u < 23, recolour=brighter)
    for y in (-1.9, 1.9):                                                         # the dark middle of the receiver
        for x in rng(-3.0, 6.0):
            for z in rng(-1.4, 1.2):
                col = (44, 43, 60)
                if z > 0.8: col = (68, 67, 92)
                if 0.0 <= x <= 3.2 and -0.2 <= z <= 0.6: col = (16, 14, 20)       # ejection slot
                if z < -0.6 and int(x + 3) % 3 == 0: col = (130, 136, 160)        # rivets
                m.add(x, y, z, col, "gun")
    m.tube(10.0, 13.6, 1.1, 0.6, lambda x, y, z: (68, 67, 92) if int(x) % 2 else (36, 34, 48), "shroud")      # vented barrel jacket
    m.tube(13.2, 15.6, 1.7, 0.6, lambda x, y, z: MET_L if z > 1.6 else MET if z > -0.2 else DARK, "nose")    # muzzle
    m.tube(15.0, 16.2, 0.95, 0.6, (14, 12, 18), "eye")                                                       # the hole in it
    for x in rng(-4.0, -1.0):                                                     # the ribbed guard at the back
        ribbed = int((x + 4.0) / 1.0) % 2 == 0
        for a in range(20, 161, 5):
            y, z = 2.2 * math.cos(math.radians(a)), 2.2 * math.sin(math.radians(a))
            m.add(x, y, z, MET_L if ribbed else (168, 190, 70), "shroud")
    m.disc(3.0, -3.4, 2.4, 1.0, 2.8, lambda x, y, z: SILVER_L if (x - 3) ** 2 + (z + 3.4) ** 2 < 1.2 else (132, 150, 96), "drum")
    m.block(-0.8, 0.8, -0.8, 0.8, 2.6, 4.6, DARK_D, "stem")
    m.tube(-3.0, 2.0, 1.8, 6.2, lambda x, y, z: SILVER_L if z > 7.2 else SILVER if z > 5.6 else MET, "sensor")      # the seeing eye
    m.block(2.0, 2.8, -1.2, 1.2, 5.2, 7.2, DARK_D, "lens")
    m.block(2.8, 3.2, -0.6, 0.6, 5.8, 6.8, RED if live else (90, 40, 50), "eye")
    for a in range(0, 360, 5):                                                    # the D handle at the back
        x, z = -15.0 + 2.6 * math.cos(math.radians(a)), 0.6 + 2.8 * math.sin(math.radians(a))
        for y in rng(-0.7, 0.7, 0.35):
            m.add(x, y, z, (60, 120, 200) if x < -16.6 else REDT, "handle")
    m.block(-13.0, -11.0, -0.7, 0.7, 0.0, 1.4, REDT, "handle")
    m.block(-2.0, 2.0, -2.0, 2.0, -4.6, -2.2, lambda x, y, z: MET_L if z > -2.8 else MET, "mount")
    m.block(-1.0, 1.0, -1.0, 1.0, -7.0, -4.6, MET, "stem")
    return m


def sentry_base(cv, H):
    # the drum, a few rows taken out of its middle so the gun does not sit too high
    short = Image.new("RGBA", (drum.width, 16))
    short.alpha_composite(drum.crop((0, 0, drum.width, 9)), (0, 0))
    short.alpha_composite(drum.crop((0, drum.height - 7, drum.width, drum.height)), (0, 9))
    cv.alpha_composite(short, (CX - short.width // 2, H - 1 - short.height))


# ------------------------------------------------------------ arc pylon: homemade, tires, a post and a copper coil
PYLON_H = 48
BALL = (CX, 8)
TIPS = ((CX - 11, 22), (CX + 11, 22))
WOOD, WOOD_L, WOOD_D = (172, 122, 90), (204, 154, 112), (122, 80, 66)
COP, COP_L, COP_D = (214, 122, 62), (250, 178, 108), (146, 74, 48)


def bolt_line(cv, a, b, seed, glow=True):
    side = -1 if b[0] < a[0] else 1
    bow = (b[0] + side * 2, a[1] + 1)                   # out and round, clear of the coil
    pts = [a]
    n = 9
    for i in range(1, n):
        t = i / n
        x = (1 - t) ** 2 * a[0] + 2 * t * (1 - t) * bow[0] + t * t * b[0]
        y = (1 - t) ** 2 * a[1] + 2 * t * (1 - t) * bow[1] + t * t * b[1]
        j = ((seed * 37 + i * 53) % 5) - 2
        pts.append((round(x + j * (1 if i % 2 else -0.5)), round(y + ((seed + i) % 3 - 1))))
    pts.append(b)
    d = ImageDraw.Draw(cv)
    if glow: d.line(pts, fill=(80, 170, 255, 110), width=3)
    d.line(pts, fill=(215, 250, 255, 255), width=1)


def plank(d, x0, y0, x1, y1):
    d.rectangle([x0, y0, x1, y1], fill=WOOD + (255,), outline=OUTL + (255,))
    d.line([x0 + 1, y0 + 1, x1 - 1, y0 + 1], fill=WOOD_L + (255,))


def pylon_frame(step, live):
    H = PYLON_H
    cv = Image.new("RGBA", (W, H))
    shadow(cv, 13, H)
    tx0 = CX - tire.width // 2
    cv.alpha_composite(tire, (tx0, H - 1 - tire.height))                          # two tires stacked
    cv.alpha_composite(tire, (tx0, H - 6 - tire.height))
    d = ImageDraw.Draw(cv)
    d.rectangle([CX - 2, BALL[1] + 3, CX + 2, H - 15], fill=WOOD + (255,), outline=OUTL + (255,))   # the post
    d.line([CX - 1, BALL[1] + 4, CX - 1, H - 16], fill=WOOD_L + (255,))
    d.line([CX + 1, BALL[1] + 4, CX + 1, H - 16], fill=WOOD_D + (255,))
    # copper wire wound round and round by hand, not quite evenly
    top, bot = 14, 27
    for n, y in enumerate(range(top, bot, 2)):
        half = 4 + (1 if n % 3 == 1 else 0) + (1 if n >= 4 else 0)
        d.line([CX - half - 1, y, CX + half + 1, y + 1], fill=OUTL + (255,), width=3)
        d.line([CX - half, y, CX + half, y + 1], fill=COP + (255,), width=1)
        d.line([CX - half + 1, y, CX - 1, y], fill=COP_L + (255,))
        cv.putpixel((CX + half, y + 1), COP_D + (255,))
    d.line([CX + 6, bot - 2, CX + 8, bot + 3, CX + 3, bot + 6], fill=COP + (255,))     # the loose end
    # a plank nailed across, a bent bar at each end with a glass insulator
    plank(d, CX - 12, 31, CX + 12, 34)
    for x in (CX - 10, CX - 2, CX + 2, CX + 10):
        cv.putpixel((x, 32), OUTL + (255,))
    for side, (tx, ty) in zip((-1, 1), TIPS):
        d.line([tx, 31, tx + side, 27, tx, ty + 1], fill=OUTL + (255,), width=3)
        d.line([tx, 31, tx + side, 27, tx, ty + 1], fill=(150, 130, 124, 255), width=1)
        d.rectangle([tx - 2, ty, tx + 2, ty + 3], fill=(120, 196, 210, 255), outline=OUTL + (255,))
        cv.putpixel((tx - 1, ty + 1), (220, 248, 250, 255))
    # the ball on top: two halves of a dented pot taped together
    d.ellipse([CX - 5, BALL[1] - 4, CX + 5, BALL[1] + 4], fill=(150, 150, 166, 255), outline=OUTL + (255,))
    d.ellipse([CX - 3, BALL[1] - 3, CX, BALL[1] - 1], fill=(214, 216, 228, 255))
    d.rectangle([CX - 4, BALL[1], CX + 4, BALL[1] + 1], fill=(184, 176, 172, 255))
    for x, y in ((CX + 2, BALL[1] - 2), (CX + 3, BALL[1] - 1), (CX + 2, BALL[1] + 2)):
        cv.putpixel((x, y), RUST + (255,))
    # the car battery that feeds it, with its two leads
    batt = car_battery()
    bx, by = 2, H - 2 - batt.height
    d.line([bx + 3, by + 1, bx + 5, by - 4, CX - 5, bot + 2, CX - 3, bot - 1], fill=(236, 44, 44, 255))
    d.line([bx + 8, by + 1, bx + 10, by - 1, CX - 4, H - 14], fill=(32, 30, 40, 255))
    cv.alpha_composite(batt, (bx, by))
    if live:
        k = step % 4
        bolt_line(cv, BALL, TIPS[k % 2], k + 1)
        if k >= 2: bolt_line(cv, BALL, TIPS[(k + 1) % 2], k + 5, glow=False)
        d = ImageDraw.Draw(cv)
        d.ellipse([CX - 6, BALL[1] - 5, CX + 6, BALL[1] + 5], outline=(120, 200, 255, 120 if k % 2 else 200))
        for tx, ty in TIPS:
            cv.putpixel((tx, ty), (150, 235, 255, 255))
    return cv


def pylon_sheet():
    sheet = Image.new("RGBA", (16 * W, 3 * PYLON_H))
    for row in range(3):
        for i in range(16):
            sheet.alpha_composite(pylon_frame(i, row < 2), (i * W, row * PYLON_H))
    return sheet


# ------------------------------------------------------------ write them all
def save(name, sheet):
    sheet.save(os.path.join(ART, "objects", name + "_scan.png"))


save("nail_turret", nail_sheet())
m_shot = shotgun_model()
save("shotgun_turret", turning_sheet(40, 19, lambda row: (0, m_shot), shotgun_base))
m_bow = [crossbow_model(True), crossbow_model(False)]
save("crossbow_turret", turning_sheet(40, 20, lambda row: (int(row == 2), m_bow[int(row == 2)]), crossbow_base))
m_fl = [flame_model(0, True), flame_model(1, True), flame_model(0, False)]
save("flame_turret", turning_sheet(40, 19, lambda row: (row, m_fl[row]), flame_base, rx=10))
m_se = [sentry_model(True), sentry_model(False)]
save("sentry_turret", turning_sheet(40, 20, lambda row: (int(row == 2), m_se[int(row == 2)]), sentry_base, rx=10))
save("arc_pylon", pylon_sheet())
