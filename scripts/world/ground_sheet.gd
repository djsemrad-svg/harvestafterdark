extends RefCounted
## Roadmap 03b (Dec 13): the still parts of the outdoor ground (the tile, its street detail and its grass shading),
## stacked once into big sheets of 8 x 8 tiles. A frame then draws each tile from a sheet instead of switching
## between hundreds of small pictures. Sheets are built a little each frame, nearest the camera first, which also
## makes the pictures for ground you haven't walked to yet. A tile that isn't ready is drawn the old way.

const CHUNK := 8           # tiles along each side of one sheet
const PX := CHUNK * 16
const TYPES := ["grass", "dirt", "sand", "pave", "road"]
const BUDGET_US := 2000    # building time allowed each frame
const NEAR := 24.0         # pixels round the screen that are finished at once on arrival
const KEEP := 4            # maps whose sheets are kept

static var enabled := true

var _maps := {}            # map instance id -> {key, chunks: {chunk number: {tex, has}}}
var _work := {}            # the sheet being built: {sheet, c, img, has, i}
var _ready: Dictionary = {}    # the finished sheets for the map being drawn
var _cols := 1
var _at: GameMap = null    # where the last step was
var _at_season := ""

func _sheet(m: GameMap, season: String) -> Dictionary:
	var id := m.get_instance_id()
	var key := "%s|%d|%d" % [season, m.tile_rev, int(Art.detail)]
	var s: Dictionary = _maps.get(id, {})
	if s.is_empty() or s.key != key:
		if _maps.size() >= KEEP and not _maps.has(id): _maps.erase(_maps.keys()[0])
		s = {"key": key, "chunks": {}}
		_maps[id] = s
	return s

## Call before drawing a map's ground.
func begin(m: GameMap, season: String) -> void:
	_cols = int(ceil(m.w / float(CHUNK)))
	_ready = _sheet(m, season).chunks if enabled and m.outdoor and not m.mine else {}

## Draws the tile from its sheet. False when it isn't in one.
func draw_tile(ci: CanvasItem, x: int, y: int, pos: Vector2) -> bool:
	var c = _ready.get(int(y / CHUNK) * _cols + int(x / CHUNK))
	if c == null or c.has[(y % CHUNK) * CHUNK + x % CHUNK] == 0: return false
	ci.draw_texture_rect_region(c.tex, Rect2(pos, Vector2(16, 16)), Rect2((x % CHUNK) * 16, (y % CHUNK) * 16, 16, 16))
	return true

## Build for a couple of thousandths of a second. On arriving somewhere new (or in a new season) the ground on and
## around the screen is finished at once, a short pause, so no pictures have to be made while you walk.
func step(view: Node, m: GameMap, season: String, seen: Rect2) -> void:
	if not enabled or not m.outdoor or m.mine or m.backdrop != "": return
	var s := _sheet(m, season)
	var cols := int(ceil(m.w / float(CHUNK)))
	var rows := int(ceil(m.h / float(CHUNK)))
	var first: Array = []      # sheets that have to be ready before this returns
	if Game.screen == "game" and (not is_same(m, _at) or season != _at_season):
		_at = m
		_at_season = season
		var near := seen.grow(NEAR)
		for cy in range(clampi(int(near.position.y / PX), 0, rows - 1), clampi(int(near.end.y / PX), 0, rows - 1) + 1):
			for cx in range(clampi(int(near.position.x / PX), 0, cols - 1), clampi(int(near.end.x / PX), 0, cols - 1) + 1):
				if not s.chunks.has(cy * cols + cx): first.append(cy * cols + cx)
	var stop := Time.get_ticks_usec() + BUDGET_US
	while not first.is_empty() or Time.get_ticks_usec() < stop:
		if _work.is_empty() or not is_same(_work.sheet, s) or (not first.is_empty() and _work.c != first[0]):
			var best: int = first[0] if not first.is_empty() else _nearest(s, cols, rows, seen.get_center())
			if best < 0: return
			var has := PackedByteArray()
			has.resize(CHUNK * CHUNK)
			_work = {"sheet": s, "c": best, "img": Image.create(PX, PX, false, Image.FORMAT_RGBA8), "has": has, "i": 0}
		var i: int = _work.i
		_add(view, m, season, (int(_work.c) % cols) * CHUNK + i % CHUNK, int(int(_work.c) / cols) * CHUNK + int(i / CHUNK), i)
		_work.i = i + 1
		if _work.i >= CHUNK * CHUNK:
			s.chunks[_work.c] = {"tex": ImageTexture.create_from_image(_work.img), "has": _work.has}
			first.erase(_work.c)
			_work = {}

func _nearest(s: Dictionary, cols: int, rows: int, mid: Vector2) -> int:
	var best := -1
	var near := INF
	for c in cols * rows:
		if s.chunks.has(c): continue
		var d := mid.distance_squared_to(Vector2((c % cols + 0.5) * PX, (int(c / cols) + 0.5) * PX))
		if d < near:
			near = d
			best = c
	return best

## Dec 14 (Daniel's big farm lag): asking a picture for its pixels means fetching them back from the graphics card,
## which is slow on his computer, and the same few pictures were asked for thousands of times. Each is fetched once.
static var _images := {}      # texture -> its pixels, ready to stack

static func _remember(t: Texture2D, im: Image) -> void:
	if _images.size() >= 20000: _images.clear()
	_images[t] = im

## Make a ground picture and keep its pixels, so they never have to be fetched back.
static func keep(im: Image) -> ImageTexture:
	var t := ImageTexture.create_from_image(im)
	if im.get_format() == Image.FORMAT_RGBA8: _remember(t, im)
	return t

static func image_of(t: Texture2D) -> Image:
	var im = _images.get(t)
	if im != null: return im
	if t is AtlasTexture and t.atlas != null and t.margin == Rect2():
		im = image_of(t.atlas).get_region(Rect2i(t.region))
	else:
		im = t.get_image()
		if im.is_compressed() or im.get_format() != Image.FORMAT_RGBA8:
			im = im.duplicate()
			if im.is_compressed(): im.decompress()
			im.convert(Image.FORMAT_RGBA8)
	_remember(t, im)
	return im

func _add(view: Node, m: GameMap, season: String, x: int, y: int, i: int) -> void:
	if not m.in_bounds(x, y): return
	var t := m.tile_at(x, y)
	if not t in TYPES or not view._shore_case(m, x, y, t).is_empty(): return
	var layers: Array = [view._ground_base(m, t, x, y, season)]
	layers.append_array(view._ground_extras(m, t, x, y, season))
	var at := Vector2i((i % CHUNK) * 16, int(i / CHUNK) * 16)
	for n in layers.size():
		var im := image_of(layers[n] as Texture2D)
		if im.get_width() != 16 or im.get_height() != 16: return      # an odd-sized picture: draw it the old way
		if n == 0: _work.img.blit_rect(im, Rect2i(0, 0, 16, 16), at)
		else: _work.img.blend_rect(im, Rect2i(0, 0, 16, 16), at)
	_work.has[i] = 1
