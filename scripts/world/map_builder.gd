class_name MapBuilder
extends RefCounted
## Builds every map. Layouts are generated from the world seed, so they are
## identical each time a save loads. Edit coordinates here to redesign a map.

static func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r

static func _border(m: GameMap, r: RandomNumberGenerator, gaps: Array) -> void:
	var in_gap := func(x, y):
		for g in gaps:
			if g.has_point(Vector2i(x, y)):
				return true
		return false
	for x in m.w:
		for y in [0, m.h - 1]:
			if not in_gap.call(x, y) and not m.objects.has(GameMap.k(x, y)):
				m.add_obj(x, y, "pine" if r.randf() < 0.5 else "tree")
	for y in m.h:
		for x in [0, m.w - 1]:
			if not in_gap.call(x, y) and not m.objects.has(GameMap.k(x, y)):
				m.add_obj(x, y, "pine" if r.randf() < 0.5 else "tree")

static func _open(m: GameMap, x: int, y: int, t := "grass") -> bool:
	return not m.objects.has(GameMap.k(x, y)) and not m.is_clear(x, y) and m.tile_at(x, y) == t and not m.solid_mask[y * m.w + x]

# ---------------------------------------------------------------- homestead
# Dec 14 (Daniel: "swap the greenhouse and the farm house, so the house can be a slightly closer walk to town", a
# trailer in the sedan's place, a patio and enough room for animal buildings): the farm is 72 x 66. Everything that
# stood on the old 50 x 38 farm keeps its coordinates; the new land is to the east and the south.
const HOME_OLD := Vector2i(50, 38)
const HOME_SIZE := Vector2i(72, 66)
const HOME_HOUSE_DOOR := Vector2i(30, 8)
const HOME_GREENHOUSE_DOOR := Vector2i(11, 8)
const HOME_BOX := Vector2i(33, 9)
const HOME_PUMP := Vector2i(28, 9)
# Nothing is zoned: you build and plant on any clear ground, near the house or far from it (Daniel, Dec 14: "not an
# assigned goal, but a farm that give the player the choice"). The rects below only keep some of it open to start with.
const HOME_ANIMALS := Rect2i(34, 42, 24, 19)      # where an older save's farm building goes if it has to move
const HOME_POND := Vector2i(49, 13)      # Dec 14 (Daniel drew the swap): the first pond is up by the house...
const HOME_POND_RECT := Rect2i(43, 9, 13, 8)
const HOME_GROVE := Rect2i(34, 23, 13, 11)      # ...and the trees are where the pond was
const HOME_CAVE := Vector2i(64, 9)      # the foot of the cliff where the cave will open one day
const HOME_CAVE_TREES := [Vector2i(60, 10), Vector2i(62, 10), Vector2i(64, 10), Vector2i(66, 10), Vector2i(68, 10)]
const HOME_POND_TREES := [[42, 10, "pine"], [41, 13, "tree"], [42, 16, "pine"], [57, 13, "pine"], [58, 16, "tree"], [56, 16, "pine"]]
const HOME_GARDEN := Rect2i(33, 10, 8, 7)      # Dec 14 (Daniel: "tillable tiles closer to the house"): clear grass east of the front door
## Where the paths run (tiles), for clearing and for moving old saves onto the new layout.
const HOME_PATHS := [Rect2i(11, 9, 2, 10), Rect2i(30, 9, 2, 10), Rect2i(11, 18, 61, 3), Rect2i(51, 21, 2, 20), Rect2i(12, 39, 41, 2)]
## The old orchard terrace's trees: column, row, fruit.
const HOME_ORCHARD := [[57, 25, "apple"], [65, 25, "pear"], [57, 27, "cherry"], [65, 27, "peach"]]

## True while every one of the old pines stands: the cave behind them isn't drawn at all, so nothing shows.
static func cave_screened(m: GameMap) -> bool:
	return HOME_CAVE_TREES.all(func(at):
		var o = m.get_obj(at.x, at.y)
		return o != null and str(o.type) == "cave_pine")

static func farmhouse() -> Dictionary:
	var fh := {"kind": "farmhouse", "x": 27, "y": 4, "w": 6, "h": 5, "door_x": HOME_HOUSE_DOOR.x, "door_y": HOME_HOUSE_DOOR.y,
		"warp": {"to": "house", "tx": 6, "ty": 8, "dir": "up"}}
	MapScale.fit_to_art(fh, 1)      # as big as its picture, standing on its door
	return fh

## The old trailer between the greenhouse and the house (FarmHand: repair it, then a farm hand lives in it).
static func farm_trailer() -> Dictionary:
	var tr := {"kind": "farm_trailer", "x": 16, "y": 4, "w": 5, "h": 5, "door_x": 18, "door_y": 8, "no_doorstep": true,
		"warp": {"to": "trailer", "tx": 5, "ty": 5, "dir": "up"},      # Dec 21: you can go in (FarmHand)
		"text": "An old trailer up on blocks. With enough work, someone could live in it."}
	MapScale.fit_to_art(tr, 1)
	return tr

static func homestead(world_seed: int) -> GameMap:
	var m := GameMap.new("homestead", HOME_SIZE.x, HOME_SIZE.y, "grass")
	m.outdoor = true; m.farmable = true; m.placeable = true; m.fish_zone = "pond"
	var r := _rng(world_seed ^ 0x51ed)
	for p in HOME_PATHS:
		m.fill(p.position.x, p.position.y, p.size.x, p.size.y, "dirt")
	m.ellipse(HOME_POND.x, HOME_POND.y, 6.0, 3.8, "sand")
	m.ellipse(HOME_POND.x, HOME_POND.y, 4.8, 2.7, "water")
	m.ellipse(64, 52, 6.4, 4.8, "sand")      # the second fishing pond, past the animal ground
	m.ellipse(64, 52, 5.0, 3.6, "water")
	m.add_structure(farmhouse())
	m.add_structure(farm_trailer())
	m.warps.append({"x": 71, "y": 18, "w": 1, "h": 3, "to": "town", "tx": 1, "ty": 19, "dir": "right"})
	m.add_obj(HOME_BOX.x, HOME_BOX.y, "shipping_box", {"w": 2})      # Dec 8: LimeZu's crate, two tiles wide
	m.add_obj(HOME_PUMP.x, HOME_PUMP.y, "pump")
	m.add_obj(68, 17, "sign", {"text": "$PROPERTY"})
	m.add_obj(27, 23, "big_stump")
	m.add_obj(19, 27, "boulder"); m.add_obj(33, 24, "boulder")
	# the mouth of the cave in the cliff (LimeZu's rock cave), hidden behind old pines that take a silver axe (FarmCave)
	m.add_obj(HOME_CAVE.x - 4, HOME_CAVE.y - 2, "rock_cave", {"w": 8, "h": 3, "v": 0, "screened": true,
		"text": "A cave mouth in the back cliff. Cold air comes out of it."})
	for i in HOME_CAVE_TREES.size():
		var at: Vector2i = HOME_CAVE_TREES[i]
		m.add_obj(at.x, at.y, "cave_pine", {"w": 2, "v": i % 4})
	for t in HOME_POND_TREES:      # a few either side of the pond ("keep": the cliff's brush clearing leaves them)
		m.add_obj(int(t[0]), int(t[1]), str(t[2]), {"keep": true})
	for t in HOME_ORCHARD:
		m.add_obj(int(t[0]), int(t[1]), "fruit_tree", {"fruit": t[2], "age": 60, "planted": 1, "fruit_n": 0})
	m.clear.append_array([Rect2i(7, 2, 9, 11), Rect2i(10, 8, 4, 13), Rect2i(29, 8, 4, 13), Rect2i(26, 9, 11, 3), Rect2i(10, 17, 62, 5),
		HOME_GARDEN, HOME_POND_RECT, Rect2i(50, 21, 4, 20), Rect2i(10, 38, 44, 4), Rect2i(56, 45, 16, 14), Rect2i(58, 9, 12, 8)])
	# (nothing kept clear where the two hills go up: Terrain would refuse them)
	_border(m, r, [Rect2i(71, 18, 1, 3)])
	for y in range(1, m.h - 1):
		for x in range(1, m.w - 1):
			if not _open(m, x, y) or Rect2i(54, 23, 15, 11).has_point(Vector2i(x, y)):      # the orchard keeps its own trees
				continue
			var forest := y <= 2 or y >= 62 or (x <= 6 and y >= 11 and y < 38) or (x <= 3 and y >= 38) or (x >= 37 and y <= 7) \
				or HOME_GROVE.has_point(Vector2i(x, y)) or (x >= 57 and y >= 34 and y <= 41) or (x >= 69 and y >= 22)
			var v := r.randf()
			if forest:
				if v < 0.42: m.add_obj(x, y, "pine" if r.randf() < 0.4 else "tree")
				elif v < 0.5: m.add_obj(x, y, "weeds")
				continue
			if y >= 38:      # the south meadow: only a light scatter, and no trees, so it's quick to clear
				if v < 0.05: m.add_obj(x, y, "weeds")
				elif v < 0.07: m.add_obj(x, y, "rock")
				elif v < 0.08: m.add_obj(x, y, "twig")
				continue
			if v < 0.15: m.add_obj(x, y, "weeds")
			elif v < 0.23: m.add_obj(x, y, "rock")
			elif v < 0.29: m.add_obj(x, y, "twig")
			elif v < 0.315: m.add_obj(x, y, "tree")
	return m

