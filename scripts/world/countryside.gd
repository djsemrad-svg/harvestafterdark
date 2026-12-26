class_name Countryside
extends RefCounted
## Roadmap 11 (Dec 25, Daniel: "include all the other farms too. Make sure the player can get to the ocean").
## The country south of the farm, one map after another, every route two-way:
##   your farm (south edge) <-> Willow Grove: a pond and a grove, a few infected about.
##   Willow Grove <-> the Miller place: a run-down farm, a few wanderers, seeds, beans, salvage, a .22 rifle.
##   Miller place <-> Hollis Farm: overrun. Broken defences, three graves and the farmer who dug them.
##   Hollis Farm (west, a side trail) <-> the Kessler homestead: walled in. Roadmap 15 (Dec 25): earn the family's trust
##     through the bucket they lower from the wall (medicine for the boy, then wood and nails for the east wall); the
##     morning after the second, the gate opens and Anna trades through the bucket.
##   Hollis Farm (east) <-> Gull Point and the sea, once Jo has cleared the slide that also blocks the coast road
##     (the same "open_coast" step, so no story lock is skipped).
## Reyes Ranch's move to its own farm (roadmap 13) is the next step; Marisol stays in town for now.
## Real tiles (none of these maps is scaled). Buildings and props are the game's LimeZu pieces.

const W := 60
const H := 44
const MAPS := {
	"willow_grove": {"name": "Willow Grove", "seed": 0x1a77, "lat": 0.45},
	"miller_farm": {"name": "Miller Place", "seed": 0x2b81, "lat": 0.55},
	"hollis_farm": {"name": "Hollis Farm", "seed": 0x3c92, "lat": 0.65},
	"kessler_place": {"name": "Kessler Homestead", "seed": 0x4da3, "lat": 0.66},
}
## Where the routes meet the farm and the coast (real tiles on those maps).
const FARM_GAP := Rect2i(29, 57, 4, 9)        # the trail cut through the farm's south trees
const FARM_EXIT := Rect2i(29, 65, 4, 1)
const COAST_GAP := Rect2i(5, 0, 4, 15)        # Gull Point: from its north edge down to the coast road
const COAST_EXIT := Rect2i(5, 0, 4, 1)
const NATURAL := ["tree", "pine", "weeds", "twig", "rock", "bush", "stump", "big_stump", "boulder", "flower_patch"]

## The Kessler gate and bucket (real tiles), what Anna asks for, and what she pays.
const K_GATE := Vector2i(25, 26)
const K_BUCKET := Vector2i(24, 27)
const K_MEDICINE := ["antibiotics", "med_kit"]
const K_WALL := [["wood", 30], ["nails", 20]]
const K_PAY := 300
const K_GIFT := [["pumpkin_seed", 6], ["garlic_seed", 6], ["honey", 2]]
const ANNA := "Anna Kessler"
const ANNA_FACE := "unassigned_extra_12"

const HOLLIS_DIARY := [
	"A notebook in a bread bag, nailed to the porch post. The first pages are seed orders and rain totals.",
	"\"Clara wants a higher fence. I told her the old one kept the deer out for thirty years. Owen agrees with his mother. He's fourteen and knows everything.\"",
	"\"Sandbags by the gate. Owen and I filled forty today. Lily slept in the wheelbarrow.\"",
	"\"They came over the low side, by the pond, in the night. I should have built it higher.\"",
	"\"I dug three. I'll stay with them. If you're reading this, the seed in the shed is good. Take it. Plant something.\"",
]

