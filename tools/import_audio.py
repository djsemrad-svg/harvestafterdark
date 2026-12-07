"""Daniel's music, ambience and sound effect uploads (Nov 22) -> res://audio/.
python3 tools/import_audio.py <folder with the zips and wavs> <project root>

music/<slug>.ogg     the Mystery 1-2, Action 1-2 and Adventure 1-2 tracks, leaving out the sci-fi ones (cyber, mech,
                     space, synthwave), each brought to the same loudness (-16 LUFS) with a fixed gain so the
                     dynamics stay as written. Which track plays where is in scripts/autoload/soundscape.gd.
ambience/<slug>.ogg  the 18 Ambiance_* loops at -24 LUFS (they sit under the music), fixed gain so loops stay seamless.
sfx/<slug>.ogg       the Home Sound Effects the game uses, mono, peaks at -3 dB.
"""
import glob
import os
import re
import subprocess
import sys
import tempfile
import zipfile

SRC, ROOT = sys.argv[1], sys.argv[2]
OUT = os.path.join(ROOT, "audio")

# file name in the packs -> slug (None = left out: sci-fi)
MUSIC = {
    "Battle Encounter": "battle_encounter", "BossBattle": "boss_battle", "Long Preparation": "long_preparation",
    "Magic Fx 7": "magic_fx_7", "jump_run_duck": "jump_run_duck",
    "Bipedal Mech": None, "Mega Bot Bay": None, "Mega-bot-pipes-forest": None, "mega-bot-pipes under": None,
    "cyber_runner": None, "cyberpunk-street": None,
    "Nesquence": "nesquence", "NeverEndingRace": "never_ending_race", "Warped Caves": "warped_caves",
    "moonlight": "moonlight", "outrunner": "outrunner",
    "Space Rider": None, "space-marine-theme": None, "space-ray": None, "spaceship shooter ": None,
    "warped vehicles": None, "warped-shooting-fx": None,
    "Going Up": "going_up", "arcade": "arcade", "dark-happy-world": "dark_happy_world", "exploration": "exploration",
    "fantasy Dragon": "fantasy_dragon", "happywalking": "happy_walking", "hurry_up_and_run": "hurry_up_and_run",
    "chibi-robot-b": None,
    "Hurt_and_heart": "hurt_and_heart", "Maniac": "maniac", "joyful": "joyful", "magic cliffs": "magic_cliffs",
    "summer nights": "summer_nights", "up_and_right": "up_and_right", "world wanderer": "world_wanderer",
    "megabot": None, "synthwave-palms": None,
    "Dark Ambient 1": "dark_ambient_1", "Dark Ambient 2": "dark_ambient_2", "Dark Ambient 3": "dark_ambient_3",
    "Distalgia": "distalgia", "anxiety": "anxiety", "dark dungeon": "dark_dungeon", "expansion": "expansion",
    "industrial": "industrial", "cyber city 2-b": None, "cyberpunk city 2": None, "dark space": None,
    "Last Journey": "last_journey", "Lost_in_thought": "lost_in_thought", "Magic Fx 6": "magic_fx_6",
    "into_the_woods": "into_the_woods", "lost_and_notfound": "lost_and_notfound", "mystery": "mystery",
    "mystic-forest": "mystic_forest", "neon-alley": None,
}
SFX = {
    "Pulling drawer": "drawer", "Pulling Drawe": "drawer_long", "Zipper": "zipper", "Turning pages": "pages",
    "Writing": "writing", "Pouring Water": "pour", "Boiling": "boiling", "Fork Drop": "drop", "Chair dragging": "drag",
    "Sink water drop": "drip", "Turning liquid": "slosh", "Cutlery drop": "cutlery", "Knife drop": "knife_drop",
    "Footsteps": "footsteps", "Drawing fast": "sketch",
}


def loudness(path):
    r = subprocess.run(["ffmpeg", "-nostdin", "-hide_banner", "-nostats", "-i", path, "-af", "ebur128", "-f", "null", "-"],
                       capture_output=True, text=True)
    m = re.findall(r"I:\s+(-?[\d.]+) LUFS", r.stderr)
    return float(m[-1]) if m else -16.0