# ---------------------------------------------------------------- interiors
static func _interior(id: String) -> GameMap:
	var m := GameMap.new(id, 12, 10, "floor")
	m.indoor = true
	m.fill(0, 0, 12, 1, "walltop"); m.fill(0, 1, 12, 1, "wall")
	m.fill(0, 0, 1, 10, "walltop"); m.fill(11, 0, 1, 10, "walltop"); m.fill(0, 9, 12, 1, "walltop")
	m.set_tile(6, 9, "floor")
	return m

## The farmhouse inside. Hal upgrades it (Game.house_level, Balance.house_upgrades):
##   0 the run-down cabin you start with, 1 cleaned up, 2 bigger with a real kitchen and a bedroom nook,
##   3 a spare room and a cellar. The bed stays top left so you always wake at (2, 4).
## The door is on the bottom wall; HOUSE_DOOR gives its column for each size.
const HOUSE_SIZE := [Vector2i(12, 10), Vector2i(12, 10), Vector2i(18, 12), Vector2i(24, 12)]
const HOUSE_DOOR := [6, 6, 9, 9]

## Dec 2 (Daniel: the chairs all faced one way): every chair turns to the table or desk beside it (looking up to
## two tiles left, right, above or below): facing right, facing left, or seen from behind on the near side.
const SEAT_AT := ["dining_table", "dining_table_white", "table", "office_desk", "loot_desk", "desk", "supper_table", "coffee_table", "work_table", "counter", "bar_counter"]
static func orient_chairs(m: GameMap) -> void:
	for kk in m.objects.keys():
		var o: Dictionary = m.objects[kk]
		if not o.type in ["chair", "chair_l", "chair_u"]: continue
		var x := int(o.x); var y := int(o.y)
		var want := ""
		for dist in [1, 2]:
			for d in [[Vector2i(1, 0), "chair"], [Vector2i(-1, 0), "chair_l"], [Vector2i(0, -1), "chair_u"], [Vector2i(0, 1), "chair_u"]]:
				if want != "": break
				var t = m.objects.get(GameMap.k(x + d[0].x * dist, y + d[0].y * dist))
				if t != null and t.type == "part": t = m.objects.get(t.of)
				if t != null and t.type in SEAT_AT:
					if dist == 2 and m.get_obj(x + d[0].x, y + d[0].y) != null: continue      # something else between
					want = d[1]
		if want != "" and want != o.type: o.type = want

static func house(level := 0) -> GameMap:
	level = clampi(level, 0, 3)
	var sz: Vector2i = HOUSE_SIZE[level]
	var door: int = HOUSE_DOOR[level]
	var m := GameMap.new("house", sz.x, sz.y, ["floor", "floor_oak", "floor_oak", "floor_oak"][level])
	m.indoor = true
	# v6 (Dec 13, Daniel: give the house upgrades "the same treatment you've given other interiors using limezu
	# assets"): real rooms with LimeZu wall divisions and animated doors (WorldView finds the one-tile doorways),
	# a fuller LimeZu fit-out for each level, rugs and pictures placed by hand. You still wake at (2, 4), the built-in
	# chest, fridge, wardrobe and ham radio are still there, and what you placed comes along (Game._fit_house).
	m.layout = "house%d_v6" % level
	var wall: String = ["wall", "wall_panel", "wall_paper", "wall_paper"][level]
	m.fill(0, 0, sz.x, 1, "walltop"); m.fill(0, 1, sz.x, 1, wall)
	m.fill(0, 0, 1, sz.y, "walltop"); m.fill(sz.x - 1, 0, 1, sz.y, "walltop"); m.fill(0, sz.y - 1, sz.x, 1, "walltop")
	m.set_tile(door, sz.y - 1, m.tile_at(door, sz.y - 2))
	m.placeable = true
	m.dressed = true
	m.warps.append({"x": door, "y": sz.y - 1, "w": 1, "h": 1, "to": "homestead", "tx": HOME_HOUSE_DOOR.x, "ty": HOME_HOUSE_DOOR.y + 1, "dir": "down", "door": true})
	var run := func(x0: int, pieces: Array) -> void:
		# a kitchen counter run against the back wall: "c0".."c3" counter pieces, "s" the two sink halves, "stove", "fridge"
		var x := x0
		for p in pieces:
			match p:
				"s":
					m.add_obj(x, 2, "sink", {"v": 0}); m.add_obj(x + 1, 2, "sink", {"v": 1}); x += 1
				"stove": m.add_obj(x, 2, "stove")
				"fridge": m.add_obj(x, 2, "fridge", {"items": []})
				_: m.add_obj(x, 2, "kitchen_counter", {"v": int(str(p).substr(1))})
			x += 1
	var vwall := func(x: int, y0: int, y1: int, gaps: Array) -> void:
		for y in range(y0, y1 + 1):
			if not gaps.has(y): m.set_tile(x, y, wall)
	var hwall := func(x0: int, x1: int, y: int) -> void:      # two rows tall like the back wall: its face shows below
		for x in range(x0, x1 + 1):
			m.set_tile(x, y, wall); m.set_tile(x, y + 1, wall)
	var A := func(x: int, y: int, t: String, extra := {}) -> void:
		m.add_obj(x, y, t, extra)
	var px := func(x: float, y: float) -> Vector2:
		return Vector2(x * 16, y * 16)
	match level:
		0:
			# the run-down cabin: one room, the bed in a nook behind a stub of wall, a cold corner kitchen
			vwall.call(4, 2, 4, [])
			A.call(1, 2, "bed", {"h": 2}); A.call(2, 2, "hs_nightlamp"); A.call(3, 2, "chest", {"items": [], "fixture": true})
			A.call(3, 1, "mirror")
			A.call(6, 1, "window"); A.call(9, 1, "window")
			run.call(6, ["c0", "s", "stove", "fridge"])
			A.call(7, 5, "table"); A.call(6, 5, "chair")
			A.call(10, 4, "ham_radio", {"fixture": true})
			A.call(1, 7, "barrel"); A.call(1, 8, "barrel"); A.call(10, 7, "crate"); A.call(10, 8, "crate"); A.call(9, 8, "crate")
			A.call(3, 7, "armchair"); A.call(10, 6, "hs_plant_small")
			m.dress_flat = [{"n": "hs_rug_dots", "p": px.call(1.0, 4.6), "rug": true}, {"n": "hs_rug_check", "p": px.call(5.6, 4.6), "rug": true},
				{"n": "hs_pic_c", "p": px.call(1.6, 1.1)}]
			m.lights = [{"x": 2, "y": 3, "r": 60}, {"x": 7, "y": 5, "r": 60}]
		1:
			# cleaned up: a little bedroom with a door, and a kitchen, dining and sitting room
			vwall.call(4, 2, 7, [4]); hwall.call(1, 3, 6)
			A.call(1, 2, "bed", {"h": 2}); A.call(2, 2, "hs_nightlamp"); A.call(3, 2, "chest", {"items": [], "fixture": true})
			A.call(3, 1, "mirror")
			A.call(6, 1, "window"); A.call(9, 1, "window"); A.call(5, 1, "wall_art", {"v": 0})
			run.call(6, ["c0", "s", "stove", "fridge"])
			A.call(6, 5, "dining_table", {"w": 2, "h": 2})
			A.call(5, 5, "chair"); A.call(5, 6, "chair"); A.call(8, 5, "chair_l"); A.call(8, 6, "chair_l")
			A.call(10, 4, "ham_radio", {"fixture": true}); A.call(10, 5, "hs_plant_tall")
			A.call(9, 8, "hs_bookshelf", {"w": 2})
			A.call(1, 8, "armchair"); A.call(2, 8, "hs_floor_lamp"); A.call(3, 8, "hs_plant_small")
			A.call(5, 8, "hs_globe")
			m.dress_flat = [{"n": "hs_rug_pink", "p": px.call(0.9, 3.9), "rug": true}, {"n": "hs_rug_green", "p": px.call(6.05, 7.2), "rug": true},
				{"n": "hs_pic_a", "p": px.call(1.6, 6.15)}, {"n": "hs_pic_b", "p": px.call(2.7, 6.15)}]
			m.lights = [{"x": 2, "y": 3, "r": 60}, {"x": 7, "y": 5, "r": 80}, {"x": 2, "y": 8, "r": 60}]
		2, 3:
			# a bedroom behind a door (top left), the long kitchen on tiles (top right), the sitting room by the hearth
			# along the bottom, and a bathroom (bottom right). Level 3 adds the spare room on the east with the cellar
			var kx1 := 16
			vwall.call(7, 2, 7, [4]); hwall.call(1, 6, 6)
			m.fill(1, 2, 6, 4, "floor_carpet")
			m.fill(8, 2, kx1 - 7, 4, "floor_tile")
			# the bathroom: walls round x 13..16, y 8..10, a door on its west side
			hwall.call(13, kx1, 6)
			vwall.call(12, 6, 10, [9])
			m.fill(13, 8, 4, 3, "floor_tile")
			A.call(1, 2, "big_bed", {"w": 2, "h": 2}); A.call(3, 2, "hs_nightlamp"); A.call(4, 2, "chest", {"items": [], "fixture": true})
			A.call(5, 2, "wardrobe", {"w": 2, "items": []})
			A.call(1, 5, "hs_plant_small"); A.call(3, 1, "wall_art", {"v": 1})
			run.call(8, ["c0", "c1", "s", "c2", "stove", "c3", "fridge"])
			A.call(10, 1, "window"); A.call(14, 1, "window")
			A.call(16, 2, "hs_plant_tall")
			A.call(11, 4, "dining_table_white", {"w": 2, "h": 2})
			A.call(10, 4, "chair"); A.call(10, 5, "chair"); A.call(13, 4, "chair_l"); A.call(13, 5, "chair_l")
			A.call(8, 1, "wall_map", {"w": 2})
			# sitting room: the hearth against the bedroom wall, armchairs and a sofa round a rug, books and the radio
			A.call(2, 8, "hearth", {"w": 2, "h": 1}); A.call(1, 8, "hs_floor_lamp")
			A.call(4, 8, "hs_bookshelf", {"w": 2}); A.call(6, 8, "hs_bookshelf_b", {"w": 2})
			A.call(1, 10, "armchair"); A.call(4, 10, "hs_sofa_brown", {"w": 2})
			A.call(11, 10, "ham_radio", {"fixture": true}); A.call(11, 8, "hs_plant_tall")
			A.call(7, 10, "hs_globe")
			# the bathroom
			A.call(13, 8, "hs_toilet"); A.call(14, 8, "hs_vanity", {"w": 2}); A.call(16, 8, "hs_tub", {"h": 2})
			A.call(13, 10, "hs_towels"); A.call(16, 10, "hs_washer")
			m.dress_flat = [{"n": "hs_rug_orange", "p": px.call(1.6, 3.8), "rug": true}, {"n": "hs_rug_round", "p": px.call(2.0, 8.95), "rug": true},
				{"n": "hs_rug_green", "p": px.call(10.6, 3.6), "rug": true},
				{"n": "hs_pic_a", "p": px.call(1.4, 6.15)}, {"n": "hs_pic_d", "p": px.call(5.3, 6.15)}, {"n": "hs_mirror", "p": px.call(14.5, 6.05)}]
			m.lights = [{"x": 12, "y": 4, "r": 90}, {"x": 3, "y": 3, "r": 70}, {"x": 4, "y": 9, "r": 80}, {"x": 14, "y": 9, "r": 50}]
			if level == 3:
				# the spare room on the east, through a door off the kitchen, with the way down to the cellar
				vwall.call(17, 2, 10, [4])
				m.fill(18, 2, 5, 9, "floor_carpet")
				A.call(18, 2, "hs_bed_blue", {"w": 2, "h": 2}); A.call(20, 2, "hs_nightlamp"); A.call(20, 1, "window")
				A.call(21, 2, "hs_cabinet", {"w": 2})
				A.call(21, 6, "cellar_ladder")
				m.warps.append({"x": 21, "y": 6, "w": 1, "h": 1, "to": "cellar", "tx": 6, "ty": 3, "dir": "down"})
				A.call(22, 10, "hs_plant_tall"); A.call(18, 10, "armchair"); A.call(19, 10, "hs_floor_lamp")
				m.dress_flat.append({"n": "hs_rug_check", "p": px.call(18.4, 4.6), "rug": true})
				m.dress_flat.append({"n": "hs_pic_c", "p": px.call(19.0, 1.1)})
				m.lights.append({"x": 20, "y": 5, "r": 70})
	orient_chairs(m)
	return m

