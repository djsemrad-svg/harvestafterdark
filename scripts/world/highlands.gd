class_name Highlands
## Frostback Highlands (Dec 13, Daniel: "a northern wild map: a mountain area past the Ridge, with height and
## regional flora and fauna"; then: "wide, in some cases whole-screen natural platforms that feed into more platforms.
## It should go up and up and up with offshoots to explore, abandoned structures"). A gap in the Ridge Path's cliffs
## opens onto the foot of a mountain, 96 x 112 tiles, built as five tiers (Terrain.FIXED "highlands"): the big first
## shelf (A, level 1) holds a survivor outpost and a ranger station on its east shelf; a lodge sits on a plateau of its
## own off to the east (E); the main way climbs on by steps, zig-zagging, through the hunters' hillside (B), the weather
## station (C) to the radio relay and its bunker on the summit (D). A checkpoint and a tarn sit at the foot.
## It sits at latitude 0 (Climate.LAT), the coldest, windiest, snowiest place there is, so Climate gives it
## birch-heavy trees, snowshoe hares and ravens, frost-split stones and mushrooms under the trees.
## Built at its real size (not through MapScale). Coordinates are real tiles.

const OUT := {"id": "highlands", "name": "Frostback Highlands", "w": 96, "h": 112, "seed": 0xf20573ac}
const ENTRY_X := 11            # the trail comes in at the bottom edge (3 wide: 10..12)
const PASS := Vector2i(5, 0)   # on the Ridge Path: the gap in the cliffs (2 wide, 5 tall)
## Trails (2 wide dirt, one run per tier, joining each tier's steps; Terrain picks the steps' column near "at")
const TRAILS := [
	[Vector2(11, 111), Vector2(11, 104), Vector2(16, 97), Vector2(20, 90), Vector2(21, 84)],                      # foot to the first steps
	[Vector2(21, 79), Vector2(28, 73), Vector2(40, 67), Vector2(52, 60)],                                          # shelf A to the second steps
	[Vector2(52, 55), Vector2(42, 49), Vector2(28, 43), Vector2(15, 38)],                                          # hillside B to the third
	[Vector2(14, 33), Vector2(21, 27), Vector2(30, 22)],                                                           # station terrace C to the fourth
	[Vector2(30, 16), Vector2(30, 12)],                                                                            # summit D
	[Vector2(52, 60), Vector2(62, 56), Vector2(68, 46), Vector2(74, 38), Vector2(78, 34)],                         # east shelf up to the lodge steps
	[Vector2(78, 29), Vector2(78, 24), Vector2(80, 22)],                                                           # lodge plateau E
	[Vector2(62, 56), Vector2(72, 62), Vector2(80, 68)],                                                           # to the ranger station
]
const TARN := Vector3(66, 97, 8.0)      # centre x, y and half width of the mountain tarn (at the foot, off the tiers)
const LOOKOUT := Vector2i(33, 9)        # the summit cairn

## The places you can walk into: [id, art kind, door_x, bottom row, name, loot tags, quality, foes]
const BUILDINGS := [
	{"id": "hl_ranger", "kind": "hl_ranger", "door_x": 80, "y1": 71, "room": "cabin", "name": "Frostback Ranger Station", "tags": ["home", "wilderness", "clothing"], "q": 0.4, "foes": [["shambler", 1], ["stalker", 1]]},
	{"id": "hl_lodge1", "kind": "hc_aframe", "door_x": 74, "y1": 25, "room": "cabin", "name": "Ski Lodge, West Wing", "tags": ["home", "kitchen", "clothing"], "q": 0.35, "foes": [["shambler", 2]]},
	{"id": "hl_lodge2", "kind": "hc_aframe", "door_x": 85, "y1": 25, "room": "diner", "name": "Ski Lodge Lounge", "tags": ["kitchen", "home"], "q": 0.35, "foes": [["shambler", 1], ["runner", 1]]},
	{"id": "hl_hunt1", "kind": "hc_aframe", "door_x": 22, "y1": 50, "room": "cabin", "name": "Hunters' Cabin 1", "tags": ["home", "wilderness", "gun_store"], "q": 0.4, "foes": [["shambler", 1], ["crawler", 1]]},
	{"id": "hl_hunt2", "kind": "hc_aframe", "door_x": 38, "y1": 48, "room": "cabin", "name": "Hunters' Cabin 2", "tags": ["home", "wilderness"], "q": 0.35, "foes": [["lurcher", 1]]},
	{"id": "hl_weather", "kind": "hl_weather", "door_x": 40, "y1": 29, "room": "cabin", "name": "Weather Station", "tags": ["hardware", "wilderness", "home"], "q": 0.5, "foes": [["stalker", 1], ["shambler", 1]]},
	{"id": "hl_armory", "kind": "hl_armory", "door_x": 82, "y1": 13, "room": "police", "name": "Post 12 Armory", "tags": ["military", "gun_store", "police"], "q": 0.9, "foes": [["soldier", 2], ["riot", 2]]},
	{"id": "hl_relay", "kind": "hl_relay", "door_x": 22, "y1": 12, "room": "cabin", "name": "Relay Station 7 and Bunker", "tags": ["military", "hardware"], "q": 0.6, "foes": [["stalker", 2], ["screamer", 1]]},
]

