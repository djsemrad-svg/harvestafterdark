class_name Hollow
## Cedar Hollow (Dec 7, Daniel: "an extension to the river ... a nice, rich nature area with some loot ... a few
## zombies for a little action, something cool and naturey"; he picked the old-growth grove and the abandoned
## summer camp, a few infected with more at night, open from the start).
##
## Down the river from Brightwater: the sandy bank past the bait shack runs off the east edge of town into the
## hollow. The river winds through it and turns south. North of it the old-growth grove (giant trees from LimeZu's
## Modern Zoo, `objects/giant_tree_<season>_<v>`, and forage you only find under them), north-east the abandoned
## Camp Kettlewood (A-frame cabins you can search, the mess hall, the camp office, lean-tos, picnic tables, a fire
## pit, a dock and canoes), south over a footbridge the deep woods and a meadow of tall grass with an old hunter's
## stash. Raised ground, waterfalls and tall grass come from `Terrain` and `TallGrass` like the other wild places.
##
## Built at its real size (not through MapScale). Coordinates below are real tiles.

const OUT := {"id": "hollow", "name": "Cedar Hollow", "w": 96, "h": 64, "seed": 0xcedaf}
const ENTRY_Y := 31            # the sand bank from town comes in here at the west edge (2 rows)
const TOWN_EXIT := Vector2i(111, 66)      # where the town's sand bank meets its east edge (real town tiles)

## The river's middle line (it runs off the west edge into town and out of the south edge)
const RIVER := [Vector2(-3, 36), Vector2(10, 36), Vector2(22, 38.5), Vector2(34, 37), Vector2(46, 34.5),
	Vector2(56, 35.5), Vector2(64, 40), Vector2(69, 47), Vector2(71, 56), Vector2(71, 67)]
const RIVER_HALF := 2.7
## Dirt trails (2 wide): along the north bank to the camp, up into the grove, and south over the footbridge
const TRAILS := [
	[Vector2(8, 31), Vector2(20, 31), Vector2(30, 30), Vector2(40, 29), Vector2(50, 27), Vector2(62, 25)],
	[Vector2(24, 30), Vector2(22, 24), Vector2(18, 17), Vector2(12, 11)],
	[Vector2(33, 42), Vector2(31, 49), Vector2(26, 55)],
]
const BRIDGE := Rect2i(32, 32, 3, 10)      # the footbridge over the river (only its water and bank tiles)
const GROVE := Rect2i(2, 2, 44, 25)
const CAMP := Rect2i(50, 3, 44, 27)
const MEADOW := Rect2i(8, 46, 30, 14)

## The camp's buildings: [id, kind, door_x, bottom row, room or "", name, loot tags, quality, foes]
const BUILDINGS := [
	{"id": "hc_cabin1", "kind": "hc_aframe", "door_x": 56, "y1": 12, "room": "cabin", "name": "Cabin 1 (Otters)", "tags": ["home", "clothing", "wilderness"], "q": 0.25, "foes": [["shambler", 1], ["crawler", 1]]},
	{"id": "hc_cabin2", "kind": "hc_aframe", "door_x": 66, "y1": 12, "room": "cabin", "name": "Cabin 2 (Foxes)", "tags": ["home", "clothing", "wilderness"], "q": 0.25, "foes": [["shambler", 2]]},
	{"id": "hc_cabin3", "kind": "hc_aframe", "door_x": 76, "y1": 12, "room": "cabin", "name": "Cabin 3 (Herons)", "tags": ["home", "wilderness"], "q": 0.3, "foes": [["lurcher", 1], ["shambler", 1]]},
	{"id": "hc_mess", "kind": "hc_aframe", "door_x": 87, "y1": 12, "room": "diner", "name": "Kettlewood Mess Hall", "tags": ["kitchen", "home"], "q": 0.3, "foes": [["shambler", 2], ["runner", 1]]},
	{"id": "hc_office", "kind": "hc_office", "door_x": 84, "y1": 27, "room": "cabin", "name": "Camp Office", "tags": ["home", "wilderness", "clothing"], "q": 0.4, "foes": [["stalker", 1], ["shambler", 1]]},
]

