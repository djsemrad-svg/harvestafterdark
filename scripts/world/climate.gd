class_name Climate
extends RefCounted
## North and south (Dec 13, Daniel: "more hilly, elevated, rocky, slightly more windy and cold ... mountainous as the
## player goes north (up) and naturally slopes down to the southern ocean area of the map where it is slightly warmer
## and calmer ... each side should share a lot of the world traits with each other, but should also have some
## specific flora and fauna to themselves").
##
## Every outdoor map has a latitude, 0 at the mountain ridge in the far north to 1 on the sea at Gull Point (LAT).
## From it and the season come:
##   wind(): how hard it blows right now, 0..1, with gusts that come and go. North and winter blow hardest; summer and
##     the south are calm. WorldView drifts the snow and carries leaves, petals, seed fluff or spindrift on it;
##     Soundscape swells the wind with the gusts.
##   snow_mult(): how thick the snow falls (heavy on the ridge, light and wet down on the coast).
##   tree_kinds(): the north grows birch and pine among the hardwoods, the south oak, elm and broad shade trees.
##   critters: snowshoe hares (white) and more ravens up north, frogs on southern banks, gulls on the coast
##     (Wildlife.table asks here).
##   dress(): once per world, what grows only at one end: mushrooms under the northern trees and frost-split stones
##     on rocky ground; sunflowers and wildflowers in the warm south.

const LAT := {"mountain": 0.05, "highlands": 0.0, "homestead": 0.35, "town": 0.42, "hollow": 0.45, "industrial": 0.45, "riverside": 0.55,
	"residential": 0.68, "dry_creek": 0.72, "riverlands": 0.75, "halvorsen": 0.85, "coast": 0.97, "sandbox": 0.45}
const SEASON_WIND := {"winter": 0.3, "autumn": 0.22, "spring": 0.16, "summer": 0.06}
const SEASON_GUST := {"winter": 0.5, "autumn": 0.4, "spring": 0.3, "summer": 0.14}
const WEATHER_WIND := {"wind": 0.35, "blizzard": 0.5, "storm": 0.3, "snow": 0.08, "rain": 0.05}

static func lat(m: GameMap) -> float:
	if m == null: return 0.45
	if Countryside.MAPS.has(m.id): return Countryside.lat(m.id)      # Dec 25
	return float(LAT.get(m.id, 0.45))

static func north(m: GameMap) -> bool:
	return m != null and m.outdoor and lat(m) < 0.3

static func south(m: GameMap) -> bool:
	return m != null and m.outdoor and lat(m) > 0.6

## Seconds on a clock every system shares, so the gust you see is the gust you hear.
static func clock() -> float:
	return Time.get_ticks_msec() / 1000.0

## Gusts: slow swells that build, hold a moment and die away, a few times a minute (0..1)
static func gust(t: float) -> float:
	var a := sin(t * 0.21) * 0.5 + sin(t * 0.53 + 1.3) * 0.35 + sin(t * 1.7 + 0.4) * 0.15
	return clampf(a, 0.0, 1.0) ** 1.6

static func wind(m: GameMap, season: String, weather: String, t: float = -1.0) -> float:
	if m == null or not m.outdoor: return 0.0
	if t < 0.0: t = clock()
	var la := lat(m)
	var base: float = float(SEASON_WIND.get(season, 0.2)) + (0.45 - la) * 0.45 + float(WEATHER_WIND.get(weather, 0.0))
	var g: float = float(SEASON_GUST.get(season, 0.2)) * (1.25 - la * 0.6)
	return clampf(base + g * gust(t), 0.0, 1.0)

static func snow_mult(m: GameMap) -> float:
	return clampf(1.4 - lat(m) * 0.85, 0.5, 1.4)

static func tree_kinds(m: GameMap, pine: bool) -> Array:
	if pine:
		return Art.PINE_KINDS
	if north(m): return ["lzbirch", "lzbirch2", "lzbirch", "lzelm", "lzbirch2", "lzoak2"]
	if south(m): return ["lzoak", "lzoak2", "lzwide", "lzelm", "lzwide", "lzoak"]
	return Art.TREE_KINDS

## Extra critters for this end of the county, merged into Wildlife's table.
static func critters(m: GameMap, season: String, night: bool, t: Dictionary) -> void:
	if m == null or not m.outdoor or night: return
	if north(m):
		t.crow = int(t.get("crow", 0)) + 2      # ravens over the ridge
		if season == "winter":
			t.erase("rabbit")
			t.hare = 3
		else:
			t.erase("butterfly")
	elif south(m):
		if season != "winter":
			t.butterfly = int(t.get("butterfly", 0)) + 2
			if Wildlife._has_water(m): t.frog = 3
		if m.id == "coast" or Wildlife._has_water(m): t.gull = 4 if m.id == "coast" else 2

static func register(d) -> void:
	d.obj_defs["rg_mush"] = {"solid": false, "hp": 1, "tool": "any", "drops": [], "name": "Mushrooms",
		"text": "Little brown caps in the leaf litter. Not the kind you eat."}
	d.obj_defs["rg_pebbles"] = {"solid": false, "hp": 1, "tool": "any", "drops": [["stone", 0, 1]], "name": "Stones",
		"text": "Stones the frost split off the bedrock. Up here the ground grows them."}
	d.obj_defs["rg_sunflower"] = {"solid": false, "hp": 1, "tool": "any", "drops": [], "name": "Sunflower",
		"text": "A wild sunflower, seeded off somebody's old garden. It grows like that down south."}

