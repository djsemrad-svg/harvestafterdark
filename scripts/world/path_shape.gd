class_name PathShape
## Dec 12, 17:22 (Daniel: "Why are all the paths and road like this? So straight"): dirt paths and tracks were laid
## out as rulered strips. Once per world, every outdoor map's dirt gets worn into the grass here and there: a tile
## of grass beside a path becomes dirt, sometimes two or three in a row, so the edge bows out and back. With the
## rounded, wobbly edges Art.dirt_tile draws, the paths read as worn ground rather than strips.
##
## Only plain grass with nothing on it, on the same level as the path, away from doors and map exits, and never
## where it would join two separate paths. Kept in the map (saved), so it happens once: state.path_shape = VERSION.

const VERSION := 1
const MAPS := ["homestead", "town", "mountain", "riverlands", "hollow", "coast", "residential", "industrial",
	"halvorsen", "dry_creek", "riverside", "highlands"]
const CHANCE := 0.16       # per grass tile beside a path: start a bulge here
const RUN_MORE := 0.55     # each further tile along the edge continues the bulge

static func setup(maps: Dictionary) -> void:
	if Game.state.is_empty() or int(Game.state.get("path_shape", 0)) >= VERSION: return
	for id in MAPS:
		var m: GameMap = maps.get(id)
		if m != null and m.outdoor: roughen(m, int(Game.state.get("seed", 0)) + hash(id))
	Game.state.path_shape = VERSION

static func roughen(m: GameMap, seed_n: int) -> int:
	var r := RandomNumberGenerator.new()
	r.seed = seed_n
	var near_warp := {}
	for wp in m.warps:
		for yy in range(int(wp.y) - 2, int(wp.y) + int(wp.get("h", 1)) + 2):
			for xx in range(int(wp.x) - 2, int(wp.x) + int(wp.get("w", 1)) + 2): near_warp[Vector2i(xx, yy)] = true
	var cands := []
	for y in range(1, m.h - 1):
		for x in range(1, m.w - 1):
			if _ok(m, x, y, near_warp) and _side(m, x, y) != Vector2i.ZERO: cands.append(Vector2i(x, y))
	var made := 0
	var done := {}
	for c in cands:
		if done.has(c) or r.randf() >= CHANCE: continue
		var side := _side(m, c.x, c.y)                 # where the path is, from this grass tile
		var along := Vector2i(side.y, side.x)          # the direction the edge runs
		var run: Array = [c]
		for dir in [along, -along]:
			var q: Vector2i = c + dir
			while r.randf() < RUN_MORE and run.size() < 3 and _ok(m, q.x, q.y, near_warp) and _side(m, q.x, q.y) == side:
				run.append(q)
				q += dir
		for p in run:
			if _joins(m, p, side): continue
			m.set_tile(p.x, p.y, "dirt")
			done[p] = true
			made += 1
		for p in run:      # leave a gap before the next bulge
			for d in [along, -along]:
				done[p + d] = true; done[p + d * 2] = true
	return made

static func _ok(m: GameMap, x: int, y: int, near_warp: Dictionary) -> bool:
	if not m.in_bounds(x, y) or m.tile_at(x, y) != "grass": return false
	var k := GameMap.k(x, y)
	if m.objects.has(k) or m.soil.has(k) or m.is_solid(x, y) or m.ramp.has(k) or m.tov.has(k) or near_warp.has(Vector2i(x, y)): return false
	return m.structure_at(x, y) == null

## The one side (N, S, E or W) where this grass tile touches dirt on its own level, or ZERO if none or several.
static func _side(m: GameMap, x: int, y: int) -> Vector2i:
	var found := Vector2i.ZERO
	var n := 0
	for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		if m.tile_at(x + d.x, y + d.y) == "dirt" and m.level(x + d.x, y + d.y) == m.level(x, y):
			found = d
			n += 1
	return found if n == 1 else Vector2i.ZERO

## Would this tile touch dirt other than the path it grows from (joining two paths, or a path and a dirt patch)?
static func _joins(m: GameMap, p: Vector2i, side: Vector2i) -> bool:
	for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		if d == side or d.x * side.x + d.y * side.y > 0: continue      # toward the path itself
		var q: Vector2i = p + d
		if m.tile_at(q.x, q.y) == "dirt" and m.tile_at(q.x - side.x, q.y - side.y) != "dirt" and m.tile_at(q.x + side.x, q.y + side.y) != "dirt":
			return true
	return false
