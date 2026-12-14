class_name TownDress
extends RefCounted
## Brightwater, dressed to look lived in (Nov 17): neighbours' homes in the empty lots, yards with mailboxes,
## flower beds and sheds, a fountain and a statue on the square, shrubs and flowers about town, and a salvage
## wall around the edge with gaps where the roads come in. Runs once on the real (doubled) town map, after
## MapScale has built it, so everything here is in real tiles. The homes aren't enterable.

## Things that may be cleared to make room (they grow back elsewhere).
const NATURE := ["tree", "pine", "weeds", "twig", "rock", "bush", "stump", "boulder", "forage", "big_stump", "dig_spot"]
## Clutter the old layout scattered about that a new yard may tidy away.
const CLUTTER := ["barrel", "crate", "tire_stack"]

## [kind, door x, bottom row, what you see at the door]
const HOMES := [
	["home_v3", 7, 33, "The Pruitt house. A radio murmurs inside. A note on the door: \"Napping. Knock only if it's bitten.\""],
	["home_m4", 5, 13, "A tidy trailer with tomatoes growing in coffee cans by the steps. Nobody answers."],
	["home_v5", 26, 17, "The Okafor place. Wind chimes made from old spoons. They're out on wall duty."],
	["home_m2", 36, 14, "Mrs. Albee's trailer. A sign: \"No soliciting. No infected. No exceptions.\""],
	["home_m2", 34, 24, "A green-trimmed trailer. Two pairs of muddy boots by the door, still wet."],
	["home_s3", 37, 34, "A little trailer with a hand-painted welcome mat. The curtains twitch, then stay still."],
	["home_m4", 88, 26, "The Lindqvist trailer. Someone inside is practising the harmonica, badly."],
	["home_b2", 67, 55, "The Castellano family. Kids' chalk drawings on the steps: a sun, a dog, a big wall."],
	["home_v5", 88, 58, "Doyle family home. The porch light is wired to a car battery. Nobody's in."],
	["home_s3", 88, 34, "A trailer with a vegetable patch where the lawn used to be. A cat watches you from the window."],
	["home_s4", 63, 23, "Grandpa Yusuf's trailer. He waves from the window and goes back to his crossword."],
]

## Where armed guards stand watch: [x, y, facing]. Every road into town has someone on it.
const POSTS := [[3, 37, "left"], [3, 40, "left"], [4, 63, "left"], [55, 4, "up"], [58, 4, "up"],
	[108, 37, "right"], [108, 40, "right"], [55, 64, "down"], [58, 64, "down"]]

## Who lives in each home (same order as HOMES), and what they say when you visit (Nov 23). Homes are open to
## visitors from 9 am to 7 pm; outside those hours the door is shut and you get the line in HOMES.
const RESIDENTS := [
	["Dale Pruitt", ["Come in, come in. Ignore the radio, it's mostly static and my brother's opinions.", "Wiped my boots? Good. Last fella tracked half the Ridge in here.", "If you hear anything on the radio that isn't static, you come tell me."]],
	["Vi Hollis", ["Mind the tomato cans. Coffee grounds, that's the secret.", "Sit if you like. I'd offer coffee, but that's what the tomatoes got.", "My son's on wall duty tonight. I don't sleep much when he is."]],
	["Ama Okafor", ["Chimes keep me company when the others are on the wall.", "Spoons from every house on our old street. Every one of them.", "Kwame's teaching the little ones to tie knots. Rope's the new reading, he says."]],
	["Mrs. Albee", ["You may come in. You may not touch anything.", "Forty years I taught third grade. You'd be surprised what that prepares you for.", "Shoes. Off. Thank you."]],
	["Tobi Reyes", ["We just got in from the fields. Sorry about the boots.", "Marisol's my cousin. Don't tell her I said she's bossy. She is, though.", "Muddy work, but it's work that feeds people."]],
	["Wynn Abara", ["Oh! Hello. Sorry, I don't get many visitors.", "I painted the mat. Is it too much? It's too much.", "Welcome. Really. I mean it, it's on the mat."]],
	["Sven Lindqvist", ["You heard that, didn't you. I'm getting better. I think.", "My grandfather played. I'm keeping it alive, badly.", "Pick a song. I'll butcher it for you."]],
	["Lucia Castellano", ["Watch your step, there's chalk everywhere.", "The kids drew the wall so they'd feel safe. It worked on me too.", "Three kids, one bathroom, no running water. Ask me anything about patience."]],
	["Mick Doyle", ["Car battery runs the porch light. Two nights a charge, if you're curious.", "Back from a supply run. Nothing worth the walk, as usual.", "Make yourself at home. Not too at home."]],
	["Peg Aldana", ["Beans by the door, squash round back. Lawns are for people who aren't hungry.", "That's Biscuit in the window. She runs the place.", "Take a bean on your way out. Take two."]],
	["Grandpa Yusuf", ["Seven letters, 'what keeps us going'. Any ideas?", "Sit, sit. My knees and I are glad of company.", "In my day we complained about the weather. Now I miss complaining about the weather."]],
]
const OPEN := 540      # 9 am
const CLOSE := 1140    # 7 pm

static var _spots := {}
static var _spot_core := {}      # Dec 12: the spots themselves and the tiles touching them (fences keep off these)

