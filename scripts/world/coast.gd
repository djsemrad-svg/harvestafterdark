class_name Coast
extends RefCounted
## The coast (Nov 29): Gull Point, an old beach town east of the Riverlands, down the coast road.
## Jo clears the road ("Clear the coast road" at Mercer Workshop, once the Riverlands are open).
##
## What's here: a sandy beach with dunes, a boardwalk of empty cottages, a beach bar, the Surf & Tackle,
## the harbor boathouse, a fishing pier (sea fishing: 18 sea fish), the lighthouse out on the point,
## beach finds that wash up every morning (shells, sea glass, driftwood, junk and two rare treasures),
## the Drowned (infected that crawl out of the surf at night) and the Wreckers (raiders camped round a
## beached trawler at the west end, with harpoons and flare guns). The road north to Saltmere is washed out.
##
## Built at its real size (not through MapScale). Coordinates below are real tiles.

const OUT := {"id": "coast", "name": "Gull Point", "w": 100, "h": 70, "seed": 0x5ea1}
const ROAD_Y := 14            # the coast road comes in from the Riverlands at the west edge
const WALK_Y := 30            # the boardwalk
const SHORE := 44             # the waterline, give or take the waves of the coastline

## [id, kind, door_x, bottom row, room or "", name, loot tags, quality, foes]
const BUILDINGS := [
	{"id": "gp_cottage1", "kind": "c_cottage_a", "door_x": 11, "y1": 29, "room": "home", "name": "Beach Cottage", "tags": ["home", "marina"], "q": 0.2, "foes": [["drowned", 1], ["shambler", 2]]},
	{"id": "gp_cottage2", "kind": "c_cottage_b", "door_x": 22, "y1": 29, "room": "home", "name": "Beach Cottage", "tags": ["home", "clothing"], "q": 0.2, "foes": [["shambler", 2], ["crawler", 1]]},
	{"id": "gp_bar", "kind": "c_beachbar", "door_x": 36, "y1": 29, "name": "The Gull's Nest",
		"text": "The Gull's Nest. The shutters are nailed down and someone painted \"CLOSED FOR THE SEASON\" on them, a long time ago."},
	{"id": "gp_tackle", "kind": "d_bait", "door_x": 47, "y1": 29, "room": "store", "swap": {"G": "V"}, "name": "Gull Point Bait & Tackle", "tags": ["marina", "wilderness"], "q": 0.35, "foes": [["shambler", 2], ["drowned", 1]]},
	{"id": "gp_cottage3", "kind": "c_cottage_c", "door_x": 61, "y1": 29, "room": "home", "name": "Beach Cottage", "tags": ["home", "kitchen"], "q": 0.2, "foes": [["shambler", 2], ["lurcher", 1]]},
	{"id": "gp_boathouse", "kind": "d_boathouse", "door_x": 74, "y1": 29, "room": "boathouse", "name": "Harbor Boathouse", "tags": ["marina"], "q": 0.4, "foes": [["drowned", 2], ["shambler", 1]]},
	{"id": "gp_lighthouse", "kind": "c_lighthouse", "door_x": 90, "y1": 47, "room": "cabin", "name": "Gull Point Lighthouse", "tags": ["marina", "home", "wilderness"], "q": 0.45, "foes": [["drowned", 1], ["stalker", 1]]},
]

const FOES := {"day": [6, 9], "night": [9, 13], "asleep": 0.3,
	"table": [["drowned", 34], ["shambler", 24], ["lurcher", 12], ["crawler", 10], ["runner", 8], ["spitter", 6]],
	"fixed": [{"x": 9, "y": 40, "type": "wrecker", "chance": 0.9}, {"x": 13, "y": 37, "type": "wrecker_harpooner", "chance": 0.85},
		{"x": 5, "y": 36, "type": "wrecker_flare", "chance": 0.75}, {"x": 16, "y": 41, "type": "wrecker", "chance": 0.6}]}

## Infected that walked into the sea and came back. Slow on land, hard to put down, and they grab.
const DROWNED := {"name": "Drowned", "hp": 85, "wander_speed": 9.0, "chase_speed": 28.0, "sight": 90.0, "damage": 16, "xp": 18, "ai": "walker",
	"armor": 0.1, "grab": 1.0,
	"looks": {"skin": ["#7d9a98", "#8aa6a0", "#6f8c8e"], "shirt": ["#4a5a5a", "#3a4a52", "#5a6a60", "#6a6a58"], "pants": ["#2a3a42", "#3a4440", "#34403c"],
		"hair": ["#2f4a36", "#3a4a2e", "#24382c"], "bodies": [0, 1, 2, 3]},
	"drops": [["washed_up_dead_fish", 0.3], ["tangled_fishing_line", 0.2], ["sea_glass", 0.04], ["cloth", 0.15]]}

