# Dec 2: picks a Pixeltiers "Modern RPG" icon for game items where the pack does them better. Each item names one
# or more shapes ("S<n>", a group of same-shaped pictures in different colours, numbered by /tmp/pt/clusters.json)
# or an exact file; for shapes, the colour closest to the item's current icon is chosen.
# Run once to write tools/pixeltiers_map.json (item id -> pack file); tools/pixeltiers_icons.py copies them in.
#   python3 tools/pixeltiers_match.py <pack dir> <current icons dir> <clusters.json>
import json, os, sys
from PIL import Image
PACK, CUR, CL = sys.argv[1], sys.argv[2], sys.argv[3]
cl = json.load(open(CL))
SPEC = {
	# medical
	"med_kit": "file:meds and drugs/firstaid_001.png", "surgery_kit": "S112", "bandage": "S114", "sterile_bandage": "S113", "suture_kit": "S116",
	"painkillers": "S117", "antibiotics": "S119", "vitamins": "S118", "iodine_tablets": "S120", "antiseptic": "S118",
	"adrenaline_shot": "S121", "antiviral": "S121", "infected_sample": "file:meds and drugs/vial_004.png", "serum_sample": "file:meds and drugs/vial_005.png",
	# food and drink
	"canned_soup": "file:food and drinks/can_016.png", "canned_peaches": "file:food and drinks/can_017.png", "canned_meat": "file:food and drinks/can_018.png",
	"canned_tuna": "file:food and drinks/can_019.png", "canned_beans": "file:food and drinks/can_013.png", 
	"old_can": "file:food and drinks/can_005.png", "soda": "file:food and drinks/can_003.png", "energy_drink": "file:food and drinks/can_001.png",
	"water_bottle": "file:food and drinks/bottle_011.png", "dirty_water": "file:food and drinks/bottle_003.png", "empty_bottle": "file:food and drinks/bottle_004.png",
	"glass_bottle": "file:food and drinks/bottle_013.png",
	# gadgets, junk, bags
	"flashlight": "S11", "binoculars": "S124", "toolbox": "S221", "dead_battery": "S7", "broken_umbrella": "S171", "plastic_bag": "S162",
	"hiking_pack": "file:bags, backpacks and suitcases/backpack_001.png", "military_rucksack": "file:bags, backpacks and suitcases/backpack_002.png",
	"satchel": "file:bags, backpacks and suitcases/dufflebag.png",
	# papers, books and finds
	"letter": "S147", "sealed_letter": "S147", "sheriff_page": "S154", "conspiracy_note": "S153", "diary_page": "S153", "lab_keycard": "S146",
	"leather_journal": "S127", "field_guide": "S127", "smith_notes": "S127", "journal_half": "S127", "journal_half_a": "S127", "journal_half_b": "S127",
	"blueprint_roll": "S126", "old_banknote": "S138", "bronze_medal": "S150", "silver_medal": "S150", "gold_medal": "S150",
	"handheld_game": "S16", "vhs_tape": "S21", "compact_disc": "S20", "memory_stick": "S9",
	# ammunition
	"buckshot": "S53", "ammo_9mm": "S57", "ammo_45acp": "S56", "ammo_22lr": "S58", "ammo_3030": "S54", "ammo_308": "S55",
	# melee weapons that were still drawn in code
	"golf_club": "S211", "police_baton": "S224", "brass_knuckles": "S223", "hockey_stick": "S210", "pipe_wrench": "S217",
	# hats and masks
	"hard_hat": "S75", "padded_hard_hat": "S75", "motorcycle_helmet": "S81", "tinted_motorcycle_helmet": "S81", "football_helmet": "S83",
	"riot_helmet": "S82", "reinforced_riot_helmet": "S82", "cowboy_hat": "S76", 
	"gas_mask": "S108", "filtered_gas_mask": "S109",
	# tops
	"t_shirt": "S178|S179", "band_tee": "S178|S179", "hawaiian_shirt": "S187", "hoodie": "S189", "padded_hoodie": "S189", 
	"leather_jacket": "S91|S92", "lined_leather_jacket": "S91|S92", "bikers_kutte": "S96", "tuxedo_jacket": "S93",
	"lab_coat": "S95", "police_vest": "S183|S184", "reinforced_police_vest": "S183|S184",
	# trousers
	"running_shorts": "S172", "jeans": "S173", "reinforced_jeans": "S173", "acid_wash_jeans": "S173", "sweatpants": "S173", "snow_pants": "S173",
	"pajama_pants": "S173", "compression_leggings": "S173|S175", "canvas_work_pants": "S173|S174", "cargo_pants": "S174|S176", "deep_pocket_cargo_pants": "S174|S176",
	"police_tactical_pants": "S175|S177", "lightweight_tactical_pants": "S175|S176", "motorcycle_pants": "S175|S177", "padded_motorcycle_pants": "S175|S177",
	"tuxedo_pants": "S177", "plaid_golf_pants": "S173",
	# shoes
	"sneakers": "S32|S33|S35|S36", "running_shoes": "S37|S38", "cushioned_running_shoes": "S37|S38", "felt_soled_sneakers": "S32|S33|S36",
	"marathon_racers": "S37|S38", "light_up_sneakers": "S35|S36", 
	"hiking_boots": "S34|S39|S40", "broken_in_hiking_boots": "S34|S39|S40", "work_boots": "S34|S39|S40", "treaded_work_boots": "S34|S39|S40",
	"combat_boots": "S40", "reinforced_combat_boots": "S40", "snow_boots": "S34|S40", "stompers": "S40",
	"dress_shoes": "S31",
}

def avg(im):
	t = [0, 0, 0]; n = 0
	for r, g, b, a in im.convert("RGBA").getdata():
		if a < 128 or (r + g + b) < 90: continue
		t[0] += r; t[1] += g; t[2] += b; n += 1
	return tuple(v / n for v in t) if n else (128, 128, 128)

out = {}
for iid, spec in SPEC.items():
	if spec.startswith("file:"):
		out[iid] = spec[5:]
		continue
	cur = os.path.join(CUR, iid + ".png")
	want = avg(Image.open(cur)) if os.path.exists(cur) else (128, 128, 128)
	best, bd = None, 1e9
	for s in spec.split("|"):
		for f in cl[int(s[1:])]["files"]:
			c = avg(Image.open(os.path.join(PACK, f)))
			d = sum((a - b) ** 2 for a, b in zip(c, want))
			if d < bd: best, bd = f, d
	out[iid] = best
json.dump(out, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "pixeltiers_map.json"), "w"), indent=1, sort_keys=True)
print(len(out), "items matched")