const FOES := {"day": [4, 7], "night": [8, 12], "asleep": 0.3,
	"night_text": "The wind is dying down. Something is walking in the snow.",
	"table": [["shambler", 30], ["stalker", 20], ["lurcher", 14], ["crawler", 10], ["runner", 8], ["screamer", 2]],
	"fixed": [{"x": 70, "y": 68, "type": "stalker", "chance": 0.6}, {"x": 34, "y": 10, "type": "stalker", "chance": 0.7}]}

## Forage that grows only up here, one per season: [name, season, price, hunger, thirst, energy, hp, desc]
const FORAGE := {
	"wild_ramps": ["Wild Ramps", "spring", 60, 6, 1, 16, 3, "Broad green leaves with a garlic bite, up through the last of the melt."],
	"bilberry": ["Bilberry", "summer", 70, 5, 5, 12, 2, "Small dark berries that grow low among the mountain rocks. Stains your fingers blue."],
	"juniper_berry": ["Juniper Berry", "autumn", 75, 3, 1, 14, 2, "Dusty blue berries off the wind-bent junipers. Sharp and resiny."],
	"spruce_tips": ["Spruce Tips", "winter", 65, 4, 2, 22, 4, "Pale green buds picked from under the snow. Tastes of pine and lemon, and keeps the cold out."],
}
const FORAGE_PER_DAY := [1, 3]
const FORAGE_CAP := 6

static func register(d) -> void:
	for id in FORAGE:
		var g: Array = FORAGE[id]
		d.def_item(id, {"name": g[0], "cat": "forage", "price": g[2], "edible": {"hunger": g[3], "thirst": g[4], "energy": g[5], "hp": g[6]},
			"desc": "%s Found only in the Frostback Highlands, in %s." % [g[7], str(g[1])], "icon": {"s": "berry" if id in ["bilberry", "juniper_berry"] else "leaf", "c": "#7a8fb8" if id in ["bilberry", "juniper_berry"] else "#8fb878"}})
	for f in d.forage:      # the common wild forage of the ridge grows here too
		var maps: Array = d.forage[f].maps
		if maps.has("mountain") and not maps.has(OUT.id): maps.append(OUT.id)
	for k in [["hl_ranger", "RANGER STATION"], ["hl_weather", "WEATHER STATION"], ["hl_relay", "RELAY 7"], ["hl_armory", "ARMORY"]]:      # the Camp Office picture with its own name boards (tools/highlands_art.py)
		d.buildings[k[0]] = d.buildings.get("hc_office", d.buildings.get("d_ranger", {})).duplicate(true)
		d.buildings[k[0]].sign = k[1]
	d.location_names[OUT.id] = OUT.name
	for b in BUILDINGS: d.location_names[b.id] = b.name
	var found := false
	for r in d.regions:
		if r.id == OUT.id: found = true
	if not found:
		d.regions.append({"id": OUT.id, "name": OUT.name, "gx": 4, "gy": 0, "gw": 1, "gh": 1, "maps": [OUT.id] + BUILDINGS.map(func(b): return b.id)})