## The Wreckers: a crew that came ashore on a trawler. People, not infected (like the Dry Creek raiders).
const WRECKERS := {
	"wrecker": {"name": "Wrecker", "human": true, "hp": 105, "wander_speed": 16.0, "chase_speed": 44.0, "sight": 110.0, "damage": 15, "xp": 22, "ai": "walker",
		"telegraph": 0.35,
		"looks": {"shirt": ["#c8a030", "#b88a2a", "#3a4a5a"], "pants": ["#2a2a32", "#3a3a40", "#2a3a4a"], "shirt_style": ["Jacket", "Hoodie"],
			"acc": ["Cap", "Bandana", "None"], "acc_color": ["#2a3a4a", "#a82a2a", "#3a3a3a"]},
		"drops": [["rope", 0.25], ["cloth", 0.25], ["canned_beans", 0.12], ["scrap", 0.2]]},
	"wrecker_harpooner": {"name": "Wrecker Harpooner", "human": true, "hp": 90, "wander_speed": 14.0, "chase_speed": 36.0, "sight": 130.0, "damage": 12, "xp": 26, "ai": "gunner",
		"gun": {"dmg": 18, "cd": 1.6, "range": 112.0, "speed": 200.0, "mag": 1, "reload": 2.4, "spread": 0.05, "n": 1, "kind": "harpoon"},
		"looks": {"shirt": ["#c8a030", "#3a4a5a"], "pants": ["#2a2a32", "#2a3a4a"], "shirt_style": ["Jacket"], "acc": ["Cap", "Bandana"], "acc_color": ["#2a3a4a", "#a82a2a"]},
		"drops": [["rope", 0.4], ["scrap", 0.25], ["harpoon_spear", 0.02]]},
	"wrecker_flare": {"name": "Wrecker with a Flare Gun", "human": true, "hp": 80, "wander_speed": 14.0, "chase_speed": 36.0, "sight": 130.0, "damage": 10, "xp": 26, "ai": "gunner",
		"gun": {"dmg": 9, "cd": 2.2, "range": 120.0, "speed": 170.0, "mag": 1, "reload": 2.8, "spread": 0.1, "n": 1, "kind": "flare", "fire": true},
		"looks": {"shirt": ["#d8502a", "#c8a030"], "pants": ["#2a2a32"], "shirt_style": ["Jacket", "Vest"], "acc": ["Bandana", "Cap"], "acc_color": ["#2a2a2a", "#a82a2a"]},
		"drops": [["flare", 0.35], ["cloth", 0.2], ["rope", 0.2]]},
}

## The 18 sea fish (Daniel's Coastal Fishing pack). w: how often they bite (higher, more often), diff: how hard to land.
const SEA_FISH := {
	"atlantic_mackerel": {"name": "Atlantic Mackerel", "seasons": ["spring", "summer", "autumn"], "time": [360, 1200], "w": 26, "diff": 25, "sell": 58, "color": "#4a7a8a", "move": "dart"},
	"silver_sardine": {"name": "Silver Sardine", "seasons": ["spring", "summer", "autumn", "winter"], "time": [360, 1560], "w": 32, "diff": 10, "sell": 22, "color": "#b8c8d0", "move": "dart"},
	"sea_herring": {"name": "Sea Herring", "seasons": ["autumn", "winter", "spring"], "time": [360, 1320], "w": 28, "diff": 18, "sell": 38, "color": "#a8b8c0", "move": "smooth"},
	"bay_anchovy": {"name": "Bay Anchovy", "seasons": ["spring", "summer"], "time": [360, 1560], "w": 30, "diff": 10, "sell": 18, "color": "#c0c8c0", "move": "dart"},
	"red_snapper": {"name": "Red Snapper", "seasons": ["summer", "autumn"], "time": [600, 1320], "w": 14, "diff": 45, "sell": 115, "color": "#d8584a", "move": "smooth"},
	"sand_flounder": {"name": "Sand Flounder", "seasons": ["spring", "summer", "autumn", "winter"], "time": [360, 1560], "w": 14, "diff": 40, "sell": 105, "color": "#b8a070", "move": "sinker"},
	"atlantic_halibut": {"name": "Atlantic Halibut", "seasons": ["winter", "spring"], "time": [360, 1080], "w": 5, "diff": 70, "sell": 280, "color": "#8a8a70", "move": "sinker"},
	"striped_sea_bass": {"name": "Striped Sea Bass", "seasons": ["spring", "autumn"], "time": [300, 600], "w": 12, "diff": 50, "sell": 145, "color": "#8a9aa0", "move": "smooth"},
	"yellowfin_tuna": {"name": "Yellowfin Tuna", "seasons": ["summer"], "time": [360, 1080], "w": 4, "diff": 80, "sell": 370, "color": "#3a5a8a", "move": "dart"},
	"great_barracuda": {"name": "Great Barracuda", "seasons": ["summer"], "time": [600, 1200], "w": 5, "diff": 72, "sell": 295, "color": "#8aa0a8", "move": "dart"},
	"moray_eel": {"name": "Moray Eel", "seasons": ["summer", "autumn"], "time": [1140, 1560], "w": 10, "diff": 55, "sell": 170, "color": "#6a7a3a", "move": "smooth"},
	"spotted_dogfish": {"name": "Spotted Dogfish", "seasons": ["autumn", "winter"], "time": [360, 1560], "w": 10, "diff": 50, "sell": 165, "color": "#a08a6a", "move": "smooth"},
	"bonnethead_shark": {"name": "Bonnethead Shark", "seasons": ["summer"], "time": [1020, 1440], "w": 4, "diff": 82, "sell": 385, "color": "#7a8a90", "move": "dart"},
	"moon_jellyfish": {"name": "Moon Jellyfish", "seasons": ["summer", "autumn"], "time": [1140, 1560], "w": 12, "diff": 30, "sell": 95, "color": "#c8c0e8", "move": "smooth"},
	"reef_octopus": {"name": "Reef Octopus", "seasons": ["spring", "summer", "autumn", "winter"], "time": [1200, 1560], "w": 5, "diff": 75, "sell": 330, "color": "#c86a5a", "move": "sinker"},
	"market_squid": {"name": "Market Squid", "seasons": ["winter", "spring"], "time": [1140, 1560], "w": 12, "diff": 40, "sell": 135, "color": "#e8b8a8", "move": "dart"},
	"striped_lionfish": {"name": "Striped Lionfish", "seasons": ["summer", "autumn"], "time": [600, 1260], "w": 5, "diff": 65, "sell": 245, "color": "#d8783a", "move": "smooth"},
	"spiny_pufferfish": {"name": "Spiny Pufferfish", "seasons": ["spring", "summer"], "time": [480, 1200], "w": 10, "diff": 45, "sell": 155, "color": "#c8b870", "move": "sinker"},
}