def encode(src, dst, target, q, mono=False, peak_only=False):
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    if peak_only:
        r = subprocess.run(["ffmpeg", "-nostdin", "-hide_banner", "-i", src, "-af", "volumedetect", "-f", "null", "-"], capture_output=True, text=True)
        mx = float(re.findall(r"max_volume: (-?[\d.]+) dB", r.stderr)[0])
        gain = -3.0 - mx
    else:
        gain = target - loudness(src)
    af = "volume=%.2fdB,alimiter=limit=0.95:level=false" % gain
    cmd = ["ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error", "-y", "-i", src, "-af", af, "-c:a", "libvorbis", "-q:a", str(q)]
    if mono:
        cmd += ["-ac", "1"]
    subprocess.run(cmd + ["-ar", "44100", dst], check=True)


# the first ambience batch (Ambiance_<Name>_Loop); later batches are chosen one take at a time below
FIRST_AMB = {"rain_calm", "rain_strong", "wind_calm", "wind_forest", "forest_birds", "cicadas", "night", "river_moderate",
             "stream_calm", "waterfall_calm", "waterfall_strong", "firecamp_small", "firecamp_medium", "fire_big",
             "cave_drips", "cave_dark", "cave_deep", "sea"}

tmp = tempfile.mkdtemp()
for z in glob.glob(os.path.join(SRC, "*.zip")):
    if re.search(r"(ACTION_PACK|Adventure_pack|adventure_pack|Mystery|Home_Sound)", os.path.basename(z)):
        with zipfile.ZipFile(z) as zf:
            zf.extractall(os.path.join(tmp, os.path.basename(z)))
n = 0
for f in glob.glob(os.path.join(tmp, "**", "*.ogg"), recursive=True):
    name = os.path.splitext(os.path.basename(f))[0]
    if name.startswith("._") or name not in MUSIC or MUSIC[name] is None:
        continue
    encode(f, os.path.join(OUT, "music", MUSIC[name] + ".ogg"), -16.0, 2)
    n += 1
for f in glob.glob(os.path.join(tmp, "**", "*.wav"), recursive=True):
    name = os.path.splitext(os.path.basename(f))[0]
    if name in SFX:
        encode(f, os.path.join(OUT, "sfx", SFX[name] + ".ogg"), 0, 3, mono=True, peak_only=True)
        n += 1
for f in glob.glob(os.path.join(SRC, "*Ambiance_*.wav")):
    m = re.search(r"Ambiance_(.+?)_Loop", os.path.basename(f))
    slug = m.group(1).lower() if m else ""
    if slug not in FIRST_AMB:      # the later batches are picked by name below
        continue
    encode(f, os.path.join(OUT, "ambience", slug + ".ogg"), -24.0, 1)
    n += 1
print("audio files:", n)

# ---- Dec 7: Daniel's second batch (NOX Sound samples and snow footsteps), loose .wav files in SRC
# ambience loops: (file name part, slug)
AMB2 = [("Ambiance_Nature_Meadow_Birds_Flies_Calm", "meadow"), ("Ambiance_Nature_Rain_Calm_Leaves", "rain_leaves"),
        ("Atmosphere_Drone_Hum_Eerie", "drone_eerie"), ("Atmosphere_Scifi_Bunker", "bunker")]
for part, slug in AMB2:
    for f in sorted(glob.glob(os.path.join(SRC, "*%s_Loop*.wav" % part)))[:1]:
        encode(f, os.path.join(OUT, "ambience", slug + ".ogg"), -24.0, 1)
        n += 1
# one-shot sounds
SFX2 = [("Backpack_Medium_Polyester_Drop", "bag_drop"), ("Backpack_Small_Polyester_PickUp", "bag_pickup"),
        ("Household_Closet_Key_Insertion", "key_unlock"), ("Household_Door_Wood_Open", "door_open")]