static func register(d) -> void:
	for id in MAPS:
		d.location_names[id] = MAPS[id].name
	d.location_names["miller_house"] = "Miller House"; d.location_names["miller_shed"] = "Miller Shed"
	d.location_names["hollis_house"] = "Hollis Farmhouse"; d.location_names["hollis_shed"] = "Hollis Shed"
	d.obj_defs["kessler_bucket"] = {"solid": true, "fixture": true, "name": "Bucket on a Rope"}
	var look := {}
	Faces.wear(look, ANNA_FACE)
	d.shops["kessler_trade"] = {"name": "The Kessler Bucket", "owner": "ruth", "keeper": ANNA, "resident": true, "look": look,
		"map": "kessler_place", "open": 360, "close": 1260, "closed_days": [], "daily_sale": false, "buys": ["crop", "forage"],
		"stock": _stock(d, [["egg", 70], ["milk", 120], ["cheese", 300], ["butter", 160], ["honey", 160], ["smoked_meat", 150],
			["pumpkin_seed", 55], ["garlic_seed", 22], ["corn_seed", 38]])}
	if not d.regions.any(func(r): return r.id == "countryside"):
		d.regions.append({"id": "countryside", "name": "Southern Farms", "gx": 1, "gy": 6, "gw": 3, "gh": 1,
			"maps": MAPS.keys() + ["miller_house", "miller_shed", "hollis_house", "hollis_shed"]})

static func all_maps(world_seed: int) -> Dictionary:
	var out := {}
	out["willow_grove"] = _grove(world_seed)
	var miller := _miller(world_seed, out)
	out["miller_farm"] = miller
	out["hollis_farm"] = _hollis(world_seed, out)
	out["kessler_place"] = _kessler(world_seed)
	return out

static func lat(id: String) -> float:
	return float(MAPS[id].lat) if MAPS.has(id) else -1.0

# ---------------------------------------------------------------- helpers
static func _base(id: String, world_seed: int) -> Array:
	var m := GameMap.new(id, W, H, "grass")
	m.outdoor = true
	m.district = id
	m.layout = id + "_v1"
	var r := RandomNumberGenerator.new()
	r.seed = world_seed ^ int(MAPS[id].seed)
	return [m, r]

static func _dist(p: Vector2, pts: Array) -> float:
	var best := 1e9
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]; var b: Vector2 = pts[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best

## A dirt trail along the points, kept clear of trees.
static func _trail(m: GameMap, pts: Array, half := 1.1) -> void:
	for y in m.h:
		for x in m.w:
			if m.tile_at(x, y) == "grass" and _dist(Vector2(x + 0.5, y + 0.5), pts) <= half: m.set_tile(x, y, "dirt")
	for p in pts: m.clear.append(Rect2i(int(p.x) - 2, int(p.y) - 2, 5, 5))
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]; var b: Vector2 = pts[i + 1]
		m.clear.append(Rect2i(int(minf(a.x, b.x)) - 2, int(minf(a.y, b.y)) - 2, int(absf(a.x - b.x)) + 5, int(absf(a.y - b.y)) + 5))

static func _pond(m: GameMap, cx: int, cy: int, rx: float, ry: float) -> void:
	m.ellipse(cx, cy, rx + 1.4, ry + 1.4, "sand")
	m.ellipse(cx, cy, rx, ry, "water")
	m.clear.append(Rect2i(int(cx - rx - 2), int(cy - ry - 2), int(rx * 2 + 5), int(ry * 2 + 5)))

## Tree border with gaps, then trees, weeds and bits on the open grass. dense: per-area tree chance override.
static func _nature(m: GameMap, r: RandomNumberGenerator, gaps: Array, trees: float, weeds: float, dense := []) -> void:
	MapBuilder._border(m, r, gaps)
	for y in range(1, m.h - 1):
		for x in range(1, m.w - 1):
			if not MapBuilder._open(m, x, y): continue
			var t := trees
			for d in dense:
				if (d[0] as Rect2i).has_point(Vector2i(x, y)): t = float(d[1])
			var v := r.randf()
			if v < t and _tree_near(m, x, y): v = t + r.randf() * (1.0 - t)      # no tree right beside another: the crowns still meet, with far less drawn on top of each other (lag)
			if v < t: m.add_obj(x, y, "pine" if r.randf() < 0.3 else "tree")
			elif v < t + weeds: m.add_obj(x, y, "weeds")
			elif v < t + weeds + 0.025: m.add_obj(x, y, "twig")
			elif v < t + weeds + 0.04: m.add_obj(x, y, "rock")
			elif v < t + weeds + 0.06: m.add_obj(x, y, "bush")
			elif v < t + weeds + 0.075: m.add_obj(x, y, "flower_patch")

