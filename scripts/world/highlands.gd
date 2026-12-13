class_name Highlands
## Frostback Highlands (Dec 13, Daniel: "a northern wild map: a mountain area past the Ridge, with height and
## regional flora and fauna"). A switchback cut into the cliffs at the north-west of the Ridge Path climbs onto a high
## plateau: birch and pine, a cold mountain tarn, a lookout cairn at the end of the trail and a few stranded travellers'
## things. It sits at latitude 0 (Climate.LAT), the coldest, windiest, snowiest place there is, so Climate gives it
## birch-heavy trees, snowshoe hares and ravens, frost-split stones and mushrooms under the trees.
## Height comes from Terrain (PLANS / FIXED "highlands": stone terraces and boulder banks with steps up).
## Built at its real size (not through MapScale). Coordinates are real tiles.

const OUT := {"id": "highlands", "name": "Frostback Highlands", "w": 80, "h": 64, "seed": 0xf20573ac}
const ENTRY_X := 11            # the switchback comes in at the bottom edge (3 wide: 10..12)
const PASS := Vector2i(5, 0)   # on the Ridge Path: the gap in the cliffs (2 wide, 5 tall)
const TRAIL := [Vector2(11, 62), Vector2(11, 55), Vector2(17, 49), Vector2(25, 45), Vector2(31, 38), Vector2(37, 32),
	Vector2(44, 27), Vector2(51, 22), Vector2(58, 15), Vector2(63, 10)]
const TARN := Vector3(20, 22, 7.0)      # centre x, y and half width of the mountain tarn
const LOOKOUT := Vector2i(63, 10)

const FOES := {"day": [2, 4], "night": [5, 8], "asleep": 0.3,
	"night_text": "The wind is dying down. Something is walking in the snow.",
	"table": [["shambler", 30], ["stalker", 20], ["lurcher", 14], ["crawler", 10], ["runner", 8], ["screamer", 2]],
	"fixed": [{"x": 62, "y": 12, "type": "stalker", "chance": 0.6}]}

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
	d.location_names[OUT.id] = OUT.name
	var found := false
	for r in d.regions:
		if r.id == OUT.id: found = true
	if not found:
		d.regions.append({"id": OUT.id, "name": OUT.name, "gx": 4, "gy": 0, "gw": 1, "gh": 1, "maps": [OUT.id]})

static func all_maps(world_seed: int) -> Dictionary:
	return {OUT.id: outdoor(world_seed)}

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