static func dress(m: GameMap) -> void:
	if m.id != "town":
		return
	_npc_spots()
	m.layout = "town_v8"      # v8 wheelie bins, flower boxes, picnic tables and hoops added (Dec 13); v7 sidewalks carry on past buildings that front the road (Dec 12, 19:45); v2 front walks and thinner planting (Nov 21); v3 flower boxes on the square (Nov 22); v4 woodpiles by the watch fires (Dec 2); v5 lawns on the square (Dec 7); v6 a planned town: sidewalks, street trees and lamps, fenced yards, greens (Dec 12)
	var r := RandomNumberGenerator.new()
	r.seed = 0x7a11d5
	_walls(m)
	var homes := []
	for i in HOMES.size():
		var h: Array = HOMES[i]
		var st := _home(m, str(h[0]), int(h[1]), int(h[2]), str(h[3]), i)
		if not st.is_empty(): homes.append(st)
	_walks(m)
	_tidy(m)                 # Dec 12: no more trees and weeds dotted about at random inside the wall
	_sidewalks(m)
	for st in homes:
		_yard(m, st, r)
	_square(m)
	_survival(m)
	_lawns(m, r)
	_gardens(m, r)
	_street(m)
	_greens(m)

## ---------------------------------------------------------------- the wall
static func _walls(m: GameMap) -> void:
	_wall_line(m, Vector2i(1, 1), Vector2i(53, 1))
	_wall_line(m, Vector2i(60, 1), Vector2i(110, 1))
	_wall_line(m, Vector2i(1, 2), Vector2i(1, 35))
	_wall_line(m, Vector2i(1, 42), Vector2i(1, 58))
	_wall_line(m, Vector2i(1, 64), Vector2i(1, 65))
	_wall_line(m, Vector2i(110, 2), Vector2i(110, 35))
	_wall_line(m, Vector2i(110, 42), Vector2i(110, 65))
	# wings either side of the bridge
	_wall_line(m, Vector2i(49, 64), Vector2i(53, 64))
	_wall_line(m, Vector2i(60, 65), Vector2i(64, 65))

static func _wall_line(m: GameMap, a: Vector2i, b: Vector2i) -> void:
	var d := Vector2i(signi(b.x - a.x), signi(b.y - a.y))
	var p := a
	while true:
		if m.in_bounds(p.x, p.y) and str(m.tile_at(p.x, p.y)) == "grass" and _structure_at(m, p.x, p.y) == null:
			var o = m.objects.get(GameMap.k(p.x, p.y))
			if o == null or NATURE.has(str(o.type)):
				if o != null: m.remove_obj(p.x, p.y)
				m.add_obj(p.x, p.y, "salvage_wall")
		if p == b: break
		p += d

## ---------------------------------------------------------------- homes
static func _home(m: GameMap, kind: String, dx: int, by: int, text: String, idx := -1) -> Dictionary:
	var meta: Dictionary = MapScale.building_meta().get(kind, {})
	if meta.is_empty():
		return {}
	var left: int = dx * 16 + 8 - int(meta.door)
	var x: int = int(floor(left / 16.0))
	var w: int = int(ceil((left + int(meta.get("sw", meta.w))) / 16.0)) - x
	var h: int = int(ceil(int(meta.get("base", meta.h)) / 16.0))
	var y: int = by - h + 1
	# room for the house and a clear step out of its door
	if not _free(m, x, y, w, h, true) or not _free(m, dx, by + 1, 2, 2, true):
		return {}
	_clear(m, x - 1, y, w + 2, h + 1, true)
	var st := {"kind": kind, "x": x, "y": y, "w": w, "h": h, "door_x": dx, "door_y": by, "art_x": left, "text": text, "home": true}
	if idx >= 0:
		# you can walk in while someone's home (World checks "hours"); the room is built by home_rooms
		st.idx = idx
		st.warp = {"to": "thome_%d" % idx, "tx": 6, "ty": 9, "dir": "up", "hours": [OPEN, CLOSE], "closed_text": text}
	m.add_structure(st)
	MapScale.front(m, st)
	return st

## The inside of every home in town, built from the district house layouts but lived in: nothing to search
## (the cupboards and drawers are the family's: World.interact_object), no infected, a warm look, and the
## resident at home during the day (Townsfolk role "resident"). Called once the town is built.
static func home_rooms(maps: Dictionary) -> void:
	var town: GameMap = maps.get("town")
	if town == null: return
	for st in town.structures:
		if not st.get("home", false) or not st.has("idx"): continue
		var id := "thome_%d" % int(st.idx)
		var b := {"id": id, "room": "home", "x": int(st.x), "y": int(st.y), "w": int(st.w), "h": int(st.h), "tags": ["home"], "q": 0.0,
			"foes": [], "spot_chance": 0.0}
		var lay := Districts.pick_layout(b)
		var m := Districts.interior_rows("town", b, Districts.ROOMS[lay])
		m.layout = "thome_" + lay
		m.mood = ""
		m.district = ""
		m.foes = {}
		for wp in m.warps:
			wp.tx = int(st.door_x)
			wp.ty = int(st.door_y) + 1
			wp.scaled_tx = true
		for kk in m.objects:
			var o: Dictionary = m.objects[kk]
			if o.has("loot"):
				o.erase("loot")
				o.owned = RESIDENTS[int(st.idx)][0]
		maps[id] = m
		Data.location_names[id] = "%s's home" % str(RESIDENTS[int(st.idx)][0])

static func resident(idx: int) -> Array:
	return RESIDENTS[idx] if idx >= 0 and idx < RESIDENTS.size() else ["Someone", ["Hello."]]

## Dec 12 (Daniel: "a planned, lived-in town"; reference picture 22): each home gets a front yard behind a LimeZu
## fence (a style per house) from its front corners down to a row short of the sidewalk, open where the front walk
## goes through; where homes stand too close for that, a fence along the front only. Inside: flowers along the
## front, the wheelie bins by a corner and, for some families, something they use; a mailbox by the gate.
## Pieces whose pictures aren't in yet (bins, toys) are left out until they are.
const YARD_THINGS := {2: ["clothesline", 4, 1], 5: ["picnic_table", 2, 1], 7: ["trampoline", 3, 2], 8: ["basketball_net", 1, 1],
	9: ["clothesline", 4, 1], 0: ["picnic_table", 2, 1], 4: ["yard_rocker", 3, 1]}