static func _tree_near(m: GameMap, x: int, y: int) -> bool:
	for d in [Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]:
		var o = m.get_obj(x + d.x, y + d.y)
		if o != null and str(o.type) in ["tree", "pine"]: return true
	return false

## A building you can enter, like the coast's: the outdoor structure and its room.
static func _building(m: GameMap, out: Dictionary, b: Dictionary) -> Dictionary:
	var s := {"id": b.id, "kind": b.kind, "x": int(b.door_x) - 2, "y": int(b.y1) - 5, "w": 5, "h": 6, "door_x": int(b.door_x), "door_y": int(b.y1)}
	MapScale.fit_to_art(s, 1)
	s.warp = {"to": b.id, "tx": 6, "ty": 9, "dir": "up"}
	m.add_structure(s)
	MapScale.front(m, s)
	m.fill(int(b.door_x), int(b.y1) + 1, 1, 2, "dirt")
	m.clear.append(Rect2i(s.x - 1, s.y - 1, s.w + 2, s.h + 4))
	var bb: Dictionary = b.duplicate(true)
	bb.x = s.x; bb.y = s.y; bb.w = s.w; bb.h = s.h
	var room := Districts.interior(m.id, bb)
	room.mood = "cold"
	for w in room.warps:
		if w.get("to", "") == m.id:
			w.tx = int(s.door_x); w.ty = int(s.door_y) + 1
	out[b.id] = room
	return s

static func _fence(m: GameMap, rect: Rect2i, gaps: Array, broken := 0.0, r: RandomNumberGenerator = null) -> void:
	var put := func(x: int, y: int) -> void:
		for g in gaps:
			if (g as Rect2i).has_point(Vector2i(x, y)): return
		if broken > 0.0 and r != null and r.randf() < broken: return
		if m.tile_free(x, y): m.add_obj(x, y, "rail_fence")
	for x in range(rect.position.x, rect.end.x):
		put.call(x, rect.position.y); put.call(x, rect.end.y - 1)
	for y in range(rect.position.y + 1, rect.end.y - 1):
		put.call(rect.position.x, y); put.call(rect.end.x - 1, y)

static func _foes(m: GameMap, day: Array, night: Array, table: Array) -> void:
	m.foes = {"day": day, "night": night, "asleep": 0.3, "table": table, "fixed": []}

# ---------------------------------------------------------------- the maps
static func _grove(world_seed: int) -> GameMap:
	var a := _base("willow_grove", world_seed)
	var m: GameMap = a[0]; var r: RandomNumberGenerator = a[1]
	m.fish_zone = "pond"
	_pond(m, 15, 21, 8.0, 5.0)
	_trail(m, [Vector2(30.5, 0), Vector2(30.5, 7), Vector2(26, 14), Vector2(27, 25), Vector2(30.5, 33), Vector2(30.5, 44)])
	m.warps.append({"x": 29, "y": 0, "w": 3, "h": 1, "to": "homestead", "tx": FARM_EXIT.position.x + 1, "ty": FARM_EXIT.position.y - 1, "dir": "up"})
	m.warps.append({"x": 29, "y": H - 1, "w": 3, "h": 1, "to": "miller_farm", "tx": 30, "ty": 1, "dir": "down"})
	m.add_obj(33, 3, "sign", {"text": "WILLOW GROVE. Back north to your farm. South: the Miller place, then Hollis Farm. The old county road ran on to the coast."})
	for c in [[22, 16], [8, 25], [21, 26]]: m.add_obj(c[0], c[1], "boulder")
	m.add_obj(24, 20, "campfire_ring")
	m.clear.append(Rect2i(22, 18, 4, 4))
	_nature(m, r, [Rect2i(29, 0, 3, 1), Rect2i(29, H - 1, 3, 1)], 0.08, 0.12, [[Rect2i(37, 1, 22, 42), 0.42], [Rect2i(1, 30, 22, 13), 0.3]])
	_foes(m, [1, 2], [3, 5], [["shambler", 60], ["lurcher", 20], ["crawler", 10], ["runner", 10]])
	return m