## Beach finds: [name, category, price, how often (weight), description]
const FINDS := {
	"common_cockle_shell": ["Cockle Shell", "forage", 12, 30, "A ridged little shell. There are thousands on the beach."],
	"bay_scallop": ["Bay Scallop", "forage", 35, 18, "A fan of a shell, pink at the edge."],
	"saltworn_driftwood": ["Saltworn Driftwood", "forage", 9, 22, "Bleached silver by the sea and the sun."],
	"sand_dollar": ["Sand Dollar", "forage", 70, 9, "Flat and white, with a five-petal flower on top."],
	"orange_sea_star": ["Orange Sea Star", "forage", 55, 9, "Dried in the sun. Not for eating."],
	"spiral_whelk_shell": ["Spiral Whelk Shell", "forage", 82, 7, "A long, twisting shell. Hold it to your ear."],
	"sea_urchin_test": ["Sea Urchin Shell", "forage", 65, 7, "The spines are gone; the shell is a delicate dome of dots."],
	"moon_snail_shell": ["Moon Snail Shell", "forage", 110, 5, "Round, glossy and swirled like a moon."],
	"sea_glass": ["Sea Glass", "forage", 85, 7, "A bottle, years ago. The sea rubbed it soft and frosted."],
	"brittle_star": ["Brittle Star", "forage", 160, 3, "Five thin arms, perfectly dried. Fragile."],
	"cowrie_shell": ["Cowrie Shell", "forage", 235, 2, "Glossy and spotted. People used to trade these."],
	"lions_paw_scallop": ["Lion's Paw Scallop", "forage", 260, 2, "A heavy, knobbly scallop. A collector's shell."],
	"washed_up_dead_fish": ["Washed-Up Fish", "junk", 1, 14, "It's been out of the water for a while. Throw it and the infected go after the smell."],
	"rusty_food_tin": ["Rusty Food Tin", "junk", 2, 9, "Empty. The label's long gone. A recycler gets scrap out of it."],
	"tangled_fishing_line": ["Tangled Fishing Line", "junk", 1, 9, "A bird's nest of line. A recycler gets a little plastic out of it."],
	"crushed_plastic_bottle": ["Crushed Plastic Bottle", "junk", 2, 9, "The sea gives everything back eventually."],
	"mega_shark_tooth": ["Mega Shark Tooth", "artifact", 1800, 0.4, "A fossil tooth as big as your hand, from a shark that died before people. Mabel would love it."],
	"heart_of_the_ocean": ["Heart of the Ocean", "artifact", 15000, 0.05, "A deep blue stone in an old silver setting, washed up in the kelp. Somebody's whole fortune, once."],
}
const FINDS_PER_DAY := [5, 8]
const FINDS_CAP := 14

const UNLOCK := {"gate": "Coast road", "locked": "A fallen pine lies across the coast road, and the bank behind it has slumped into mud. Jo at Mercer Workshop could clear it."}