static func outdoor(world_seed: int) -> GameMap:
	var m := GameMap.new(OUT.id, int(OUT.w), int(OUT.h), "grass")
	m.outdoor = true
	m.fish_zone = "lake"
	m.foes = FOES.duplicate(true)
	var r := RandomNumberGenerator.new()
	r.seed = world_seed ^ int(OUT.seed)
	# the peaks: a wall of cliff across the back, ragged along its foot
	m.fill(0, 0, m.w, 5, "cliff")
	for x in m.w:
		if r.randf() < 0.45: m.set_tile(x, 5, "cliff")
	# the tarn, with a rim of bare stone-coloured shore
	m.ellipse(int(TARN.x), int(TARN.y), TARN.z + 1.2, 5.2, "sand")
	m.ellipse(int(TARN.x), int(TARN.y), TARN.z, 4.0, "water")
	# the trail
	for y in m.h:
		for x in m.w:
			if m.tile_at(x, y) == "grass" and _dist_to_line(Vector2(x + 0.5, y + 0.5), TRAIL) <= 1.05: m.set_tile(x, y, "dirt")
	m.warps.append({"x": ENTRY_X - 1, "y": m.h - 1, "w": 3, "h": 1, "to": "mountain", "tx": PASS.x, "ty": 6, "dir": "down"})
	m.clear.append(Rect2i(ENTRY_X - 4, m.h - 8, 9, 8))
	for p in TRAIL: m.clear.append(Rect2i(int(p.x) - 2, int(p.y) - 2, 5, 5))
	# ---- the lookout: a cairn, a fire and a stranded traveller's things at the end of the trail
	m.clear.append(Rect2i(LOOKOUT.x - 5, LOOKOUT.y - 3, 11, 8))
	m.fill(LOOKOUT.x - 3, LOOKOUT.y + 1, 7, 2, "dirt")
	m.add_obj(LOOKOUT.x - 1, LOOKOUT.y + 1, "campfire_ring")
	m.lights = [{"x": LOOKOUT.x - 1, "y": LOOKOUT.y + 1, "r": 60, "fire": true}]
	m.add_obj(LOOKOUT.x + 2, LOOKOUT.y, "supply_crate", {"loot": ["wilderness", "home", "sports"], "quality": 0.45})
	m.add_obj(LOOKOUT.x - 3, LOOKOUT.y, "suitcase")
	m.add_obj(LOOKOUT.x, LOOKOUT.y - 2, "sign", {"text": "FROSTBACK LOOKOUT. 6,100 ft. On a clear day you can see the whole county. Someone has drawn the town in the frost on the glass, with a heart over the farms."})
	m.add_obj(24, 44, "toppled_sign")
	m.add_obj(26, 46, "car_wreck", {"w": 4, "h": 2})
	m.add_obj(30, 47, "suitcase")
	m.add_obj(14, 52, "sign", {"text": "WATCH FOR ICE ON THE SWITCHBACKS."})
	m.add_obj(int(TARN.x) + 11, int(TARN.y) + 1, "sign", {"text": "FROSTBACK TARN. No swimming. The fishing is good through the ice, they say."})
	# ---- the edge of the map, then the mountainside
	MapBuilder._border(m, r, [Rect2i(ENTRY_X - 1, m.h - 1, 3, 1), Rect2i(0, 0, m.w, 5)])
	for kk in m.objects.keys():
		var o: Dictionary = m.objects[kk]
		if m.tile_at(int(o.x), int(o.y)) != "grass" and str(o.type) in ["tree", "pine"]: m.objects.erase(kk)
	var terraces: Array = []      # Terrain's hand-placed rises: boulders (which Terrain won't build over) stay off them
	for fz in Terrain.FIXED.get(OUT.id, []): terraces.append(Rect2i(int(fz[0]) - 1, int(fz[1]) - 1, int(fz[2]) + 2, int(fz[3]) + 5))
	for y in range(5, m.h - 1):
		for x in range(1, m.w - 1):
			if not MapBuilder._open(m, x, y): continue
			var on_terrace := false
			for tr in terraces:
				if tr.has_point(Vector2i(x, y)): on_terrace = true
			var lowland: float = clampf(float(y - 26) / 32.0, 0.0, 1.0)      # forest toward the bottom of the map, bare rock and scree above
			var alpine: float = 1.0 - lowland
			var v := r.randf()
			var near_tree := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var o = m.get_obj(x + d.x, y + d.y)
				if o != null and str(o.type) in ["tree", "pine"]: near_tree = true
			var tree_p := 0.012 + 0.17 * lowland * lowland
			var rock_p := 0.05 + 0.10 * alpine
			if v < tree_p: m.add_obj(x, y, "pine" if r.randf() < 0.65 else "tree")
			elif v < tree_p + rock_p: m.add_obj(x, y, "boulder" if (r.randf() < 0.12 + 0.25 * alpine and not on_terrace) else "rock")
			elif v < tree_p + rock_p + 0.04: m.add_obj(x, y, "weeds")
			elif v < tree_p + rock_p + 0.055: m.add_obj(x, y, "twig")
			elif near_tree and v < tree_p + rock_p + 0.10: m.add_obj(x, y, "rg_mush", {"v": r.randi_range(0, 5)})      # mushrooms under the northern trees
			elif v < tree_p + rock_p + 0.04 + 0.07 + 0.05 * alpine: m.add_obj(x, y, "rg_pebbles", {"v": r.randi_range(0, 3)})      # frost-split stones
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
