class_name LightShadows
extends RefCounted
## Light shadows (Dec 2, Daniel). Each map gets LightOccluder2D shapes for what should block light: walls and
## cliffs (the solid tiles), buildings, trees, boulders and big wrecks. In this top-down view the shapes sit at the
## foot of things (the bottom of a wall's face, the base of a building, a tree's trunk), so the fronts of walls and
## buildings still catch the light while what's behind them falls into shadow. Settings can turn it off
## ("light_shadows"); then no shapes are made and lights work as before.

const TALL := ["tree", "pine", "boulder", "big_rock", "car_wreck", "bus_wreck", "van_wreck", "school_bus", "shipping_container", "fire_truck", "police_car", "big_stump", "cave_pine"]

## Clears the old shapes and makes the new map's (m null: none).
static func build(root: Node2D, m: GameMap) -> void:
	for c in root.get_children():
		c.queue_free()
	if m == null: return
	var polys: Array = []
	# solid tiles, merged into runs along each row; the bottom row of a wall above open floor only blocks with its
	# lower part, so the face itself stays lit
	for y in m.h:
		var x := 0
		while x < m.w:
			if not _blocks(m, x, y):
				x += 1
				continue
			var x1 := x
			while x1 + 1 < m.w and _blocks(m, x1 + 1, y) and _open_below(m, x1 + 1, y) == _open_below(m, x, y): x1 += 1
			var top: float = y * 16.0 + (10.0 if _open_below(m, x, y) else 0.0)
			polys.append(Rect2(x * 16.0, top, (x1 - x + 1) * 16.0, y * 16.0 + 16.0 - top))
			x = x1 + 1
	# buildings: a strip along the front, a third of the way up from the ground
	for st in m.structures:
		var bx: float = int(st.x) * 16.0
		var by: float = (int(st.y) + int(st.h)) * 16.0
		polys.append(Rect2(bx + 2, by - 10, int(st.w) * 16.0 - 4, 8))
	# trees by their trunks, boulders and wrecks by their footprint
	for kk in m.objects:
		var o: Dictionary = m.objects[kk]
		if not TALL.has(str(o.type)): continue
		var ox: float = int(o.x) * 16.0
		var oy: float = int(o.y) * 16.0
		if o.type in ["tree", "pine", "cave_pine"]:
			polys.append(Rect2(ox + 3, oy + 8, 10, 6))
		else:
			polys.append(Rect2(ox + 2, oy + 6, int(o.get("w", 1)) * 16.0 - 4, int(o.get("h", 1)) * 16.0 - 8))
	for r in polys:
		var occ := LightOccluder2D.new()
		var poly := OccluderPolygon2D.new()
		poly.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		poly.cull_mode = OccluderPolygon2D.CULL_DISABLED
		occ.occluder = poly
		root.add_child(occ)

static func _blocks(m: GameMap, x: int, y: int) -> bool:
	var t := m.tile_at(x, y)
	return t != "water" and t != "void" and Art.tile_solid(t)

static func _open_below(m: GameMap, x: int, y: int) -> bool:
	return y + 1 < m.h and not _blocks(m, x, y + 1)

## The flashlight's beam: a soft cone opening to the right from the middle of the picture.
static var _beam: Texture2D
static func beam_texture() -> Texture2D:
	if _beam != null: return _beam
	var n := 256
	var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n / 2.0, n / 2.0)
	for y in n:
		for x in n:
			var d := Vector2(x, y) - c
			var r := d.length()
			var a := 0.0
			if r > 0.5:
				var ang := absf(d.angle())
				var edge := clampf((0.42 - ang) / 0.16, 0.0, 1.0)      # about 50 degrees wide, soft at the sides
				a = edge * clampf(1.0 - r / (n / 2.0), 0.0, 1.0)
			a = maxf(a, clampf(1.0 - r / 18.0, 0.0, 1.0) * 0.6)      # a little spill round the lamp itself
			im.set_pixel(x, y, Color(1, 1, 1, a))
	_beam = ImageTexture.create_from_image(im)
	return _beam