# ================================================================ registering
static func register(d) -> void:
	var dr: Dictionary = DROWNED.duplicate(true)
	dr.look = d.enemies.shambler.look.duplicate(true)
	d.enemies["drowned"] = dr
	for id in WRECKERS:
		var e: Dictionary = WRECKERS[id].duplicate(true)
		e.look = d.enemies.shambler.look.duplicate(true)
		e.look.infected = false
		e.look.erase("sprite")
		d.enemies[id] = e
	for id in SEA_FISH:
		var f: Dictionary = SEA_FISH[id].duplicate(true)
		f.locs = ["ocean"]
		f.weather = "any"
		d.fish[id] = f
		d.def_item(id, {"name": f.name, "cat": "fish", "price": f.sell,
			"desc": "A sea fish, from the water off Gull Point. Season: %s. Cook it at a stove before eating." % ", ".join(f.seasons.map(func(s): return str(s).capitalize())),
			"icon": {"s": "fish", "c": f.color}})
	for id in FINDS:
		var fd: Array = FINDS[id]
		d.def_item(id, {"name": fd[0], "cat": fd[1], "price": fd[2], "desc": fd[4], "icon": {"s": "shell", "c": "#e8d8c0"}})
	for id in d.enemies.keys():
		var dl: Array = d.enemies[id].get("drops", [])
		d.enemies[id].drops = dl.filter(func(x): return d.items.has(x[0]))
	# sea tackle and bait, held back for the coast (Nov 22)
	var tk: Dictionary = d.items.get("circle_hook", {})
	var jig := {"name": "Jig", "cat": tk.get("cat", "tackle"), "price": 90,
		"desc": "A heavy lead-headed jig for the sea. At the coast the rare sea fish bite at it far more often, and bites come a little sooner. Use it from the toolbar to put it on your rod."}
	for k in ["sheet", "loot", "stack"]:
		if tk.has(k): jig[k] = tk[k]
	d.def_item("jig_lure", jig)
	var bt: Dictionary = d.items.get("minnows", {})
	d.def_item("shrimp_bait", {"name": "Shrimp", "cat": bt.get("cat", "resource"), "price": 12, "stack": int(bt.get("stack", 999)),
		"desc": "Live bait for the sea. At the coast it's used before any other bait: bites come quicker and the bigger sea fish come up more often."})
	for sid in ["baitshack"]:
		if d.shops.has(sid):
			d.shops[sid].stock.append_array([{"id": "shrimp_bait", "price": 35}, {"id": "jig_lure", "price": 900},
				{"service": "fish_checklist", "name": "Wren's fish checklist", "desc": "", "price": 0, "verb": "Check"}])
	if d.shops.has("workshop"):
		d.shops.workshop.stock.append({"service": "unlock", "region": "coast", "needs_region": "riverlands", "name": "Clear the coast road",
			"desc": "Jo's crew saws up the fallen pine on the Riverlands coast road and shores up the bank overnight. Opens the road to Gull Point. Also needs 60 Wood and 2 Rope.",
			"price": 2500, "mats": [["wood", 60], ["rope", 2]]})
	for t in ["rowboat", "motorboat", "fishing_boat", "big_sea_rock", "sea_rock", "beach_sign", "beach_umbrella", "sand_castle", "life_ring", "pier_barrel", "pier_crates"]:
		d.obj_defs[t] = {"solid": true, "fixture": true, "district_art": true}
	d.obj_defs["fishing_boat"].w = 6; d.obj_defs["fishing_boat"].h = 3
	d.obj_defs["motorboat"].w = 5; d.obj_defs["motorboat"].h = 2
	d.obj_defs["rowboat"].w = 4; d.obj_defs["rowboat"].h = 2
	d.obj_defs["big_sea_rock"].w = 4; d.obj_defs["big_sea_rock"].h = 3
	for t in ["beach_towel", "beach_bucket", "dune_grass", "buoy", "sea_buoy_0", "sea_buoy_1", "sea_buoy_2"]:
		d.obj_defs[t] = {"solid": false, "fixture": true, "district_art": true}
	for t in ["sea_buoy_0", "sea_buoy_1", "sea_buoy_2"]:
		d.obj_defs[t]["text"] = "A channel buoy, still bobbing where the harbor put it. Nobody has steered by it in a long time."
	d.obj_defs["sea_arch"] = {"solid": true, "fixture": true, "district_art": true, "text": "A sea stack worn through into an arch. The waves boom inside it."}
	d.obj_defs["fish_crate"] = {"solid": true, "fixture": true, "container": true, "name": "Fish Crate", "what": "the fish crate", "tags": ["marina", "kitchen"], "district_art": true, "w": 2}
	# building looks (condition drives the weathering: 1 abandoned, 2 weathered)
	d.buildings["c_cottage_a"] = {"roof": "#5a5e6a", "roof2": "#464a54", "wall": "#e8e4ec", "trim": "#5a5a5a", "windows": 2, "condition": 1}
	d.buildings["c_cottage_b"] = {"roof": "#3a6a6a", "roof2": "#2c5454", "wall": "#e8e4ec", "trim": "#5a5a5a", "windows": 2, "condition": 2}
	d.buildings["c_cottage_c"] = {"roof": "#8a3a3a", "roof2": "#6e2a2a", "wall": "#e8e4ec", "trim": "#5a5a5a", "windows": 2, "condition": 1}
	d.buildings["c_beachbar"] = {"roof": "#8a5a3a", "roof2": "#6a4428", "wall": "#b08a5a", "trim": "#4a3020", "windows": 1, "condition": 1}
	d.buildings["c_lighthouse"] = {"roof": "#b83a2a", "roof2": "#8a2c20", "wall": "#e8e4ec", "trim": "#5a5a5a", "windows": 1, "condition": 2}
	d.location_names[OUT.id] = OUT.name
	for b in BUILDINGS:
		if b.has("room"): d.location_names[b.id] = b.name
	for r in d.regions:
		if r.id == "coast":
			r.lock = "Down the coast road from the Riverlands."
			r.name = "Gull Point"
			r.maps = [OUT.id] + BUILDINGS.filter(func(b): return b.has("room")).map(func(b): return b.id)

