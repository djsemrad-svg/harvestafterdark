class_name GameMap
extends RefCounted
## One map: a tile grid plus objects, tilled soil, buildings and warps.
## Static layout is rebuilt from the world seed; objects and soil are saved.

var id: String
var w: int
var h: int
var tiles: PackedByteArray
var solid_mask: PackedByteArray
var objects := {}       # "x,y" -> object dictionary
var soil := {}          # "x,y" -> {"w": 0/1, "crop": null or {id, g, regrown, dead}}
var structures := []    # buildings
var warps := []         # doors and map edges
var clear := []         # rectangles kept free of random debris
var purge := []         # rectangles where natural debris from older saves is removed on load
var lights := []        # extra light sources [{x, y, r}]
var decor := {}         # pictures painted on the ground or a rock face, by tile key (mine details); never solid
var drops := []         # items lying on the ground (not saved)
var dressed := false     # Dresser has been through (Dec 2): rugs and wall pictures, things on surfaces, standing props
var dress_flat := []     # [{n, p (px), rug}] drawn on the floor and the back wall
var dress_top := {}      # tile key of a table, counter or desk -> {n, dx, drop}
var dress_floor := []    # [{n, x, y, solid}] standing props (solid ones are in solid_mask)
var outdoor := false
var indoor := false
var farmable := false
var placeable := false
var fish_zone := ""
var dark := false
## Colour mood: "warm" for safe places (farm, town), "cold" for dangerous ones (mine, outskirts).
var mood := "warm"
## A room picture drawn instead of tiles (path under res://art/), "" for tiled maps.
var backdrop := ""
## Rooms: which layout this room was built from (older saves of a changed layout are rebuilt).
var layout := ""
var mine := false
## Districts: which district this map belongs to, and who roams it
## ({"day": [min, max], "night": [...], "table": [...]} outside, {"spots": [...]} in rooms).
var district := ""
var foes := {}
# mine floors only
var floor_n := 0
var band := {}
var entry := Vector2i.ZERO
var spawns := []
var floor_tiles := []
var ladder_shown := false
## How many real tiles one design tile became (see MapScale); design spots go through dt().
var scale := 1
# Height (Nov 22): raised ground. Empty when the map is flat. Tiles on different levels only connect through a
# ramp tile (steps or a trail); cliff faces are solid. See scripts/world/terrain.gd.
var height := PackedByteArray()
var ice := PackedByteArray()      # Dec 13: 1 where a pond or lake is frozen over and can be walked on (Climate.freeze)
var ramp := {}          # "x,y" -> true for steps and trails
var tov := {}           # "x,y" -> [overlay picture paths] drawn over the ground (lips, faces, steps, shadow)
var rises := []         # the raised areas on this map

func dt(x: int, y: int) -> Vector2i:
	return Vector2i(x * scale, y * scale)

static func k(x: int, y: int) -> String:
	return "%d,%d" % [x, y]

static func unk(s: String) -> Vector2i:
	var p := s.split(",")
	return Vector2i(int(p[0]), int(p[1]))

func _init(map_id: String, width: int, height: int, base: String) -> void:
	id = map_id
	w = width
	h = height
	tiles = PackedByteArray()
	tiles.resize(w * h)
	tiles.fill(Art.TID[base])
	solid_mask = PackedByteArray()
	solid_mask.resize(w * h)

func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < w and y < h

func tile_at(x: int, y: int) -> String:
	return Art.TILE_TYPES[tiles[y * w + x]] if in_bounds(x, y) else "void"

var soil_rev := 0      # Dec 21: bumped when soil changes without being added or removed (raised beds), for SoilLook
var tile_rev := 0      # Dec 12: bumped on every tile change, so cached edge pictures (dirt, shores) are worked out again

func set_tile(x: int, y: int, t: String) -> void:
	if in_bounds(x, y):
		tiles[y * w + x] = Art.TID[t]
		tile_rev += 1

func fill(x: int, y: int, fw: int, fh: int, t: String) -> void:
	for j in range(y, y + fh):
		for i in range(x, x + fw):
			set_tile(i, j, t)

func ellipse(cx: float, cy: float, rx: float, ry: float, t: String) -> void:
	for j in range(int(floor(cy - ry)), int(ceil(cy + ry)) + 1):
		for i in range(int(floor(cx - rx)), int(ceil(cx + rx)) + 1):
			if pow(i - cx, 2) / (rx * rx) + pow(j - cy, 2) / (ry * ry) <= 1.0:
				set_tile(i, j, t)

func get_obj(x: int, y: int):
	var o = objects.get(k(x, y))
	if o != null and o.type == "part":
		o = objects.get(o.of)
	return o

func add_obj(x: int, y: int, type: String, extra := {}) -> Dictionary:
	if not in_bounds(x, y):
		return {}
	var o := {"type": type, "x": x, "y": y, "v": int(Art.hash2(x, y, 77) * 4)}
	o.merge(extra, true)
	var def: Dictionary = Data.obj_defs.get(type, {})
	if not o.has("hp") and def.has("hp"):
		o.hp = def.hp
	if not o.has("hp") and def.has("max_hp"):
		o.hp = def.max_hp
	objects[k(x, y)] = o
	var ow: int = o.get("w", 1)
	var oh: int = o.get("h", 1)
	for dy in oh:
		for dx in ow:
			if dx or dy:
				objects[k(x + dx, y + dy)] = {"type": "part", "x": x + dx, "y": y + dy, "of": k(x, y)}
	return o