## Below the farmhouse (house level 3): two big built-in chests, shelves, barrels and crates.
static func cellar() -> GameMap:
	var m := GameMap.new("cellar", 12, 10, "floor_concrete")
	m.indoor = true
	m.layout = "cellar_v1"
	m.mood = "cold"
	m.fill(0, 0, 12, 1, "walltop"); m.fill(0, 1, 12, 1, "wall_brick")
	m.fill(0, 0, 1, 10, "walltop"); m.fill(11, 0, 1, 10, "walltop"); m.fill(0, 9, 12, 1, "walltop")
	m.placeable = true
	m.add_obj(6, 2, "ladder_up")
	m.warps.append({"x": 6, "y": 2, "w": 1, "h": 1, "to": "house", "tx": 21, "ty": 7, "dir": "down"})
	m.add_obj(1, 2, "large_chest", {"items": [], "fixture": true})
	m.add_obj(3, 2, "large_chest", {"items": [], "fixture": true})
	m.add_obj(9, 2, "shelf"); m.add_obj(10, 2, "shelf")
	m.add_obj(1, 7, "barrel"); m.add_obj(1, 8, "barrel"); m.add_obj(10, 8, "crate"); m.add_obj(9, 8, "crate")
	m.add_obj(10, 5, "crate"); m.add_obj(10, 6, "barrel")
	m.lights = [{"x": 6, "y": 4, "r": 70}]
	return m

## Furniture as [x, y, type, extra]: extra may give "w" (tiles wide) for pieces wider than a tile.
static func _furnish(m: GameMap, list: Array) -> void:
	for f in list:
		m.add_obj(int(f[0]), int(f[1]), str(f[2]), f[3] if f.size() > 3 else {})

## Shops: the keeper stands behind the counter (row 3), and the row in front of the counter and the
## walk from the door stay clear.
static func store() -> GameMap:
	var m := _interior("store")
	m.layout = "store_v2"
	m.warps.append({"x": 6, "y": 9, "w": 1, "h": 1, "to": "town", "tx": 12, "ty": 17, "dir": "down", "door": true})
	for i in range(3, 9):
		m.add_obj(i, 4, "counter", {"shop": "general"})
	_furnish(m, [[1, 2, "stocked_shelf", {"w": 2}], [7, 2, "stocked_shelf", {"w": 2}], [10, 2, "drink_fridge"], [3, 2, "checkout", {"w": 3}],
		[1, 6, "stocked_shelf", {"w": 2}], [9, 6, "stocked_shelf", {"w": 2}], [1, 8, "produce_crate", {"w": 2}], [9, 8, "produce_crate", {"w": 2}],
		[4, 8, "basket_stack"]])
	m.add_obj(4, 1, "window"); m.add_obj(7, 1, "window")
	m.lights = [{"x": 6, "y": 5, "r": 90}]
	return m

static func ranch() -> GameMap:
	var m := _interior("ranch")
	m.layout = "ranch_v2"
	m.warps.append({"x": 6, "y": 9, "w": 1, "h": 1, "to": "town", "tx": 37, "ty": 9, "dir": "down", "door": true})
	for i in range(3, 10):
		m.add_obj(i, 4, "counter", {"shop": "ranch"})
	_furnish(m, [[1, 2, "hay_pile"], [2, 2, "hay_bale"], [9, 2, "egg_crate"], [10, 2, "milk_cans"], [4, 2, "feed_sacks", {"w": 2}],
		[1, 6, "water_trough"], [1, 7, "hay_bale"], [1, 8, "hay_pile"], [9, 7, "feed_sacks", {"w": 2}], [10, 8, "milk_cans"], [9, 8, "nest_box"]])
	m.add_obj(4, 1, "window"); m.add_obj(7, 1, "window")
	m.lights = [{"x": 6, "y": 5, "r": 90}]
	return m