const FOES := {"day": [3, 5], "night": [7, 10], "asleep": 0.25,
	"night_text": "It's dark in the hollow. Things are moving between the trees.",
	"table": [["shambler", 32], ["lurcher", 16], ["stalker", 18], ["crawler", 10], ["runner", 8], ["screamer", 3]],
	"fixed": [{"x": 66, "y": 18, "type": "shambler", "chance": 0.7}, {"x": 20, "y": 52, "type": "stalker", "chance": 0.6}]}

## Forage that only grows in the grove, under the giant trees: [name, season, price, hunger, thirst, energy, hp, desc]
const GROVE_FORAGE := {
	"goldenseal": ["Goldenseal", "spring", 180, 2, 1, 20, 8, "A golden root from the deep shade under the old trees. Bitter, and good for what ails you."],
	"lions_mane": ["Lion's Mane", "summer", 200, 10, 2, 25, 4, "A shaggy white mushroom that grows on the trunks of very old trees. Tastes like crab, people say."],
	"hen_of_woods": ["Hen of the Woods", "autumn", 220, 12, 0, 22, 4, "A frilly brown mushroom that grows in a ring at the foot of an old giant. Rich, and rare."],
	"chaga": ["Chaga", "winter", 200, 2, 4, 30, 6, "A black, cracked lump that grows on old bark in the cold. Steeped, it makes a warming tea."],
}
const GROVE_PER_DAY := [1, 2]
const GROVE_CAP := 4
const GIANTS := [[8, 9], [17, 6], [29, 8], [39, 12], [10, 20], [24, 17], [36, 22], [4, 14], [44, 6]]

static func register(d) -> void:
	for id in GROVE_FORAGE:
		var g: Array = GROVE_FORAGE[id]
		d.def_item(id, {"name": g[0], "cat": "forage", "price": g[2], "edible": {"hunger": g[3], "thirst": g[4], "energy": g[5], "hp": g[6]},
			"desc": "%s Found only in the old-growth grove at Cedar Hollow, in %s." % [g[7], str(g[1])], "icon": {"s": "mushroom", "c": "#b89060"}})
	# the common wild forage of the woods grows here too
	for f in d.forage:
		var maps: Array = d.forage[f].maps
		if maps.has("mountain") and not maps.has(OUT.id): maps.append(OUT.id)
	d.obj_defs["giant_tree"] = {"solid": true, "fixture": true, "name": "Old-Growth Tree"}
	d.obj_defs["camp_arch"] = {"solid": false, "fixture": true}
	for t in ["camp_tarp", "camp_picnic", "camp_bbq", "camp_log_bench", "camp_axe_stump"]:
		d.obj_defs[t] = {"solid": true, "fixture": true}
	d.obj_defs["camp_tarp"].w = 3; d.obj_defs["camp_tarp"].h = 2
	d.obj_defs["camp_picnic"].w = 2
	d.obj_defs["camp_log_bench"].w = 2
	# the Camp Office: the Ranger Station's mobile home with its own name board (art from tools/hollow_art.py)
	d.buildings["hc_office"] = d.buildings.get("d_ranger", {}).duplicate(true)
	d.buildings["hc_office"].sign = "CAMP OFFICE"
	d.buildings["hc_aframe"] = {"roof": "#4a4a5a", "roof2": "#3a3a48", "wall": "#b08a5a", "trim": "#4a3020", "windows": 1, "condition": 1, "nosign": true}
	d.location_names[OUT.id] = OUT.name
	for b in BUILDINGS:
		if b.has("room"): d.location_names[b.id] = b.name
	var found := false
	for r in d.regions:
		if r.id == "coast": r.gx = 8; r.gw = 1      # Gull Point moves over one square on the journal map
		if r.id == OUT.id: found = true
	if not found:
		d.regions.append({"id": OUT.id, "name": OUT.name, "gx": 7, "gy": 5, "gw": 1, "gh": 1,
			"maps": [OUT.id] + BUILDINGS.map(func(b): return b.id)})

