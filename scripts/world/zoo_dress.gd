class_name ZooDress
## Dec 6 (Daniel: "see if [Modern Zoo] can add more visual flair"; "do whatever you think is best"). Pictures from
## tools/zoo_art.py, set about the world:
## - Dry Creek's wall of barricades and sandbags becomes a log palisade, with gate posts beside the gaps.
## - Outhouses at the survivor camps (Maple Park, the Riverlands campsite, Dry Creek).
## - Mossy rock caves and slabs on the Ridge and in the Riverlands woods.
## - Rusted safari jeeps by the Ranger Station and in Halvorsen's lot.
## - Hay feeders, a trough and loose hay beside Reyes Ranch.
## - More dead trees (bare, bleached) in the districts, at Halvorsen and the Riverlands' south road.
## Runs on every load (Game.load_maps, after RiverPosts): things it placed carry "zoo" and are taken away and put
## back. Where they go is worked out once per world from its seed and kept in state.zoo, so they never move between
## loads (older saves get theirs on their next load). A thing is only
## placed where its whole footprint is free open ground and it doesn't split the open ground round it.

const PROPS := {
	"palisade": {"solid": true},
	"rock_cave": {"solid": true, "w": 8, "h": 3, "above": 4},
	"rock_slabs": {"solid": true, "w": 5, "h": 2, "above": 2},
	"outhouse": {"solid": true, "w": 3, "h": 2, "above": 3},
	"hay_feeder": {"solid": true, "w": 2, "h": 1, "above": 2},
	"hay_trough": {"solid": true, "w": 3, "h": 1},
	"hay_heap": {"solid": false},
	"jeep_wreck": {"solid": true, "w": 4, "h": 2, "above": 3},
	"jeep_wreck_end": {"solid": true, "w": 3, "h": 2, "above": 3},
}
const WALL := ["barricade", "sandbags", "tire_stack"]
const GROUND := ["grass", "dirt", "sand", "pave"]

## [map, design x, y, type, extra, how far to look]: placed at or near that spot.
const SPOTS := [
	["residential", 55, 33, "outhouse", {"v": 0}, 4],
	["riverlands", 11, 29, "outhouse", {"v": 1}, 4],
	["dry_creek", 15, 14, "outhouse", {"v": 0}, 3],
	["riverlands", 4, 38, "rock_cave", {"v": 1}, 6],
	["riverlands", 15, 37, "rock_slabs", {}, 5],
	["mountain", 31, 13, "rock_cave", {"v": 0}, 6],
	["mountain", 11, 26, "rock_slabs", {}, 5],
	["riverlands", 21, 30, "jeep_wreck", {}, 4],
	["halvorsen", 24, 11, "jeep_wreck_end", {"v": 0}, 4],
	["halvorsen", 32, 15, "jeep_wreck", {}, 4],
]
## How many more dead trees each map gets.
const DEAD := {"residential": 8, "industrial": 8, "halvorsen": 10, "riverlands": 5, "dry_creek": 4}

const VERSION := 2      # 2 (Dec 8): re-planned once so nothing sits on a building's back rows

static func setup(maps: Dictionary) -> void:
	var seed_n := int(Game.state.get("seed", 0))
	for id in maps:
		var m: GameMap = maps[id]
		if m == null or not m.outdoor: continue
		for kk in m.objects.keys():
			var o = m.objects.get(kk)
			if o != null and o.get("zoo", false): m.remove_obj(int(o.x), int(o.y))
	if maps.has("dry_creek"): _palisade(maps.dry_creek)
	# planned once per world (state.zoo), then put back exactly where they were on every load
	var rec = Game.state.get("zoo")
	if rec is Dictionary and int(rec.get("_v", 0)) == VERSION:
		for id in rec:
			if id == "_v" or not maps.has(id): continue
			var m2: GameMap = maps[id]
			for e in rec[id]:
				_replay(m2, str(e[0]), int(e[1]), int(e[2]), e[3])
		return
	_log = {"_v": VERSION}
	_plan(maps, seed_n)
	Game.state.zoo = _log

static var _log := {}

static func _replay(m: GameMap, type: String, x: int, y: int, extra: Dictionary) -> void:
	var fw := int(extra.get("w", 1)); var fh := int(extra.get("h", 1))
	for dy in fh:
		for dx in fw:
			var o = m.objects.get(GameMap.k(x + dx, y + dy))
			if o == null: continue
			if not Terrain.NATURAL.has(str(o.type)): return
			m.remove_obj(int(o.x), int(o.y))
	m.add_obj(x, y, type, extra.duplicate())