## A coop's inside. One per farm for now; "b" is the building record from the save.
static func coop(b: Dictionary) -> GameMap:
	var m := _interior("coop")
	m.mood = "warm"
	m.fill(1, 2, 10, 7, "dirt")
	m.warps.append({"x": 6, "y": 9, "w": 1, "h": 1, "to": "homestead", "tx": int(b.door_x), "ty": int(b.door_y) + 1, "dir": "down", "door": true})
	m.add_obj(2, 2, "hay_hopper")
	m.add_obj(4, 2, "water_trough")
	for x in [7, 8, 9, 10]:
		m.add_obj(x, 2, "nest_box")
	m.add_obj(6, 1, "window")
	m.lights = [{"x": 6, "y": 5, "r": 80}]
	return m

## Rooms for the Clinic, Workshop, Combat Guild and Greenhouse, 14 x 11 tiles.
## Grid letters: W wall, . floor, C shop counter, P greenhouse plot, and furniture:
## B bed, S shelf, T table, h chair, X crate, O barrel, L lamp, w window, R rug, D target dummy.
const ROOMS := {
	"clinic": {"exit": ["town", 8, 8], "shop": "clinic", "floor": "floor", "layout": "clinic_v2", "grid": [
		"WWWWWWWWWWWWWW", "WWWwWWWWWwWWWW", "W............W", "W............W", "W........CCCCW",
		"W............W", "W............W", "W............W", "W............W", "W............W", "WWWWWW..WWWWWW"],
		"props": [[1, 3, "clinic_bed", {"w": 2}], [1, 6, "clinic_bed", {"w": 2}], [3, 3, "med_cart"], [3, 6, "drawers"], [5, 2, "doctor_desk", {"w": 2}],
			[9, 2, "med_cabinet", {"w": 2}], [12, 2, "drawers"], [9, 8, "wait_chair"], [10, 8, "wait_chair"], [11, 8, "wait_chair"],
			[12, 8, "clinic_plant"], [1, 9, "clinic_plant"], [12, 6, "clinic_plant"]]},
	"workshop": {"exit": ["town", 48, 15], "shop": "workshop", "floor": "floor", "layout": "workshop_v2", "grid": [
		"WWWWWWWWWWWWWW", "WSSwSSSSwSSXXW", "W............W", "W............W", "W....CCCCC...W",
		"W............W", "W............W", "W............W", "W............W", "W............W", "WWWWWW..WWWWWW"],
		"props": [[1, 3, "board_stack"], [2, 3, "log_stack"], [10, 3, "diy_table", {"w": 3}], [1, 8, "work_table", {"w": 4}],
			[12, 8, "barrel"], [12, 7, "crate"], [11, 8, "crate"]]},
	"guild": {"exit": ["town", 12, 29], "shop": "guild", "floor": "floor", "layout": "guild_v2", "grid": [
		"WWWWWWWWWWWWWW", "WSSwSSWWSSwSSW", "W............W", "W...CCCCCC...W", "W............W",
		"W............W", "W....RRRR....W", "W....RRRR....W", "W............W", "W............W", "WWWWWW..WWWWWW"],
		"props": [[11, 2, "range_target"], [12, 2, "range_target"], [11, 4, "range_bench", {"w": 2}], [1, 4, "punching_bag"], [2, 4, "punching_bag"],
			[1, 8, "dumbbell_rack", {"w": 3}], [10, 8, "weight_bench"], [12, 8, "barrel"], [12, 9, "crate"]]},
	"greenhouse": {"exit": ["homestead", 0, 0], "shop": "", "floor": "dirt", "grid": [
		"WWWWWWWWWWWWWW", "WwwwwwwwwwwwwW", "W.PPPPP.PPPPPW", "W............W", "W............W",
		"W.PPPPP.PPPPPW", "W............W", "WO..........XW", "W............W", "WWWWWW...WWWWW", "WWWWWW...WWWWW"]},
}

static func room(id: String, exit_override := []) -> GameMap:
	var R: Dictionary = ROOMS[id]
	var rows: Array = R.grid
	var m := GameMap.new(id, 14, 11, R.get("floor", "floor"))
	m.indoor = true
	var ex: Array = exit_override if not exit_override.is_empty() else R.exit
	var furniture := {"B": "bench", "S": "shelf", "T": "table", "h": "chair", "X": "crate", "O": "barrel", "L": "lamp", "w": "window", "R": "rug", "D": "crate"}
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if ch == "W":
				m.set_tile(x, y, "walltop" if y == 0 or x == 0 or x == row.length() - 1 or y == rows.size() - 1 else "wall")
				if y == 1: m.set_tile(x, y, "wall")
			if ch == "w":
				m.set_tile(x, y, "wall")
				m.add_obj(x, y, "window")
			elif furniture.has(ch):
				m.add_obj(x, y, furniture[ch], {"h": 2} if ch == "B" else {})
				if y == 1 and ch != "R": m.set_tile(x, y, "wall")      # Dec 2: the back wall runs on behind furniture
			if ch == "C":
				m.add_obj(x, y, "counter", {"shop": R.shop})
			if ch == "P":
				m.set_tile(x, y, "dirt")
				m.soil[GameMap.k(x, y)] = {"w": 0, "crop": null, "fixed": true}
			if (ch == "." or ch == "C") and y == 1: m.set_tile(x, y, "wall")
			if ch == "." and y == rows.size() - 1:
				m.warps.append({"x": x, "y": y, "w": 1, "h": 1, "to": ex[0], "tx": ex[1], "ty": ex[2], "dir": "down", "door": true})
	_furnish(m, R.get("props", []))
	orient_chairs(m)
	m.layout = str(R.get("layout", ""))
	if id == "greenhouse":
		m.farmable = true
	m.lights = [{"x": 7, "y": 5, "r": 110}]
	return m

static func forge() -> GameMap:
	var m := _interior("forge")
	m.warps.append({"x": 6, "y": 9, "w": 1, "h": 1, "to": "town", "tx": 39, "ty": 17, "dir": "down", "door": true})
	for i in range(3, 9):
		m.add_obj(i, 4, "counter", {"shop": "forge"})
	m.add_obj(9, 2, "furnace"); m.add_obj(2, 6, "anvil")
	m.add_obj(1, 2, "shelf"); m.add_obj(2, 2, "shelf")
	m.add_obj(10, 7, "barrel"); m.add_obj(1, 8, "crate"); m.add_obj(10, 8, "crate")
	m.add_obj(10, 6, "log_stack"); m.add_obj(1, 6, "board_stack")
	m.layout = "forge_v2"
	m.add_obj(5, 1, "window")
	return m