static func all_maps(world_seed: int) -> Dictionary:
	var out := {OUT.id: outdoor(world_seed)}
	var m: GameMap = out[OUT.id]
	for b in BUILDINGS:
		var st = null
		for s in m.structures:
			if s.get("id", "") == b.id: st = s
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

## The town end: a way out along the sand at the east edge, and a sign. Called on the real (scaled) town.
static func link_town(town: GameMap) -> void:
	if town == null: return
	town.warps.append({"x": TOWN_EXIT.x, "y": TOWN_EXIT.y, "w": 1, "h": 2, "to": OUT.id, "tx": 1, "ty": ENTRY_Y, "dir": "right"})
	for y in [TOWN_EXIT.y, TOWN_EXIT.y + 1]:
		var o = town.get_obj(TOWN_EXIT.x, y)
		if o != null: town.remove_obj(TOWN_EXIT.x, y)
		town.solid_mask[y * town.w + TOWN_EXIT.x] = 0
	if town.get_obj(TOWN_EXIT.x - 2, TOWN_EXIT.y - 1) == null:
		town.add_obj(TOWN_EXIT.x - 2, TOWN_EXIT.y - 1, "sign", {"anchor": true,
			"text": "CEDAR HOLLOW, 1 MI. CAMP KETTLEWOOD. A kid's drawing of a fish is taped under it, faded white."})