static func all_maps(world_seed: int) -> Dictionary:
	var out := {OUT.id: outdoor(world_seed)}
	var m: GameMap = out[OUT.id]
	for b in BUILDINGS:
		if not b.has("room"): continue
		var st = null
		for s in m.structures:
			if s.get("id", "") == b.id: st = s
		var bb: Dictionary = b.duplicate(true)
		bb.x = st.x; bb.y = st.y; bb.w = st.w; bb.h = st.h
		var room := Districts.interior("coast", bb)
		room.mood = "cold"
		for w in room.warps:
			if w.get("to", "") == "coast":
				w.tx = int(st.door_x); w.ty = int(st.door_y) + 1
		out[b.id] = room
	return out

## Dec 12 (Daniel's sea picture: "make sure we are using the rocks, buoys and beach plants"): rocks out in the water in
## all ten LimeZu looks, a few broken arches, the three bobbing buoys (a marker, a red bell buoy, an orange one) and
## more dune plants on the sand. Once per world (flags.coast_dec12), so older saves get them too.
static func dress_dec12(maps: Dictionary) -> void:
	if not maps.has(OUT.id) or Game.state.get("flags", {}).get("coast_dec12", false): return
	var m: GameMap = maps[OUT.id]
	var r := RandomNumberGenerator.new()
	r.seed = hash("coast12|%d" % int(Game.state.get("seed", 0)))
	var near_bridge := func(x: int, y: int) -> bool:
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				if m.tile_at(x + dx, y + dy) == "bridge": return true
		return false
	var open_sea := func(x: int, y: int, lo: int, hi: int) -> bool:
		if not m.in_bounds(x, y) or x < 2 or x > m.w - 3 or y > m.h - 2: return false
		var d := y - shore_y(x)
		if d < lo or d > hi or m.tile_at(x, y) != "water" or near_bridge.call(x, y): return false
		for dy in range(-1, 2):
			for dx in range(-2, 3):
				if m.get_obj(x + dx, y + dy) != null: return false
		return true
	var put := func(type: String, lo: int, hi: int, n: int, extra := {}) -> int:
		var made := 0
		for i in 300:
			if made >= n: break
			var x := r.randi_range(2, m.w - 3)
			var y := shore_y(x) + r.randi_range(lo, hi)
			if not open_sea.call(x, y, lo, hi): continue
			var ex: Dictionary = extra.duplicate()
			if type == "sea_rock": ex["wv"] = r.randi() % 10
			if type == "sea_arch": ex["wv"] = r.randi() % 4
			m.add_obj(x, y, type, ex)
			made += 1
		return made
	put.call("sea_rock", 2, 9, 14)
	put.call("sea_arch", 4, 10, 3)
	for b in 3:
		put.call("sea_buoy_%d" % b, 6, 12, 1)
	# more beach plants on the dry sand above the tide line
	var plants := 0
	for i in 400:
		if plants >= 26: break
		var x := r.randi_range(1, m.w - 2)
		var y := r.randi_range(1, m.h - 2)
		if m.tile_at(x, y) != "sand" or y >= shore_y(x) - 2 or m.get_obj(x, y) != null or m.structure_at(x, y) != null: continue      # (not solid: fine on the open beach)
		m.add_obj(x, y, "dune_grass", {"wv": r.randi() % 8})
		plants += 1
	Game.state.flags["coast_dec12"] = true

## The shoreline: the first water row in column x (the coast wanders a little).
static func shore_y(x: int) -> int:
	var y := SHORE + int(round(sin(x / 9.0) * 1.4 + sin(x / 23.0) * 0.8))
	if x >= 78: y += clampi((x - 78) / 2, 0, 8)       # the point reaches out to sea in the east
	return y