# ---------------------------------------------------------------- Brightwater
static func town(world_seed: int) -> GameMap:
	var m := GameMap.new("town", 56, 40, "grass")
	m.outdoor = true; m.fish_zone = "river"
	var r := _rng(world_seed ^ 0x7a11)
	m.fill(21, 13, 15, 11, "pave")
	m.fill(0, 18, 56, 3, "road")
	m.fill(27, 0, 3, 34, "road")
	m.fill(0, 33, 56, 1, "sand")
	m.fill(0, 34, 56, 3, "water")
	m.fill(27, 33, 3, 4, "bridge")
	m.fill(27, 37, 3, 3, "dirt")
	m.fill(0, 30, 27, 2, "road")              # Maple Street, west to the Residential District
	m.add_structure({"kind": "store", "x": 8, "y": 11, "w": 8, "h": 6, "door_x": 12, "door_y": 16, "warp": {"to": "store", "tx": 6, "ty": 8, "dir": "up", "shop": "general"}})
	m.add_structure({"kind": "forge", "x": 36, "y": 11, "w": 7, "h": 6, "door_x": 39, "door_y": 16, "warp": {"to": "forge", "tx": 6, "ty": 8, "dir": "up", "shop": "forge"}})
	m.add_structure({"kind": "townhall", "x": 20, "y": 4, "w": 7, "h": 5, "door_x": 23, "door_y": 8, "text": "Ruth's house. The door is locked. She keeps it tidy, even now."})
	m.add_structure({"kind": "tavern", "x": 16, "y": 24, "w": 8, "h": 6, "door_x": 20, "door_y": 29, "text": "The Lantern Post tavern is boarded up. A note on the door: \"Reopening when the town has more hands. -R\""})
	m.add_structure({"kind": "archive", "x": 35, "y": 24, "w": 9, "h": 6, "door_x": 39, "door_y": 29, "text": "Brightwater Community Archive. The doors are chained. Through a gap you can see empty display cases waiting to be filled."})
	m.add_structure({"kind": "house_a", "x": 3, "y": 24, "w": 6, "h": 5, "door_x": 6, "door_y": 28, "text": "Hal's house. A hand-painted sign reads: \"Out back, or at the store.\""})
	m.add_structure({"kind": "house_b", "x": 46, "y": 24, "w": 6, "h": 5, "door_x": 49, "door_y": 28, "text": "Ines and Wren share this house. Nobody answers."})
	m.add_structure({"kind": "ranch", "x": 34, "y": 3, "w": 8, "h": 6, "door_x": 37, "door_y": 8, "warp": {"to": "ranch", "tx": 6, "ty": 8, "dir": "up", "shop": "ranch"}})
	m.fill(35, 9, 3, 1, "dirt"); m.fill(35, 9, 1, 4, "dirt")
	# Marisol's little paddock beside the road
	for xx in range(31, 34):
		m.add_obj(xx, 3, "fence"); m.add_obj(xx, 8, "fence")
	for yy in range(4, 8):
		m.add_obj(31, yy, "fence")
	m.add_obj(32, 5, "hay_bale"); m.add_obj(32, 7, "water_trough")
	m.add_structure({"kind": "clinic", "x": 5, "y": 3, "w": 7, "h": 5, "door_x": 8, "door_y": 7, "warp": {"to": "clinic", "tx": 7, "ty": 9, "dir": "up", "shop": "clinic"}})
	m.add_structure({"kind": "workshop", "x": 45, "y": 10, "w": 7, "h": 5, "door_x": 48, "door_y": 14, "warp": {"to": "workshop", "tx": 6, "ty": 9, "dir": "up", "shop": "workshop"}})
	m.add_structure({"kind": "guild", "x": 9, "y": 24, "w": 7, "h": 5, "door_x": 12, "door_y": 28, "warp": {"to": "guild", "tx": 6, "ty": 9, "dir": "up", "shop": "guild"}})
	m.add_structure({"kind": "ruin", "x": 45, "y": 3, "w": 7, "h": 5, "door_x": 48, "door_y": 7, "text": "A collapsed house. Too dangerous to enter."})
	m.warps.append({"x": 0, "y": 18, "w": 1, "h": 3, "to": "homestead", "tx": HOME_SIZE.x - 2, "ty": 19, "dir": "left"})
	m.warps.append({"x": 27, "y": 0, "w": 3, "h": 1, "to": "mountain", "tx": 19, "ty": 30, "dir": "up"})
	# barricades where roads enter town (west from the homestead, north from the ridge)
	for y in [15, 16, 17]: m.add_obj(1, y, "sandbags")
	for y in [21, 22, 23]: m.add_obj(1, y, "sandbags")
	m.add_obj(2, 16, "barricade"); m.add_obj(2, 22, "barricade"); m.add_obj(3, 17, "tire_stack")
	for xx in [24, 25, 26]: m.add_obj(xx, 1, "sandbags")
	for xx in [30, 31, 32]: m.add_obj(xx, 1, "sandbags")
	m.add_obj(25, 2, "barricade"); m.add_obj(31, 2, "barricade")
	m.add_obj(3, 22, "sign", {"text": "BRIGHTWATER. Survivors welcome. Show your arms at the gate: no bites, no trouble."})
	for c in [[8, 19], [41, 20], [29, 8]]:
		m.add_obj(c[0], c[1], "road_crack")
	m.add_obj(24, 15, "notice_board")
	m.add_obj(26, 15, "town_ledger", {"anchor": true})
	for lp in [[22, 14], [34, 14], [22, 22], [34, 22], [10, 21], [45, 21], [6, 17], [50, 17]]:
		m.add_obj(lp[0], lp[1], "lamp_post")
	m.add_obj(24, 23, "bench"); m.add_obj(32, 23, "bench")
	m.add_obj(7, 16, "barrel"); m.add_obj(16, 16, "barrel"); m.add_obj(43, 15, "crate"); m.add_obj(43, 16, "barrel")
	m.add_obj(46, 18, "car_wreck", {"w": 2}); m.add_obj(4, 20, "car_wreck", {"w": 2})
	# the three district gates. "anchor" objects are put back on load if an older save has something else there.
	for y in [16, 17, 21, 22]:
		m.add_obj(55, y, "rubble")
	for y in [18, 19, 20]:
		m.add_obj(55, y, "district_gate", {"region": "industrial", "anchor": true})
	m.add_obj(53, 16, "sign", {"text": "INDUSTRIAL DISTRICT. The east gate is sealed and the power is out. Jo at Mercer Workshop might get it running.", "anchor": true})
	for x in range(27, 30):
		m.add_obj(x, 39, "district_gate", {"region": "riverlands", "anchor": true})
	m.add_obj(26, 38, "sign", {"text": "Riverlands Road. The far bridge washed out. Jo at Mercer Workshop could rebuild it.", "anchor": true})
	for y in [30, 31]:
		m.add_obj(1, y, "district_gate", {"region": "residential", "anchor": true})
	m.add_obj(2, 29, "sign", {"text": "MAPLE STREET. Residential District. Closed by order of the Combat Guild.", "anchor": true})
	m.warps.append({"x": 0, "y": 30, "w": 1, "h": 2, "to": "residential", "tx": 58, "ty": 22, "dir": "left", "requires": "open_residential"})
	m.warps.append({"x": 55, "y": 18, "w": 1, "h": 3, "to": "industrial", "tx": 1, "ty": 19, "dir": "right", "requires": "open_industrial"})
	m.warps.append({"x": 27, "y": 39, "w": 3, "h": 1, "to": "riverlands", "tx": 29, "ty": 1, "dir": "down", "requires": "open_riverlands"})
	m.purge.append(Rect2i(0, 29, 27, 4))
	m.add_obj(31, 32, "sign", {"text": "Brightwater River. Good fishing, says Wren."})
	m.clear.append_array([Rect2i(20, 12, 17, 13), Rect2i(0, 14, 5, 11), Rect2i(0, 17, 56, 5), Rect2i(23, 0, 11, 4), Rect2i(26, 0, 5, 40), Rect2i(12, 31, 6, 3), Rect2i(37, 30, 5, 3), Rect2i(5, 28, 3, 3), Rect2i(11, 20, 4, 3), Rect2i(30, 2, 13, 11), Rect2i(4, 2, 9, 8), Rect2i(44, 9, 9, 8), Rect2i(8, 23, 9, 9), Rect2i(0, 29, 27, 4)])
	_border(m, r, [Rect2i(0, 18, 1, 3), Rect2i(27, 0, 3, 1), Rect2i(55, 16, 1, 7), Rect2i(27, 39, 3, 1), Rect2i(0, 33, 1, 4), Rect2i(55, 33, 1, 4), Rect2i(0, 30, 1, 2)])
	for y in range(1, m.h - 1):
		for x in range(1, m.w - 1):
			if not _open(m, x, y):
				continue
			var v := r.randf()
			var dense := y >= 37 or y <= 2
			if v < (0.35 if dense else 0.08): m.add_obj(x, y, "pine" if r.randf() < 0.3 else "tree")
			elif v < (0.4 if dense else 0.12): m.add_obj(x, y, "weeds")
	return m

# ---------------------------------------------------------------- Ridge Path
static func mountain(world_seed: int) -> GameMap:
	var m := GameMap.new("mountain", 40, 32, "grass")
	m.outdoor = true; m.fish_zone = "lake"; m.mood = "cold"
	var r := _rng(world_seed ^ 0x3b0b)
	m.fill(0, 0, 40, 5, "cliff")
	m.fill(18, 5, 3, 27, "dirt")
	m.set_tile(19, 4, "dirt")
	m.ellipse(8, 15, 6.4, 5.2, "sand")
	m.ellipse(8, 15, 5.2, 4.1, "water")
	m.add_structure({"kind": "mine", "x": 17, "y": 2, "w": 5, "h": 3, "door_x": 19, "door_y": 4, "warp": {"to": "mine", "floor": 1}})
	m.add_obj(23, 4, "mine_lift", {"w": 2})      # Dec 2 (Daniel): set into the cliff wall, not standing in front of it
	m.add_obj(15, 5, "sign", {"text": "OLD MINE. Enter at your own risk. -Ines"})
	for y in range(12, 19):
		m.add_obj(39, y, "rubble")
	m.add_obj(37, 14, "sign", {"text": "Ridge trail east. Closed by a rockslide."})
	m.add_obj(21, 22, "car_wreck", {"w": 4, "h": 2}); m.add_obj(16, 26, "toppled_sign")
	m.add_obj(21, 24, "suitcase"); m.add_obj(24, 18, "suitcase"); m.add_obj(15, 12, "tire_stack")
	m.add_obj(18, 15, "road_crack"); m.add_obj(20, 20, "road_crack"); m.add_obj(19, 27, "road_crack")
	m.warps.append({"x": 18, "y": 31, "w": 3, "h": 1, "to": "town", "tx": 28, "ty": 1, "dir": "down"})
	m.clear.append_array([Rect2i(16, 4, 9, 4), Rect2i(17, 5, 5, 27), Rect2i(0, 8, 16, 16), Rect2i(22, 8, 5, 4), Rect2i(8, 20, 4, 4),
		Rect2i(33, 11, 7, 9), Rect2i(2, 5, 8, 7)])      # Dec 13: no rise over the rockslide sign or the way up to the Highlands gap
	_border(m, r, [Rect2i(18, 31, 3, 1), Rect2i(39, 12, 1, 7), Rect2i(0, 0, 40, 5)])
	for y in range(5, m.h - 1):
		for x in range(1, m.w - 1):
			if not _open(m, x, y):
				continue
			var v := r.randf()
			if (x >= 27 or y >= 25) and v < 0.22:
				m.add_obj(x, y, "pine" if r.randf() < 0.7 else "tree")
				continue
			if v < 0.2: m.add_obj(x, y, "rock")
			elif v < 0.22: m.add_obj(x, y, "boulder")
			elif v < 0.26: m.add_obj(x, y, "twig")
			elif v < 0.33: m.add_obj(x, y, "weeds")
	return m