static func _miller(world_seed: int, out: Dictionary) -> GameMap:
	var a := _base("miller_farm", world_seed)
	var m: GameMap = a[0]; var r: RandomNumberGenerator = a[1]
	_trail(m, [Vector2(30.5, 0), Vector2(30.5, 44)])
	_trail(m, [Vector2(30.5, 15), Vector2(20.5, 15)], 0.8)
	_trail(m, [Vector2(30.5, 15), Vector2(42.5, 15)], 0.8)
	_building(m, out, {"id": "miller_house", "kind": "d_house_red", "door_x": 20, "y1": 13, "room": "cabin", "name": "Miller House", "tags": ["farm", "home", "kitchen"], "q": 0.25, "foes": [["shambler", 2]]})
	_building(m, out, {"id": "miller_shed", "kind": "d_shed", "door_x": 42, "y1": 13, "room": "cabin", "name": "Miller Shed", "tags": ["farm", "hardware"], "q": 0.25, "foes": [["shambler", 1], ["crawler", 1]]})
	# the field, gone to seed, and its fence with gaps where it fell
	m.fill(10, 21, 18, 10, "dirt")
	_fence(m, Rect2i(9, 20, 20, 12), [Rect2i(18, 20, 2, 1)], 0.2, r)
	for y in range(21, 31):
		for x in range(10, 28):
			if r.randf() < 0.42 and m.tile_free(x, y): m.add_obj(x, y, "weeds")
	m.add_obj(18, 25, "scarecrow_old")
	m.clear.append(Rect2i(8, 19, 22, 14))
	m.add_obj(28, 4, "mailbox", {"text": "A rusted mailbox. MILLER, in white paint, and a seed catalogue from the last spring before the Fall."})
	for c in [[36, 22], [37, 23], [39, 21]]: m.add_obj(c[0], c[1], "hay_bale")
	m.add_obj(44, 18, "water_trough")
	# what the Millers left: seed, beans, salvage, a little ammunition and the old .22
	m.add_obj(38, 18, "cave_cache", {"w": 2, "name": "Miller's Crates", "items": _items([["potato_seed", 8], ["carrot_seed", 6], ["canned_beans", 3], ["scrap", 6], ["cloth", 3], ["rope", 1], ["ammo_22lr", 12], ["rifle_22", 1]])})
	m.clear.append(Rect2i(35, 16, 12, 9))
	m.warps.append({"x": 29, "y": 0, "w": 3, "h": 1, "to": "willow_grove", "tx": 30, "ty": H - 2, "dir": "up"})
	m.warps.append({"x": 29, "y": H - 1, "w": 3, "h": 1, "to": "hollis_farm", "tx": 30, "ty": 1, "dir": "down"})
	m.add_obj(33, 2, "sign", {"text": "MILLER PLACE. Willow Grove is north. Hollis Farm is south."})
	_nature(m, r, [Rect2i(29, 0, 3, 1), Rect2i(29, H - 1, 3, 1)], 0.07, 0.2, [[Rect2i(46, 26, 13, 17), 0.35]])
	_foes(m, [2, 3], [4, 6], [["shambler", 60], ["lurcher", 20], ["crawler", 20]])
	return m