static func all_maps(world_seed: int) -> Dictionary:
	var out := {OUT.id: outdoor(world_seed)}
	var m: GameMap = out[OUT.id]
	for b in BUILDINGS:
		var st = null
		for sx in m.structures:
			if sx.get("id", "") == b.id: st = sx
		if st == null: continue
		var bb: Dictionary = b.duplicate(true)
		bb.x = st.x; bb.y = st.y; bb.w = st.w; bb.h = st.h
		var room := Districts.interior(OUT.id, bb)
		room.mood = "cold"
		for w in room.warps:
			if w.get("to", "") == OUT.id:
				w.tx = int(st.door_x); w.ty = int(st.door_y) + 1
		out[b.id] = room
	return out

## The Ridge Path end: the gap in the cliffs at the north-west, a trail marker, and the way up. Called on the mountain map.
static func link_ridge(mt: GameMap) -> void:
	if mt == null: return
	for y in range(0, 5):
		for x in [PASS.x, PASS.x + 1]:
			var o = mt.get_obj(x, y)
			if o != null: mt.remove_obj(x, y)
			mt.set_tile(x, y, "dirt")
			mt.solid_mask[y * mt.w + x] = 0
	for y in range(5, 11):      # the way down from the gap: bare dirt, nothing left standing on it or beside it
		for x in range(PASS.x - 1, PASS.x + 3):
			var o2 = mt.get_obj(x, y)
			if o2 != null: mt.remove_obj(x, y)
			if x in [PASS.x, PASS.x + 1]: mt.set_tile(x, y, "dirt")
	mt.warps.append({"x": PASS.x, "y": 0, "w": 2, "h": 1, "to": OUT.id, "tx": ENTRY_X, "ty": OUT.h - 2, "dir": "up"})
	mt.clear.append(Rect2i(PASS.x - 2, 0, 6, 8))
	if mt.get_obj(PASS.x + 3, 6) == null:
		mt.add_obj(PASS.x + 3, 6, "sign", {"text": "FROSTBACK HIGHLANDS. Switchback trail, 3 mi to the lookout. Bring a coat. Someone has added: \"and a gun\"."})