static func _yard(m: GameMap, st: Dictionary, r: RandomNumberGenerator) -> void:
	var x := int(st.x); var w := int(st.w); var dx := int(st.door_x); var by := int(st.get("step_y", int(st.door_y) + 1)) - 1
	var top := maxi(int(st.y) + int(st.h), by + 1)      # first row of open ground in front of the house
	var x0 := x - 1; var x1 := x + w
	var style := int(st.get("idx", 0)) % 4
	var depth := 0      # how deep the yard can go: up to 4 rows, a row short of a sidewalk or road
	for d in range(1, 5):
		var ok := true
		for xx in range(x0, x1 + 1):
			var t := str(m.tile_at(xx, top + d))
			if t == "road" or (t == "pave" and _by_road(m, xx, top + d)) or t == "water" or not m.in_bounds(xx, top + d + 1): ok = false
		if not ok: break
		depth = d
	var fenced := false
	var fd := depth
	while fd >= 2 and not fenced:
		var line := []
		for yy in range(top - 1, top + fd + 1):
			line.append(Vector2i(x0, yy)); line.append(Vector2i(x1, yy))
		for xx in range(x0 + 1, x1):
			line.append(Vector2i(xx, top + fd))
		var blocked := 0
		var put := []
		for t in line:
			var tt := str(m.tile_at(t.x, t.y))
			if tt == "pave" or tt == "road": continue      # the front walk: the gate
			if tt != "grass" or not _fence_ok(m, t, st): blocked += 1; continue
			put.append(t)
		if blocked == 0 and put.size() >= 6:
			for t in put:
				_clear(m, t.x, t.y, 1, 1, true)
				m.add_obj(t.x, t.y, "yard_fence", {"v": style})
			fenced = true
			depth = fd
		else:
			fd -= 1
	if not fenced:      # homes stand close: a fence along the front only, with its gate at the walk
		for fd2 in [2, 1]:
			if fd2 > depth: continue
			var row := []
			var bad := false
			for xx in range(x0, x1 + 1):
				var t := Vector2i(xx, top + fd2)
				var tt := str(m.tile_at(t.x, t.y))
				if tt == "pave" or tt == "road": continue
				if tt != "grass" or not _fence_ok(m, t, st): bad = true; break
				row.append(t)
			if bad or row.size() < 4: continue
			for t in row:
				_clear(m, t.x, t.y, 1, 1, true)
				m.add_obj(t.x, t.y, "yard_fence", {"v": style})
			fenced = true
			depth = fd2
			break
	# a mailbox by the gate (outside the fence when there is one)
	var my := top + depth + 1 if fenced else by + 1
	var mb := false
	for c in [Vector2i(dx + 2, my), Vector2i(dx - 1, my), Vector2i(dx + 2, my - 1), Vector2i(dx - 1, my - 1), Vector2i(dx + 3, by + 1), Vector2i(dx - 2, by + 1)]:
		if _prop(m, c.x, c.y, "mailbox"): mb = true; break
	if not mb: _prop_near(m, dx + 2, by + 2, "mailbox", 1, 1, false, 3)
	# flowers along the front of the house, clear of the steps
	for fx in [x, x + w - 2]:
		if fx + 1 < dx - 1 or fx > dx + 2:
			_prop(m, fx, top, "flower_bed" if r.randf() < 0.6 else "flower_patch", 2)
	# the bins by a front corner
	if Art.override("objects/street_bin_0.png") != null:
		if not _prop(m, x1 - 2, top + (1 if depth >= 2 else 0), "street_bin", 2):
			_prop(m, x0 + 1, top + (1 if depth >= 2 else 0), "street_bin", 2)
	# something the family uses
	var idx := int(st.get("idx", -1))
	if YARD_THINGS.has(idx) and Art.override("objects/%s.png" % str(YARD_THINGS[idx][0])) != null:
		var th: Array = YARD_THINGS[idx]
		for c in [Vector2i(x0 + 1, top + depth - int(th[2])), Vector2i(x1 - int(th[1]), top + depth - int(th[2])), Vector2i(x1 + 2, top - 2), Vector2i(x0 - int(th[1]) - 1, top - 2)]:
			if c.x + int(th[1]) > dx - 1 and c.x <= dx + 2 and c.y >= top: continue      # never across the front walk
			if _prop(m, c.x, c.y, str(th[0]), int(th[1]), int(th[2])): break
	if not fenced and r.randf() < 0.5:
		_prop(m, x + w + 1, by - 1, "garden_shed", 3, 2)

## A tile in a sidewalk: paving with a road beside it.
static func _by_road(m: GameMap, x: int, y: int) -> bool:
	for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
		if str(m.tile_at(x + d.x, y + d.y)) == "road": return true
	return false