static func _dist_to_line(p: Vector2, pts: Array) -> float:
	var best := 1e9
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]; var b: Vector2 = pts[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best

static func outdoor(world_seed: int) -> GameMap:
	var m := GameMap.new(OUT.id, int(OUT.w), int(OUT.h), "grass")
	m.outdoor = true
	m.district = OUT.id
	m.fish_zone = "river"
	m.foes = FOES.duplicate(true)
	var r := RandomNumberGenerator.new()
	r.seed = world_seed ^ int(OUT.seed)
	# the river, a sandy bank where the town's sand comes in, the trails
	for y in m.h:
		for x in m.w:
			var d := _dist_to_line(Vector2(x + 0.5, y + 0.5), RIVER)
			if d <= RIVER_HALF: m.set_tile(x, y, "water")
			elif x < 9 and y >= ENTRY_Y and y < 34: m.set_tile(x, y, "sand")
	for tr in TRAILS:
		for y in m.h:
			for x in m.w:
				if m.tile_at(x, y) == "grass" and _dist_to_line(Vector2(x + 0.5, y + 0.5), tr) <= 1.05: m.set_tile(x, y, "dirt")
	for y in range(BRIDGE.position.y - 2, BRIDGE.end.y + 1):
		for x in range(BRIDGE.position.x, BRIDGE.end.x):
			if m.tile_at(x, y) == "water": m.set_tile(x, y, "bridge")
			elif m.tile_at(x, y) == "grass": m.set_tile(x, y, "dirt")      # the trail down to the bridge and off it
	# TOWN_EXIT is already in real town tiles: "scaled_tx" stops MapScale.fix_arrivals doubling it (Dec 8: it put
	# you about 110 tiles past the town's edge, so you couldn't get back)
	m.warps.append({"x": 0, "y": ENTRY_Y, "w": 1, "h": 2, "to": "town", "tx": TOWN_EXIT.x - 1, "ty": TOWN_EXIT.y, "dir": "left", "scaled_tx": true})
	m.clear.append_array([Rect2i(0, ENTRY_Y - 2, 10, 6), Rect2i(BRIDGE.position.x - 1, BRIDGE.position.y - 2, BRIDGE.size.x + 2, BRIDGE.size.y + 4)])
	for tr in TRAILS:
		for p in tr: m.clear.append(Rect2i(int(p.x) - 2, int(p.y) - 2, 5, 5))
	# ---- Camp Kettlewood
	m.clear.append(Rect2i(CAMP.position.x, CAMP.position.y + 6, CAMP.size.x, CAMP.size.y - 6))
	for b in BUILDINGS:
		var meta: Dictionary = MapScale.building_meta().get(str(b.kind), {})
		var s := {"id": b.id, "kind": b.kind, "x": int(b.door_x) - 2, "y": int(b.y1) - 5, "w": 5, "h": 6, "door_x": int(b.door_x), "door_y": int(b.y1)}
		if not meta.is_empty(): MapScale.fit_to_art(s, 1)
		s.warp = {"to": b.id, "tx": 6, "ty": 9, "dir": "up"}
		m.add_structure(s)
		MapScale.front(m, s)      # Dec 8: the office's deck: up its steps and in at the real door
		if s.get("porch", false): m.fill(int(b.door_x) + 2, int(b.y1) - 1, 1, 4, "dirt")      # path to the foot of the steps
		else: m.fill(int(b.door_x), int(b.y1) + 1, 1, 2, "dirt")
	m.fill(54, 14, 36, 2, "dirt")       # the path along the cabins
	m.fill(64, 16, 2, 9, "dirt")        # down to the fire pit and the trail
	m.add_obj(63, 25, "camp_arch")
	m.add_obj(60, 26, "sign", {"text": "CAMP KETTLEWOOD. Est. 1961. \"Leave it better than you found it.\" Someone has scratched a tally of days into the post: it stops at forty-one."})
	m.add_obj(66, 20, "campfire_ring")
	for c in [[62, 19], [69, 19], [62, 22], [69, 22]]: m.add_obj(c[0], c[1], "camp_log_bench", {"w": 2})
	for c in [[78, 17, 0], [82, 17, 1], [78, 20, 1]]: m.add_obj(c[0], c[1], "camp_picnic", {"v": c[2], "w": 2})
	m.add_obj(85, 17, "camp_bbq")
	for c in [[55, 18, 0], [55, 22, 1], [73, 23, 2]]: m.add_obj(c[0], c[1], "camp_tarp", {"v": c[2], "w": 3, "h": 2})
	m.add_obj(59, 22, "camp_axe_stump")
	m.add_obj(51, 17, "outhouse", {"v": 0, "w": 3, "h": 2})
	Districts._place(m, 52, 25, "log_pile")
	m.add_obj(75, 19, "supply_crate", {"loot": ["home", "wilderness", "kitchen"], "quality": 0.35})
	for c in [[60, 15], [72, 15], [82, 15], [67, 23]]: m.add_obj(c[0], c[1], "mine_lamp")      # camp lanterns, still lit
	m.lights = [{"x": 66, "y": 20, "r": 70, "fire": true}]
	# the dock and the canoes pulled up on the bank
	for y in range(30, 37):
		for x in [57, 58]:
			m.set_tile(x, y, "bridge")
	m.add_obj(50, 30, "rowboat", {"v": 0, "w": 4, "h": 2})
	m.add_obj(60, 30, "rowboat", {"v": 2, "w": 4, "h": 2})
	m.add_obj(59, 29, "sign", {"text": "CANOES SIGN OUT AT THE OFFICE. Under it in marker: \"no one's signing anything anymore\"."})
	m.clear.append(Rect2i(49, 28, 16, 4))
	# ---- the meadow over the footbridge: a hunter's stash under a tarp
	m.add_obj(22, 53, "camp_tarp", {"v": 1, "w": 3, "h": 2})
	m.add_obj(26, 54, "supply_crate", {"loot": ["wilderness", "gun_store"], "quality": 0.5})
	m.add_obj(19, 55, "rowboat", {"v": 1, "w": 4, "h": 2})
	m.add_obj(28, 52, "sign", {"text": "PRIVATE LAND. NO HUNTING. Shot full of holes, years ago."})
	m.clear.append(Rect2i(18, 51, 12, 7))
	# ---- the old-growth grove
	for g in GIANTS:
		var gx: int = int(g[0]); var gy: int = int(g[1])
		if m.tile_at(gx, gy) != "grass" or m.tile_at(gx + 1, gy) != "grass": continue
		m.add_obj(gx, gy, "giant_tree", {"v": r.randi() % 4, "w": 2})
	m.add_obj(13, 13, "sign", {"text": "OLD-GROWTH GROVE. Some of these trees were standing before the town was. Please stay on the path."})
	# ---- the edge of the map, then the woods
	MapBuilder._border(m, r, [Rect2i(0, ENTRY_Y, 1, 2)])
	for kk in m.objects.keys():
		var o: Dictionary = m.objects[kk]
		if m.tile_at(int(o.x), int(o.y)) == "water" and str(o.type) in ["tree", "pine"]: m.objects.erase(kk)
	for y in range(1, m.h - 1):
		for x in range(1, m.w - 1):
			if not MapBuilder._open(m, x, y): continue
			var near_water := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if m.tile_at(x + d.x, y + d.y) == "water": near_water = true
			var v := r.randf()
			var grove := GROVE.has_point(Vector2i(x, y))
			if grove:
				# under the giants: ferns and bushes, a few younger trees, mossy boulders
				if _near_giant(x, y): continue
				if v < 0.05: m.add_obj(x, y, "pine" if r.randf() < 0.4 else "tree")
				elif v < 0.12: m.add_obj(x, y, "bush")
				elif v < 0.24: m.add_obj(x, y, "weeds")
				elif v < 0.25: m.add_obj(x, y, "boulder")
				elif v < 0.27: m.add_obj(x, y, "stump")
			elif near_water:
				if v < 0.25: m.add_obj(x, y, "weeds")
			elif MEADOW.has_point(Vector2i(x, y)):
				if v < 0.04: m.add_obj(x, y, "tree")
				elif v < 0.12: m.add_obj(x, y, "weeds")
			else:
				if v < 0.15: m.add_obj(x, y, "pine" if r.randf() < 0.5 else "tree")
				elif v < 0.25: m.add_obj(x, y, "weeds")
				elif v < 0.29: m.add_obj(x, y, "bush")
				elif v < 0.30: m.add_obj(x, y, "boulder")
				elif v < 0.31: m.add_obj(x, y, "big_stump")
	return m

static func _near_giant(x: int, y: int) -> bool:
	for g in GIANTS:
		if x >= int(g[0]) - 2 and x <= int(g[0]) + 3 and y >= int(g[1]) - 1 and y <= int(g[1]) + 1: return true
	return false

## Each morning a find or two from the season grows in the shade at the foot of a giant (at most GROVE_CAP).
static func daily(maps: Dictionary, r: RandomNumberGenerator) -> void:
	var m: GameMap = maps.get(OUT.id)
	if m == null: return
	var season: String = Game.season()
	var ids: Array = GROVE_FORAGE.keys().filter(func(k): return GROVE_FORAGE[k][1] == season)
	if ids.is_empty(): return
	var have := 0
	for kk in m.objects:
		if m.objects[kk].type == "forage" and GROVE_FORAGE.has(str(m.objects[kk].get("item", ""))): have += 1
	var n := mini(GROVE_CAP - have, r.randi_range(GROVE_PER_DAY[0], GROVE_PER_DAY[1]))
	var giants := []
	for kk in m.objects:
		if m.objects[kk].type == "giant_tree": giants.append(m.objects[kk])
	var tries := 0
	while n > 0 and tries < 80 and not giants.is_empty():
		tries += 1
		var g: Dictionary = giants[r.randi() % giants.size()]
		var t := Vector2i(int(g.x) + r.randi_range(-2, 3), int(g.y) + r.randi_range(-1, 2))
		if t.y == int(g.y) and (t.x == int(g.x) or t.x == int(g.x) + 1): continue
		if m.tile_at(t.x, t.y) != "grass" or not m.tile_free(t.x, t.y): continue
		m.add_obj(t.x, t.y, "forage", {"item": ids[r.randi() % ids.size()]})
		n -= 1