static func _hollis(world_seed: int, out: Dictionary) -> GameMap:
	var a := _base("hollis_farm", world_seed)
	var m: GameMap = a[0]; var r: RandomNumberGenerator = a[1]
	_trail(m, [Vector2(30.5, 0), Vector2(30.5, 18), Vector2(44, 26), Vector2(60, 31)])
	_trail(m, [Vector2(30.5, 18), Vector2(14, 21), Vector2(0, 21)], 0.8)      # the side trail west
	_building(m, out, {"id": "hollis_house", "kind": "d_farmhouse", "door_x": 24, "y1": 14, "room": "cabin", "name": "Hollis Farmhouse", "tags": ["farm", "home", "kitchen", "gun_store"], "q": 0.45, "foes": [["shambler", 2], ["runner", 1]]})
	_building(m, out, {"id": "hollis_shed", "kind": "d_shed", "door_x": 40, "y1": 14, "room": "cabin", "name": "Hollis Shed", "tags": ["farm", "hardware", "construction"], "q": 0.45, "foes": [["brute", 1], ["shambler", 1]]})
	# the defences they built too late: sandbags by the gate, a log wall with its middle pulled down
	for x in range(18, 44):
		if x in [29, 30, 31]: continue
		if r.randf() < 0.55 and m.tile_free(x, 17): m.add_obj(x, 17, "sandbags", {"broken": r.randf() < 0.4})
	for x in range(12, 20):
		if x != 15 and x != 16 and m.tile_free(x, 30): m.add_obj(x, 30, "log_wall")
	m.add_obj(25, 16, "barricade", {"text": "Boards nailed across the porch, from the outside. Whoever did it was trying to keep something in, or out."})
	m.add_obj(23, 16, "cave_journal", {"pages": HOLLIS_DIARY})
	# three graves by the pond, and the farmer who dug them
	_pond(m, 12, 37, 6.0, 3.0)
	for g in [[20, 33, "CLARA HOLLIS. She wanted the fence higher."], [22, 33, "OWEN HOLLIS. 14. Filled forty sandbags in a day."], [24, 33, "LILY. 2. Asleep in the wheelbarrow."]]:
		m.add_obj(g[0], g[1], "gravestone", {"text": g[2]})
		m.add_obj(g[0], g[1] + 1, "flower_patch")
	m.dress_flat.append({"n": "mine_skeleton", "p": Vector2(26.2 * 16, 34.4 * 16)})
	m.add_obj(27, 33, "sign", {"text": "A board stuck in the ground beside the graves, the letters dug in with a knife: I SHOULD HAVE BUILT IT HIGHER. A man's remains sit against it, a shovel across what's left of his knees."})
	m.clear.append(Rect2i(17, 31, 13, 6))
	# chores left half done
	for c in [[36, 22], [38, 24]]: m.add_obj(c[0], c[1], "hay_bale")
	m.add_obj(34, 24, "water_trough"); m.add_obj(45, 20, "barrel")
	m.add_obj(43, 18, "cave_cache", {"w": 2, "name": "Hollis Seed Crates", "items": _items([["potato_seed", 10], ["tomato_seed", 6], ["quality_fertilizer", 6], ["scrap", 10], ["iron_bar", 2], ["bandage", 3], ["ammo_308", 10]])})
	m.clear.append(Rect2i(32, 18, 16, 9))
	m.warps.append({"x": 29, "y": 0, "w": 3, "h": 1, "to": "miller_farm", "tx": 30, "ty": H - 2, "dir": "up"})
	m.warps.append({"x": 0, "y": 20, "w": 1, "h": 3, "to": "kessler_place", "tx": W - 2, "ty": 21, "dir": "left"})
	m.warps.append({"x": W - 1, "y": 30, "w": 1, "h": 3, "to": "coast", "tx": COAST_EXIT.position.x + 1, "ty": 1, "dir": "down",
		"requires": "open_coast", "locked_text": "The trail drops toward the coast road, but the whole bank has slumped into mud here too, the same slide that blocks the coast road. Jo at Mercer Workshop could clear it."})
	m.add_obj(33, 2, "sign", {"text": "HOLLIS FARM. North: the Miller place. West: a side trail into the hills. East: down to the coast road and Gull Point."})
	m.add_obj(5, 19, "sign", {"text": "Someone painted this over an old trail marker: KESSLERS. KEEP OUT."})
	_nature(m, r, [Rect2i(29, 0, 3, 1), Rect2i(0, 20, 1, 3), Rect2i(W - 1, 30, 1, 3)], 0.07, 0.24, [[Rect2i(1, 1, 14, 16), 0.35], [Rect2i(46, 1, 13, 18), 0.3]])
	_foes(m, [3, 5], [5, 7], [["shambler", 50], ["runner", 20], ["brute", 10], ["lurcher", 20]])
	return m