static func outdoor(world_seed: int) -> GameMap:
	var m := GameMap.new(OUT.id, int(OUT.w), int(OUT.h), "grass")
	m.outdoor = true
	m.mood = "cold"
	m.district = "coast"
	m.fish_zone = "ocean"
	m.foes = FOES.duplicate(true)
	var r := RandomNumberGenerator.new()
	r.seed = world_seed ^ int(OUT.seed)
	# sand from the boardwalk down, the sea below the shoreline
	for x in m.w:
		var sy := shore_y(x)
		for y in range(WALK_Y + 2, m.h):
			m.set_tile(x, y, "water" if y >= sy else "sand")
	# the coast road in from the Riverlands, the car park, the boardwalk
	m.fill(0, ROAD_Y, 40, 2, "road")
	m.fill(38, ROAD_Y, 2, 10, "road")
	m.fill(30, 22, 22, 6, "pave")                 # car park behind the beach bar
	m.fill(2, WALK_Y, 94, 2, "pave")              # the boardwalk
	m.fill(46, 24, 2, 6, "pave")
	m.fill(94, WALK_Y + 2, 2, 17, "pave")         # the path out to the lighthouse, round its east side
	m.fill(90, 48, 6, 1, "pave")
	m.warps.append({"x": 0, "y": ROAD_Y, "w": 1, "h": 2, "to": "riverlands", "tx": 57, "ty": 20, "dir": "left"})
	m.clear.append_array([Rect2i(0, ROAD_Y - 2, 42, 6), Rect2i(36, ROAD_Y, 6, 12), Rect2i(28, 20, 26, 10), Rect2i(0, WALK_Y - 2, 100, 40)])
	# the pier: out from the beach, with a T at the end
	var py := shore_y(51) - 3
	m.fill(50, py, 3, 58 - py, "bridge")
	m.fill(45, 57, 13, 3, "bridge")
	# cottages, bar, shop, boathouse and lighthouse
	for b in BUILDINGS:
		var meta: Dictionary = MapScale.building_meta().get(str(b.kind), {})
		var s := {"id": b.id, "kind": b.kind, "x": int(b.door_x) - 2, "y": int(b.y1) - 5, "w": 5, "h": 6, "door_x": int(b.door_x), "door_y": int(b.y1)}
		if not meta.is_empty():
			MapScale.fit_to_art(s, 1)
		if b.has("room"):
			s.warp = {"to": b.id, "tx": 6, "ty": 9, "dir": "up"}
		else:
			s.text = b.text
		m.add_structure(s)
		m.fill(int(b.door_x), int(b.y1) + 1, 1, maxi(0, WALK_Y - int(b.y1) - 1), "pave")
	m.lights = [{"x": 90, "y": 33, "r": 140}]      # the lighthouse lamp still turns at night
	# signs
	m.add_obj(3, ROAD_Y - 1, "sign", {"text": "GULL POINT BEACH. Est. 1952. Under it, painted over twice: \"NO SAFE HARBOR\". Then, in different paint: \"GO HOME\"."})
	m.add_obj(95, WALK_Y - 1, "sign", {"text": "SHORE ROAD NORTH. SALTMERE 9 MI. The road beyond the point is gone: the sea took it."})
	m.add_obj(48, py - 1, "sign", {"text": "MUNICIPAL PIER. NO SWIMMING. Someone added: \"They come up from under it at night.\""})
	m.add_obj(28, 36, "lookout")       # the lifeguard tower
	m.add_obj(27, 35, "sign", {"text": "LIFEGUARD ON DUTY. The chair up top is empty. A whistle hangs from a nail."})
	m.add_obj(54, 33, "beach_sign")
	# sandbags along the top of the beach, a gap for the pier
	for x in range(20, 46):
		if x % 7 != 3: m.add_obj(x, WALK_Y + 2, "sandbags")
	for x in range(56, 80):
		if x % 7 != 3: m.add_obj(x, WALK_Y + 2, "sandbags")
	# a day at the beach, left years ago
	for c in [[31, 39, "beach_umbrella", 0], [35, 41, "beach_umbrella", 2], [42, 38, "beach_umbrella", 1], [60, 40, "beach_umbrella", 3], [67, 38, "beach_umbrella", 0]]:
		m.add_obj(c[0], c[1], c[2], {"v": c[3]})
	for c in [[33, 40, 0], [43, 39, 1], [61, 41, 2], [37, 37, 0]]:
		m.add_obj(c[0], c[1], "beach_towel", {"v": c[2]})
	m.add_obj(39, 40, "sand_castle", {"v": 0}); m.add_obj(65, 41, "sand_castle", {"v": 1})
	for c in [[40, 41, 0], [58, 39, 1], [66, 40, 2]]:
		m.add_obj(c[0], c[1], "beach_bucket", {"v": c[2]})
	# the harbor end: boats pulled up, crates, life rings
	m.add_obj(70, 40, "rowboat", {"v": 0, "w": 4, "h": 2})
	m.add_obj(77, 41, "motorboat", {"v": 1, "w": 5, "h": 2})
	m.add_obj(72, 35, "fish_crate", {"w": 2, "loot": ["marina", "kitchen"], "quality": 0.25})
	m.add_obj(80, 35, "fish_crate", {"w": 2, "loot": ["marina"], "quality": 0.25})
	for c in [[75, 34, 0], [76, 34, 1], [83, 36, 2]]:
		m.add_obj(c[0], c[1], "pier_barrel", {"v": c[2]})
	for c in [[49, py + 2], [53, py + 6], [49, 56], [53, 52]]:
		m.add_obj(c[0], c[1], "life_ring", {"v": 0})
	m.add_obj(56, 58, "pier_crates", {"v": 0}); m.add_obj(46, 58, "pier_barrel", {"v": 1})
	# buoys out on the water
	for c in [[40, 60, 0], [63, 62, 1], [30, 55, 2], [72, 58, 3], [20, 63, 0]]:
		m.add_obj(c[0], c[1], "buoy", {"v": c[2]})
	# sea rocks round the point and along the shore
	for c in [[83, 52, 0], [86, 55, 1], [95, 54, 2], [92, 58, 3], [97, 50, 0], [12, 49, 1], [24, 47, 3]]:
		var t := Vector2i(c[0], c[1])
		if m.in_bounds(t.x, t.y): m.add_obj(t.x, t.y, "sea_rock", {"v": c[2]})
	m.add_obj(80, 54, "big_sea_rock", {"w": 4, "h": 3})
	# the Wreckers' camp: a trawler run aground, tarps, crates and a fire
	m.add_obj(4, 41, "fishing_boat", {"v": 0, "w": 6, "h": 3})
	Districts._place(m, 12, 36, "tent"); Districts._place(m, 3, 35, "tent")
	m.add_obj(9, 38, "campfire_ring")
	m.add_obj(15, 39, "supply_crate", {"loot": ["marina", "military"], "quality": 0.55})
	m.add_obj(1, 38, "supply_crate", {"loot": ["marina", "gun_store"], "quality": 0.5})
	for c in [[14, 35, 0], [16, 36, 2]]:
		m.add_obj(c[0], c[1], "pier_barrel", {"v": c[1] % 3})
	m.add_obj(10, 34, "sign", {"text": "Painted on a plank: \"WRECKERS. WHAT THE SEA BRINGS IS OURS.\" Under it, a row of hash marks."})
	m.clear.append(Rect2i(0, 33, 20, 12))
	# cars left in the car park
	for c in [[31, 23], [41, 24], [47, 23]]:
		m.add_obj(c[0], c[1], "car_wreck", {"w": 4, "h": 2})
	Districts._place(m, 50, 26, "dumpster")
	for c in [[33, 28], [44, 28], [56, 28], [70, 28], [84, 28]]:
		m.add_obj(c[0], c[1], "lamp_post")
	# the edge of the map: trees on land, nothing on water
	MapBuilder._border(m, r, [Rect2i(0, ROAD_Y, 1, 2)])
	for kk in m.objects.keys():      # no trees standing in the sea along the edge
		var o: Dictionary = m.objects[kk]
		if m.tile_at(int(o.x), int(o.y)) == "water" and str(o.type) in ["tree", "pine", "bush", "weeds", "twig", "rock", "stump"]:
			m.objects.erase(kk)
	for y in range(1, m.h - 1):
		for x in range(1, m.w - 1):
			if not MapBuilder._open(m, x, y): continue
			var tl := m.tile_at(x, y)
			var v := r.randf()
			if tl == "grass":
				if y < WALK_Y - 6 and v < 0.12: m.add_obj(x, y, "pine" if r.randf() < 0.55 else "tree")
				elif v < 0.24: m.add_obj(x, y, "weeds")
				elif v < 0.27: m.add_obj(x, y, "bush")
			elif tl == "sand":
				var sy := shore_y(x)
				if y < WALK_Y + 6 and v < 0.2: m.add_obj(x, y, "dune_grass", {"v": r.randi() % 3})
				elif y > sy - 3 and v < 0.03: m.add_obj(x, y, "sea_rock", {"v": 3})
	return m