# ---------------------------------------------------------------- mine floors
static func mine_band(floor_n: int) -> Dictionary:
	for b in Data.mine_bands:
		if floor_n >= b.floors[0] and floor_n <= b.floors[1]:
			return b
	return Data.mine_bands[-1]

static func weighted(r: RandomNumberGenerator, table: Array) -> Dictionary:
	var total := 0.0
	for e in table:
		total += e.w
	var v := r.randf() * total
	for e in table:
		v -= e.w
		if v <= 0:
			return e
	return table[-1]

static func mine_floor(floor_n: int, world_seed: int, day: int, visit: int) -> GameMap:
	var band := mine_band(floor_n)
	var deep: bool = band.palette != "upper"
	var W := 30
	var H := 22
	var wall := "mwall2" if deep else "mwall"
	var flo := "mfloor2" if deep else "mfloor"
	if band.has("tile"):       # floors 21-100: each depth band has its own stone
		wall = "mwall" + str(band.tile)
		flo = "mfloor" + str(band.tile)
	var m: GameMap
	var r: RandomNumberGenerator
	var attempt := 0
	while true:
		r = _rng(world_seed * 31 + floor_n * 977 + day * 131 + visit * 7919 + attempt * 104729)
		var grid := []
		for y in H:
			var row := []
			for x in W:
				row.append(1 if (x == 0 or y == 0 or x == W - 1 or y == H - 1) else (1 if r.randf() < 0.4 else 0))
			grid.append(row)
		for it in 4:
			var n := []
			for y in H:
				n.append(grid[y].duplicate())
			for y in range(1, H - 1):
				for x in range(1, W - 1):
					var c := 0
					for j in [-1, 0, 1]:
						for i in [-1, 0, 1]:
							c += grid[y + j][x + i]
					n[y][x] = 1 if c >= 5 else 0
			grid = n
		var seen := {}
		var best := []
		for y in range(1, H - 1):
			for x in range(1, W - 1):
				if grid[y][x] or seen.has(y * W + x):
					continue
				var region := []
				var q := [Vector2i(x, y)]
				seen[y * W + x] = true
				while not q.is_empty():
					var c: Vector2i = q.pop_back()
					region.append(c)
					for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var nb: Vector2i = c + d
						if not grid[nb.y][nb.x] and not seen.has(nb.y * W + nb.x):
							seen[nb.y * W + nb.x] = true
							q.append(nb)
				if region.size() > best.size():
					best = region
		if best.size() >= 170 or attempt > 12:
			m = GameMap.new("mine", W, H, wall)
			m.indoor = true; m.mine = true; m.dark = true; m.floor_n = floor_n; m.band = band
			m.set_meta("pitch_dark", MineLights.pitch_dark(floor_n, world_seed, day))
			for t in best:
				m.set_tile(t.x, t.y, flo)
			m.floor_tiles = best
			break
		attempt += 1
	var tiles: Array = m.floor_tiles.duplicate()
	tiles.sort_custom(func(a, b): return a.x + a.y < b.x + b.y)
	var floor_set := {}
	for t in tiles:
		floor_set[t] = true
	# Dec 2 (Daniel): the way in stands against a back wall (rock above it, floor in front). On lift floors the lift
	# is the way in and out, so there's no ladder: two tiles of back wall for the lift doors, and you arrive in
	# front of them.
	var lift_floor: bool = floor_n % Balance.mining.lift_every == 0 or floor_n == 1
	var start_i := int(tiles.size() * 0.05)
	var entry: Vector2i = tiles[start_i]
	var found := false
	for pass_n in 3:
		for i in range(start_i if pass_n == 0 else 0, tiles.size()):
			var t: Vector2i = tiles[i]
			if not floor_set.has(t + Vector2i(0, 1)): continue
			if pass_n < 2 and not m.tile_at(t.x, t.y - 1).begins_with("mwall"): continue
			if lift_floor and pass_n == 0:
				var t2 := t + Vector2i(1, 0)
				if not floor_set.has(t2) or not floor_set.has(t2 + Vector2i(0, 1)) or not m.tile_at(t2.x, t2.y - 1).begins_with("mwall"): continue
			entry = t
			found = true
			break
		if found: break
	m.entry = entry
	if lift_floor and floor_set.has(entry + Vector2i(1, 0)) and m.tile_at(entry.x + 1, entry.y - 1).begins_with("mwall"):
		m.add_obj(entry.x, entry.y, "mine_lift", {"w": 2})
	else:
		m.add_obj(entry.x, entry.y, "ladder_up")
		if lift_floor:
			_place_lift(m, tiles, entry)
	var rocks := []
	var tough: float = 1.0 + Balance.mining.depth_hp_step * ((floor_n - 1) / 20)      # tougher every 20 floors
	var MB: Dictionary = Balance.mining
	for t in m.floor_tiles:
		if abs(t.x - entry.x) <= 1 and abs(t.y - entry.y) <= 1:
			continue
		if m.objects.has(GameMap.k(t.x, t.y)):
			continue
		var v := r.randf()
		if v < band.rock_density:
			var v2 := r.randf()
			var o: Dictionary
			var geo: float = float(band.geode_chance) if MB.get("geodes", true) else 0.0
			var gem: float = float(band.gem_chance) * float(MB.get("gem_mult", 1.0))
			if v2 < band.ore_chance:
				o = m.add_obj(t.x, t.y, "ore_rock", {"ore": weighted(r, band.ores).id, "palette": band.palette, "hp": MB.ore_hp * tough})
			elif v2 < band.ore_chance + geo:
				o = m.add_obj(t.x, t.y, "geode_rock", {"geode": band.geode, "palette": band.palette, "hp": MB.geode_hp * tough})
			elif v2 < band.ore_chance + geo + gem:
				o = m.add_obj(t.x, t.y, "ore_rock", {"ore": band.gems[r.randi() % band.gems.size()], "palette": band.palette, "hp": MB.gem_hp * tough})
			else:
				o = m.add_obj(t.x, t.y, "rock", {"palette": band.palette, "hp": MB.rock_hp * tough, "v": r.randi() % 6})      # Dec 7: six looks
			rocks.append(o)
	if floor_n < Balance.mining.max_floor_phase1 and not DeepMine.boss_due(floor_n):
		DeepMine.add_stairs(m, r, tiles)
	DeepMine.add_loot(m, r)
	# an old supply crate now and then, more often deeper down
	var SC: Array = Balance.mining.get("supply_crate", [0.2, 0.02, 1.0])
	if r.randf() < minf(float(SC[2]), float(SC[0]) + floor_n * float(SC[1])):
		var cands := m.floor_tiles.filter(func(t): return not m.objects.has(GameMap.k(t.x, t.y)) and abs(t.x - entry.x) + abs(t.y - entry.y) > 5)
		if not cands.is_empty():
			var ct: Vector2i = cands[r.randi() % cands.size()]
			m.add_obj(ct.x, ct.y, "supply_crate", {"quality": clampf(floor_n / 20.0, 0.0, 1.0)})
	DeepMine.shape_floor(m, r)
	_mine_details(m, r, entry, deep)
	MineLights.lamps(m, r, entry)
	_unwall(m, r)
	var count := r.randi_range(band.enemy_count[0], band.enemy_count[1])
	var free := m.floor_tiles.filter(func(t): return not m.objects.has(GameMap.k(t.x, t.y)) and abs(t.x - entry.x) + abs(t.y - entry.y) > 9)
	for i in count:
		if free.is_empty():
			break
		var idx := r.randi() % free.size()
		m.spawns.append({"x": free[idx].x, "y": free[idx].y, "type": weighted(r, band.enemies).id})
		free.remove_at(idx)
	if band.has("power"):
		for sp in m.spawns:
			if sp.type != "boss_foreman": sp.power = float(band.power); sp.tint = str(band.tint)
	# Dec 7: survivors camped on this floor (or holding it): MineFolk. They get the band's toughness, not its tint.
	m.set_meta("camp_note", MineFolk.camp(m, r, entry))
	if band.has("power"):
		for sp in m.spawns:
			if not sp.has("power"): sp.power = float(band.power)
	return m