static func _kessler(world_seed: int) -> GameMap:
	var a := _base("kessler_place", world_seed)
	var m: GameMap = a[0]; var r: RandomNumberGenerator = a[1]
	_trail(m, [Vector2(60, 21.5), Vector2(44, 21.5), Vector2(36, 27.5)])
	# the walls: a palisade all round, the gate barred from inside
	var wall := Rect2i(12, 6, 26, 21)
	for x in range(wall.position.x, wall.end.x):
		for y in [wall.position.y, wall.end.y - 1]:
			if not (y == wall.end.y - 1 and x == 25): m.add_obj(x, y, "palisade")
	for y in range(wall.position.y + 1, wall.end.y - 1):
		m.add_obj(wall.position.x, y, "palisade"); m.add_obj(wall.end.x - 1, y, "palisade")
	m.add_obj(K_GATE.x, K_GATE.y, "barricade", {"kessler": "gate"})
	m.add_obj(K_BUCKET.x, K_BUCKET.y, "kessler_bucket", {"kessler": "bucket"})
	var s := {"id": "kessler_house", "kind": "d_cabin", "x": 22, "y": 10, "w": 5, "h": 6, "door_x": 25, "door_y": 15,
		"text": "The cabin door is shut. You'd have to get past the wall first."}
	MapScale.fit_to_art(s, 1)
	m.add_structure(s)
	m.fill(14, 18, 8, 6, "dirt")      # their garden, inside the wall
	for y in range(19, 23):
		for x in range(15, 21):
			if r.randf() < 0.5: m.add_obj(x, y, "weeds")
	m.add_obj(30, 20, "campfire_ring")
	m.clear.append(Rect2i(wall.position.x - 2, wall.position.y - 2, wall.size.x + 4, wall.size.y + 8))      # room below the gate: no tree crowns over the bucket
	for c in [[34, 28, "PRIVATE. TURN BACK."], [44, 23, "KESSLER LAND. WE SEE YOU."]]:
		m.add_obj(c[0], c[1], "sign", {"text": "A sign, freshly painted: " + c[2]})
	m.warps.append({"x": W - 1, "y": 20, "w": 1, "h": 3, "to": "hollis_farm", "tx": 1, "ty": 21, "dir": "right"})
	_nature(m, r, [Rect2i(W - 1, 20, 1, 3)], 0.12, 0.16, [[Rect2i(1, 28, 58, 15), 0.4]])
	_foes(m, [0, 1], [2, 3], [["shambler", 70], ["lurcher", 30]])
	return m

static func _stock(d, list: Array) -> Array:
	var out := []
	for c in list:
		if d.items.has(c[0]): out.append({"id": c[0], "price": c[1]})
	return out

static func _items(list: Array) -> Array:
	var out := []
	for c in list:
		if Data.items.has(c[0]): out.append({"id": c[0], "qty": c[1]})
	return out

# ---------------------------------------------------------------- the two ends
## On every load: the trail through the farm's south trees and the path down into Gull Point (older saves keep their
## trees in maps_dyn, so they are cleared here). Only natural things are removed.
static func setup(maps: Dictionary) -> void:
	var h: GameMap = maps.get("homestead")
	if h != null:
		_cut(h, FARM_GAP)
		for y in range(FARM_GAP.position.y, FARM_GAP.end.y):
			for x in range(FARM_GAP.position.x + 1, FARM_GAP.end.x - 1): h.set_tile(x, y, "dirt")
		h.clear.append(FARM_GAP)
		var sx := FARM_GAP.end.x - 1      # a signpost where the trail starts, so the way south is easy to find
		if h.get_obj(sx, FARM_GAP.position.y) == null:
			h.add_obj(sx, FARM_GAP.position.y, "sign", {"text": "A hand-painted signpost: SOUTH TRAIL. Willow Grove, the Miller place, Hollis Farm. Someone has added, in pencil: \"Watch for wanderers.\""})
		if not h.warps.any(func(w): return w.get("to", "") == "willow_grove"):
			h.warps.append({"x": FARM_EXIT.position.x, "y": FARM_EXIT.position.y, "w": FARM_EXIT.size.x, "h": 1, "to": "willow_grove", "tx": 30, "ty": 1, "dir": "down"})
	var c: GameMap = maps.get("coast")
	if c != null:
		_cut(c, COAST_GAP)
		for y in range(COAST_GAP.position.y, COAST_GAP.end.y):
			for x in range(COAST_GAP.position.x + 1, COAST_GAP.end.x - 1):
				if c.tile_at(x, y) == "grass": c.set_tile(x, y, "dirt")
		c.clear.append(COAST_GAP)
		if not c.warps.any(func(w): return w.get("to", "") == "hollis_farm"):
			c.warps.append({"x": COAST_EXIT.position.x, "y": 0, "w": COAST_EXIT.size.x, "h": 1, "to": "hollis_farm", "tx": W - 2, "ty": 31, "dir": "left"})

	var k: GameMap = maps.get("kessler_place")
	if k != null: _kessler_sync(k)

