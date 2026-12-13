"""Frostback Highlands (Dec 13): three name boards for the camp office picture (LimeZu's Ranger Station mobile home,
already used by Cedar Hollow's Camp Office): the Ranger Station, the Weather Station and Relay Station 7 are each
their own building kind (hl_ranger, hl_weather, hl_relay) so each can carry its own sign. Run after hollow_art.py:
    python3 tools/highlands_art.py art
Copies buildings/hc_office.png and its index.json entry."""
import json, os, shutil, sys
OUT = sys.argv[1] if len(sys.argv) > 1 else "art"
src = os.path.join(OUT, "buildings", "hc_office.png")
p = os.path.join(OUT, "buildings", "index.json")
idx = json.load(open(p))
n = 0
for k in ["hl_ranger", "hl_weather", "hl_relay", "hl_armory"]:
    shutil.copyfile(src, os.path.join(OUT, "buildings", k + ".png"))
    idx[k] = dict(idx["hc_office"])
    n += 1
json.dump(idx, open(p, "w"), indent=1, sort_keys=True)
print("highlands name boards:", n)