## Where a yard fence may stand: open grass (wild things may go), not in a building or near another one, not on a
## door step, a warp, a neighbour's spot or anything already there.
static func _fence_ok(m: GameMap, t: Vector2i, own: Dictionary) -> bool:
	if not m.in_bounds(t.x, t.y) or t.x < 2 or t.x > m.w - 3 or t.y < 2: return false
	for st in m.structures:
		if t.x >= int(st.x) and t.x < int(st.x) + int(st.w) and t.y >= int(st.y) and t.y < int(st.y) + int(st.h): return false
		if st != own and t.x >= int(st.x) - 1 and t.x <= int(st.x) + int(st.w) and t.y >= int(st.y) and t.y <= int(st.y) + int(st.h) + 2: return false
	if _door_step(m, t.x, t.y) or _spot_core.has(t): return false
	for wp in m.warps:
		if t.x >= int(wp.x) - 1 and t.x <= int(wp.x) + int(wp.get("w", 1)) and t.y >= int(wp.y) - 1 and t.y <= int(wp.y) + int(wp.get("h", 1)) + 2: return false
	var o = m.objects.get(GameMap.k(t.x, t.y))
	if o == null: return true
	var ot := str(o.type)
	if ot == "part":
		var parent = m.objects.get(str(o.of))
		ot = str(parent.type) if parent != null else "part"
	return NATURE.has(ot) or CLUTTER.has(ot)

## ---------------------------------------------------------------- tidy town, sidewalks, the street (Dec 12)
## Inside the wall nothing grows at random any more: trees and weeds go, except a belt of woods along the wall
## itself and down by the river; street trees, yard planting, greens and lawns are planted on purpose.
static func _tidy(m: GameMap) -> void:
	for kk in m.objects.keys():
		var o = m.objects.get(kk)
		if not (o is Dictionary) or not NATURE.has(str(o.type)): continue
		var x := int(o.x); var y := int(o.y)
		if x <= 4 or x >= m.w - 5 or y <= 4 or y >= 61: continue
		m.remove_obj(x, y)

## A paved sidewalk, one tile wide, along both sides of every road in town (the curb is drawn where they meet).
static func _sidewalks(m: GameMap) -> void:
	var walk := []
	for y in range(2, m.h - 2):
		for x in range(2, m.w - 2):
			if str(m.tile_at(x, y)) != "grass" or not _by_road(m, x, y) or _in_building(m, x, y): continue
			var o = m.objects.get(GameMap.k(x, y))
			if o != null and not NATURE.has(str(o.type)) and not CLUTTER.has(str(o.type)): continue
			walk.append(Vector2i(x, y))
	for t in walk:
		if m.objects.has(GameMap.k(t.x, t.y)) and str(m.objects[GameMap.k(t.x, t.y)].type) == "salvage_wall":
			m.set_tile(t.x, t.y, "pave")      # the town wall where it meets the sidewalk stands on the paving
			continue
		_clear(m, t.x, t.y, 1, 1, true)
		m.set_tile(t.x, t.y, "pave")
	_fronts(m)

## Dec 12, 19:45 (Daniel: the cobbles "abruptly drop off" at the Lantern Post): a building whose front sits right on
## the road broke the sidewalk, and grass showed either side of it under the picture. Now the sidewalk carries on in
## front of it (the road gives up its edge row there) and the ground under the building's front row is paved.
static func _fronts(m: GameMap) -> void:
	for st in m.structures:
		var by := int(st.y) + int(st.h) - 1
		var x0 := int(st.x); var x1 := int(st.x) + int(st.w) - 1
		var on_road := 0
		for x in range(x0, x1 + 1):
			if str(m.tile_at(x, by + 1)) == "road": on_road += 1
		if on_road < int(st.w) / 2: continue
		var walk_left := str(m.tile_at(x0 - 1, by)) == "pave" or str(m.tile_at(x0 - 1, by + 1)) == "pave"
		var walk_right := str(m.tile_at(x1 + 1, by)) == "pave" or str(m.tile_at(x1 + 1, by + 1)) == "pave"
		if not (walk_left or walk_right): continue
		for x in range(x0 - 1, x1 + 2):
			if not m.in_bounds(x, by + 1): continue
			if str(m.tile_at(x, by + 1)) == "road":
				var o = m.objects.get(GameMap.k(x, by + 1))
				if o != null and str(o.type) in ["car_wreck", "van_wreck", "road_crack"]: m.remove_obj(x, by + 1)
				m.set_tile(x, by + 1, "pave")
		for x in range(x0, x1 + 1):
			if str(m.tile_at(x, by)) == "grass": m.set_tile(x, by, "pave")

static func _in_building(m: GameMap, x: int, y: int) -> bool:
	for st in m.structures:
		if x >= int(st.x) and x < int(st.x) + int(st.w) and y >= int(st.y) and y < int(st.y) + int(st.h): return true
	return false

## Along the sidewalks, at a steady beat: a street lamp every 12 tiles, a street tree on the grass behind the
## sidewalk halfway between, a fire hydrant every other block; outside every shop flower boxes either side of the
## door and a bench (with the bins beside it once their picture is in).
static func _street(m: GameMap) -> void:
	for y in range(3, m.h - 3):
		for x in range(3, m.w - 3):
			if str(m.tile_at(x, y)) != "pave" or not _by_road(m, x, y): continue
			var horiz := str(m.tile_at(x, y - 1)) == "road" or str(m.tile_at(x, y + 1)) == "road"
			var along := x if horiz else y
			var away := Vector2i(0, -1 if str(m.tile_at(x, y + 1)) == "road" else 1) if horiz else Vector2i(-1 if str(m.tile_at(x + 1, y)) == "road" else 1, 0)
			if along % 12 == 4 and not _near_type(m, x, y, "lamp_post", 5):
				_prop(m, x, y, "lamp_post", 1, 1, true)
			elif along % 12 == 10:
				var tp := Vector2i(x, y) + away
				_prop(m, tp.x, tp.y, "tree")
			elif along % 24 == 16 and not _near_type(m, x, y, "hydrant", 8):
				_prop(m, x, y, "hydrant", 1, 1, true)
	var boxes := Art.override("objects/flower_box_0.png") != null
	for st in m.structures:
		if not st.has("warp") or st.get("home", false): continue
		var dx := int(st.door_x); var dy := int(st.get("step_y", int(st.door_y) + 1))
		if boxes:
			_prop(m, dx - 3, dy, "flower_box", 2, 1, true)
			_prop(m, dx + 3, dy, "flower_box", 2, 1, true)
		else:
			_prop(m, dx - 2, dy, "planter", 1, 1, true)
			_prop(m, dx + 3, dy, "planter", 1, 1, true)
		var b := _prop_near(m, dx + 6, dy + 1, "bench", 1, 1, true, 2)
		if b.x >= 0 and Art.override("objects/street_bin_0.png") != null: _prop_near(m, b.x + 1, b.y, "street_bin", 2, 1, true, 1)