static func _cut(m: GameMap, rect: Rect2i) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var o = m.get_obj(x, y)
			if o != null and NATURAL.has(str(o.type)): m.remove_obj(int(o.x), int(o.y))

# ---------------------------------------------------------------- the Kessler family (roadmap 15)
## Stage: 0 not met, 1 asked for medicine, 2 medicine left (pay waits overnight), 3 asked for wall timber,
## 4 timber left (the gate opens next morning), 5 the gate is open.
static func k_stage() -> int:
	return int(Game.state.flags.get("kessler_stage", 0))

static func _k_set(stage: int) -> void:
	Game.state.flags["kessler_stage"] = stage
	Game.state.flags["kessler_day"] = int(Game.state.day)

static func _k_waited() -> bool:
	return int(Game.state.day) > int(Game.state.flags.get("kessler_day", 0))

## The gate stands open once they trust you, the bucket is always there, and the cabin says where things stand.
static func _kessler_sync(k: GameMap) -> void:
	var g = k.get_obj(K_GATE.x, K_GATE.y)
	var open := int(Game.state.get("flags", {}).get("kessler_stage", 0)) >= 5
	if open:
		if g != null and str(g.type) == "barricade": k.remove_obj(K_GATE.x, K_GATE.y)
	elif g == null:
		k.add_obj(K_GATE.x, K_GATE.y, "barricade", {"kessler": "gate"})
	elif not g.has("kessler"):
		g.kessler = "gate"
	if k.get_obj(K_BUCKET.x, K_BUCKET.y) == null:
		k.add_obj(K_BUCKET.x, K_BUCKET.y, "kessler_bucket", {"kessler": "bucket"})
	for s in k.structures:
		if str(s.get("id", "")) == "kessler_house":
			s.text = "Anna, from the window: \"Not inside. Not yet. But you're welcome at our fire.\"" if open else "The cabin door is shut. You'd have to get past the wall first."

## Each morning (Game): the gate opens the morning after the timber.
static func daily(maps: Dictionary) -> void:
	if k_stage() == 4 and _k_waited():
		_k_set(5)
		if maps.has("kessler_place"): _kessler_sync(maps.kessler_place)

static func _anna(text: String) -> void:
	Game.ui.say_as(ANNA, Data.shops.kessler_trade.look, text)

static func _has_all(list: Array) -> bool:
	return list.all(func(r): return Game.count_item(str(r[0])) >= int(r[1]))

static func _list(list: Array) -> String:
	return ", ".join(PackedStringArray(list.map(func(r): return "%d %s (you have %d)" % [int(r[1]), Data.items[r[0]].name, Game.count_item(str(r[0]))])))

## Called for every object you use. True when it was the Kessler gate or bucket.
static func interact(o: Dictionary) -> bool:
	match str(o.get("kessler", "")):
		"gate": _gate()
		"bucket": _bucket()
		_: return false
	return true