static func _plan(maps: Dictionary, seed_n: int) -> void:
	var rr := RandomNumberGenerator.new()
	for sp in SPOTS:
		if not maps.has(sp[0]): continue
		var m: GameMap = maps[sp[0]]
		rr.seed = hash("zoo|%d|%s|%s|%d" % [seed_n, sp[0], sp[3], int(sp[1])])
		var at := _real(sp[0], int(sp[1]), int(sp[2]))
		_put_near(m, at, str(sp[3]), sp[4], int(sp[5]) * MapScale.f(sp[0]), rr)
	if maps.has("town"): _ranch(maps.town, seed_n)
	for id in DEAD:
		if not maps.has(id): continue
		var m: GameMap = maps[id]
		rr.seed = hash("zoo|dead|%d|%s" % [seed_n, id])
		var n := 0
		for i in 400:
			if n >= int(DEAD[id]): break
			var at2 := Vector2i(rr.randi_range(2, m.w - 3), rr.randi_range(2, m.h - 3))
			if m.tile_at(at2.x, at2.y) != "grass" or m.is_clear(at2.x, at2.y): continue
			if _put(m, at2, "dead_tree", {}): n += 1

static func _real(map_id: String, x: int, y: int) -> Vector2i:
	return MapScale.t(map_id, x, y) if MapScale.SCALED.has(map_id) else Vector2i(x, y)

## Dry Creek: the barricades, sandbags and tyre stacks of the camp wall become logs (they join, and an end beside a
## gap draws as a gate post). Kept as it is from then on.
static func _palisade(m: GameMap) -> void:
	for kk in m.objects.keys():
		var o = m.objects.get(kk)
		if o == null or not WALL.has(str(o.type)): continue
		# one log to a tile: a wide barricade (with "part" tiles) becomes a log on each of its tiles
		var x0 := int(o.x); var y0 := int(o.y)
		var ow := int(o.get("w", 1)); var oh := int(o.get("h", 1))
		m.remove_obj(x0, y0)
		for dy in oh:
			for dx in ow:
				m.add_obj(x0 + dx, y0 + dy, "palisade")
	# the old wall had one-tile holes where a wide picture (sandbags) hid an empty tile: logs fill them. The gates
	# are wider than one tile, so they stay open.
	var is_log := func(x: int, y: int) -> bool:
		var o2 = m.objects.get(GameMap.k(x, y))
		return o2 != null and str(o2.type) == "palisade"
	var holes := []
	for y in range(1, m.h - 1):
		for x in range(1, m.w - 1):
			if m.objects.has(GameMap.k(x, y)) or m.is_solid(x, y): continue
			if (is_log.call(x - 1, y) and is_log.call(x + 1, y)) or (is_log.call(x, y - 1) and is_log.call(x, y + 1)): holes.append(Vector2i(x, y))
	for hp in holes: m.add_obj(hp.x, hp.y, "palisade")

## Reyes Ranch: two hay feeders and a trough along the east side of the ranch house, loose hay about.
static func _ranch(m: GameMap, seed_n: int) -> void:
	var st = null
	for s in m.structures:
		if str(s.get("kind", "")) == "ranch": st = s
	if st == null: return
	var rr := RandomNumberGenerator.new()
	rr.seed = hash("zoo|ranch|%d" % seed_n)
	var x0 := int(st.x) + int(st.w) + 1
	var yb := int(st.y) + int(st.h) - 1
	_put_near(m, Vector2i(x0, yb - 3), "hay_feeder", {"v": 0}, 2, rr)
	_put_near(m, Vector2i(x0 + 3, yb - 3), "hay_feeder", {"v": 1}, 2, rr)
	_put_near(m, Vector2i(x0 + 1, yb - 1), "hay_trough", {}, 2, rr)
	for i in 3:
		_put_near(m, Vector2i(x0 + rr.randi_range(0, 5), yb - rr.randi_range(0, 4)), "hay_heap", {"v": i}, 2, rr)

static func _put_near(m: GameMap, at: Vector2i, type: String, extra: Dictionary, reach: int, rr: RandomNumberGenerator) -> bool:
	if _put(m, at, type, extra): return true
	for i in 30:
		var p := at + Vector2i(rr.randi_range(-reach, reach), rr.randi_range(-reach, reach))
		if _put(m, p, type, extra): return true
	return false