for part, slug in SFX2:
    for f in glob.glob(os.path.join(SRC, "*%s*.wav" % part))[:1]:
        encode(f, os.path.join(OUT, "sfx", slug + ".ogg"), 0, 3, mono=True, peak_only=True)
        n += 1
# the cloth recordings hold several takes in a row: the first three, cut at the quiet gaps
TAKES = {"Cloth_Coat_PickUp": ("cloth_on", [(0.0, 0.62), (1.40, 1.92), (2.54, 3.12)]),
         "Cloth_Winter_Coat_Throw_Moderate": ("cloth_off", [(0.0, 0.60), (1.74, 2.24), (3.40, 3.88)])}
for part, (slug, cuts) in TAKES.items():
    for f in glob.glob(os.path.join(SRC, "*%s*.wav" % part))[:1]:
        for i, (a, b) in enumerate(cuts):
            cut = os.path.join(tmp, "%s_%d.wav" % (slug, i))
            subprocess.run(["ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error", "-y", "-ss", str(a), "-to", str(b), "-i", f,
                            "-af", "afade=t=out:st=%.2f:d=0.06" % max(0.0, b - a - 0.06), cut], check=True)
            encode(cut, os.path.join(OUT, "sfx", "%s_%d.ogg" % (slug, i)), 0, 3, mono=True, peak_only=True)
            n += 1
# footsteps: Footsteps_<Surface>_[Hard_](Walk|Run)_NN -> step_<surface>[_hard]_(walk|run)_NN (snow, tile so far).
# The game uses whatever sets exist for the ground under you (World._footstep, Sfx.step).
for f in glob.glob(os.path.join(SRC, "*Footsteps_*.wav")):
    base = os.path.basename(f)
    # two packs name theirs differently
    base = re.sub(r"Footsteps_Walk_Grass_Mono_", "Footsteps_Grass_Walk_", base)
    base = re.sub(r"Footsteps_Grass_Tall_Movement_", "Footsteps_Tallgrass_Walk_", base)
    m = re.search(r"Footsteps_([A-Za-z]+?)(V\d)?_(Hard_)?(Walk|Run)_(\d+)", base)
    if not m:
        continue
    num = int(m.group(5)) + (100 * int(m.group(2)[1:]) if m.group(2) else 0)      # WaterV1 / WaterV2: one set, numbered apart
    slug = "step_%s%s_%s_%02d" % (m.group(1).lower(), "_hard" if m.group(3) else "", m.group(4).lower(), num)
    encode(f, os.path.join(OUT, "sfx", slug + ".ogg"), 0, 3, mono=True, peak_only=True)
    n += 1
print("audio files (with the Dec 7 batch):", n)

# ---- Dec 7 (later the same morning): coast, waterfalls, hot springs and electrical hums. One take of each.
AMB3 = [("Ambiance_Ocean_Praia_dos_Moinhos_Loop_Stereo_01", "ocean_shore", False),
        ("Ambiance_Sea_Strong_Vik_Close_Loop_Stereo_01", "sea_storm", False),
        ("Ambiance_Waterfall_Big_Sk_gafoss_Far_Loop_Stereo_01", "waterfall_far", False),
        ("Ambiance_Hot_Spring_Furnas_Caldeiras_Loop_Stereo_01", "acid_hiss", False),
        ("Ambiance_Stream_Moderate_Skaftafell_Loop_Stereo_01", "river_bank", False),
        ("Electromagnetic_Neon_Light_Loop_Mono_Elektrousi_01", "neon_hum", True),
        ("Electromagnetic_Computer_Idle_Loop_Mono_Elektrousi_01", "computer_hum", True),
        ("Electromagnetic_Electric_Box_Loop_Mono_Elektrousi_01", "power_hum", True)]
for part, slug, mono in AMB3:
    for f in sorted(glob.glob(os.path.join(SRC, "*%s.wav" % part)))[:1]:
        encode(f, os.path.join(OUT, "ambience", slug + ".ogg"), -24.0, 1, mono=mono)
        n += 1
