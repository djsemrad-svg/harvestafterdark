class_name FarmGrow
extends RefCounted
## Dec 14: moving an older save onto the bigger farm. The farm kept its top-left corner, so what you built and planted
## stays where it was, except where the house, the greenhouse, the trailer and the new paths now go. Nothing of yours
## is thrown away: it is set down somewhere free, seeds come back to your pack, and farm buildings move south.

const NOTE_MOVED := "The farm got bigger. A few of your things were moved out of the way of the house and paths."

## The ground the new layout needs (the buildings, their doorsteps and the paths).
static func taken() -> Array:
	var out := []
	for st in [MapBuilder.farmhouse(), MapBuilder.farm_trailer(), {"x": 7, "y": 2, "w": 9, "h": 7}]:
		out.append(Rect2i(int(st.x), int(st.y), int(st.w), int(st.h)))
	out.append(Rect2i(MapBuilder.HOME_HOUSE_DOOR.x - 1, MapBuilder.HOME_HOUSE_DOOR.y + 1, 3, 2))
	out.append(Rect2i(MapBuilder.HOME_GREENHOUSE_DOOR.x - 1, MapBuilder.HOME_GREENHOUSE_DOOR.y + 1, 3, 2))
	out.append(MapBuilder.HOME_POND_RECT)
	out.append_array(MapBuilder.HOME_PATHS)
	return out

static func _hit(r: Rect2i, rects: Array) -> bool:
	return rects.any(func(t): return r.intersects(t))

## Coops, barns and hutches that stand where the new layout goes are moved to the animal ground in the south.
static func move_buildings(_m: GameMap, buildings: Array) -> int:
	var rects := taken()
	var moved := 0
	var used := []
	for b in buildings:
		used.append(Rect2i(int(b.x), int(b.y), int(b.w), int(b.h) + 1))
	var area: Rect2i = MapBuilder.HOME_ANIMALS
	for b in buildings:
		var w := int(b.w); var h := int(b.h)
		var now := Rect2i(int(b.x), int(b.y), w, h + 1)
		if not _hit(now, rects): continue
		var found := false
		for y in range(area.position.y + 2, area.end.y - h):
			for x in range(area.position.x + 1, area.end.x - w):
				var r := Rect2i(x, y, w, h + 1)
				if used.any(func(u): return r.grow(1).intersects(u)): continue
				var dx := int(b.get("door_x", int(b.x) + w / 2)) - int(b.x)
				b.x = x; b.y = y; b.door_x = x + dx; b.door_y = y + h - 1
				used.append(r); moved += 1; found = true
				break
			if found: break
	return moved