## Beach finds wash up along the tide line every morning.
static func daily_beach(maps: Dictionary, r: RandomNumberGenerator) -> void:
	if not maps.has(OUT.id): return
	var m: GameMap = maps[OUT.id]
	var existing := 0
	for kk in m.objects:
		if m.objects[kk].type == "forage" and FINDS.has(str(m.objects[kk].get("item", ""))): existing += 1
	var pool := []
	for id in FINDS:
		if id == "heart_of_the_ocean" and Game.state.flags.get("found_heart_of_ocean", false): continue
		pool.append({"id": id, "w": float(FINDS[id][3])})
	var n: int = mini(FINDS_CAP - existing, r.randi_range(int(FINDS_PER_DAY[0]), int(FINDS_PER_DAY[1])))
	var tries := 0
	while n > 0 and tries < 400:
		tries += 1
		var x := r.randi_range(2, m.w - 3)
		var sy := shore_y(x)
		var y := sy - r.randi_range(1, 4)
		if m.tile_at(x, y) != "sand" or not m.tile_free(x, y): continue
		var id: String = MapBuilder.weighted(r, pool).id
		m.add_obj(x, y, "forage", {"item": id})
		if id == "heart_of_the_ocean": Game.state.flags.found_heart_of_ocean = true
		n -= 1