## Planted on purpose in the open ground that's left: a shade tree either side of every home, set back by its walls,
## and little greens where people pass (two trees, a bench between them, flowers in front), 12 tiles apart at least.
static func _greens(m: GameMap) -> void:
	for st in m.structures:
		if not st.get("home", false): continue
		var x := int(st.x); var w := int(st.w); var yb := int(st.y) + int(st.h) - 1
		for c in [Vector2i(x - 2, yb - 1), Vector2i(x + w + 1, yb - 1)]:
			if _free(m, c.x, c.y, 1, 1, false) and _free(m, c.x, c.y - 2, 1, 2, false): _prop(m, c.x, c.y, "tree")
	var greens := []
	for y in range(6, 58, 2):
		for x in range(6, m.w - 12, 2):
			var p := Vector2i(x, y)
			var far := true
			for g in greens:
				if p.distance_to(g) < 12: far = false
			if not far or not _green_free(m, x - 1, y - 1, 9, 7): continue
			var near_walk := false
			for yy in range(y - 3, y + 7):
				for xx in range(x - 2, x + 9):
					if str(m.tile_at(xx, yy)) == "pave": near_walk = true
			if not near_walk: continue      # only where people pass
			m.add_obj(x, y + 2, "tree")
			m.add_obj(x + 6, y + 2, "tree")
			m.add_obj(x + 3, y + 3, "bench")
			m.add_obj(x + 1, y + 4, "flower_bed", {"w": 2})
			m.add_obj(x + 5, y + 4, "flower_patch", {"w": 2})
			greens.append(p)

static func _green_free(m: GameMap, x: int, y: int, w: int, h: int) -> bool:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			if not m.in_bounds(xx, yy) or str(m.tile_at(xx, yy)) != "grass" or m.objects.has(GameMap.k(xx, yy)): return false
			if _structure_at(m, xx, yy) != null or _door_step(m, xx, yy) or _spot_core.has(Vector2i(xx, yy)): return false
			for wp in m.warps:
				if xx >= int(wp.x) - 1 and xx <= int(wp.x) + int(wp.get("w", 1)) and yy >= int(wp.y) - 1 and yy <= int(wp.y) + int(wp.get("h", 1)) + 2: return false
	return true

static func _near_type(m: GameMap, x: int, y: int, type: String, r: int) -> bool:
	for yy in range(y - r, y + r + 1):
		for xx in range(x - r, x + r + 1):
			var o = m.objects.get(GameMap.k(xx, yy))
			if o != null and str(o.type) == type: return true
	return false

## ---------------------------------------------------------------- the square
static func _square(m: GameMap) -> void:
	_prop(m, 64, 29, "fountain", 2, 2, true)
	_prop(m, 45, 33, "statue", 3, 2, true)
	for b in [[62, 34], [67, 34]]:
		_prop(m, b[0], b[1], "bench", 1, 1, true)
	for f in [[61, 30], [67, 30], [43, 34], [52, 35]]:
		_prop(m, f[0], f[1], "flower_bed", 2, 1, true)
	# the edge of the square, softened with planting
	for x in range(42, 72, 5):
		if x >= 53 and x <= 59: continue
		_prop(m, x, 25, ["shrub", "flower_bed", "planter"][(x / 5) % 3], 1 if (x / 5) % 3 == 2 else 2)
	# (Dec 12: shop doors get flower boxes and a bench in _street)

## Dec 7 (Daniel: "lets add some more greenery/detail to the town again. there is so much stone"): little lawns set
## into the wide paved squares, each with a shade tree, a shrub and flowers, rounded at the corners. Only where a
## lawn and a tile of paving all round it fit with nothing else there, so walkways and stalls stay open.
static func _lawns(m: GameMap, r: RandomNumberGenerator) -> void:
	var cands := []
	for y in range(3, m.h - 9):
		for x in range(3, m.w - 9):
			cands.append(Vector2i(x, y))
	# the same lawns every time (r is seeded), in a shuffled order so they don't all crowd one corner
	for i in range(cands.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t = cands[i]; cands[i] = cands[j]; cands[j] = t
	var placed := []
	# big lawns first (5 x 4), then smaller ones (4 x 3) in the gaps, each with a paved tile all round it
	for sz: Vector2i in [Vector2i(5, 4), Vector2i(4, 3)]:
		for c: Vector2i in cands:
			if placed.size() >= 18: break
			if placed.any(func(p): return c.x < p.x + p.z + 2 and p.x < c.x + sz.x + 2 and c.y < p.y + p.w + 2 and p.y < c.y + sz.y + 2): continue
			if not _pave_free(m, c.x, c.y, sz.x, sz.y) or not _ring_open(m, c.x - 1, c.y - 1, sz.x + 2, sz.y + 2): continue
			for yy in range(c.y, c.y + sz.y):
				for xx in range(c.x, c.x + sz.x):
					var corner: bool = (xx == c.x or xx == c.x + sz.x - 1) and (yy == c.y or yy == c.y + sz.y - 1)
					if not corner: m.set_tile(xx, yy, "grass")
			var mid := Vector2i(c.x + sz.x / 2, c.y + sz.y - 2)
			for tp in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(1, -1)]:
				var tt: Vector2i = mid + tp
				if tt.y <= c.y: continue
				if m.get_obj(tt.x, tt.y) == null and m.get_obj(tt.x, tt.y - 1) == null and not _spots.has(tt):
					m.add_obj(tt.x, tt.y, "tree", {"v": r.randi() % 4})
					break
			_prop(m, c.x + 1, c.y + sz.y - 2, "shrub") if r.randf() < 0.5 else _prop(m, c.x + sz.x - 2, c.y + sz.y - 2, "shrub")
			_prop(m, c.x + 1, c.y + 1 if sz.y > 3 else c.y, "flower_patch")
			_prop(m, c.x + sz.x - 2, c.y, "flower_patch")
			placed.append(Vector4i(c.x, c.y, sz.x, sz.y))
	m.set_meta("lawns", placed.size())