## Once per world: what grows at each end. Only on open grass, never on a path, in town lots, by a door or a warp.
static func dress(maps: Dictionary) -> void:
	if Game.state.is_empty() or Game.state.flags.get("_regions1", false): return
	Game.state.flags["_regions1"] = true
	for id in maps:
		var m: GameMap = maps[id]
		if not m.outdoor or not LAT.has(id) or id == "town" or id == "sandbox": continue
		var la := lat(m)
		var r := RandomNumberGenerator.new()
		r.seed = hash("regions|%s|%d" % [id, int(Game.state.get("seed", 0))])
		for y in range(2, m.h - 2):
			for x in range(2, m.w - 2):
				if not _open(m, x, y): continue
				var by_tree := false
				for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var o = m.get_obj(x + dd.x, y + dd.y)
					if o != null and str(o.type) in ["tree", "pine"]: by_tree = true
				var v := r.randf()
				if la < 0.4:
					var k := (0.4 - la) / 0.35      # 1 on the ridge, fading to nothing by the middle of the county
					if by_tree and v < 0.05 * k: m.add_obj(x, y, "rg_mush", {"v": r.randi_range(0, 5)})
					elif v < 0.035 * k: m.add_obj(x, y, "rg_pebbles", {"v": r.randi_range(0, 3)})
					elif v < 0.042 * k and id == "mountain": m.add_obj(x, y, "boulder")
				elif la > 0.6:
					var k2 := (la - 0.6) / 0.37
					if v < 0.012 * k2 and not by_tree: m.add_obj(x, y, "rg_sunflower")
					elif v < 0.026 * k2 and not by_tree: m.add_obj(x, y, "flower_patch", {"v": r.randi_range(0, 3)})

static func _open(m: GameMap, x: int, y: int) -> bool:
	if str(m.tile_at(x, y)) != "grass" or not m.tile_free(x, y) or m.is_clear(x, y) or m.is_ramp(x, y): return false
	if m.soil.has(GameMap.k(x, y)) or m.tov.has(GameMap.k(x, y)) or m.structure_at(x, y) != null or m.structure_at(x, y + 1) != null: return false
	if not m.height.is_empty() and int(m.height[y * m.w + x]) != int(m.height[mini(y + 1, m.h - 1) * m.w + x]): return false
	for w in m.warps:
		if absi(x - int(w.x)) <= 3 and absi(y - int(w.y)) <= 3: return false
	return true

## Ponds and lakes freeze over in winter (not rivers, which run off the map's edges, and not the warm south by the
## sea). Frozen water can be walked on; you fish through a hole in it. Worked out on load and each morning.
static func freeze(maps: Dictionary) -> void:
	var winter: bool = not Game.state.is_empty() and Game.season() == "winter"
	for id in maps:
		var m: GameMap = maps[id]
		if not m.outdoor or not winter or lat(m) > 0.8:
			m.ice = PackedByteArray()
			continue
		var ice := PackedByteArray(); ice.resize(m.w * m.h)
		var seen := PackedByteArray(); seen.resize(m.w * m.h)
		for y0 in m.h:
			for x0 in m.w:
				var i0 := y0 * m.w + x0
				if seen[i0] == 1 or str(m.tile_at(x0, y0)) != "water": continue
				var comp: Array = []
				var edge := false
				var q: Array = [Vector2i(x0, y0)]
				seen[i0] = 1
				while not q.is_empty():
					var c: Vector2i = q.pop_back()
					comp.append(c)
					if c.x == 0 or c.y == 0 or c.x == m.w - 1 or c.y == m.h - 1: edge = true
					for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var n: Vector2i = c + d
						if not m.in_bounds(n.x, n.y): continue
						var ni := n.y * m.w + n.x
						if seen[ni] == 1 or str(m.tile_at(n.x, n.y)) != "water": continue
						seen[ni] = 1
						q.append(n)
				if edge: continue      # a river: it keeps running
				for c in comp: ice[c.y * m.w + c.x] = 1
		m.ice = ice

static func is_ice(m: GameMap, x: int, y: int) -> bool:
	return m != null and not m.ice.is_empty() and m.in_bounds(x, y) and m.ice[y * m.w + x] == 1

## Dec 13 (deep cold): the infected stiffen up outdoors in winter: slower on the ridge, at night and in a blizzard,
## hardly at all down by the warm sea. People (raiders) and bosses aren't slowed.
static func cold_slow(m: GameMap) -> float:
	if m == null or not m.outdoor or Game.state.is_empty() or Game.season() != "winter": return 1.0
	var k := 0.88 - (0.45 - lat(m)) * 0.2
	var t := int(Game.state.get("time", 720))
	if t >= 1200 or t < 300: k *= 0.93
	if str(Game.state.get("weather", "")) == "blizzard": k *= 0.9
	return clampf(k, 0.7, 0.97)