for part, slug in [("Electromagnetic_Nuc_On_Mono_Elektrousi", "power_on")]:
    for f in sorted(glob.glob(os.path.join(SRC, "*%s.wav" % part)))[:1]:
        encode(f, os.path.join(OUT, "sfx", slug + ".ogg"), 0, 3, mono=True, peak_only=True)
        n += 1
print("audio files (with the later Dec 7 sounds):", n)

# ---- Dec 7: voices (Voice_<Male|Female>_<V1|V2>_<What>...), up to 8 takes per kind and voice:
# voice_<m1|m2|f1|f2>_<kind>_NN. Kinds: hit, pain, attack, effort, gasp, shocked, frozen, cough.
VOICE_KINDS = [("hit", ["Hit_Short", "Hit"]), ("pain", ["Pain"]), ("attack", ["Attack_Short", "Attack"]),
               ("effort", ["Effort"]), ("gasp", ["Breath_Gasp"]), ("shocked", ["Breath_Shocked"]),
               ("frozen", ["Breath_Frozen_Sequence", "Breath_Frozen"]), ("cough", ["Cough_Multiple"])]
nv = 0
for sex, letter in [("Male", "m"), ("Female", "f")]:
    for v in ["1", "2"]:
        for kind, parts in VOICE_KINDS:
            got = []
            for part in parts:
                rx = re.compile(r"Voice_%s_V%s_%s_Mono(_\d+)?\.wav$" % (sex, v, part))
                seen = set()
                for f in sorted(glob.glob(os.path.join(SRC, "*Voice_%s_V%s_%s_Mono*.wav" % (sex, v, part)))):
                    m = rx.search(os.path.basename(f))
                    if not m or m.group(0) in seen: continue
                    seen.add(m.group(0)); got.append(f)
                if len(got) >= 8: break
            for i, f in enumerate(got[:8]):
                encode(f, os.path.join(OUT, "sfx", "voice_%s%s_%s_%02d.ogg" % (letter, v, kind, i + 1)), 0, 3, mono=True, peak_only=True)
                nv += 1
print("voice files:", nv)

# ---- Dec 7: ZOMBIE VOICES Free Starter Pack (unpacked folder in SRC, or ZV=<folder>): the clean "Cinematic" takes
# (the "Retro" folder has the same sounds lo-fi). zvoice_<idle|walk|chase|attack|hurt|dead>_NN
ZV = os.environ.get("ZV", SRC)
nz = 0
for f in sorted(glob.glob(os.path.join(ZV, "**", "Cinematic*", "*", "zombie_*_dry.wav"), recursive=True)):
    m = re.search(r"zombie_([a-z]+)_(\d+)_dry\.wav$", os.path.basename(f))
    if not m: continue
    encode(f, os.path.join(OUT, "sfx", "zvoice_%s_%s.ogg" % (m.group(1), m.group(2))), 0, 3, mono=True, peak_only=True)
    nz += 1
print("zombie voices:", nz)

# ---- Dec 7 (afternoon): Daniel's own tracks, named for where they play (TITLE_SCREEN, SUMMER_1, ...). Short loops
# made to repeat; levelled to -16 LUFS like the rest, quality 4 (the uploads are 500 kbps). audio/music/<name>.ogg
ns = 0
for f in sorted(glob.glob(os.path.join(SRC, "*.ogg"))):
    m = re.search(r"(TITLE_SCREEN|SUMMER_\d|FALL_\d|WINTER_\d|SPRING_\d|TOWN_\d|MINE_\d|SHOPPING_\d|OCEAN_\d)\.ogg$", os.path.basename(f))
    if not m: continue
    encode(f, os.path.join(OUT, "music", m.group(1).lower() + ".ogg"), -16.0, 4)
    ns += 1
print("Daniel's tracks:", ns)

# ---- Dec 7: Daniel's cassette button click (Lofi_Click_02_Cassette_Button) for menus and buttons
for f in sorted(glob.glob(os.path.join(SRC, "*Lofi_Click_02_Cassette_Button*.ogg")))[:1]:
    encode(f, os.path.join(OUT, "sfx", "ui_click.ogg"), 0, 4, mono=True, peak_only=True)
    print("ui click: 1")