static func _ring_open(m: GameMap, x: int, y: int, w: int, h: int) -> bool:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			if yy != y and yy != y + h - 1 and xx != x and xx != x + w - 1: continue
			if not m.in_bounds(xx, yy) or str(m.tile_at(xx, yy)) != "pave" or _structure_at(m, xx, yy) != null: return false
			# keep clear of the big pieces (the statue, the fountain, stalls): a lawn crowding them looks cramped
			var o = m.objects.get(GameMap.k(xx, yy))
			if o != null and (str(o.type) == "part" or int(o.get("w", 1)) > 1 or int(o.get("h", 1)) > 1): return false
	return true

## Paving that can be grassed over: no building, doorstep or doorway. Lamp posts, benches and the like can stay
## (they stand on the lawn); the tree goes in only where the middle is clear.
static func _pave_free(m: GameMap, x: int, y: int, w: int, h: int) -> bool:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			if not m.in_bounds(xx, yy) or str(m.tile_at(xx, yy)) != "pave": return false
			if _structure_at(m, xx, yy) != null or _door_step(m, xx, yy): return false
			for wp in m.warps:
				if absi(xx - int(wp.x)) < 3 and absi(yy - int(wp.y)) < 3: return false
	return true

## ---------------------------------------------------------------- a town surviving together
## Watch fires and notices at the gates, a ration depot on the square (Townsfolk queue at it), communal
## garden beds (Townsfolk tend them) and a militia drill yard with targets (Townsfolk drill there).
const GATE_FIRES := [[6, 34], [52, 6], [105, 34], [61, 62], [6, 60]]
const NOTICES := [
	[7, 43, "CURFEW AT DUSK. Lights out by ten. Report any bite to the clinic: no shame, no exceptions."],
	[61, 7, "RATIONS at the depot on the square. One share per family. Bring your ledger card."],
	[104, 43, "WALL CREWS wanted every morning. Nails, boards and strong backs: ask at the Combat Guild."],
	[44, 48, "RATION DAYS: Monday and Thursday. Extra for anyone who brings in food for the depot."],
]

static func _survival(m: GameMap) -> void:
	for f in GATE_FIRES:
		var fp := _prop_near(m, int(f[0]), int(f[1]), "watch_fire", 1, 1, true)
		if fp.x >= 0:      # Dec 2: a stack of firewood beside every fire
			for side in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, -2), Vector2i(2, 1)]:
				if _prop(m, fp.x + side.x, fp.y + side.y, "firewood_pile", 1, 1, true): break
	for ni in NOTICES.size():
		var n: Array = NOTICES[ni]
		var at := _prop_near(m, int(n[0]), int(n[1]), "notice_board", 1, 1, true)
		if at.x >= 0:
			m.get_obj(at.x, at.y).text = str(n[2])
			m.get_obj(at.x, at.y).v = ni % 4      # Dec 7: each board a different LimeZu signboard
	# the ration depot, on the square south-west of the crossroads
	var st := _prop_near(m, 44, 43, "ration_stall", 4, 1, true, 3)
	if st.x >= 0:
		_prop_near(m, st.x - 3, st.y, "supply_stack", 2, 1, true, 1)
		_prop_near(m, st.x - 3, st.y + 2, "feed_sacks", 2, 1, true, 1)
	# an old camper pushed off the road and left to weather
	for c in [[64, 8], [96, 44], [14, 8], [40, 50]]:
		if _prop_near(m, int(c[0]), int(c[1]), "van_wreck", 5, 1, false, 4).x >= 0: break
	# the drill yard: two targets on the open block nearest the Combat Guild
	var near := Vector2i(m.w / 2, m.h / 2)
	for st2 in m.structures:
		if str(st2.get("kind", "")) == "guild": near = Vector2i(int(st2.door_x), int(st2.door_y))
	var best := Vector2i(-1, -1)
	for yy in range(4, m.h - 10, 2):
		for xx in range(4, m.w - 12, 2):
			if best.x >= 0 and Vector2i(xx, yy).distance_to(near) >= best.distance_to(near): continue
			if _block_free(m, xx, yy, 9, 6): best = Vector2i(xx, yy)
	if best.x >= 0:
		var x0 := best.x + 1; var y0 := best.y
		_prop(m, x0 + 1, y0, "range_target", 1, 1, true)
		_prop(m, x0 + 5, y0, "range_target", 1, 1, true)
		if _prop(m, x0 + 7, y0 + 4, "sign", 1, 1, true):
			m.get_obj(x0 + 7, y0 + 4).text = "MILITIA DRILL. Volunteers every afternoon. Cole provides the rifles; you provide the nerve."
		for yy in range(best.y, best.y + 6):          # keep the yard open: nothing else is planted here
			for xx in range(best.x, best.x + 9): _spots[Vector2i(xx, yy)] = true

