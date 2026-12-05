extends RefCounted
class_name RiverPosts
## Guard posts on the town's raised riverbanks (Dec 5, Daniel: "the natural platforms by the river aren't really
## serving a purpose"). Each hand-placed bank (Terrain.FIXED "town") becomes a lookout over the river: a sandbag line
## along the river edge with a floodlight, a watch fire and its woodpile, crates and barrels; a post fence round the
## sides and the back with a gap where the steps come up; and two guards (Townsfolk.post_folk): one walking the
## length of the platform, one standing at a gap in the sandbags watching the water, day and night.
## The objects are marked "rpost" and put back fresh every load (setup), so older saves get them and they never pile up.

## The banks that get a post: the town's fixed banks, by their top left corner.
static func banks(m: GameMap) -> Array:
	var fixed := {}
	for fz in Terrain.FIXED.get("town", []):
		fixed[Vector2i(int(fz[0]), int(fz[1]))] = true
	var out := []
	for r in Game.state.get("terrain", {}).get("town", []):
		if fixed.has(Vector2i(int(r.x), int(r.y))): out.append(r)
	return out

static func setup(maps: Dictionary) -> void:
	if not maps.has("town"):
		return
	var m: GameMap = maps.town
	for kk in m.objects.keys():
		if m.objects[kk].get("rpost", false):
			m.objects.erase(kk)
	for r in banks(m):
		dress(m, r)
	Townsfolk.map_id = ""      # rebuild the townsfolk, so the posts' guards match the banks of this world

## Where the steps come up onto the top (kept clear).
static func arrival(r: Dictionary) -> Vector2i:
	return Vector2i(int(r.stairs), int(r.y) + int(r.h) - 1)

static func dress(m: GameMap, r: Dictionary) -> void:
	var x0 := int(r.x); var y0 := int(r.y); var w := int(r.w); var h := int(r.h)
	var lvl := int(r.get("lvl", 1))
	var up := arrival(r)
	var gap := x0 + w / 2 + 1           # where the watcher stands, behind the sandbags (just past the woodpile)
	# clear the top first: town dressing (flower boxes, shrubs, benches) may have landed there
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			var o0 = m.objects.get(GameMap.k(x, y))
			if o0 == null or m.level(x, y) != lvl: continue
			var d0: Dictionary = Data.obj_defs.get(str(o0.type), {})
			if d0.get("fixture", false) or d0.get("generic", false) or Terrain.NATURAL.has(str(o0.type)) or not d0.has("returns"):
				m.remove_obj(x, y)
	var put := func(x: int, y: int, type: String, extra := {}) -> void:
		if x < x0 or x >= x0 + w or y < y0 or y >= y0 + h: return
		if m.level(x, y) != lvl or m.is_ramp(x, y) or m.objects.has(GameMap.k(x, y)) or Vector2i(x, y) == up: return
		var e: Dictionary = extra.duplicate()
		e.rpost = true
		m.add_obj(x, y, type, e)
	# the river edge: floodlight, sandbags, the watch fire and its wood, supplies at the far end
	put.call(x0 + 1, y0, "post_floodlight")
	var fire := x0 + w / 2 - 1
	for x in range(x0 + 2, x0 + w - 3):
		if x == gap: continue
		if x == fire: put.call(x, y0, "watch_fire")
		elif x == fire + 1: put.call(x, y0, "firewood_pile")
		elif (x - x0) % 2 == 0: put.call(x, y0, "sandbags")
	put.call(x0 + w - 3, y0, "supply_stack")
	put.call(x0 + w - 2, y0, "barrel", {"v": 1})
	# fence down both sides and along the back, open where the steps come up
	for y in range(y0, y0 + h):
		put.call(x0, y, "post_fence")
		put.call(x0 + w - 1, y, "post_fence")
	for x in range(x0 + 1, x0 + w - 1):
		if absi(x - up.x) <= 0: continue
		put.call(x, y0 + h - 1, "post_fence")
	put.call(x0 + 1, y0 + h - 1, "crate")
	_keep_open(m, r)

## Safety: every free tile on top must be reachable from the steps; take out whatever post prop cuts one off.
static func _keep_open(m: GameMap, r: Dictionary) -> void:
	var x0 := int(r.x); var y0 := int(r.y); var w := int(r.w); var h := int(r.h)
	var lvl := int(r.get("lvl", 1))
	for guard in 20:
		var up := arrival(r)
		var seen := {up: true}
		var q := [up]
		while not q.is_empty():
			var c: Vector2i = q.pop_back()
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nb: Vector2i = c + d
				if seen.has(nb) or nb.x < x0 or nb.x >= x0 + w or nb.y < y0 or nb.y >= y0 + h: continue
				if m.objects.has(GameMap.k(nb.x, nb.y)) or m.level(nb.x, nb.y) != lvl: continue
				seen[nb] = true
				q.append(nb)
		var fixed := false
		for y in range(y0, y0 + h):
			for x in range(x0, x0 + w):
				if fixed or m.objects.has(GameMap.k(x, y)) or m.level(x, y) != lvl or seen.has(Vector2i(x, y)): continue
				# a cut-off tile: open the first post prop next to it that touches the reached area
				for d in [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)]:
					var t: Vector2i = Vector2i(x, y) + d
					var o = m.objects.get(GameMap.k(t.x, t.y))
					if o != null and o.get("rpost", false):
						m.remove_obj(t.x, t.y)
						fixed = true
						break
		if not fixed:
			return

## The two guards' spots: [patrol from, patrol to, watcher] in tiles, for Townsfolk.
static func guard_spots(r: Dictionary) -> Array:
	var x0 := int(r.x); var y0 := int(r.y); var w := int(r.w)
	return [Vector2i(x0 + 1, y0 + 1), Vector2i(x0 + w - 2, y0 + 1), Vector2i(x0 + w / 2 + 1, y0)]