## Places one thing if its whole footprint is open ground (wild plants on it are cleared), not a door step, warp,
## steps or raised ground, and the map's reachable ground stays reachable.
static func _put(m: GameMap, at: Vector2i, type: String, extra: Dictionary) -> bool:
	var pd: Dictionary = PROPS.get(type, {})
	var fw := int(pd.get("w", 1)); var fh := int(pd.get("h", 1))
	var cleared := []
	for dy in fh:
		for dx in fw:
			var x := at.x + dx; var y := at.y + dy
			if x < 1 or y < 1 or x >= m.w - 1 or y >= m.h - 1: return false
			if not GROUND.has(str(m.tile_at(x, y))) or m.solid_mask[y * m.w + x] or m.level(x, y) != 0 or m.is_ramp(x, y): return false
			if m.id == "town" and m.is_clear(x, y): return false      # town keeps its paths and neighbours' spots
			for st in m.structures:      # Dec 8: a building's back rows are walkable now (walking behind), but not free
				if x >= int(st.x) and x < int(st.x) + int(st.w) and y >= int(st.y) and y < int(st.y) + int(st.h): return false
			for wp in m.warps:
				if x >= int(wp.x) - 1 and x <= int(wp.x) + int(wp.get("w", 1)) and y >= int(wp.y) - 1 and y <= int(wp.y) + int(wp.get("h", 1)): return false
			var o = m.objects.get(GameMap.k(x, y))
			if o != null:
				if not Terrain.NATURAL.has(str(o.type)) or o.get("anchor", false): return false
				cleared.append(o)
	# trees and brush standing where the picture rises above its footprint are cleared too, so it isn't lost in them
	var up := int(pd.get("above", 0))
	if up > 0:
		for y in range(at.y - up, at.y):
			for x in range(at.x - 1, at.x + fw + 1):
				var o2 = m.objects.get(GameMap.k(x, y))
				if o2 != null and o2.type != "part" and Terrain.NATURAL.has(str(o2.type)) and not o2.get("anchor", false) and not cleared.has(o2):
					cleared.append(o2)
	var box := Rect2i(at.x - 6, at.y - 6, fw + 12, fh + 12)
	var ring := []
	for y in range(at.y - 1, at.y + fh + 1):
		for x in range(at.x - 1, at.x + fw + 1):
			if (x == at.x - 1 or x == at.x + fw or y == at.y - 1 or y == at.y + fh) and m.in_bounds(x, y): ring.append(Vector2i(x, y))
	var saved := []
	for o in cleared:
		saved.append(o.duplicate())
		m.remove_obj(int(o.x), int(o.y))
	var before := _parts(m, ring, box)
	var e: Dictionary = extra.duplicate()
	e.zoo = true
	if fw > 1: e.w = fw
	if fh > 1: e.h = fh
	m.add_obj(at.x, at.y, type, e)
	if pd.get("solid", true) and _parts(m, ring, box) > before:
		# it would split the open ground round it: put things back as they were
		m.remove_obj(at.x, at.y)
		for o in saved: m.add_obj(int(o.x), int(o.y), str(o.type), o)
		return false
	if not _log.has(m.id): _log[m.id] = []
	_log[m.id].append([type, at.x, at.y, e])
	return true

## How many separate pieces the open tiles of `ring` fall into, walking only inside `box` (a quick, local stand-in
## for "nothing gets cut off": placing something that splits the ground round it is refused).
static func _parts(m: GameMap, ring: Array, box: Rect2i) -> int:
	var seen := {}
	var n := 0
	for st in ring:
		if seen.has(st) or m.is_solid(st.x, st.y): continue
		n += 1
		seen[st] = true
		var q: Array[Vector2i] = [st]
		var i := 0
		while i < q.size():
			var c: Vector2i = q[i]; i += 1
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nb: Vector2i = c + d
				if seen.has(nb) or not box.has_point(nb) or not m.in_bounds(nb.x, nb.y) or m.is_solid(nb.x, nb.y): continue
				if m.level(nb.x, nb.y) != m.level(c.x, c.y) and not (m.is_ramp(nb.x, nb.y) or m.is_ramp(c.x, c.y)): continue
				seen[nb] = true
				q.append(nb)
	return n
