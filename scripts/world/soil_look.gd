class_name SoilLook
extends RefCounted
## Roadmap 09 (Dec 21): farmland with depth. Tilled ground is drawn as one patch: furrows run straight through
## neighbouring tiles, the edges get a broken sunlit lip on the grass side (light from the top left) and a darker
## face of turned soil along the near (bottom) edge, outer corners are rounded. Wet soil darkens, deepest in the
## grooves, with a few glints. Raised beds get one wooden frame round the whole bed (LimeZu planter wood colours):
## brighter plank tops, a darker front face, corner joints. Ordinary soil never looks raised.
## Pictures are made once per shape and kept; which shape each tile has is worked out again only when the soil changes.
## Colours: LimeZu's dirt and planter wood (Modern Exteriors), drawn in code.

const DRY := {"base": "#9c6444", "groove": "#76462f", "ridge": "#b0744c", "clump": "#c48656", "clump_d": "#7e4c34",
	"lip": "#d49864", "face": "#6e4230", "face_d": "#4e2e24", "shade": "#86563a"}
const WOOD := {"out": "#3a3a50", "dark": "#a85f46", "mid": "#b5754d", "light": "#c78c59", "deep": "#7a4436", "nail": "#5e5051"}
const N := 1; const E := 2; const S := 4; const W := 8; const NE := 16; const SE := 32; const SW := 64; const NW := 128

static var _tex := {}
static var _masks := {}      # tile key -> [soil mask, bed edge mask]
static var _for = null       # the soil dictionary the masks belong to
static var _size := -1
static var _rev := -1
static var _season := ""
const DIRS := [[0, -1, 1], [1, 0, 2], [0, 1, 4], [-1, 0, 8], [1, -1, 16], [1, 1, 32], [-1, 1, 64], [-1, -1, 128]]

## Draws one soil tile (call where the old soil picture was drawn). kk is the tile's key, if the caller has it.
static func draw(ci: CanvasItem, m: GameMap, x: int, y: int, s: Dictionary, season: String, pos: Vector2, kk := "") -> void:
	if not is_same(_for, m.soil) or _size != m.soil.size() or _rev != m.soil_rev or _season != season:
		_for = m.soil; _size = m.soil.size(); _rev = m.soil_rev; _season = season
		_masks.clear()
	if kk == "": kk = GameMap.k(x, y)
	var e = _masks.get(kk)
	if e == null:
		e = _mask(m, x, y, kk)
		_masks[kk] = e
	var wet := int(s.get("w", 0)) == 1
	var t = e[3] if wet else e[2]
	if t == null:
		t = _tile(int(e[0]), int(e[1]), wet, season, int(Art.hash2(x, y, 61) * 4), x, y)
		e[3 if wet else 2] = t
	ci.draw_texture(t, pos)

## [soil mask, bed edge mask, dry picture, wet picture] for one tile.
static func _mask(m: GameMap, x: int, y: int, kk: String) -> Array:
	var me: Dictionary = m.soil.get(kk, {})
	var bed := _bed(me)
	var sm := 0
	var bm := 0
	for d in DIRS:
		var o = m.soil.get(GameMap.k(x + int(d[0]), y + int(d[1])))
		if o != null: sm |= int(d[2])
		if bed != "" and (o == null or _bed(o) != bed): bm |= int(d[2])
	return [sm, bm, null, null]

## Which bed a tile belongs to: its own id when it has one, or "" for ordinary soil. Older saves only say "raised",
## so their beds share one outer edge rather than guessing where one ended and the next began.
static func _bed(s: Dictionary) -> String:
	if not s.get("raised", false): return ""
	return str(s.get("bed", "old"))

