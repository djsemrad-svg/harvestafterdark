extends RefCounted
class_name RiverPosts
## Guard posts on the town's raised riverbanks (Dec 5, Daniel: "the natural platforms by the river aren't really
## serving a purpose"). Each hand-placed bank (Terrain.FIXED "town") becomes a lookout over the river: a sandbag line
## along the river edge, props by layout (LAYOUTS: a floodlight post, a gun nest, a radio post, a barricade line;
## each bank in a world gets a different one, maybe mirrored), a fence round the sides and the back with a gap where
## the steps come up, and two guards (Townsfolk): one walking the length of the platform, one at the river edge
## watching the water, day and night. Dec 5: the banks are grey stone (Terrain.FIXED).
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

## Dec 5 (Daniel: "each river platform has the exact same layout"): four layouts. In each world the banks get
## different ones (a seeded shuffle), and each may be mirrored.
const LAYOUTS := ["floodlight", "gun_nest", "radio", "barricades"]
static var watch := {}      # bank "x,y" -> the tile where its watcher stands, set by dress()

static func layout_of(r: Dictionary) -> Dictionary:
	var order: Array = LAYOUTS.duplicate()
	var rr := RandomNumberGenerator.new()
	rr.seed = hash("riverposts|%d" % int(Game.state.get("seed", 0)))
	for i in range(order.size() - 1, 0, -1):
		var j := rr.randi_range(0, i)
		var tmp = order[i]; order[i] = order[j]; order[j] = tmp
	var idx := 0
	for fz in Terrain.FIXED.get("town", []):
		if int(fz[0]) == int(r.x) and int(fz[1]) == int(r.y): break
		idx += 1
	return {"kind": order[idx % order.size()], "flip": hash("riverposts|flip|%d|%d" % [int(Game.state.get("seed", 0)), int(r.x)]) % 2 == 1}

static func dress(m: GameMap, r: Dictionary) -> void:
	var x0 := int(r.x); var y0 := int(r.y); var w := int(r.w); var h := int(r.h)
	var lvl := int(r.get("lvl", 1))
	var up := arrival(r)
	var lay := layout_of(r)
	var flip: bool = lay.flip
	# clear the top first: town dressing (flower boxes, shrubs, benches) may have landed there
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			var o0 = m.objects.get(GameMap.k(x, y))
			if o0 == null or m.level(x, y) != lvl: continue
			var d0: Dictionary = Data.obj_defs.get(str(o0.type), {})
			if d0.get("fixture", false) or d0.get("generic", false) or Terrain.NATURAL.has(str(o0.type)) or not d0.has("returns"):
				m.remove_obj(x, y)
	# u counts along the platform (mirrored when flipped), v from the river edge (0) to the back (h - 1)
	var put := func(u: int, v: int, type: String, extra := {}) -> void:
		var x := x0 + ((w - 1 - u) if flip else u)
		var y := y0 + v
		if x < x0 or x >= x0 + w or y < y0 or y >= y0 + h: return
		if m.level(x, y) != lvl or m.is_ramp(x, y) or m.objects.has(GameMap.k(x, y)) or Vector2i(x, y) == up: return
		var e: Dictionary = extra.duplicate()
		e.rpost = true
		m.add_obj(x, y, type, e)
	var at := func(u: int, v: int) -> Vector2i:
		return Vector2i(x0 + ((w - 1 - u) if flip else u), y0 + v)
	var mid := w / 2
	var side := "post_fence"
	var wu := mid + 1      # where the watcher stands (u, on the river edge)
	match str(lay.kind):
		"floodlight":
			# a floodlight at one end, sandbags, the watch fire and its wood, supplies at the far end
			put.call(1, 0, "post_floodlight")
			var fire := mid - 1
			for u in range(2, w - 3):
				if u == wu: continue
				if u == fire: put.call(u, 0, "watch_fire")
				elif u == fire + 1: put.call(u, 0, "firewood_pile")
				elif u % 2 == 0: put.call(u, 0, "sandbags")
			put.call(w - 3, 0, "supply_stack")
			put.call(w - 2, 0, "barrel", {"v": 1})
			put.call(1, h - 1, "crate")
		"gun_nest":
			# a mounted gun in the middle of the sandbag line, barricades at the ends, ammo and a lamp at the back
			side = "salvage_wall"
			put.call(mid, 0, "post_gun")
			put.call(mid - 2, 0, "sandbags")
			put.call(mid + 2, 0, "sandbags")
			put.call(1, 0, "barricade")
			put.call(w - 2, 0, "barricade")
			put.call(3, 0, "barrel", {"v": 2})
			put.call(w - 4, 0, "crate")
			wu = mid + 1
			put.call(2, h - 1, "lamp_post")
			put.call(w - 2, h - 1, "supply_stack")
			put.call(w - 3, h - 1, "crate")
		"radio":
			# the radio set and its generator at one end, a guard on the headset, sandbags along the rest
			put.call(1, 0, "post_generator")
			put.call(2, 0, "post_radio")
			wu = 3
			for u in range(5, w - 2, 2):
				put.call(u, 0, "sandbags")
			put.call(w - 2, 0, "barrel", {"v": 0})
			put.call(4, h - 1, "lamp_post")
			put.call(w - 2, h - 1, "crate")
			put.call(w - 3, h - 1, "barrel", {"v": 3})
		"barricades":
			# striped barricades and sandbags with a floodlight in the middle; the watch fire at the back
			side = "salvage_wall"
			put.call(1, 0, "barricade")
			put.call(3, 0, "sandbags")
			put.call(mid, 0, "post_floodlight")
			put.call(mid + 3, 0, "sandbags")
			put.call(w - 2, 0, "barricade")
			wu = mid + 1
			put.call(2, h - 1, "watch_fire")
			put.call(3, h - 1, "firewood_pile")
			put.call(w - 2, h - 1, "supply_stack")
	# the sides, and the back (open where the steps come up). Tall props (lamp posts) go on the back row only where
	# the river edge in front of them is empty, so they don't draw over the front props.
	for v in h:
		put.call(0, v, side)
		put.call(w - 1, v, side)
	for u in range(1, w - 1):
		put.call(u, h - 1, "post_fence")
	var ws: Vector2i = at.call(wu, 0)
	if m.objects.has(GameMap.k(ws.x, ws.y)): ws = at.call(wu, 1)
	watch["%d,%d" % [x0, y0]] = ws
	_keep_open(m, r)