## The lift (Dec 2): a two-tile cage set against the rock face near the ladder, so it stands in the wall like a
## real shaft. Falls back to one tile two steps from the ladder.
static func _place_lift(m: GameMap, tiles: Array, entry: Vector2i) -> void:
	var near := tiles.duplicate()
	near.sort_custom(func(a, b): return absi(a.x - entry.x) + absi(a.y - entry.y) < absi(b.x - entry.x) + absi(b.y - entry.y))
	for t in near:
		var d := absi(t.x - entry.x) + absi(t.y - entry.y)
		if d < 2 or d > 8: continue
		var ok := true
		for i in 2:
			var c := Vector2i(t.x + i, t.y)
			if not m.tile_at(c.x, c.y).begins_with("mfloor") or m.objects.has(GameMap.k(c.x, c.y)) or c == entry or c == entry + Vector2i(0, 1): ok = false
			if not m.tile_at(c.x, c.y - 1).begins_with("mwall") or not m.tile_at(c.x, c.y + 1).begins_with("mfloor"): ok = false
		if ok and _mine_block_ok(m, [t, t + Vector2i(1, 0)], entry):
			m.add_obj(t.x, t.y, "mine_lift", {"w": 2})
			return
	for t in tiles:
		if abs(t.x - entry.x) + abs(t.y - entry.y) == 2 and not m.objects.has(GameMap.k(t.x, t.y)) and t != entry + Vector2i(0, 1):
			m.add_obj(t.x, t.y, "mine_lift")
			return

## True when making these floor tiles solid still leaves every floor tile reachable from the ladder (rocks can be
## broken, so they don't count).
static func _mine_block_ok(m: GameMap, cells: Array, entry: Vector2i) -> bool:
	var block := {}
	for c in cells: block[c] = true
	var count := func(extra: Dictionary) -> int:
		var seen := {entry: true}
		var q := [entry]
		while not q.is_empty():
			var c: Vector2i = q.pop_back()
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nb: Vector2i = c + d
				if seen.has(nb) or extra.has(nb) or not m.tile_at(nb.x, nb.y).begins_with("mfloor") or m.solid_mask[nb.y * m.w + nb.x]: continue
				var o = m.objects.get(GameMap.k(nb.x, nb.y))
				if o != null and o.type in ["mine_lift", "part"]: continue
				seen[nb] = true
				q.append(nb)
		return seen.size()
	return count.call(block) + cells.size() >= count.call({})

## Details (Dec 2, Daniel: "the mine needs WAY more detail"). Pictures from tools/mine_art.py (LimeZu props, ROGN
## stones) and Daniel's Selected Assets (lanterns, timber, lichen, seeps, gravel, webs, carts).
## - On the rock face: lanterns (they light the tunnel), timber props in the worked mine, lichen or seeps.
## - On the floor: pebbles, dirt, puddles, gravel, scraps of rail, and by depth band left tools and helmets (the
##   worked mine), mushrooms (caves), crystals (deep), bones now and then.
## - A rail line along the longest straight run of floor in the worked mine (floors 1-20). (The ore cart that stood on
##   it, and on some deeper floors, was removed Dec 3: Daniel didn't like it, and it could box you in at the entrance.)
## - The miners' camp by the ladder on the worked floors: stacked planks or rebar, a toolbox, barrels, crates,
##   firewood, a standing lantern; a floodlight on floor 1.
## - Big boulders and a stone spire standing in open ground deeper down.
## Standing props go against the rock face (nothing can be behind them) and never cut any floor off.
static func _mine_details(m: GameMap, r: RandomNumberGenerator, entry: Vector2i, deep: bool) -> void:
	var fl: int = m.floor_n
	var worked := fl <= 20
	var cave := fl > 20 and fl <= 60
	for y in range(1, m.h - 1):
		for x in range(1, m.w - 1):
			var t := m.tile_at(x, y)
			var k := GameMap.k(x, y)
			if t.begins_with("mwall") and m.tile_at(x, y + 1).begins_with("mfloor"):
				var f := r.randf()
				if f < 0.05:
					# Dec 7 (Daniel): torches and hanging lanterns on the rock face, none on a pitch-dark floor
					if not m.get_meta("pitch_dark", false):
						var torch := r.randf() < 0.6
						m.decor[k] = "wall_torch" if torch else "wall_lantern"
						m.lights.append({"x": x, "y": y + 1, "r": 58 if torch else 50, "fire": torch})
					else: m.decor[k] = "timber_support" if worked else "wall_lichen"
				elif f < 0.10 and worked: m.decor[k] = "timber_support"
				elif f < 0.16: m.decor[k] = "wall_water_seep" if deep else "wall_lichen"
			elif t.begins_with("mfloor") and not m.objects.has(k) and Vector2i(x, y) != entry and r.randf() < 0.16:
				var by_wall := false
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
					if m.tile_at(x + d.x, y + d.y).begins_with("mwall"): by_wall = true
				var peb := "pebbles_grey" if deep else "pebbles"
				var pool: Array = [peb, peb, "dirt_clods", "floor_gravel", "lz_mound_1", "lz_mound_2", "lz_mound_3"]
				if worked: pool.append_array(["dirt_pile", "rail_scrap", "rail_broken", "salt_stones", "lz_rope", "lz_bottle", "lz_puddle"])
				# Dec 7 (Daniel: too many yellow work hats): dropped gear is rare now
				if worked and r.randf() < 0.05: pool.append_array(["helmet"])
				if worked and r.randf() < 0.12: pool.append_array(["pick_lying", "shovel_lying", "lz_bottles"])
				if cave: pool.append_array(["lz_moss_1", "lz_moss_2"])
				if deep: pool.append_array(["puddle", "crystal_scatter"])
				if cave: pool.append_array(["mushrooms", "mushrooms2", "small_fungi"])
				if fl > 10 and r.randf() < 0.15: pool.append_array(["skull", "ribs"])
				if by_wall: pool.append_array(["web_patch", "dirt_mound"])
				m.decor[k] = pool[r.randi() % pool.size()]
	if worked:
		_mine_rails(m, r, entry)
		_mine_camp(m, r, entry)
	_mine_scenery(m, r, entry)

## The longest straight run of floor (at least 6 tiles, across or down) gets a track.
static func _mine_rails(m: GameMap, r: RandomNumberGenerator, entry: Vector2i) -> void:
	var best := []
	for horiz in [true, false]:
		var a := m.h if horiz else m.w
		var b := m.w if horiz else m.h
		for i in range(1, a - 1):
			var run := []
			for j in range(1, b):
				var c := Vector2i(j, i) if horiz else Vector2i(i, j)
				var o = m.objects.get(GameMap.k(c.x, c.y))
				if m.tile_at(c.x, c.y).begins_with("mfloor") and c != entry and (o == null or o.type in ["rock", "ore_rock"]):
					run.append(c)
				else:
					if run.size() > best.size(): best = run.duplicate()
					run = []
	if best.size() < 6:
		return
	var horiz: bool = best[0].y == best[1].y
	for c in best:
		m.decor[GameMap.k(c.x, c.y)] = "rail_h" if horiz else "rail_v"

## Dec 3 (Daniel was boxed in by an ore cart): nothing solid that can't be broken may wall any floor off from the
## way in. Rocks don't count (a pickaxe gets through). A loot box, chest or crate in the way is moved to a spot
## against the rock face; a crystal or sign in the way is taken out. Repeats until every floor tile can be reached.
const MOVABLE_LOOT := ["mine_loot_box", "mine_big_chest", "mine_legendary_chest", "supply_crate"]