## At night the Drowned walk up out of the surf, a few at a time, somewhere near you.
static var _surf_t := 0.0
static func tick(dt: float) -> void:
	if Game.map == null or Game.map.id != OUT.id or Game.world == null: return
	var t := int(Game.state.time)
	if t < 1200 and t >= 300: return
	_surf_t -= dt
	if _surf_t > 0: return
	_surf_t = Game.rng.randf_range(18.0, 34.0)
	var alive := Game.enemies.filter(func(e): return e.type == "drowned").size()
	if alive >= 7: return
	var pt: Vector2i = Game.world.player_tile()
	for tries in 60:
		var x := pt.x + Game.rng.randi_range(-14, 14)
		if x < 2 or x > Game.map.w - 3: continue
		var y := shore_y(x) - 1
		if Vector2(Vector2i(x, y) - pt).length() < 8.0: continue
		if Game.map.tile_at(x, y) != "sand" or not Game.map.tile_free(x, y): continue
		var e: Dictionary = Game.world.spawn_enemy("drowned", x, y)
		e.state = "wander"
		Game.world.splash(Vector2i(x, y + 1))
		return

# ================================================================ Wren's fish checklist
## Every 5 new kinds of fish, and every water finished (river, pond, lake, sea), Wren pays out.
const WATERS := {"river": "the river", "pond": "the ponds", "lake": "the lake", "ocean": "the sea"}
static func caught_kinds() -> Array:
	var j = Game.state.get("fish_log", {})
	if not (j is Dictionary): return []
	return Data.fish.keys().filter(func(f): return j.get(f) is Dictionary and int(j[f].get("n", 0)) > 0)

static func checklist_text() -> String:
	var got := caught_kinds()
	var parts := []
	for w in WATERS:
		var all: Array = Data.fish.keys().filter(func(f): return Data.fish[f].locs.has(w) and not Data.fish[f].get("legend", false))
		var have := all.filter(func(f): return got.has(f)).size()
		parts.append("%s %d/%d" % [str(WATERS[w]).capitalize(), have, all.size()])
	var paid := int(Game.state.flags.get("checklist_fives", 0))
	return "Every 5 new kinds of fish: 300 gold and bait. Finish a water for a bigger reward. You've caught %d kinds (paid up to %d). %s." % [got.size(), paid * 5, ", ".join(parts)]

static func claim_checklist() -> String:
	var got := caught_kinds()
	var fives := got.size() / 5
	var paid := int(Game.state.flags.get("checklist_fives", 0))
	var lines := []
	if fives > paid:
		var n := fives - paid
		Game.state.money = int(Game.state.money) + 300 * n
		Game.add_item("premium_bait", 10 * n, {"silent": true})
		Game.state.flags.checklist_fives = fives
		lines.append("%d gold and %d Premium Bait for %d more kinds of fish" % [300 * n, 10 * n, n * 5])
	var done: Array = Game.state.flags.get("checklist_waters", [])
	for w in WATERS:
		if done.has(w): continue
		var all: Array = Data.fish.keys().filter(func(f): return Data.fish[f].locs.has(w) and not Data.fish[f].get("legend", false))
		if not all.is_empty() and all.all(func(f): return got.has(f)):
			done.append(w)
			var prize: String = {"river": "braided_line", "pond": "fluoro_line", "lake": "moonlight_lure", "ocean": "jig_lure"}[w]
			Game.state.money = int(Game.state.money) + 2000
			if Data.items.has(prize): Game.add_item(prize, 1, {"silent": true})
			lines.append("2000 gold and a %s for every fish in %s" % [Data.items[prize].name if Data.items.has(prize) else "prize", WATERS[w]])
	Game.state.flags.checklist_waters = done
	if lines.is_empty():
		return "Wren looks over your journal. \"Nothing new yet. Five more kinds and I'll pay out.\""
	Sfx.play("coin")
	Game.toast("Wren pays out: " + "; ".join(lines) + ".", "", "gold")
	return ""