## The wall and sandbags behind the drill yard's targets. Run on every load, so older saves get them without
## the town being rebuilt; only empty grass is used, so nothing already there is moved or covered.
static func backstop(maps: Dictionary) -> void:
	var m: GameMap = maps.get("town")
	if m == null: return
	var targets: Array[Vector2i] = []
	var old := []
	for o in m.objects.values():
		if o.get("drill", false): old.append(Vector2i(int(o.x), int(o.y)))
		elif str(o.type) == "range_target": targets.append(Vector2i(int(o.x), int(o.y)))
	for p in old: m.remove_obj(p.x, p.y)
	if targets.size() < 2: return
	targets.sort()
	var a := targets[0]
	var b := targets[-1]
	for x in range(a.x - 1, b.x + 2):
		if _bare(m, x, a.y - 1): m.add_obj(x, a.y - 1, "drill_wall", {"drill": true, "v": x % 4})
	# between the two targets, never in front of one
	var w := b.x - a.x - 1
	if w == 3 and _bare(m, a.x + 1, a.y) and _bare(m, a.x + 2, a.y) and _bare(m, a.x + 3, a.y):
		m.add_obj(a.x + 1, a.y, "drill_sandbags", {"drill": true, "w": 3})

static func _bare(m: GameMap, x: int, y: int) -> bool:
	return m.in_bounds(x, y) and str(m.tile_at(x, y)) == "grass" and m.objects.get(GameMap.k(x, y)) == null \
		and _structure_at(m, x, y) == null

static func _block_free(m: GameMap, x: int, y: int, w: int, h: int) -> bool:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			if not _free(m, xx, yy, 1, 1, false): return false
	return true

## The top-left of a w x h block of open ground (grass or paving, nothing on it) near cx, cy, or (-1, -1).
static func _find_block(m: GameMap, cx: int, cy: int, w: int, h: int, radius: int) -> Vector2i:
	for rr in radius + 1:
		for dy in range(-rr, rr + 1):
			for dx in range(-rr, rr + 1):
				if maxi(absi(dx), absi(dy)) != rr: continue
				var ok := true
				for yy in range(cy + dy, cy + dy + h):
					for xx in range(cx + dx, cx + dx + w):
						if not _free(m, xx, yy, 1, 1, false, true):
							ok = false
							break
					if not ok: break
				if ok: return Vector2i(cx + dx, cy + dy)
	return Vector2i(-1, -1)

## Like _prop, searching outwards up to "radius" tiles. Returns where it went, or (-1, -1).
static func _prop_near(m: GameMap, x: int, y: int, type: String, w := 1, h := 1, on_pave := false, radius := 3) -> Vector2i:
	for rr in radius + 1:
		for dy in range(-rr, rr + 1):
			for dx in range(-rr, rr + 1):
				if maxi(absi(dx), absi(dy)) != rr: continue
				if _prop(m, x + dx, y + dy, type, w, h, on_pave):
					return Vector2i(x + dx, y + dy)
	return Vector2i(-1, -1)

## A few planted plots in the bigger gaps: communal vegetable beds and some flowers.
static func _gardens(m: GameMap, r: RandomNumberGenerator) -> void:
	var i := 0
	for g in [[29, 47], [29, 51], [3, 48], [3, 52], [15, 22], [15, 26], [44, 21], [48, 21], [72, 47], [96, 33]]:
		if i % 2 == 0:
			_prop(m, g[0], g[1], "garden_bed", 2)
			_prop(m, g[0] + 3, g[1], "garden_bed", 2)
		else:
			_prop(m, g[0], g[1], "flower_patch", 2)
			if r.randf() < 0.5: _prop(m, g[0] + 2, g[1], "shrub", 2)
		i += 1

## Shrubs, topiaries and flowers scattered over open grass (never on paths, never by doors).
static func _sprinkle(m: GameMap, r: RandomNumberGenerator) -> void:
	var kinds := ["shrub", "shrub", "flower_patch", "flower_patch", "topiary", "hedge"]
	var placed := 0
	for tries in 900:
		if placed >= 32: break
		var x := r.randi_range(4, m.w - 6); var y := r.randi_range(4, 63)
		var t: String = kinds[r.randi() % kinds.size()]
		var w := 1 if t == "topiary" else 2
		if _near_path(m, x, y, w): continue
		if _prop(m, x, y, t, w):
			placed += 1

static func _near_path(m: GameMap, x: int, y: int, w: int) -> bool:
	for yy in range(y - 1, y + 3):
		for xx in range(x - 1, x + w + 1):
			if not m.in_bounds(xx, yy): return true
			if str(m.tile_at(xx, yy)) != "grass": return true
			for st in m.structures:
				# keep the gaps between buildings open
				if xx >= int(st.x) - 2 and xx < int(st.x) + int(st.w) + 2 and yy >= int(st.y) - 1 and yy < int(st.y) + int(st.h) + 1:
					return true
				# keep the ground in front of every door open
				if xx >= int(st.door_x) - 1 and xx <= int(st.door_x) + 2 and yy > int(st.door_y) and yy <= int(st.door_y) + 3:
					return true
	return false

## ---------------------------------------------------------------- front walks
## A two-tile paved walk from every door to the nearest road or paving, laid before the yards and
## shrubs so nothing is planted on it. Nature and clutter on the way are cleared (and purged from
## older saves); a walk never goes through a building.
const WALK_ON := ["grass", "dirt", "pave", "road", "bridge"]