func remove_obj(x: int, y: int) -> void:
	var o = get_obj(x, y)
	if o == null:
		return
	for dy in int(o.get("h", 1)):
		for dx in int(o.get("w", 1)):
			objects.erase(k(int(o.x) + dx, int(o.y) + dy))

func add_structure(s: Dictionary) -> void:
	structures.append(s)
	for j in range(s.y, s.y + s.h):
		for i in range(s.x, s.x + s.w):
			if i == s.door_x and j == s.door_y and s.has("warp"):
				continue
			solid_mask[j * w + i] = 1
	if s.has("warp"):
		var wp := {"x": s.door_x, "y": s.door_y, "w": 1, "h": 1, "door": true}
		wp.merge(s.warp, true)
		warps.append(wp)
	clear.append(Rect2i(s.x - 1, s.y - 1, s.w + 2, s.h + 3))
	_open_around(s)

## Dec 7 (Daniel: "I can't walk behind or on the sides of some of the buildings. It stops me like an invisible
## wall"): the back rows of a building with a picture are where its roof hangs over the ground behind it, so they
## can be walked through (the roof turns see-through over you, `WorldView._draw_building`), and footprint columns
## the picture doesn't reach at the sides are open ground.
const BACK_ROWS_MIN := 2
const BACK_ROWS_MAX := 4
static func back_rows(s: Dictionary) -> int:
	return clampi(roundi(int(s.h) * 0.3), BACK_ROWS_MIN, BACK_ROWS_MAX)

func _open_around(s: Dictionary) -> void:
	if s.get("solid_all", false): return
	var tex: Texture2D = Art.building_override(s)
	if tex == null: return
	var img := tex.get_image()
	if img == null: return
	if img.is_compressed(): img.decompress()
	var tw := img.get_width(); var th := img.get_height()
	var bx: int = int(s.art_x) if s.has("art_x") else int(s.x) * 16 + (int(s.w) * 16 - tw) / 2
	var top: int = (int(s.y) + int(s.h)) * 16 + int(s.get("art_drop", 0)) - th
	var back := back_rows(s)
	for j in range(int(s.y), int(s.y) + int(s.h)):
		for i in range(int(s.x), int(s.x) + int(s.w)):
			if not in_bounds(i, j) or (i == int(s.door_x) and j == int(s.door_y)): continue
			var open := j < int(s.y) + back
			if not open:
				# how much of this tile's width the picture covers, looking across the middle of the tile
				var cover := 0
				for px in range(i * 16, i * 16 + 16):
					var ix := px - bx
					var iy := j * 16 + 8 - top
					if ix >= 0 and ix < tw and iy >= 0 and iy < th and img.get_pixel(ix, iy).a > 0.3: cover += 1
				open = cover < 6
			if open: solid_mask[j * w + i] = 0

func structure_at(x: int, y: int):
	for s in structures:
		if x >= s.x and x < s.x + s.w and y >= s.y and y < s.y + s.h:
			return s
	return null

func is_clear(x: int, y: int) -> bool:
	for r in clear:
		if r.has_point(Vector2i(x, y)):
			return true
	return false

func is_solid(x: int, y: int) -> bool:
	if not in_bounds(x, y):
		return true
	if Art.tile_solid(tile_at(x, y)) and (ice.is_empty() or ice[y * w + x] == 0):
		return true
	if solid_mask[y * w + x]:
		return true
	var o = objects.get(k(x, y))
	if o != null:
		if o.type == "part":
			return not o.get("walk", false)      # Dec 21: a cave mouth's open floor
		if o.get("broken", false) or o.get("open", false):
			return false
		if Data.obj_defs.get(o.type, {}).get("solid", false):
			return true
	return false

func level(x: int, y: int) -> int:
	if height.is_empty() or not in_bounds(x, y): return 0
	return height[y * w + x]

func level_at(pos: Vector2) -> int:
	return level(int(floor(pos.x / 16.0)), int(floor((pos.y - 1) / 16.0)))

func is_ramp(x: int, y: int) -> bool:
	return ramp.has(k(x, y))

## Can something walk from tile a to the next tile b? Only on the same level, or through steps.
func can_step(ax: int, ay: int, bx: int, by: int) -> bool:
	if height.is_empty(): return true
	if level(ax, ay) == level(bx, by): return true
	return is_ramp(ax, ay) or is_ramp(bx, by)

func tile_free(x: int, y: int) -> bool:
	if not in_bounds(x, y) or is_solid(x, y) or soil.has(k(x, y)): return false
	if not ice.is_empty() and ice[y * w + x] == 1: return false      # nothing set down on the ice: it thaws in spring
	var o = objects.get(k(x, y))
	return o == null or str(o.type) == "tall_grass"      # Dec 7: tall grass gives way to anything put or spawned there
