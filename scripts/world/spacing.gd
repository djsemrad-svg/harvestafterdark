class_name Spacing
extends RefCounted
## Dec 13 (Daniel, looking at the summit relay: rocks, sticks and crates "so close to one another", crates "randomly
## placed on the grass"): run once on every NEW outdoor map after it is built.
##  - ground details (field rocks, twigs, pebbles, mushrooms, flower patches) may not touch each other and no more than
##    two stand within two tiles of one another, unless they hug a tree, boulder or stump (a real reason to cluster);
##  - a supply crate out in the open needs something to stand against (a building, tent, vehicle, fence, barricade or
##    sandbags); one stray crate is allowed in each stretch of 24 tiles, the rest are moved up against the nearest such
##    thing, side by side, so a group of crates reads as stored, not dropped;
##  - every crate gets a look that fits what's inside (army boxes, tool boxes, first aid kits, plain crates, sacks).
## Nothing here touches the farm (its rocks are the first stone you mine) or mine floors.

const DETAIL := ["rock", "twig", "rg_pebbles", "rg_mush", "flower_patch"]
const HUG := ["tree", "pine", "boulder", "stump", "log_pile", "dead_tree"]
const ANCHORS := ["tent", "army_tent", "medical_tent", "field_tent", "car_wreck", "van_wreck", "jeep_wreck", "school_bus", "fence", "wood_fence",
	"post_fence", "chain_fence", "yard_fence", "sandbags", "sandbag_wall", "barricade", "jersey_barrier", "log_wall", "palisade", "camp_tarp",
	"shipping_container", "boulder", "log_pile", "campfire_ring", "metal_gate", "salvage_wall", "tire_stack", "dumpster", "lamp_post"]
const LOOSE_GAP := 24      # one stray crate is fine in each stretch of this many tiles
const CRATES := ["supply_crate"]

# looks in art/objects/supply_crate_<n>.png: 0-3 army boxes, 4-6 tool boxes, 7-9 first aid, 10-15 plain crates, boxes and packs
const POOLS := {"military": [0, 1, 2, 3], "police": [0, 1, 3], "gun_store": [0, 2, 3], "hardware": [4, 5, 6], "garage": [4, 5, 6], "vehicle": [4, 5, 6],
	"scrapyard": [4, 5, 6], "lab": [7, 8, 9], "pharmacy": [7, 8, 9], "medical": [7, 8, 9], "clinic": [7, 8, 9]}
const PLAIN := [10, 11, 12, 13, 14, 15]
const LOOKS := 16

static func skip(m: GameMap) -> bool:
	return m.indoor or m.id == "homestead" or m.id.begins_with("mine") or m.id.begins_with("thome")

## A new map, right after it is built: details spaced out, crates stored and given looks.
static func tidy(m: GameMap) -> void:
	if skip(m): return
	_thin(m)
	_crates(m)

## Once per world, after everything else has dressed the maps (regional plants, zoo pieces, tall grass): thin the details again.
static func tidy_details(maps: Dictionary) -> void:
	if Game.state.flags.get("spacing1", false): return
	Game.state.flags["spacing1"] = true
	for id in maps:
		if not skip(maps[id]): _thin(maps[id])

static func _cheb(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))

static func _hugs(m: GameMap, p: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var o = m.get_obj(p.x + dx, p.y + dy)
			if o != null and str(o.type) in HUG: return true
	return false

static func _thin(m: GameMap) -> void:
	var cands := []
	for kk in m.objects:
		var o: Dictionary = m.objects[kk]
		if str(o.type) in DETAIL and (str(o.type) != "rock" or str(o.get("palette", "field")) == "field"): cands.append(Vector2i(int(o.x), int(o.y)))
	cands.sort_custom(func(a, b): return Art.hash2(a.x, a.y, 301) < Art.hash2(b.x, b.y, 301))      # a fixed shuffle, so every world thins the same way
	var kept: Array = []
	for p in cands:
		var near2 := 0
		var touching := false
		for q in kept:
			var d := _cheb(p, q)
			if d <= 1: touching = true
			if d <= 2: near2 += 1
		var hug := _hugs(m, p)
		if (touching and not hug) or near2 >= (3 if hug else 2) or touching and near2 >= 2:
			m.remove_obj(p.x, p.y)
		else:
			kept.append(p)

static func _solid_free(m: GameMap, x: int, y: int) -> bool:
	return m.in_bounds(x, y) and not m.is_solid(x, y) and m.get_obj(x, y) == null and str(m.tile_at(x, y)) in ["grass", "dirt", "sand", "road", "pave", "gravel"] \
		and not m.is_clear(x, y)

static func _anchored(m: GameMap, p: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0: continue
			var x := p.x + dx; var y := p.y + dy
			if m.in_bounds(x, y) and m.is_solid(x, y) and m.get_obj(x, y) == null: return true      # a wall or cliff face
			var o = m.get_obj(x, y)
			if o != null and (str(o.type) in ANCHORS or str(o.type) in CRATES): return true
			for s in m.structures:
				if Rect2i(int(s.x) - 1, int(s.y) - 1, int(s.w) + 2, int(s.h) + 2).has_point(Vector2i(x, y)) and not Rect2i(int(s.x), int(s.y), int(s.w), int(s.h)).has_point(p): return true
	return false

static func _crates(m: GameMap) -> void:
	var crates := []
	for kk in m.objects:
		var o: Dictionary = m.objects[kk]
		if str(o.type) in CRATES and not o.get("inside", false): crates.append(o)
	crates.sort_custom(func(a, b): return Art.hash2(int(a.x), int(a.y), 302) < Art.hash2(int(b.x), int(b.y), 302))
	var strays: Array = []
	for o in crates:
		o["wv"] = look(o)
		var p := Vector2i(int(o.x), int(o.y))
		if _anchored(m, p): continue
		var ok := true
		for s in strays:
			if _cheb(p, s) < LOOSE_GAP: ok = false
		if ok:
			strays.append(p)      # the one allowed to stand alone in this stretch
			continue
		var to := _spot(m, p)
		if to.x >= 0 and to != p:
			m.remove_obj(p.x, p.y)
			var o2: Dictionary = m.add_obj(to.x, to.y, str(o.type), o.duplicate())
			o2.x = to.x; o2.y = to.y

## The nearest free tile that touches an anchor (a building, tent, vehicle, fence...) and still leaves room to walk round.
static func _spot(m: GameMap, p: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bd := 99999
	for dy in range(-12, 13):
		for dx in range(-12, 13):
			var t := p + Vector2i(dx, dy)
			if not _solid_free(m, t.x, t.y) or not _anchored(m, t): continue
			var open := 0
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if _solid_free(m, t.x + d.x, t.y + d.y): open += 1
			if open < 3: continue      # never wall a gap or a path shut
			var door := false
			for w in m.warps:
				if Rect2i(int(w.x) - 2, int(w.y) - 2, int(w.get("w", 1)) + 4, int(w.get("h", 1)) + 4).has_point(t): door = true
			if door: continue
			var dd := dx * dx + dy * dy
			if dd < bd: bd = dd; best = t
	return best

## A crate's look from what's inside (its first loot tag), so army kit looks like army kit and a hardware find is a tool box.
static func look(o: Dictionary) -> int:
	var pool: Array = PLAIN
	for tag in o.get("loot", []):
		if POOLS.has(str(tag)): pool = POOLS[str(tag)]; break
	return int(pool[int(Art.hash2(int(o.x), int(o.y), 303) * pool.size()) % pool.size()])
