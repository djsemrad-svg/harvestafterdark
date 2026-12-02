class_name Dresser
extends RefCounted
## Dec 2 (Daniel: "that same level of detail" as LimeZu's sample rooms). Every room gets dressed the first time you
## walk in: pictures, mirrors and racks on the back wall, a rug or two on the floor, small things on tables, counters
## and desks (cups, lamps, plants, fruit, phones), and plants, lamps and boxes standing against the walls. Pictures
## come from art/decor/ (tools/dresser_art.py). Nothing is saved: the same room always gets the same things, picked
## by its id, and a room built again (a house upgrade) is dressed again.
## Standing things never close off a way through: each one is kept only if every spot you could reach before is
## still reachable from the door.

static var enabled := true      # off: rooms look as they did before Dec 2 (screenshots compare)
static var _lib = null
static func lib() -> Dictionary:
	if _lib == null:
		_lib = {}
		var f := FileAccess.open("res://art/decor/index.json", FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary: _lib = d
	return _lib

static func names(kind: String, pool: Array) -> Array:
	var L := lib()
	return pool.filter(func(n): return L.has(n) and L[n].kind == kind)

## What each kind of room gets (names from art/decor/index.json) and how much of it.
const STYLES := {
	"home": {"wall": ["frame_red", "frame_green", "frame_blue", "paint_forest", "paint_sunset", "paint_sea", "mirror_wide", "pic_a", "pic_b", "pic_c", "pic_d", "pic_e", "pic_f", "mirror_tall", "frame_small_a", "frame_small_b", "utensil_hooks", "pan_rack"],
		"top": ["plant_small", "fruit_a", "fruit_b", "fruit_c", "lamp_a", "lamp_b", "lamp_c", "lamp_d", "vase_a", "vase_b", "vase_c", "book_blue", "cup_a", "cup_b", "teapot", "bonsai_a", "bonsai_b", "pot_a", "phone_cream", "plate_food_a", "bread", "trinket"],
		"floor": ["plant_a", "plant_b", "plant_c", "plant_f", "plant_g", "plant_h", "plant_i", "plant_j", "floor_lamp_d", "floor_lamp_e", "palm", "tree_a"],
		"small": ["teddy_a", "teddy_b", "teddy_c", "toy_train"],
		"rug": ["rug_round_brown", "rug_round_tan", "rug_round_green", "rug_dots", "rug_tan", "rug_green", "rug_tan_l", "rug_green_l", "rug_blue", "rug_gold"],
		"wall_rate": 0.45, "top_rate": 0.6, "floor_n": 4, "small_n": 1, "rugs": 2},
	"shop": {"wall": ["frame_small_a", "frame_small_b", "paint_sea", "pic_c", "pic_d", "world_map", "utensil_hooks"],
		"top": ["plant_small", "bonsai_a", "bonsai_c", "jars", "jar_a", "bottles", "oranges", "phone_grey", "cup_c", "fruit_a"],
		"floor": ["plant_a", "plant_d", "plant_e", "tree_b", "boxes", "palm_b"],
		"small": [], "rug": ["rug_grey", "rug_tan"], "wall_rate": 0.35, "top_rate": 0.5, "floor_n": 3, "small_n": 0, "rugs": 1},
	"work": {"wall": ["world_map", "frame_small_a", "frame_small_b", "paint_forest", "mirror_wide", "pic_c", "pic_d"],
		"top": ["phone_grey", "cup_a", "cup_c", "plant_small", "bonsai_b", "pot_b", "book_blue", "lamp_c", "bottle_small", "globe"],
		"floor": ["plant_a", "plant_d", "plant_e", "tree_a", "tree_b", "boxes", "floor_lamp_d"],
		"small": [], "rug": ["rug_grey", "rug_grey_l", "rug_green"], "wall_rate": 0.35, "top_rate": 0.55, "floor_n": 3, "small_n": 0, "rugs": 1},
	"kitchen": {"wall": ["utensil_hooks", "pan_rack", "frame_small_a", "frame_small_b", "pic_e", "pic_f"],
		"top": ["toaster", "kettle_a", "cup_a", "cup_b", "cup_c", "bottles", "bottle_a", "dishes", "plate_food_a", "plate_food_b", "plate_food_c", "plate_food_d", "jars", "jar_a", "oranges", "bread", "plate_a", "plate_b"],
		"floor": ["plant_b", "plant_c", "plant_h", "boxes"], "small": [], "rug": ["rug_dots", "rug_tan", "rug_round_tan"],
		"wall_rate": 0.45, "top_rate": 0.75, "floor_n": 3, "small_n": 0, "rugs": 1},
	"rough": {"wall": ["frame_small_a", "paint_forest", "poster_b", "poster_d"], "top": ["bottles", "bottle_a", "cup_c", "jar_a", "jars", "phone_grey"],
		"floor": ["boxes", "plant_d"], "small": [], "rug": [], "wall_rate": 0.2, "top_rate": 0.4, "floor_n": 3, "small_n": 0, "rugs": 0},
}
## What goes on a surface depends on what it is and what's round it (Daniel: think about where things would really be).
const TOP_FOR := {
	"dining": ["fruit_a", "fruit_b", "fruit_c", "plate_food_a", "plate_food_b", "plate_food_c", "plate_food_d", "teapot", "cup_a", "cup_b", "bread", "vase_a", "plant_small"],
	"kitchen": ["toaster", "kettle_a", "dishes", "jars", "jar_a", "bottles", "bottle_a", "oranges", "bread", "plate_a", "cup_c"],
	"desk": ["phone_grey", "phone_cream", "lamp_c", "lamp_d", "book_blue", "cup_c", "plant_small", "globe", "pot_b", "bonsai_b"],
	"bedside": ["lamp_a", "lamp_b", "lamp_red", "book_blue", "bottle_small", "trinket", "plant_small", "vase_c"],
	"shop": ["phone_grey", "jars", "jar_a", "plant_small", "bonsai_a", "cup_c", "oranges"],
	"rough": ["bottles", "bottle_a", "cup_c", "jar_a", "jars", "phone_grey"],
}
const KITCHEN_THINGS := ["kitchen_counter", "stove", "sink", "fridge", "loot_fridge", "loot_cabinet", "microwave", "fryer"]
const SEATS := ["armchair", "lounge_chair", "office_sofa", "sofa", "old_bed", "bed", "big_bed", "chair", "chair_l", "chair_u", "wait_chair"]
const BEDS := ["old_bed", "bed", "big_bed"]

static func _near_type(m: GameMap, x: int, y: int, types: Array, r := 1) -> bool:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var o = m.objects.get(GameMap.k(x + dx, y + dy))
			if o != null and o.type == "part": o = m.objects.get(o.of)
			if o != null and o.type in types: return true
	return false

## Things you can set something down on, and how far below the top of their picture the surface is (px).
const SURFACES := {"table": 6, "counter": 6, "kitchen_counter": 5, "nightstand": 4, "office_desk": 7, "loot_desk": 6, "loot_dresser": 4,
	"loot_cabinet": 3, "dresser": 4, "side_table": 4, "bar_counter": 5, "coffee_table": 4, "reception_desk": 6, "work_table": 6, "lab_bench": 6}
const SKIP_MAPS := ["coop", "barn", "hutch", "mine", "sandbox"]

## Which style a room gets, from its id and layout.
static func style_of(m: GameMap) -> String:
	var key := (m.id + " " + m.layout).to_lower()
	for w in ["diner", "kitchen", "tavern", "bar", "cafe", "burger", "pizza", "slice", "cluck", "taco", "dogs"]:
		if w in key: return "kitchen"
	for w in ["police", "office", "clinic", "lab", "hv_", "school", "church", "guild", "ranger", "station", "museum", "archive", "curio", "townhall"]:
		if w in key: return "work"
	for w in ["store", "shop", "pawn", "thrift", "pharmacy", "general", "bait", "tackle", "trading", "forge", "ranch"]:
		if w in key: return "shop"
	for w in ["garage", "warehouse", "scrap", "lumber", "mill", "hardware", "auto", "fire", "boathouse", "clubhouse", "cellar", "gym", "workshop", "cabin", "barn_", "spoke", "gas"]:
		if w in key: return "rough"
	return "home"

static func dress(m: GameMap) -> void:
	if m == null or m.outdoor or m.dressed or lib().is_empty() or not enabled: return
	m.dressed = true
	for s in SKIP_MAPS:
		if m.id.begins_with(s) or m.mine: return
	var st: Dictionary = STYLES[style_of(m)]
	var r := RandomNumberGenerator.new()
	r.seed = hash(m.id + "|" + m.layout)
	_rugs(m, st, r)
	_walls(m, st, r)
	_tops(m, st, r)
	_floor(m, st, r)

# ---------------------------------------------------------------- rugs
static func _rugs(m: GameMap, st: Dictionary, r: RandomNumberGenerator) -> void:
	var pool: Array = names("rug", st.rug)
	var home: bool = st == STYLES.home
	var placed := []
	for i in int(st.rugs):
		if pool.is_empty(): return
		var nm: String = pool[r.randi() % pool.size()]
		var L: Dictionary = lib()[nm]
		var tw := int(ceil(float(L.w) / 16.0)); var th := int(ceil(float(L.h) / 16.0))
		# prefer a spot under a table, else any open floor in the room
		var best := Vector2i(-1, -1); var bscore := -1
		for tries in 60:
			var x := r.randi_range(1, m.w - 1 - tw); var y := r.randi_range(2, m.h - 1 - th)
			var ok := true
			var score := 0
			for dy in th:
				for dx in tw:
					var t := m.tile_at(x + dx, y + dy)
					if Art.tile_solid(t) or t == "water" or not m.in_bounds(x + dx, y + dy): ok = false
					var o = m.get_obj(x + dx, y + dy)
					if o != null and o.type == "part": o = m.objects.get(o.of)
					if o != null and str(o.type).begins_with("rug"): ok = false      # there's a rug here already
					if o != null:
						if o.type in ["table", "chair", "chair_l", "armchair", "lounge_chair", "office_sofa", "coffee_table"]: score += 3
						elif Data.obj_defs.get(o.type, {}).get("solid", false): score -= 2
					if m.warps.any(func(wp): return int(wp.x) == x + dx and int(wp.y) == y + dy): ok = false
			for p in placed:
				if Rect2i(p.x, p.y, p.w, p.h).intersects(Rect2i(x, y, tw, th).grow(1)): ok = false
			if ok and not home and score <= 0: ok = false      # shops and offices: a rug only under seating
			if ok:      # otherwise near the middle of the room
				score += 4 - int(Vector2(x + tw / 2.0, y + th / 2.0).distance_to(Vector2(m.w / 2.0, m.h / 2.0)) / 2.0)
			if ok and score > bscore:
				bscore = score; best = Vector2i(x, y)
		if best.x >= 0:
			placed.append({"x": best.x, "y": best.y, "w": tw, "h": th})
			m.dress_flat.append({"n": nm, "p": Vector2(best.x * 16 + (tw * 16 - int(L.w)) / 2, best.y * 16 + (th * 16 - int(L.h)) / 2), "rug": true})

# ---------------------------------------------------------------- the back wall
## A spot on the back wall: the wall's upper half (row 0) over a wall at row 1, with nothing tall standing in front.
static func _front(m: GameMap, x: int) -> Array:
	## what stands in front of the back wall at column x (rows 1 and 2), wide pieces included
	var out := []
	for y in [1, 2]:
		var o = m.objects.get(GameMap.k(x, y))
		if o != null and o.type == "part": o = m.objects.get(o.of)
		if o != null and not out.has(o): out.append(o)
	return out

static func _wall_slot(m: GameMap, x: int) -> bool:
	if not m.in_bounds(x, 1) or m.tile_at(x, 0) != "walltop": return false
	var t := m.tile_at(x, 1)
	if not (t.begins_with("wall") and t != "walltop"): return false
	if m.get_obj(x, 0) != null: return false
	for o in _front(m, x):
		if o.type in ["window", "whiteboard", "certificate", "wall_tv", "picture_frame", "wall_map", "wall_art", "mirror"]: return false
		var tex: Texture2D = Art.override("objects/%s.png" % o.type)
		var hh: int = tex.get_height() if tex != null else 16
		# its picture's top edge, in px from the top of the map: keep clear of anything reaching into the upper wall
		var top_px: int = (int(o.y) + int(o.get("h", 1))) * 16 - hh
		if top_px < 24: return false
	return true

static func _walls(m: GameMap, st: Dictionary, r: RandomNumberGenerator) -> void:
	var pool: Array = names("wall", st.wall)
	if pool.is_empty(): return
	var x := 1
	var last := ""
	while x < m.w - 1:
		if not _wall_slot(m, x) or r.randf() > float(st.wall_rate):
			x += 1
			continue
		var over_kitchen: bool = _front(m, x).any(func(o): return o.type in KITCHEN_THINGS)
		var choices: Array = pool.filter(func(n): return (n in ["utensil_hooks", "pan_rack"]) == over_kitchen and not (over_kitchen and n.begins_with("mirror")))
		if over_kitchen and choices.is_empty(): choices = names("wall", ["utensil_hooks", "pan_rack", "frame_small_a"])
		if choices.is_empty():
			x += 1
			continue
		var nm: String = choices[r.randi() % choices.size()]
		if nm == last: nm = choices[r.randi() % choices.size()]
		var L: Dictionary = lib()[nm]
		var tw := int(ceil(float(L.w) / 16.0))
		var fits := true
		for dx in tw:
			if not _wall_slot(m, x + dx): fits = false
		if not fits:
			x += 1
			continue
		# hung so it sits across the middle of the two-tile wall, a little above eye level
		var bottom := 16 + 6 if int(L.h) > 14 else 16 + 2
		m.dress_flat.append({"n": nm, "p": Vector2(x * 16 + (tw * 16 - int(L.w)) / 2, bottom - int(L.h))})
		last = nm
		x += tw + 1      # a gap between pictures

# ---------------------------------------------------------------- tabletops
static func _tops(m: GameMap, st: Dictionary, r: RandomNumberGenerator) -> void:
	var sty := style_of(m)
	for kk in m.objects:
		var o: Dictionary = m.objects[kk]
		if not SURFACES.has(o.type): continue
		if r.randf() > float(st.top_rate): continue
		var x := int(o.x); var y := int(o.y)
		var ctx := "desk"
		if sty == "rough": ctx = "rough"
		elif o.type in ["kitchen_counter", "loot_cabinet"] or _near_type(m, x, y, ["stove", "sink", "fridge", "loot_fridge", "microwave", "kitchen_counter"], 1): ctx = "kitchen"
		elif o.type in ["nightstand", "loot_dresser", "dresser"] or _near_type(m, x, y, BEDS, 1): ctx = "bedside"
		elif o.type == "counter" and (o.get("shop") != null or sty == "shop"): ctx = "shop"
		elif o.type in ["table", "coffee_table"] and _near_type(m, x, y, ["chair", "chair_l", "chair_u", "armchair", "office_sofa", "lounge_chair"], 1): ctx = "dining" if sty != "work" else "desk"
		elif o.type in ["counter"] and sty == "kitchen": ctx = "dining"
		var pool: Array = names("top", TOP_FOR[ctx])
		if pool.is_empty(): continue
		var nm: String = pool[r.randi() % pool.size()]
		if o.get("shop") != null and nm == "phone_grey" and r.randf() < 0.5: continue      # keep the shop counter clear mostly
		m.dress_top[kk] = {"n": nm, "dx": r.randi_range(-2, 2) + (8 * (int(o.get("w", 1)) - 1) if r.randf() < 0.5 else 0), "drop": int(SURFACES[o.type])}

# ---------------------------------------------------------------- standing things
static func _reach(m: GameMap, extra := {}) -> Dictionary:
	var seen := {}
	var q := []
	for wp in m.warps:
		var t := Vector2i(int(wp.x), int(wp.y))
		if m.in_bounds(t.x, t.y - 1): q.append(Vector2i(t.x, t.y - 1))
		q.append(t)
	while not q.is_empty():
		var p: Vector2i = q.pop_back()
		if seen.has(p) or not m.in_bounds(p.x, p.y) or extra.has(p) or (m.is_solid(p.x, p.y) and not m.warps.any(func(wp): return int(wp.x) == p.x and int(wp.y) == p.y)): continue
		seen[p] = true
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			q.append(p + d)
	return seen

static func _floor(m: GameMap, st: Dictionary, r: RandomNumberGenerator) -> void:
	var pool: Array = names("floor", st.floor)
	var small: Array = names("small", st.small)
	if pool.is_empty() and small.is_empty(): return
	var base := _reach(m)
	if base.is_empty(): return
	var spots: Array = m.foes.get("spots", []) if m.foes is Dictionary else []
	var cands := []
	for p in base:
		if m.get_obj(p.x, p.y) != null or m.soil.has(GameMap.k(p.x, p.y)) or not m.tile_free(p.x, p.y): continue
		if m.warps.any(func(wp): return Vector2(p).distance_to(Vector2(int(wp.x), int(wp.y))) < 3.0): continue
		if spots.has(p): continue
		if Vector2i(p) == Vector2i(2, 4) and m.id == "house": continue      # where you wake up
		# only against the room's walls (not beside furniture), and never on the spot in front of something you use
		var walls := 0
		var near_thing := false
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var t := m.tile_at(p.x + d.x, p.y + d.y) if m.in_bounds(p.x + d.x, p.y + d.y) else "walltop"
			if Art.tile_solid(t) and d.y <= 0: walls += 1
			if m.get_obj(p.x + d.x, p.y + d.y) != null: near_thing = true
		if walls == 0 or near_thing: continue
		cands.append([walls * 10 + r.randi_range(0, 9), p, walls])
	cands.sort_custom(func(a, b): return a[0] > b[0])
	var blocked := {}
	var want := int(st.floor_n)
	var want_small := int(st.small_n)
	for c in cands:
		if want <= 0 and want_small <= 0: break
		var p: Vector2i = c[1]
		if blocked.has(p) or blocked.has(p + Vector2i(1, 0)) or blocked.has(p - Vector2i(1, 0)): continue
		var corner: bool = int(c[2]) >= 2
		var by_window: bool = _near_type(m, p.x, p.y, ["window"], 1)
		var by_seat: bool = _near_type(m, p.x, p.y, ["armchair", "lounge_chair", "office_sofa", "sofa", "old_bed", "bed", "big_bed"], 1)
		var by_bed: bool = _near_type(m, p.x, p.y, BEDS, 3)
		# what makes sense here: a lamp beside a seat or bed, a plant in a corner or by a window, boxes only in
		# stockrooms and garages, toys only near a bed
		var fits: Array = pool.filter(func(n): return (n.begins_with("floor_lamp") and by_seat) or (n == "boxes" and style_of(m) in ["rough", "shop"] and corner) or ((n.begins_with("plant") or n.begins_with("palm") or n.begins_with("tree")) and (corner or by_window)))
		if want_small > 0 and not small.is_empty() and by_bed and r.randf() < 0.4:
			m.dress_floor.append({"n": small[r.randi() % small.size()], "x": p.x, "y": p.y})
			blocked[p] = true
			want_small -= 1
			continue
		if want <= 0 or fits.is_empty(): continue
		var trial := blocked.duplicate()
		trial[p] = true
		var now := _reach(m, trial)
		var lost := false
		for q in base:
			if not trial.has(q) and not now.has(q): lost = true; break
		if lost: continue
		blocked[p] = true
		m.solid_mask[p.y * m.w + p.x] = 1
		m.dress_floor.append({"n": fits[r.randi() % fits.size()], "x": p.x, "y": p.y, "solid": true})
		want -= 1