static func _walls_you_in(o) -> bool:
	if o == null: return false
	var t: String = str(o.type)
	if t.begins_with("ladder") or t.begins_with("stairs") or t in ["mine_lift", "part"]: return false
	var d: Dictionary = Data.obj_defs.get(t, {})
	return d.get("solid", false) and (d.get("unbreakable", false) or d.get("fixture", false))

static func _mine_reach(m: GameMap, fixtures_block: bool) -> Dictionary:
	var seen := {m.entry: true}
	var q := [m.entry]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = c + d
			if seen.has(nb) or not m.tile_at(nb.x, nb.y).begins_with("mfloor") or m.solid_mask[nb.y * m.w + nb.x]: continue
			var o = m.objects.get(GameMap.k(nb.x, nb.y))
			if o != null and o.type in ["mine_lift", "part"]: continue
			if fixtures_block and _walls_you_in(o): continue
			seen[nb] = true
			q.append(nb)
	return seen

static func _unwall(m: GameMap, r: RandomNumberGenerator) -> void:
	for guard in 30:
		var all := _mine_reach(m, false)
		var got := _mine_reach(m, true)
		if got.size() >= all.size():
			return
		var fixed := false
		for kk in m.objects.keys():
			var o = m.objects[kk]
			if not _walls_you_in(o): continue
			var t := Vector2i(int(o.x), int(o.y))
			var by_got := false
			var by_cut := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nb: Vector2i = t + d
				if got.has(nb): by_got = true
				elif all.has(nb): by_cut = true
			if not (by_got and by_cut):
				continue
			var keep: Dictionary = o.duplicate(true)
			m.remove_obj(t.x, t.y)
			if keep.type in MOVABLE_LOOT:
				# a spot against the rock face, not by the way in, where it can't stand in anyone's way
				var spots := []
				for c in got.keys():
					if c == m.entry or c == m.entry + Vector2i(0, 1) or m.objects.has(GameMap.k(c.x, c.y)): continue
					var wl: bool = m.tile_at(c.x - 1, c.y).begins_with("mwall")
					var wr: bool = m.tile_at(c.x + 1, c.y).begins_with("mwall")
					if m.tile_at(c.x, c.y - 1).begins_with("mwall") and wl != wr: spots.append(c)
				if not spots.is_empty():
					var c2: Vector2i = spots[r.randi() % spots.size()]
					var extra := keep.duplicate(true)
					for f in ["type", "x", "y"]: extra.erase(f)
					m.add_obj(c2.x, c2.y, str(keep.type), extra)
			fixed = true
			break
		if not fixed:
			return

## Standing props against the rock face. "w" is how many tiles the picture covers.
static func _mine_prop(m: GameMap, c: Vector2i, n: String, entry: Vector2i, w := 1, light := 0) -> bool:
	var cells := []
	for i in w:
		var t := Vector2i(c.x + i, c.y)
		if not m.tile_at(t.x, t.y).begins_with("mfloor") or m.objects.has(GameMap.k(t.x, t.y)) or m.solid_mask[t.y * m.w + t.x]: return false
		if t == entry or t == entry + Vector2i(0, 1) or not m.tile_at(t.x, t.y - 1).begins_with("mwall"): return false
		cells.append(t)
	if not _mine_block_ok(m, cells, entry): return false
	for t in cells:
		m.solid_mask[t.y * m.w + t.x] = 1
		m.decor.erase(GameMap.k(t.x, t.y))
	m.dress_floor.append({"n": "mine_" + n, "x": c.x, "y": c.y, "solid": true, "w": w})
	if light > 0: m.lights.append({"x": c.x, "y": c.y, "r": light})
	return true

static func _mine_camp(m: GameMap, r: RandomNumberGenerator, entry: Vector2i) -> void:
	var spots := m.floor_tiles.filter(func(t): return absi(t.x - entry.x) + absi(t.y - entry.y) <= 7 and m.tile_at(t.x, t.y - 1).begins_with("mwall"))
	spots.sort_custom(func(a, b): return absi(a.x - entry.x) + absi(a.y - entry.y) < absi(b.x - entry.x) + absi(b.y - entry.y))
	var kit := ["planks" if r.randf() < 0.6 else "rebar", "toolbox", "barrels", "crate", "firewood", "lantern", "bucket", "shovel"]
	if m.floor_n == 1: kit.push_front("light_tower")
	if m.get_meta("pitch_dark", false): kit.erase("lantern")      # Dec 7: a dark floor has no lights left burning
	var placed := 0
	var want := r.randi_range(3, 5) + (1 if m.floor_n == 1 else 0)
	for n in kit:
		if placed >= want: break
		var w := 3 if n == "light_tower" else (2 if n in ["planks", "rebar", "toolbox", "barrels"] else 1)
		var lt := 70 if n == "light_tower" else (40 if n == "lantern" else 0)
		for t in spots:
			if _mine_prop(m, t, n, entry, w, lt):
				placed += 1
				break
	# a few more crates and barrels further in
	var far := m.floor_tiles.filter(func(t): return absi(t.x - entry.x) + absi(t.y - entry.y) > 9 and m.tile_at(t.x, t.y - 1).begins_with("mwall"))
	for i in r.randi_range(0, 2):
		if far.is_empty(): break
		# Dec 7: fewer crates; old pipes and boards, a tire, a coil of rope (LimeZu Worksite and Camping)
		var pk: String = ["barrel", "log", "pipes", "boards", "tire", "rope", "crate"][r.randi() % 7]
		_mine_prop(m, far[r.randi() % far.size()], pk, entry, 2 if pk in ["pipes", "boards"] else 1)

## Scenery you walk round: boulders, a stone spire, loose stones; a skeleton against the wall now and then.
static func _mine_scenery(m: GameMap, r: RandomNumberGenerator, entry: Vector2i) -> void:
	var open := m.floor_tiles.filter(func(t): return absi(t.x - entry.x) + absi(t.y - entry.y) > 5)
	for i in r.randi_range(1, 3):
		if open.is_empty(): break
		var c: Vector2i = open[r.randi() % open.size()]
		var n: String = ["stones", "boulder", "spire"][r.randi() % 3] if m.floor_n > 5 else "stones"
		var w := 3 if n == "boulder" else 2
		var cells := []
		var ok := true
		for i2 in w:
			var t := Vector2i(c.x + i2, c.y)
			if not m.tile_at(t.x, t.y).begins_with("mfloor") or m.objects.has(GameMap.k(t.x, t.y)) or m.solid_mask[t.y * m.w + t.x] or t == entry:
				ok = false
			cells.append(t)
		if n == "boulder" or n == "spire":      # tall: the row behind it must be clear too, so nothing hides
			for t in cells:
				if m.objects.has(GameMap.k(t.x, t.y - 1)): ok = false
		if not ok or not _mine_block_ok(m, cells, entry): continue
		for t in cells:
			m.solid_mask[t.y * m.w + t.x] = 1
			m.decor.erase(GameMap.k(t.x, t.y))
		m.dress_floor.append({"n": "mine_" + n, "x": c.x, "y": c.y, "solid": true, "w": w})
	if m.floor_n > 10 and r.randf() < 0.3:
		var walls := m.floor_tiles.filter(func(t): return m.tile_at(t.x, t.y - 1).begins_with("mwall") and absi(t.x - entry.x) + absi(t.y - entry.y) > 8)
		if not walls.is_empty(): _mine_prop(m, walls[r.randi() % walls.size()], "skeleton", entry, 1)

# ---------------------------------------------------------------- pathfinding (NPCs)
## "avoid": extra tiles (Vector2i keys) to walk round, such as where the player is standing.
static func find_path(m: GameMap, sx: int, sy: int, tx: int, ty: int, max_nodes := 4000, avoid := {}):
	if sx == tx and sy == ty:
		return []
	var start := sy * m.w + sx
	var goal := ty * m.w + tx
	var prev := {start: start}
	var q := [start]
	var head := 0
	var found := false
	while head < q.size() and q.size() < max_nodes:
		var cur: int = q[head]
		head += 1
		if cur == goal:
			found = true
			break
		var cx := cur % m.w
		var cy := cur / m.w
		for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var nx: int = cx + d[0]
			var ny: int = cy + d[1]
			if not m.in_bounds(nx, ny):
				continue
			var ni := ny * m.w + nx
			if prev.has(ni):
				continue
			if ni != goal and (m.is_solid(nx, ny) or avoid.has(Vector2i(nx, ny))):
				continue
			if not m.can_step(cx, cy, nx, ny):      # raised ground: only through steps
				continue
			prev[ni] = cur
			q.append(ni)
	if not found:
		return null
	var path := []
	var c := goal
	while c != start:
		path.append(Vector2i(c % m.w, c / m.w))
		c = prev[c]
	path.reverse()
	return path