static func _dist_to_line(p: Vector2, pts: Array) -> float:
	var best := 1e9
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]; var b: Vector2 = pts[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best

static func _tier(x: int, y: int) -> int:
	var t := 0
	for fz in Terrain.FIXED.get(OUT.id, []):
		if x >= int(fz[0]) and x < int(fz[0]) + int(fz[2]) and y >= int(fz[1]) and y < int(fz[1]) + int(fz[3]): t = maxi(t, int(fz[7]))
	return t

## Within three tiles of a tier's edge or foot: only things Terrain can build around (no boulders) stand here.
static func _edge(x: int, y: int) -> bool:
	for fz in Terrain.FIXED.get(OUT.id, []):
		var x0 := int(fz[0]); var y0 := int(fz[1]); var w := int(fz[2]); var h := int(fz[3])
		if Rect2i(x0 - 3, y0 - 3, w + 6, h + 9).has_point(Vector2i(x, y)) and not Rect2i(x0 + 3, y0 + 3, w - 6, h - 6 - 3).has_point(Vector2i(x, y)): return true
	return false

static func outdoor(world_seed: int) -> GameMap:
	var m := GameMap.new(OUT.id, int(OUT.w), int(OUT.h), "grass")
	m.outdoor = true
	m.fish_zone = "lake"
	m.foes = FOES.duplicate(true)
	var r := RandomNumberGenerator.new()
	r.seed = world_seed ^ int(OUT.seed)
	# the peaks: a wall of cliff across the back
	m.fill(0, 0, m.w, 5, "cliff")
	# the tarn at the foot, with a rim of bare shore
	m.ellipse(int(TARN.x), int(TARN.y), TARN.z + 1.2, 5.2, "sand")
	m.ellipse(int(TARN.x), int(TARN.y), TARN.z, 4.0, "water")
	# the trails
	for tr in TRAILS:
		for y in m.h:
			for x in m.w:
				if m.tile_at(x, y) == "grass" and _dist_to_line(Vector2(x + 0.5, y + 0.5), tr) <= 1.05: m.set_tile(x, y, "dirt")
	m.warps.append({"x": ENTRY_X - 1, "y": m.h - 1, "w": 3, "h": 1, "to": "mountain", "tx": PASS.x, "ty": 6, "dir": "down"})
	m.clear.append(Rect2i(ENTRY_X - 4, m.h - 8, 9, 8))
	# ---- the buildings: ranger station, lodge, hunters' cabins, weather station, relay and bunker
	for b in BUILDINGS:
		var meta: Dictionary = MapScale.building_meta().get(str(b.kind), {})
		var st := {"id": b.id, "kind": b.kind, "x": int(b.door_x) - 2, "y": int(b.y1) - 5, "w": 5, "h": 6, "door_x": int(b.door_x), "door_y": int(b.y1)}
		if not meta.is_empty(): MapScale.fit_to_art(st, 1)
		st.warp = {"to": b.id, "tx": 6, "ty": 9, "dir": "up"}
		m.add_structure(st)
		MapScale.front(m, st)
		if st.get("porch", false): m.fill(int(b.door_x) + 2, int(b.y1) - 1, 1, 4, "dirt")
		else: m.fill(int(b.door_x), int(b.y1) + 1, 1, 2, "dirt")
	for fz in Terrain.FIXED.get(OUT.id, []):      # no scatter in the column beside each tier, so Terrain never finds a pocket cut off by a rise
		for cx in [int(fz[0]) - 1, int(fz[0]) + int(fz[2])]:
			if cx >= 1 and cx <= m.w - 2: m.clear.append(Rect2i(cx, int(fz[1]), 1, int(fz[3]) + 3))
	m.clear.append(Rect2i(64, 5, 5, 52))      # the lane between the hillside and the lodge plateau stays open (so no pocket is cut off)
	# ---- the checkpoint at the foot: sandbags and jersey barriers either side of the trail, wrecks pushed off it
	for x in [7, 8, 9, 13, 14, 15]: m.add_obj(x, 100, "sandbags")
	for x in [5, 6, 16, 17]: m.add_obj(x, 100, "jersey_barrier")
	m.add_obj(18, 98, "car_wreck", {"w": 4, "h": 2}); m.add_obj(4, 103, "tire_stack"); m.add_obj(20, 103, "suitcase")
	m.add_obj(14, 102, "sign", {"text": "CHECKPOINT. HIGH GROUND. Turn back or be searched. Someone has crossed out SEARCHED."})
	m.clear.append(Rect2i(int(TARN.x) + 8, int(TARN.y) - 2, 7, 6))      # nothing grows round the tarn sign, so it can always be reached
	m.add_obj(int(TARN.x) + 11, int(TARN.y) + 1, "sign", {"text": "FROSTBACK TARN. No swimming. The fishing is good through the ice, they say."})
	m.add_obj(24, 94, "toppled_sign")
	# ---- shelf A: the survivor outpost by the second steps, a road bend with wrecks, camp gear
	for c in [[46, 63], [47, 63], [48, 63], [56, 63], [57, 63], [58, 63]]: m.add_obj(c[0], c[1], "sandbags")
	for c in [[55, 66, 0], [44, 68, 1]]: m.add_obj(c[0], c[1], "camp_tarp", {"v": c[2], "w": 3, "h": 2})
	m.add_obj(50, 68, "campfire_ring"); m.add_obj(48, 67, "camp_log_bench", {"w": 2}); m.add_obj(52, 70, "camp_picnic", {"v": 0, "w": 2})
	m.add_obj(58, 69, "supply_crate", {"loot": ["military", "wilderness", "home"], "quality": 0.45}); m.add_obj(43, 65, "barricade")
	m.add_obj(51, 61, "sign", {"text": "OUTPOST. We hold the stairs. Knock, then say your name, then wait."})
	m.lights.append({"x": 50, "y": 68, "r": 70, "fire": true})
	m.add_obj(30, 70, "car_wreck", {"w": 4, "h": 2}); m.add_obj(36, 74, "suitcase"); m.add_obj(10, 62, "tire_stack"); m.add_obj(12, 70, "toppled_sign")
	m.add_obj(8, 74, "road_crack"); m.add_obj(11, 74, "road_crack"); m.add_obj(14, 76, "road_crack")
	# the east shelf: the ranger station's yard
	m.clear.append(Rect2i(70, 60, 24, 18))
	for x in [74, 75, 76, 85, 86, 87]: m.add_obj(x, 74, "chain_fence")
	m.add_obj(90, 68, "log_pile"); m.add_obj(89, 71, "supply_crate", {"loot": ["wilderness", "home", "hardware"], "quality": 0.5})
	m.add_obj(72, 66, "van_wreck", {"w": 5, "h": 1}); m.add_obj(90, 60, "toppled_sign"); m.add_obj(68, 52, "tire_stack")
	m.add_obj(78, 75, "sign", {"text": "FROSTBACK RANGER STATION. Fire danger today: [scratched out]. Check in before you go up."})
	# ---- plateau E: the lodge (two wings, a fire pit, picnic tables)
	m.add_obj(80, 22, "campfire_ring"); m.add_obj(77, 21, "camp_log_bench", {"w": 2}); m.add_obj(79, 24, "camp_log_bench", {"w": 2})
	m.add_obj(70, 26, "camp_picnic", {"v": 1, "w": 2}); m.add_obj(90, 26, "camp_picnic", {"v": 2, "w": 2}); m.add_obj(91, 22, "camp_bbq")
	m.add_obj(75, 19, "sign", {"text": "FROSTBACK LODGE. Closed for the season. Skis rented at the Lounge. Under it, in grease pencil: \"the season ended\"."})
	m.add_obj(71, 20, "supply_crate", {"loot": ["home", "kitchen", "sports"], "quality": 0.4}); m.add_obj(91, 20, "tire_stack")
	Outpost.build(m)      # the army's Forward Observation Post 12 fills the north half of the plateau
	m.lights.append({"x": 80, "y": 22, "r": 64, "fire": true})
	# ---- hillside B: the hunters' cabins, an old road, a stash
	m.add_obj(30, 44, "campfire_ring"); m.add_obj(28, 43, "camp_log_bench", {"w": 2}); m.add_obj(10, 44, "log_pile"); m.add_obj(44, 45, "log_pile")
	m.add_obj(8, 45, "camp_tarp", {"v": 2, "w": 3, "h": 2}); m.add_obj(14, 49, "supply_crate", {"loot": ["wilderness", "gun_store"], "quality": 0.5})
	m.add_obj(46, 40, "camp_tarp", {"v": 1, "w": 3, "h": 2}); m.add_obj(54, 50, "suitcase"); m.add_obj(58, 44, "toppled_sign"); m.add_obj(56, 12, "tire_stack")
	m.add_obj(33, 41, "sign", {"text": "HUNTERS' HILL. Hunting by permit. Permits issued at the ranger station, which is closed."})
	m.lights.append({"x": 30, "y": 44, "r": 60, "fire": true})
	# ---- terrace C: the weather station and its mast of poles
	for c in [[18, 25], [24, 25], [30, 25]]: m.add_obj(c[0], c[1], "power_pole")      # (above the tier's lake, which fills the rows along its edge)
	m.add_obj(47, 30, "supply_crate", {"loot": ["hardware", "wilderness"], "quality": 0.5}); m.add_obj(10, 20, "van_wreck", {"w": 5, "h": 1}); m.add_obj(46, 20, "tire_stack")
	m.add_obj(36, 31, "sign", {"text": "WEATHER STATION. Readings every six hours. The last one is dated the day the radio went quiet."})
	# ---- the summit D: the lookout cairn, the relay's turbines and poles, the bunker's door
	m.add_obj(LOOKOUT.x, LOOKOUT.y + 1, "campfire_ring"); m.lights.append({"x": LOOKOUT.x, "y": LOOKOUT.y + 1, "r": 60, "fire": true})
	m.add_obj(LOOKOUT.x + 3, LOOKOUT.y, "supply_crate", {"loot": ["military", "wilderness", "hardware"], "quality": 0.6})
	m.add_obj(LOOKOUT.x - 3, LOOKOUT.y, "suitcase")
	m.add_obj(LOOKOUT.x, LOOKOUT.y - 2, "sign", {"text": "FROSTBACK SUMMIT. 6,100 ft. On a clear day you can see the whole county. Someone has drawn the town in the frost on the glass, with a heart over the farms."})
	m.add_obj(16, 7, "ridge_turbine", {"w": 2}); m.add_obj(37, 7, "ridge_turbine", {"w": 2})
	for c in [[26, 6], [29, 6], [32, 6], [35, 6]]: m.add_obj(c[0], c[1], "power_pole")
	m.add_obj(28, 13, "sign", {"text": "RELAY STATION 7. Authorized personnel. The door is propped open with a cinder block, from the inside."})
	m.add_obj(31, 13, "supply_crate", {"loot": ["military", "hardware"], "quality": 0.6}); m.add_obj(17, 13, "rubble"); m.add_obj(18, 13, "rubble")
	m.add_obj(38, 13, "jersey_barrier"); m.add_obj(39, 13, "jersey_barrier")
	# ---- the edge of the map, then the mountainside
	MapBuilder._border(m, r, [Rect2i(ENTRY_X - 1, m.h - 1, 3, 1), Rect2i(0, 0, m.w, 5)])
	for kk in m.objects.keys():
		var o: Dictionary = m.objects[kk]
		if m.tile_at(int(o.x), int(o.y)) != "grass" and str(o.type) in ["tree", "pine"]: m.objects.erase(kk)
	var stairs: Array = []      # keep the stairs' columns open (Terrain picks them near "at")
	for fz in Terrain.FIXED.get(OUT.id, []):
		stairs.append(Rect2i(int(fz[8]) - 2, int(fz[1]) + int(fz[3]) - 3, 6, 9))
	for y in range(5, m.h - 1):
		for x in range(1, m.w - 1):
			if not MapBuilder._open(m, x, y): continue
			var near_stairs := false
			for sr in stairs:
				if sr.has_point(Vector2i(x, y)): near_stairs = true
			if near_stairs: continue
			var tier := _tier(x, y)
			var alpine: float = clampf(float(tier) / 4.0, 0.0, 1.0)      # bare rock and scree the higher you go
			var lowland: float = 1.0 - alpine
			var v := r.randf()
			var near_tree := false
			for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var o = m.get_obj(x + dd.x, y + dd.y)
				if o != null and str(o.type) in ["tree", "pine"]: near_tree = true
			var tree_p := 0.01 + 0.12 * lowland * lowland
			var rock_p := 0.04 + 0.08 * alpine
			if v < tree_p: m.add_obj(x, y, "pine" if r.randf() < 0.65 else "tree")
			elif v < tree_p + rock_p: m.add_obj(x, y, "boulder" if (r.randf() < 0.1 + 0.25 * alpine and not _edge(x, y)) else "rock")
			elif v < tree_p + rock_p + 0.035: m.add_obj(x, y, "weeds")
			elif v < tree_p + rock_p + 0.05: m.add_obj(x, y, "twig")
			elif near_tree and v < tree_p + rock_p + 0.09: m.add_obj(x, y, "rg_mush", {"v": r.randi_range(0, 5)})      # mushrooms under the northern trees
			elif v < tree_p + rock_p + 0.04 + 0.06 + 0.05 * alpine: m.add_obj(x, y, "rg_pebbles", {"v": r.randi_range(0, 3)})      # frost-split stones
	return m

## Each morning a find or two from the season grows in the shelter of the rocks and pines (at most FORAGE_CAP).
static func daily(maps: Dictionary, r: RandomNumberGenerator) -> void:
	var m: GameMap = maps.get(OUT.id)
	if m == null: return
	var season: String = Game.season()
	var ids: Array = FORAGE.keys().filter(func(k): return FORAGE[k][1] == season)
	if ids.is_empty(): return
	var have := 0
	for kk in m.objects:
		if m.objects[kk].type == "forage" and FORAGE.has(str(m.objects[kk].get("item", ""))): have += 1
	var n := mini(FORAGE_CAP - have, r.randi_range(FORAGE_PER_DAY[0], FORAGE_PER_DAY[1]))
	var tries := 0
	while n > 0 and tries < 300:
		tries += 1
		var x := r.randi_range(2, m.w - 3)
		var y := r.randi_range(7, m.h - 3)
		if m.tile_at(x, y) != "grass" or not m.tile_free(x, y) or m.is_clear(x, y): continue
		var sheltered := false
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var o = m.get_obj(x + d.x, y + d.y)
			if o != null and str(o.type) in ["rock", "boulder", "pine", "tree"]: sheltered = true
		if not sheltered: continue
		m.add_obj(x, y, "forage", {"item": ids[r.randi() % ids.size()]})
		n -= 1