static func _walks(m: GameMap) -> void:
	for st in m.structures:
		if not st.has("door_x"): continue
		var start := Vector2i(int(st.door_x), int(st.get("step_y", int(st.door_y) + 1)))
		var path := _walk_path(m, start)
		for c in path:
			for t in [c, c + Vector2i(1, 0)]:
				if str(m.tile_at(t.x, t.y)) in ["grass", "dirt"]:
					m.set_tile(t.x, t.y, "pave")
				_clear(m, t.x, t.y, 1, 1, true)
				m.purge.append(Rect2i(t.x, t.y, 1, 1))

## Breadth-first from the doorstep over 2-wide steps until it reaches road or paving (not counting the
## doorstep itself). Returns the left column of each step, or [] if nothing is in reach.
static func _walk_path(m: GameMap, start: Vector2i) -> Array:
	var prev := {start: start}
	var q := [start]
	var head := 0
	while head < q.size() and q.size() < 3000:
		var c: Vector2i = q[head]
		head += 1
		if c != start and c.y > start.y and _is_path(m, c) and _is_path(m, c + Vector2i(1, 0)):
			var out := []
			var k := c
			while k != start:
				k = prev[k]
				if k != start: out.push_front(k)
			out.push_front(start)
			return out
		for d in [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if prev.has(n) or not _walkable(m, n) or not _walkable(m, n + Vector2i(1, 0)): continue
			prev[n] = c
			q.append(n)
	return []

static func _is_path(m: GameMap, t: Vector2i) -> bool:
	return str(m.tile_at(t.x, t.y)) in ["road", "pave", "bridge", "sand"]

static func _walkable(m: GameMap, t: Vector2i) -> bool:
	if not m.in_bounds(t.x, t.y) or not str(m.tile_at(t.x, t.y)) in WALK_ON: return false
	for st in m.structures:
		if t.x >= int(st.x) and t.x < int(st.x) + int(st.w) and t.y >= int(st.y) and t.y < int(st.y) + int(st.h): return false
	var o = m.objects.get(GameMap.k(t.x, t.y))
	if o == null: return true
	var ot := str(o.type)
	if ot == "part":
		var parent = m.objects.get(str(o.of))
		ot = str(parent.type) if parent != null else "part"
	return NATURE.has(ot) or CLUTTER.has(ot) or not Data.obj_defs.get(ot, {}).get("solid", false)

## ---------------------------------------------------------------- helpers
static func _prop(m: GameMap, x: int, y: int, type: String, w := 1, h := 1, on_pave := false) -> bool:
	if not _free(m, x, y, w, h, false, on_pave):
		return false
	_clear(m, x, y, w, h, false)
	var extra := {}
	if w > 1: extra.w = w
	if h > 1: extra.h = h
	m.add_obj(x, y, type, extra)
	return true

static func _free(m: GameMap, x: int, y: int, w: int, h: int, tidy: bool, on_pave := false) -> bool:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			if not m.in_bounds(xx, yy) or xx < 2 or xx > m.w - 3 or yy < 2: return false
			var t := str(m.tile_at(xx, yy))
			if not (t == "grass" or (on_pave and t == "pave")): return false
			if _structure_at(m, xx, yy) != null or _door_step(m, xx, yy) or _spots.has(Vector2i(xx, yy)): return false
			for wp in m.warps:
				if xx >= int(wp.x) and xx < int(wp.x) + int(wp.get("w", 1)) and yy >= int(wp.y) and yy < int(wp.y) + int(wp.get("h", 1)) + 2:
					return false
			var o = m.objects.get(GameMap.k(xx, yy))
			if o == null: continue
			var ot := str(o.type)
			if ot == "part":
				var parent = m.objects.get(str(o.of))
				ot = str(parent.type) if parent != null else "part"
			if NATURE.has(ot) or (tidy and CLUTTER.has(ot)): continue
			return false
	return true

static func _clear(m: GameMap, x: int, y: int, w: int, h: int, tidy: bool) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			var o = m.objects.get(GameMap.k(xx, yy))
			if o == null: continue
			if o.type == "part":
				var parent = m.objects.get(str(o.of))
				if parent == null: continue
				o = parent
			if NATURE.has(str(o.type)) or (tidy and CLUTTER.has(str(o.type))):
				m.remove_obj(int(o.x), int(o.y))

static func _structure_at(m: GameMap, x: int, y: int):
	for st in m.structures:
		if x >= int(st.x) - 1 and x < int(st.x) + int(st.w) + 1 and y >= int(st.y) and y < int(st.y) + int(st.h):
			return st
	return null

## Where the neighbours stand during the day (their schedules, on the real grid): kept clear.
static func _npc_spots() -> void:
	_spots = {}
	_spot_core = {}
	for id in Data.npcs:
		var S: Dictionary = Data.npcs[id].get("schedules", {})
		for k in S:
			for e in S[k]:
				if e.size() < 4 or str(e[1]) != "town": continue
				var rt := MapScale.t("town", int(e[2]), int(e[3]))
				for cy in range(-1, 2):
					for cx in range(-1, 3): _spot_core[rt + Vector2i(cx, cy)] = true
				for dy in range(-2, 3):
					for dx in range(-2, 4):
						_spots[rt + Vector2i(dx, dy)] = true

## The two tiles out from a door (and the tile either side) stay open.
static func _door_step(m: GameMap, x: int, y: int) -> bool:
	for st in m.structures:
		var dx := int(st.door_x); var dy := int(st.get("step_y", int(st.door_y) + 1)) - 1
		if x >= dx - 1 and x <= dx + 2 and y > dy and y <= dy + 2:
			return true
	return false