## True on top of a guard post (daily forage keeps off them: a mushroom on the walkway could box a corner in).
static func on_top(m: GameMap, x: int, y: int) -> bool:
	if m.id != "town": return false
	for r in banks(m):
		if x >= int(r.x) and x < int(r.x) + int(r.w) and y >= int(r.y) and y < int(r.y) + int(r.h): return true
	return false

## The two guards' spots: [patrol from, patrol to, watcher] in tiles, for Townsfolk.
static func guard_spots(r: Dictionary) -> Array:
	var x0 := int(r.x); var y0 := int(r.y); var w := int(r.w)
	var ws: Vector2i = watch.get("%d,%d" % [x0, y0], Vector2i(x0 + w / 2 + 1, y0))
	return [Vector2i(x0 + 1, y0 + 1), Vector2i(x0 + w - 2, y0 + 1), ws]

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
		# a post prop touching both the reached area and a cut-off free tile goes
		for kk in m.objects.keys():
			var o = m.objects[kk]
			if fixed or not o.get("rpost", false): continue
			var t := Vector2i(int(o.x), int(o.y))
			var by_got := false
			var by_cut := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nb: Vector2i = t + d
				if nb.x < x0 or nb.x >= x0 + w or nb.y < y0 or nb.y >= y0 + h: continue
				if seen.has(nb): by_got = true
				elif not m.objects.has(GameMap.k(nb.x, nb.y)) and m.level(nb.x, nb.y) == lvl: by_cut = true
			if by_got and by_cut:
				m.remove_obj(t.x, t.y)
				fixed = true
		if not fixed:
			# fallback: anything still cut off loses the post prop next to it (the next pass re-checks)
			for kk in m.objects.keys():
				var o2 = m.objects[kk]
				if fixed or not o2.get("rpost", false): continue
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nb2: Vector2i = Vector2i(int(o2.x), int(o2.y)) + d
					if nb2.x < x0 or nb2.x >= x0 + w or nb2.y < y0 or nb2.y >= y0 + h or seen.has(nb2): continue
					if not m.objects.has(GameMap.k(nb2.x, nb2.y)) and m.level(nb2.x, nb2.y) == lvl:
						m.remove_obj(int(o2.x), int(o2.y))
						fixed = true
						break
		if not fixed:
			return