## After the saved farm has been laid over the new one.
static func apply(m: GameMap, world_seed: int) -> void:
	var fresh := MapBuilder.homestead(world_seed)
	var old: Vector2i = MapBuilder.HOME_OLD
	# the old east and south tree lines come down, the old sedan goes, and the fixed things move to their new spots
	var box := {}
	for kk in m.objects.keys():
		var o = m.objects.get(kk)
		if o == null or str(o.type) == "part": continue
		var x := int(o.x); var y := int(o.y)
		var type := str(o.type)
		if (x == old.x - 1 or y == old.y - 1) and type in ["tree", "pine"]: m.remove_obj(x, y)
		elif type == "car_wreck": m.remove_obj(x, y)
		elif type == "shipping_box": box = o.duplicate(true); m.remove_obj(x, y)
		elif type == "pump" or o.get("trade_sign", false) or (type == "sign" and str(o.get("text", "")) == "$PROPERTY"): m.remove_obj(x, y)
	# the new land, as a new farm would have it
	for kk in fresh.objects:
		var f: Dictionary = fresh.objects[kk]
		if f.type == "part": continue
		var x := int(f.x); var y := int(f.y)
		var new_land: bool = x >= old.x - 1 or y >= old.y - 1 or MapBuilder.HOME_GROVE.has_point(Vector2i(x, y)) or f.get("keep", false)
		var fixed: bool = f.type in ["pump", "shipping_box"]
		if not (new_land or fixed): continue
		if fixed:      # whatever of yours is on the crate's or the pump's new spot steps aside
			for dx in int(f.get("w", 1)):
				if m.get_obj(x + dx, y) != null: _move(m, m.get_obj(x + dx, y))
		if m.get_obj(x, y) != null or m.structure_at(x, y) != null: continue
		var e: Dictionary = f.duplicate(true)
		if f.type == "shipping_box" and not box.is_empty(): e = box
		for key in ["type", "x", "y"]: e.erase(key)
		m.add_obj(x, y, str(f.type), e)
	# the garden east of the front door is cleared once (trees you planted and anything you built stay)
	for y in range(MapBuilder.HOME_GARDEN.position.y, MapBuilder.HOME_GARDEN.end.y):
		for x in range(MapBuilder.HOME_GARDEN.position.x, MapBuilder.HOME_GARDEN.end.x):
			var o = m.get_obj(x, y)
			if o != null and not o.has("planted") and (Terrain.NATURAL.has(str(o.type)) or str(o.type) == "tall_grass"): m.remove_obj(int(o.x), int(o.y))
	# what stands where the house, greenhouse, trailer and paths now go
	var rects := taken()
	var moved := 0
	for r in rects:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var o = m.get_obj(x, y)
				if o == null or Data.obj_defs.get(o.type, {}).get("fixture", false): continue
				if Terrain.NATURAL.has(str(o.type)) or str(o.type) == "tall_grass": m.remove_obj(int(o.x), int(o.y))
				elif _move(m, o): moved += 1
	# crab pots left where the old pond was go into the pond's new water
	for kk in m.objects.keys():
		var o = m.objects.get(kk)
		if o != null and Data.obj_defs.get(o.type, {}).get("crab_pot", false) and str(m.tile_at(int(o.x), int(o.y))) != "water":
			_to_water(m, o)
	# nothing grows under a moved farm building or in front of its door
	for b in Game.state.get("buildings", []):
		for y in range(int(b.y), int(b.y) + int(b.h) + 1):
			for x in range(int(b.x), int(b.x) + int(b.w)):
				var o = m.get_obj(x, y)
				if o != null and Terrain.NATURAL.has(str(o.type)): m.remove_obj(int(o.x), int(o.y))
	# crops there come back as seeds
	var back := 0
	for kk in m.soil.keys():
		var p := GameMap.unk(kk)
		if not rects.any(func(r): return r.has_point(p)): continue
		var s: Dictionary = m.soil[kk]
		if s.get("crop") != null and not s.crop.get("dead", false):
			var seed := Yard.seed_for(str(s.crop.id))
			if seed != "":
				var left := Game.add_item(seed, 1, {"silent": true})
				if left > 0: m.drops.append({"id": seed, "qty": left, "pos": Vector2(MapBuilder.HOME_BOX.x * 16 + 8, (MapBuilder.HOME_BOX.y + 2) * 16),
					"z": 0.0, "vz": 0.0, "vel": Vector2.ZERO, "t": 1.0, "dropped": true, "extra": {}})
				back += 1
		m.soil.erase(kk)
	# the cliff at the back now runs to the new east edge, and the orchard terrace is new
	if not (Game.state.get("terrain") is Dictionary): Game.state.terrain = {}
	var rises: Array = []
	for q in Game.state.terrain.get("homestead", []):
		if int(q.y) == 0:
			q.x = 38; q.w = 34; q.stairs = maxi(int(q.stairs), 39)
			rises.append(q)
	if rises.is_empty():
		rises.append({"x": 38, "y": 0, "w": 34, "h": 7, "lvl": 1, "style": "earth", "stairs": 44, "way": "steps", "clear": "face", "fall": -1})
	rises.append({"x": 55, "y": 24, "w": 13, "h": 6, "lvl": 1, "style": "earth", "stairs": 59, "way": "steps", "clear": "face", "fall": -1})
	Game.state.terrain["homestead"] = rises
	Game.state.terrain["_home3"] = true
	if moved > 0 or back > 0:
		Game.state.flags["farm_moved"] = NOTE_MOVED + (" Seeds from the crops that were in the way are back in your pack." if back > 0 else "")

## Set an object down on the nearest free grass past the front of the house, with everything it holds.
static func _move(m: GameMap, o: Dictionary) -> bool:
	var w := int(o.get("w", 1)); var h := int(o.get("h", 1))
	var rects := taken()
	var from := Vector2i(int(o.x), int(o.y))
	var start := Vector2i(36, 22)
	for ring in range(0, 45):
		for dy in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dy)) != ring: continue
				var at := start + Vector2i(dx, dy)
				var r := Rect2i(at, Vector2i(w, h))
				if at.x < 2 or at.y < 10 or r.end.x > m.w - 2 or r.end.y > m.h - 2 or _hit(r, rects) or r.intersects(Yard.RECT) or r.intersects(MapBuilder.HOME_GARDEN): continue
				var free := true
				for yy in range(r.position.y, r.end.y):
					for xx in range(r.position.x, r.end.x):
						if str(m.tile_at(xx, yy)) != "grass" or m.structure_at(xx, yy) != null or m.soil.has(GameMap.k(xx, yy)) or m.get_obj(xx, yy) != null: free = false
				if not free: continue
				var e: Dictionary = o.duplicate(true)
				for key in ["type", "x", "y"]: e.erase(key)
				var type := str(o.type)
				m.remove_obj(from.x, from.y)
				m.add_obj(at.x, at.y, type, e)
				return true
	return false

static func _to_water(m: GameMap, o: Dictionary) -> void:
	var r: Rect2i = MapBuilder.HOME_POND_RECT
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if str(m.tile_at(x, y)) != "water" or m.get_obj(x, y) != null: continue
			var e: Dictionary = o.duplicate(true)
			for key in ["type", "x", "y"]: e.erase(key)
			var type := str(o.type)
			m.remove_obj(int(o.x), int(o.y))
			m.add_obj(x, y, type, e)
			return
