class_name Prints
extends RefCounted
## Footprints (Dec 13, Daniel's backlog): walking leaves boot prints in snow, mud and sand, drawn on the ground under
## everyone. Not saved; each map's prints are dropped when you leave. They fade (snow keeps them longest, sand loses
## them fastest) and fresh snowfall fills them in. LimeZu has no footprint art, so the prints are drawn in code in
## LimeZu's slate and its snow, mud and sand colours.

const CAP := 90
const LIFE := {"snow": 110.0, "mud": 70.0, "sand": 45.0}
const OUTLINE := Color("#3a3a50")

static var list: Array = []      # {x, y, dir, side, kind, age}
static var map_id := ""
static var _tex := {}
static var _avg := {}      # tile type + season -> average colour

## "snow", "mud" or "sand" for a step_surface() result, else "" (no print).
static func kind_for(surface: String) -> String:
	match surface:
		"snow", "snow_hard": return "snow"
		"mud": return "mud"
		"sand": return "sand"
	return ""

static func add(pos: Vector2, dir: String, surface: String) -> void:
	var k := kind_for(surface)
	if k == "" or Game.map == null: return
	if map_id != Game.map.id:
		list.clear(); map_id = Game.map.id
	var side := 1 if list.size() % 2 == 0 else -1
	if not list.is_empty() and list.back().kind == k and Vector2(list.back().x, list.back().y).distance_to(pos) < 4.0: return
	var tl := str(Game.map.tile_at(int(pos.x / 16.0), int(pos.y / 16.0)))
	list.append({"x": pos.x, "y": pos.y, "dir": dir, "side": side, "kind": k, "age": 0.0, "tile": tl})
	while list.size() > CAP: list.pop_front()

static func update(dt: float) -> void:
	var snowing: bool = str(Game.state.get("weather", "")) in ["snow", "blizzard"]
	var i := list.size() - 1
	while i >= 0:
		var pr: Dictionary = list[i]
		pr.age = float(pr.age) + dt * (2.5 if snowing and pr.kind == "snow" else 1.0)
		if float(pr.age) >= float(LIFE[pr.kind]): list.remove_at(i)
		i -= 1

static func clear() -> void:
	list.clear(); map_id = ""

static func draw(ci: CanvasItem) -> void:
	if Game.map == null or map_id != Game.map.id: return
	for pr in list:
		var life: float = LIFE[pr.kind]
		var a := clampf(1.0 - float(pr.age) / life, 0.0, 1.0)
		var t := texture(pr.kind, pr.dir)
		var tint := Color.WHITE
		if pr.kind != "snow": tint = ground_tint(str(pr.get("tile", "")), pr.kind)
		var off := Vector2(0, 0)
		if pr.dir in ["up", "down"]: off.x = 2.0 * float(pr.side)
		else: off.y = 2.0 * float(pr.side)
		ci.draw_texture(t, Vector2(pr.x, pr.y) + off - Vector2(t.get_width(), t.get_height()) / 2.0, Color(tint.r, tint.g, tint.b, a * tint.a))

## Mud and sand prints are drawn in the colour of the tile they sit on: its average colour, darker (mud more than sand),
## and see-through so the ground's own speckle shows. The picture itself is a white-ish shape that this colour multiplies.
static func ground_tint(tile: String, kind: String) -> Color:
	var key := tile + kind
	if _avg.has(key): return _avg[key]
	var c := Color("#6b4a30") if kind == "mud" else Color("#b79a62")
	if tile != "":
		var tx: Texture2D = Art.get_tile(tile, Game.season(), 0)
		if tx != null:
			var im := tx.get_image()
			if im != null and not im.is_empty():
				if im.is_compressed(): im.decompress()
				var r := 0.0; var g := 0.0; var b := 0.0; var n := 0.0
				for y in im.get_height():
					for x in im.get_width():
						var px := im.get_pixel(x, y)
						if px.a > 0.5: r += px.r; g += px.g; b += px.b; n += 1.0
				if n > 0.0: c = Color(r / n, g / n, b / n)
	var k := 0.62 if kind == "mud" else 0.82
	var out := Color(c.r * k, c.g * k, c.b * k, 0.55 if kind == "mud" else 0.7)
	_avg[key] = out
	return out

## A boot print: a sole and a heel, 4 x 6 (up and down) or 6 x 4 (sideways), with a darker rim in the ground's colour.
static func texture(kind: String, dir: String) -> ImageTexture:
	var key := kind + dir
	if _tex.has(key): return _tex[key]
	var vertical: bool = dir in ["up", "down"]
	var w := 4 if vertical else 6
	var h := 6 if vertical else 4
	var im := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rim: Color
	var fill: Color
	match kind:
		"snow": rim = Color("#7f9bc0"); fill = Color("#aac0dc")
		"mud": rim = Color.WHITE; fill = Color.WHITE      # tinted to the tile in draw()
		_: rim = Color.WHITE; fill = Color(0.94, 0.94, 0.94)
	for y in h:
		for x in w:
			var u := (float(y) if vertical else float(x)) / float((h if vertical else w) - 1)      # 0 toe .. 1 heel
			if dir == "up" or dir == "left": u = 1.0 - u      # toe points the way you walk
			var half := 1.6 if u < 0.6 else 1.0      # broad sole, narrow heel
			var across := absf((float(x) if vertical else float(y)) - (float(w if vertical else h) - 1.0) / 2.0)
			if across <= half:
				im.set_pixel(x, y, rim if (across > half - 0.9 or u < 0.05 or u > 0.95) and kind != "mud" else fill)
	var tex := ImageTexture.create_from_image(im)
	_tex[key] = tex
	return tex