static func _tile(sm: int, bm: int, wet: bool, season: String, v: int, x: int, y: int) -> ImageTexture:
	var key := "%d|%d|%s|%s|%d" % [sm, bm, wet, season, v]
	var t = _tex.get(key)
	if t != null: return t
	var im := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var c := {}
	for k in DRY: c[k] = _wet(Color(DRY[k])) if wet else Color(DRY[k])
	im.fill(c.base)
	# furrows: a groove every 4 rows with a lit ridge above it, broken here and there; the same rows on every tile
	for r in 4:
		var gy := r * 4 + 3
		for px in 16:
			var h := Art.hash2(px + v * 16, gy, 62)
			if h < 0.12: continue
			im.set_pixel(px, gy, c.groove)
			if h > 0.3: im.set_pixel(px, gy - 1, c.ridge)
	# a few stable clumps
	for i in 3:
		var cx := 2 + int(Art.hash2(v, i, 63) * 11)
		var cy := 1 + int(Art.hash2(i, v, 64) * 12)
		im.set_pixel(cx, cy, c.clump); im.set_pixel(cx + 1, cy, c.clump); im.set_pixel(cx, cy + 1, c.clump_d); im.set_pixel(cx + 1, cy + 1, c.clump_d)
	if wet and v % 2 == 0:      # now and then a glint where water sits in a groove
		for i in 1:
			var gx := 2 + int(Art.hash2(v, i, 65) * 12)
			var gy := int(Art.hash2(i, v, 66) * 4) * 4 + 3
			im.set_pixel(gx, gy, Color("#cfe3f0"))
	if season == "winter":
		for i in 4:
			im.set_pixel(1 + int(Art.hash2(v, i, 67) * 14), int(Art.hash2(i, v, 68) * 4) * 4 + 2, Color("#e6edf3"))
	# edges against the grass
	if not sm & N:
		for px in 16:
			if Art.hash2(px, v, 69) > 0.25: im.set_pixel(px, 0, c.lip)
			im.set_pixel(px, 1, c.shade)
	if not sm & W:
		for py in 16:
			if Art.hash2(v, py, 70) > 0.3: im.set_pixel(0, py, c.lip.darkened(0.08))
	if not sm & E:
		for py in 16: im.set_pixel(15, py, c.shade)
	if not sm & S:      # the near edge: a face of turned soil, lighter on its upper rim
		for px in 16:
			im.set_pixel(px, 13, c.ridge)
			im.set_pixel(px, 14, c.face)
			im.set_pixel(px, 15, c.face_d)
	# inside corners (a grass gap diagonal to the tile, like the middle of a ring round a sprinkler): carry the edge
	# round the corner so the gap gets the same lip and face as the outside
	if sm & S and sm & E and not sm & SE:
		im.set_pixel(15, 13, c.ridge); im.set_pixel(15, 14, c.face); im.set_pixel(15, 15, c.face_d)
		for py in range(10, 13): im.set_pixel(15, py, c.shade)
	if sm & S and sm & W and not sm & SW:
		im.set_pixel(0, 13, c.ridge); im.set_pixel(0, 14, c.face); im.set_pixel(0, 15, c.face_d)
		for py in range(10, 13): im.set_pixel(0, py, c.lip.darkened(0.08))
	if sm & N and sm & E and not sm & NE:
		im.set_pixel(15, 0, c.lip); im.set_pixel(15, 1, c.shade)
	if sm & N and sm & W and not sm & NW:
		im.set_pixel(0, 0, c.lip); im.set_pixel(0, 1, c.shade)
	# rounded outer corners (the grass shows through)
	var clear := Color(0, 0, 0, 0)
	if not sm & N and not sm & W: for p in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]: im.set_pixelv(p, clear)
	if not sm & N and not sm & E: for p in [Vector2i(15, 0), Vector2i(14, 0), Vector2i(15, 1)]: im.set_pixelv(p, clear)
	if not sm & S and not sm & W: for p in [Vector2i(0, 15), Vector2i(1, 15), Vector2i(0, 14)]: im.set_pixelv(p, clear)
	if not sm & S and not sm & E: for p in [Vector2i(15, 15), Vector2i(14, 15), Vector2i(15, 14)]: im.set_pixelv(p, clear)
	if bm & (N | E | S | W):
		_frame(im, bm)
	t = ImageTexture.create_from_image(im)
	_tex[key] = t
	return t

## The wooden frame of a raised bed on the sides that face out of it.
static func _frame(im: Image, bm: int) -> void:
	var wd := {}
	for k in WOOD: wd[k] = Color(WOOD[k])
	var plank := func(px: int, py: int, along: int) -> void:
		var g: Color = wd.light if (along / 5) % 2 == 0 else wd.mid
		if along % 5 == 4: g = wd.dark      # a joint between planks
		im.set_pixel(px, py, g)
	if bm & N:
		for px in 16:
			im.set_pixel(px, 0, wd.out); plank.call(px, 1, px); plank.call(px, 2, px + 2); im.set_pixel(px, 3, wd.deep)
	if bm & S:
		for px in 16:
			plank.call(px, 10, px); plank.call(px, 11, px + 2)
			im.set_pixel(px, 12, wd.dark); im.set_pixel(px, 13, wd.deep); im.set_pixel(px, 14, wd.deep.darkened(0.15)); im.set_pixel(px, 15, wd.out)
	if bm & W:
		for py in 16:
			if (bm & S and py >= 10) or (bm & N and py <= 3): continue
			im.set_pixel(0, py, wd.out); plank.call(1, py, py); plank.call(2, py, py + 2); im.set_pixel(3, py, wd.deep)
	if bm & E:
		for py in 16:
			if (bm & S and py >= 10) or (bm & N and py <= 3): continue
			im.set_pixel(15, py, wd.out); plank.call(14, py, py + 1); plank.call(13, py, py + 3); im.set_pixel(12, py, wd.deep)
	# corner joints: a darker block with a nail where two sides meet
	for corner in [[N | W, 1, 1], [N | E, 12, 1], [S | W, 1, 10], [S | E, 12, 10]]:
		if bm & int(corner[0]) == int(corner[0]):
			for dy in 3:
				for dx in 3: im.set_pixel(int(corner[1]) + dx, int(corner[2]) + dy, wd.dark)
			im.set_pixel(int(corner[1]) + 1, int(corner[2]) + 1, wd.nail)

static func _wet(c: Color) -> Color:
	return Color(c.r * 0.66, c.g * 0.64, c.b * 0.7, c.a)

## A small shadow under a crop, so it stands in the ground.
static func crop_shadow(ci: CanvasItem, x: int, y: int) -> void:
	ci.draw_rect(Rect2(x * 16 + 4, y * 16 + 13, 8, 2), Color(0, 0, 0, 0.18))
	ci.draw_rect(Rect2(x * 16 + 5, y * 16 + 15, 6, 1), Color(0, 0, 0, 0.1))