static func _gate() -> void:
	match k_stage():
		0:
			_k_set(1)
			Game.ui.dialogue("", ["The gate is barred from the inside. A voice from the wall, a woman's: \"Turn around. We don't want trouble, and we don't want visitors.\"",
				"Behind the logs, a boy coughs. A long, wet cough. The voice again, lower: \"...Wait. Have you got medicine? Antibiotics, a med kit, anything.\"",
				"\"There's a bucket on a rope by the gate. Leave it there and walk away. We'll pay. We're not thieves.\""])
			Game.toast("The Kessler family wants medicine: Antibiotics or a Med Kit, in the bucket.", "", "gold")
		1: _anna("\"The bucket. Medicine. Then we'll talk.\"")
		2: _anna("\"He took it. Come back tomorrow, and check the bucket.\"" if not _k_waited() else "\"Check the bucket. We left something for you.\"")
		3: _anna("\"The east wall. %s, in the bucket. My husband can't do it alone, not with the fever going round.\"" % _list(K_WALL))
		4: _anna("\"Tom's working on the wall now. Come back in the morning.\"")
		_: _anna("\"Go on in. Mind the garden.\"")

static func _bucket() -> void:
	match k_stage():
		0, 5:
			if k_stage() == 0:
				Game.ui.say("", "A bucket on a rope, let down from the top of the wall. It's empty and someone keeps it clean.")
			else:
				Game.ui.choice("The Kessler Bucket", "Anna trades through the bucket: eggs, milk, cheese, honey and seed for your crops and finds.", [
					{"label": "Trade", "fn": func(): Game.ui.open("shop", {"shop": "kessler_trade"})},
					{"label": "Close", "fn": func(): pass}])
		1:
			var med := ""
			for id in K_MEDICINE:
				if Game.count_item(id) > 0: med = id; break
			if med == "":
				Game.ui.say("", "The bucket's empty. They asked for medicine: Antibiotics or a Med Kit.")
				return
			Game.ui.choice("The Kessler Bucket", "Leave 1 %s in the bucket for the coughing boy?" % Data.items[med].name, [
				{"label": "Leave it", "fn": func(): give_medicine(med)},
				{"label": "Not now", "fn": func(): pass}])
		2:
			if not _k_waited():
				Game.ui.say("", "The rope's been pulled up. They'll pay tomorrow, they said.")
				return
			take_payment()
		3:
			var opts := [{"label": "Close", "fn": func(): pass}]
			if _has_all(K_WALL): opts.push_front({"label": "Leave the wood and nails", "fn": func(): give_wall()})
			Game.ui.choice("The Kessler Bucket", "For the east wall: %s." % _list(K_WALL), opts)
		4:
			Game.ui.say("", "The bucket's empty. Over the wall, someone is hammering.")

static func give_medicine(id: String) -> void:
	Game.remove_item(id, 1)
	_k_set(2)
	Game.toast("The rope goes taut and the bucket rises over the wall.", id, "gold")

static func take_payment() -> void:
	Game.state.money = int(Game.state.money) + K_PAY
	_k_set(3)
	Game.toast("%d gold in an old coffee tin, and a note." % K_PAY, "", "gold")
	Game.ui.dialogue("", ["A note, in pencil: \"His fever broke in the night. Thank you. I'm Anna. Tom is my husband, Eli is our boy.\"",
		"\"I'll be honest: the east wall is rotten through. If you've got %s, Tom could fix it. Then maybe we'd open the gate.\"" % _list(K_WALL)])

static func give_wall() -> void:
	for r in K_WALL: Game.remove_item(str(r[0]), int(r[1]))
	_k_set(4)
	Game.toast("The bucket goes up twice. Then the hammering starts.", "wood", "gold")

## The morning the gate opens, the first visit inside brings Anna's thanks.
static func gift_ready() -> bool:
	return k_stage() >= 5 and not Game.state.flags.get("kessler_gift", false)

static func entered() -> void:
	if not gift_ready(): return
	if not K_GIFT.all(func(g): return not Data.items.has(g[0]) or Game.can_fit(str(g[0]), int(g[1]))):
		Game.toast("Anna has something for you. Make room in your bag and come back.", "", "warn")
		return
	Game.state.flags["kessler_gift"] = true
	for g in K_GIFT:
		if Data.items.has(g[0]): Game.add_item(str(g[0]), int(g[1]))
	_anna("\"The gate's open. Eli wanted to give you these: seed we saved from before, and some of our honey. Trade with us any time, through the bucket.\"")
