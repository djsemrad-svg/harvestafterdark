extends Node
## Procedural pixel art. Every sprite is painted once into a small Image,
## outlined, turned into an ImageTexture and cached.
## To switch to hand-drawn art later, replace what these get_* functions return
## (for example load("res://assets/...png")) and nothing else needs to change.

const T := 16

var PAL := {
	"spring": {"g": ["#5aa54a", "#4f9a41", "#68b455", "#3f8a39"], "leaf": ["#2f7a30", "#3f9a3a", "#5ab84a", "#7cd060"], "flower": ["#f4e36b", "#f08fb8", "#ffffff", "#9ad0f0"], "dirt": ["#9b7650", "#8a6744", "#a8835b", "#7a5a3a"], "weed": ["#3f8a2f", "#62b04a"]},
	"summer": {"g": ["#3e9a3a", "#358c33", "#4aa846", "#2c7a2c"], "leaf": ["#1f5a24", "#2a7a2c", "#3a9a3a", "#5ab84a"], "flower": ["#f0c040", "#e86a40", "#ffffff"], "dirt": ["#9b7650", "#8a6744", "#a8835b", "#7a5a3a"], "weed": ["#2a7a2a", "#4a9a3a"]},
	"autumn": {"g": ["#9c9a45", "#8e8a3c", "#aaa553", "#7c7a33"], "leaf": ["#8a3a1a", "#c8642a", "#e0903a", "#f0c050"], "flower": ["#d87a3a", "#a05a8a"], "dirt": ["#9b7650", "#8a6744", "#a8835b", "#7a5a3a"], "weed": ["#a08a3a", "#c0a050"]},
	"winter": {"g": ["#e6edf3", "#d6e0ea", "#f6f9fc", "#c4d0dc"], "leaf": [], "flower": [], "dirt": ["#b8aa9a", "#a89888", "#cabcac", "#988878"], "weed": ["#a0b0b8", "#c8d4dc"]},
}
var WATER := {"normal": ["#3a7fc0", "#4a90d0", "#2f6aa8", "#b8e0f8"], "winter": ["#7fa8c8", "#9cc0dc", "#6a94b8", "#eef8fc"]}
var PINE := ["#163f2a", "#1f5a36", "#2e7a46", "#46985a"]

const TILE_TYPES := ["grass", "dirt", "road", "pave", "sand", "water", "floor", "wall", "walltop", "mfloor", "mwall", "cliff", "bridge", "void", "mfloor2", "mwall2",
	"floor_oak", "floor_tile", "floor_carpet", "floor_concrete", "floor_lab",
	"wall_paper", "wall_rose", "wall_panel", "wall_brick", "wall_concrete", "wall_lab",
	"mfloor3", "mwall3", "mfloor4", "mwall4", "mfloor5", "mwall5", "mfloor6", "mwall6",      # mine depth bands 21-100
	"yard1", "yard2", "yard3", "ypath1", "ypath2", "ypath3",      # Dec 13: the work yard
	"mfloor7", "mwall7"]      # Dec 21: the farm cave (LimeZu dirt floor, LimeZu cliff walls)
## Floor and wall styles for rooms (Districts.STYLES picks them per building).
const FLOOR_STYLES := ["floor", "floor_oak", "floor_tile", "floor_carpet", "floor_concrete", "floor_lab"]
const WALL_STYLES := ["wall", "wall_paper", "wall_rose", "wall_panel", "wall_brick", "wall_concrete", "wall_lab"]
var TID := {}
var TILE_PROPS := {
	"grass": {"till": true}, "dirt": {"till": true}, "road": {}, "pave": {}, "sand": {},
	"water": {"solid": true, "water": true}, "floor": {}, "wall": {"solid": true}, "walltop": {"solid": true},
	"mfloor": {}, "mwall": {"solid": true}, "cliff": {"solid": true}, "bridge": {}, "void": {"solid": true},
	"mfloor2": {}, "mwall2": {"solid": true},
	"mfloor3": {}, "mwall3": {"solid": true}, "mfloor4": {}, "mwall4": {"solid": true}, "mfloor5": {}, "mwall5": {"solid": true}, "mfloor6": {}, "mwall6": {"solid": true}, "mfloor7": {}, "mwall7": {"solid": true},
	"floor_oak": {}, "floor_tile": {}, "floor_carpet": {}, "floor_concrete": {}, "floor_lab": {},
	"wall_paper": {"solid": true}, "wall_rose": {"solid": true}, "wall_panel": {"solid": true}, "wall_brick": {"solid": true},
	"wall_concrete": {"solid": true}, "wall_lab": {"solid": true},
	"yard1": {}, "yard2": {}, "yard3": {}, "ypath1": {}, "ypath2": {}, "ypath3": {},      # Dec 13: the work yard (Yard)
}

const FONT := {
	"A": "010101111101101", "B": "110101110101110", "C": "011100100100011", "D": "110101101101110", "E": "111100110100111",
	"F": "111100110100100", "G": "011100101101011", "H": "101101111101101", "I": "111010010010111", "J": "001001001101010",
	"K": "101101110101101", "L": "100100100100111", "M": "101111111101101", "N": "110101101101101", "O": "010101101101010",
	"P": "110101110100100", "Q": "010101101110011", "R": "110101110101101", "S": "011100010001110", "T": "111010010010010",
	"U": "101101101101111", "V": "101101101101010", "W": "101101111111101", "X": "101101010101101", "Y": "101101010010010",
	"Z": "111001010100111", "0": "111101101101111", "1": "010110010010111", "2": "110001010100111", "3": "110001010001110",
	"4": "101101111001001", "5": "111100110001110", "6": "011100111101111", "7": "111001010010010", "8": "111101111101111",
	"9": "111101111001110", "+": "000010111010000", "-": "000000111000000", "!": "010010010000010", ".": "000000000000010",
	"'": "010010000000000", "&": "010101010101011", ":": "000010000010000", "?": "110001010000010", "/": "001001010100100", " ": "000000000000000",
}

var _col_cache := {}
var _tex := {}
## Detailed art preview (Settings): more shading on everything, plus a richer
## grass tile and oak tree. Switching clears the picture caches.
var detail := false

func set_detail(on: bool) -> void:
	if on == detail:
		return
	detail = on
	_tex.clear()
	_char_n = 0
	_obj.clear()
var light_texture: GradientTexture2D

func _init() -> void:
	for i in TILE_TYPES.size():
		TID[TILE_TYPES[i]] = i
	light_texture = GradientTexture2D.new()
	light_texture.width = 128
	light_texture.height = 128
	light_texture.fill = GradientTexture2D.FILL_RADIAL
	light_texture.fill_from = Vector2(0.5, 0.5)
	light_texture.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.5, Color(1, 1, 1, 0.55))
	light_texture.gradient = g

# ---------------------------------------------------------------- helpers
static func hash2(x: int, y: int, s: int) -> float:
	var h: int = (x * 374761393 + y * 668265263 + s * 2147483647) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return float(h % 100000) / 100000.0

func col(c) -> Color:
	if c is Color:
		return c
	if not _col_cache.has(c):
		_col_cache[c] = Color(c)
	return _col_cache[c]

func shade(c, amt: float) -> Color:
	var cc := col(c)
	return cc.darkened(-amt) if amt < 0 else cc.lightened(amt)

func img(w: int, h: int) -> Image:
	return Image.create_empty(w, h, false, Image.FORMAT_RGBA8)

func R(im: Image, x, y, w, h, c) -> void:
	var cc := col(c)
	var x0: int = max(0, int(x)); var y0: int = max(0, int(y))
	var x1: int = min(im.get_width(), int(x) + int(w)); var y1: int = min(im.get_height(), int(y) + int(h))
	if x1 <= x0 or y1 <= y0:
		return
	if cc.a >= 0.999:
		im.fill_rect(Rect2i(x0, y0, x1 - x0, y1 - y0), cc)
	else:
		for yy in range(y0, y1):
			for xx in range(x0, x1):
				im.set_pixel(xx, yy, im.get_pixel(xx, yy).blend(cc))

func P(im: Image, x, y, c) -> void:
	var xi := int(x); var yi := int(y)
	if xi < 0 or yi < 0 or xi >= im.get_width() or yi >= im.get_height():
		return
	var cc := col(c)
	if cc.a >= 0.999:
		im.set_pixel(xi, yi, cc)
	else:
		im.set_pixel(xi, yi, im.get_pixel(xi, yi).blend(cc))

func outline(im: Image, c = "#2a1d1d") -> Image:
	var w := im.get_width(); var h := im.get_height()
	var oc := col(c); oc.a = 0.78
	var src := im.duplicate()
	for y in h:
		for x in w:
			if src.get_pixel(x, y).a > 0.0:
				continue
			var n := false
			if x > 0 and src.get_pixel(x - 1, y).a > 0.4: n = true
			elif x < w - 1 and src.get_pixel(x + 1, y).a > 0.4: n = true
			elif y > 0 and src.get_pixel(x, y - 1).a > 0.4: n = true
			elif y < h - 1 and src.get_pixel(x, y + 1).a > 0.4: n = true
			if n:
				im.set_pixel(x, y, oc)
	return im

func shaded_mask(im: Image, w: int, h: int, in_mask: Callable, pal: Array, cx: float, cy: float, seed_v: int) -> void:
	for y in h:
		for x in w:
			if not in_mask.call(x, y):
				continue
			var n := hash2(x, y, seed_v) - 0.5
			var d := (x - cx) * 0.045 + (y - cy) * 0.055 + n * 0.7
			P(im, x, y, pal[3] if d < -0.35 else (pal[2] if d < 0.02 else (pal[1] if d < 0.38 else pal[0])))

func draw_text_px(im: Image, text: String, x: int, y: int, c, shadow = null) -> void:
	var cx := x
	for ch in text.to_upper():
		var glyph: String = FONT.get(ch, FONT["?"])
		for i in 15:
			if glyph[i] == "1":
				if shadow != null:
					P(im, cx + i % 3 + 1, y + i / 3 + 1, shadow)
				P(im, cx + i % 3, y + i / 3, c)
		cx += 4

static func text_px_width(text: String) -> int:
	return text.length() * 4 - 1

func to_tex(im: Image) -> ImageTexture:
	return ImageTexture.create_from_image(im)

## Dec 5: people pictures are kept until there are more than CHAR_CAP of them, then the people pictures are let go
## and rebuilt as needed. Townsfolk get new looks every day, so without a cap this grew day after day.
const CHAR_CAP := 4000
var _char_n := 0

func cached(k: String, maker: Callable) -> ImageTexture:
	if not _tex.has(k):
		if k.begins_with("ch|"):
			_char_n += 1
			if _char_n > CHAR_CAP: _drop_people()
		_tex[k] = to_tex(maker.call())
	return _tex[k]

func _drop_people() -> void:
	for kk in _tex.keys():
		if str(kk).begins_with("ch|"): _tex.erase(kk)
	_char_n = 1

# ---------------------------------------------------------------- tiles
func tile_solid(t: String) -> bool:
	return TILE_PROPS[t].get("solid", false)

func get_tile(type: String, season: String, v: int, frame: int = 0) -> ImageTexture:
	return cached("t|%s|%s|%d|%d" % [type, season, v, frame], func():
		var ot := tile_override(type, season, v)
		if ot != null: return ot
		if detail and type == "grass" and season != "winter": return _grass_hd(season, v)
		var im := _draw_tile(type, season, v, frame)
		if detail and not type in ["water", "walltop", "void"]: im = texture_pass(im, v)
		return im)

## Dec 12 (Daniel: "make the water edges smoother like in all the pictures", and the grass meeting the water with
## an earth bank: "It gives the world more dimension"): the edge of every pond, lake and river is worked out per pixel
## from the 3 x 3 tiles round it. Which tiles are water (pattern: 9 bits, row by row, 1 = water) is smoothed with a
## 13 x 13 box, so one-tile steps become diagonals and corners round off. Then, in LimeZu's colours (Modern Exteriors
## grass-and-water tiles): a dark outline round the land, and where land stands above the water an earth bank, a dark
## lip and lighter water (sand: wet sand and a line of foam instead). The picture is clear where it's open water, so
## draw the moving water first. base_type and v say which ground fills the land part.
const SHORE_BANK := ["6b5052", "b5754d", "a85f46", "22648d", "2a709b", "2987a6", "369ab0"]
const SHORE_TOP := ["3690ae", "369ab0"]
var _shore_box: PackedInt32Array
func shore_tile(pattern: int, base_type: String, season: String, v: int) -> ImageTexture:
	return cached("shr|%d|%s|%s|%d" % [pattern, base_type, season, v], func():
		var base: Image = get_tile(base_type, season, v, 0).get_image()
		base.convert(Image.FORMAT_RGBA8)
		# summed-area table over the 48 x 48 pixels of the 3 x 3 tiles
		var n := 48
		var sat := PackedInt32Array()
		sat.resize((n + 1) * (n + 1))
		for yy in n:
			var row := 0
			for xx in n:
				var bit := (pattern >> ((yy / 16) * 3 + (xx / 16))) & 1
				row += bit
				sat[(yy + 1) * (n + 1) + xx + 1] = sat[yy * (n + 1) + xx + 1] + row
		var wet := func(px: int, py: int) -> bool:      # px, py: pixels in the middle tile (may be -8..23)
			var cx := px + 16; var cy := py + 16
			var x0 := clampi(cx - 6, 0, n); var x1 := clampi(cx + 7, 0, n)
			var y0 := clampi(cy - 6, 0, n); var y1 := clampi(cy + 7, 0, n)
			var sm := sat[y1 * (n + 1) + x1] - sat[y0 * (n + 1) + x1] - sat[y1 * (n + 1) + x0] + sat[y0 * (n + 1) + x0]
			return sm * 2 > (x1 - x0) * (y1 - y0)
		var m := {}      # the smoothed water mask, a margin of 8 round the tile
		for py in range(-8, 24):
			for px in range(-8, 24):
				m[Vector2i(px, py)] = wet.call(px, py)
		var sand := base_type == "sand"
		var snow := season == "winter"
		var out := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		for py in 16:
			for px in 16:
				var here: bool = m[Vector2i(px, py)]
				var g := base.get_pixel(px, py)
				if not here:
					var edge := false
					for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
						if m[Vector2i(px + d.x, py + d.y)]: edge = true
					var near2 := false
					for d in [Vector2i(0, 2), Vector2i(0, -2), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
						if m[Vector2i(px + d.x, py + d.y)]: near2 = true
					if edge: out.set_pixel(px, py, Color(g.r * 0.82, g.g * 0.78, g.b * 0.72) if sand else (Color(g.r * 0.62, g.g * 0.68, g.b * 0.78) if snow else Color("34555d")))
					elif near2: out.set_pixel(px, py, Color(g.r * 0.9, g.g * 0.88, g.b * 0.84) if sand else Color(g.r * 0.8, g.g * 0.8, g.b * 0.82))
					else: out.set_pixel(px, py, g)
					continue
				# water: an earth bank and a dark lip under land that stands above it
				var k_up := 0
				for k in range(1, 8):
					if not m.get(Vector2i(px, py - k), true): k_up = k; break
				if k_up > 0:
					if sand:
						if k_up <= 2: out.set_pixel(px, py, Color(g.r * (0.78 - 0.06 * k_up), g.g * (0.74 - 0.06 * k_up), g.b * (0.68 - 0.05 * k_up)))
						elif k_up == 3: out.set_pixel(px, py, Color("cfe9ea"))
						elif k_up == 4: out.set_pixel(px, py, Color("7cc8cf"))
					else:
						out.set_pixel(px, py, Color(SHORE_BANK[k_up - 1]))
					continue
				var k_dn := 0
				for k in range(1, 3):
					if not m.get(Vector2i(px, py + k), true): k_dn = k; break
				var side: bool = not m[Vector2i(px - 1, py)] or not m[Vector2i(px + 1, py)]
				if k_dn > 0: out.set_pixel(px, py, Color(SHORE_TOP[k_dn - 1]))
				elif side: out.set_pixel(px, py, Color("369ab0"))
		return out)

## Dec 12, 17:22 (Daniel: "Why are all the paths and road like this? So straight ... make the dirt more detailed and
## varied, and the edges more natural and curved"): where dirt (or sand) meets grass, the edge is worked out per pixel
## like the shoreline: the 3 x 3 tiles round it (pattern: 9 bits, 1 = dirt) are smoothed with a 13 x 13 box so corners
## round off, then a smooth noise field in world pixels bends the line, so long edges meander instead of running
## ruler-straight. Along the edge, as in LimeZu's terrains: grass tufts
## reaching over the dirt, a dark rim, then the dirt. In winter the "grass" is the snowy ground, so the tufts are snow.
## Opaque: draw it instead of the tile.
## noise: 22 x 22 values (-1..1) of a smooth noise field in world pixels, for this tile and 3 pixels round it
## (WorldView._dirt_noise), so the edge bends the same way on both sides of every tile line. Not cached here: each
## tile's picture is its own (WorldView keeps them per map).
func dirt_tile(pattern: int, fill: String, base_type: String, season: String, v: int, noise: PackedFloat32Array, wv: int) -> ImageTexture:
	return (func():
		var base: Image = get_tile(base_type, season, v % 4, 0).get_image()
		base.convert(Image.FORMAT_RGBA8)
		# Dec 12, 19:45: sand has four tiles (a fifth fell back to a pale square on the riverbank), dirt eight
		var dirt: Image = get_tile(fill, season, (v + wv) % (4 if fill == "sand" else 8), 0).get_image()
		dirt.convert(Image.FORMAT_RGBA8)
		var n := 48
		var sat := PackedInt32Array()
		sat.resize((n + 1) * (n + 1))
		for yy in n:
			var row := 0
			for xx in n:
				row += (pattern >> ((yy / 16) * 3 + (xx / 16))) & 1
				sat[(yy + 1) * (n + 1) + xx + 1] = sat[yy * (n + 1) + xx + 1] + row
		var amp := 0.36
		# the mask with a margin of 3 round the tile (34 x 34, index (py + 3) * 22 + px + 3 for -3..18)
		var M := PackedByteArray()
		M.resize(22 * 22)
		for py in range(-3, 19):
			for px in range(-3, 19):
				var cx := px + 16; var cy := py + 16
				var x0 := clampi(cx - 6, 0, n); var x1 := clampi(cx + 7, 0, n)
				var y0 := clampi(cy - 6, 0, n); var y1 := clampi(cy + 7, 0, n)
				var sm := sat[y1 * (n + 1) + x1] - sat[y0 * (n + 1) + x1] - sat[y1 * (n + 1) + x0] + sat[y0 * (n + 1) + x0]
				var f := float(sm) / float((x1 - x0) * (y1 - y0)) + amp * noise[(py + 3) * 22 + px + 3]
				M[(py + 3) * 22 + px + 3] = 1 if f > 0.5 else 0
		var sand := fill == "sand"
		var out := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		for py in 16:
			for px in 16:
				if M[(py + 3) * 22 + px + 3] == 0:
					out.set_pixel(px, py, base.get_pixel(px, py))
					continue
				# how far this dirt pixel is from the grass (1 = touching, up to 3)
				var dist := 4
				for d in range(1, 4):
					var hit := false
					for oy in range(-d, d + 1):
						for ox in range(-d, d + 1):
							if maxi(absi(ox), absi(oy)) != d: continue
							if M[(py + oy + 3) * 22 + px + ox + 3] == 0: hit = true
					if hit: dist = d; break
				var c := dirt.get_pixel(px, py)
				var h := hash2(px * 7 + wv * 31, py * 13 + pattern, 41)
				if dist == 1:
					if h < 0.5: c = base.get_pixel(px, py).darkened(0.12)      # a tuft reaching over the dirt
					elif sand: c = Color(c.r * 0.88, c.g * 0.84, c.b * 0.78)
					else: c = Color(c.r * 0.62, c.g * 0.5, c.b * 0.52)          # LimeZu's dark red-brown rim
				elif dist == 2:
					if h < 0.16: c = base.get_pixel(px, py).darkened(0.22)
					elif sand: c = Color(c.r * 0.94, c.g * 0.92, c.b * 0.88)
					else: c = Color(c.r * 0.8, c.g * 0.7, c.b * 0.66)
				elif dist == 3 and not sand:
					c = Color(c.r * 0.93, c.g * 0.9, c.b * 0.88)
				out.set_pixel(px, py, c)
		return preload("res://scripts/world/ground_sheet.gd").keep(out)).call()

## Dec 12, 14:21 (Daniel: "the grass looks pretty uniform everywhere. I love the patches of sand/dirt"): soft darker
## and lighter patches over the grass and the odd rounded patch of bare ground, laid over one grass tile. shade and
## bare are the four corner values (nw, ne, sw, se; 0-9 each) of two slow noise fields (WorldView._grass_detail);
## inside the tile they're blended, so patches run smoothly from tile to tile. Edges are dithered like LimeZu's.
## bare_type: the ground that shows through (dirt, or sand near the sea). Clear where nothing changes.
func grass_detail(shade: int, bare: int, season: String, bare_type: String) -> ImageTexture:
	return cached("gd|%d|%d|%s|%s" % [shade, bare, season, bare_type], func():
		var out := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		var sv := [float(shade / 1000), float(shade / 100 % 10), float(shade / 10 % 10), float(shade % 10)]
		var bv := [float(bare / 1000), float(bare / 100 % 10), float(bare / 10 % 10), float(bare % 10)]
		var dirt: Image = get_tile(bare_type, season, 0, 0).get_image()
		dirt.convert(Image.FORMAT_RGBA8)
		var snow := season == "winter"
		var dark := Color(0.08, 0.19, 0.11, 0.3) if not snow else Color(0.5, 0.6, 0.75, 0.16)
		var light := Color(0.9, 1.0, 0.55, 0.11) if not snow else Color(1, 1, 1, 0.12)
		for py in 16:
			for px in 16:
				var fx := (px + 0.5) / 16.0; var fy := (py + 0.5) / 16.0
				var s_: float = (sv[0] * (1 - fx) + sv[1] * fx) * (1 - fy) + (sv[2] * (1 - fx) + sv[3] * fx) * fy
				var b_: float = (bv[0] * (1 - fx) + bv[1] * fx) * (1 - fy) + (bv[2] * (1 - fx) + bv[3] * fx) * fy
				var chk := (px + py) % 2 == 0
				if not snow and (b_ > 7.4 or (b_ > 7.0 and chk)):
					var dc := dirt.get_pixel(px, py)
					var rim := b_ < 7.7
					out.set_pixel(px, py, Color(dc.r * (0.86 if rim else 1.0), dc.g * (0.84 if rim else 1.0), dc.b * (0.8 if rim else 1.0), 1.0))
				elif s_ > 6.2 or (s_ > 5.8 and chk):
					out.set_pixel(px, py, dark)
				elif s_ < 2.6 or (s_ < 3.0 and chk):
					out.set_pixel(px, py, light)
		return out)

## Detailed grass: soft light and dark patches, clumps of blades with bright tips.
func _grass_hd(season: String, v: int) -> Image:
	var x := img(16, 16)
	var g: Array = (PAL.get(season, PAL.spring) as Dictionary).g
	R(x, 0, 0, 16, 16, g[0])
	# soft patches of darker and lighter grass with dithered edges, so tiles blend
	var blobs := [[int(hash2(v, 1, 31) * 16), int(hash2(v, 2, 31) * 16), 4.5, g[1]], [int(hash2(v, 3, 31) * 16), int(hash2(v, 4, 31) * 16), 3.5, g[2]]]
	for yy in 16:
		for xx in 16:
			for bl in blobs:
				var ddx: float = min(abs(xx - bl[0]), 16 - abs(xx - bl[0])); var ddy: float = min(abs(yy - bl[1]), 16 - abs(yy - bl[1]))
				var d := sqrt(ddx * ddx + ddy * ddy)
				if d < bl[2] - 1.0 or (d < bl[2] + 0.5 and (xx + yy) % 2 == 0):
					P(x, xx, yy, bl[3])
	for i in 8:
		P(x, int(hash2(i, v, 3) * 16), int(hash2(i, v, 7) * 16), g[1 + i % 2])
	# tufts: a dark base, a mid blade and a bright tip, with a one-pixel shadow
	var tip := shade(g[2], 0.18)
	for i in 4:
		var px := 2 + int(hash2(i, v, 11) * 11); var py := 4 + int(hash2(i, v, 13) * 10)
		P(x, px - 1, py + 1, g[3].darkened(0.1) if g[3] is Color else col(g[3]).darkened(0.1))
		P(x, px, py, g[3]); P(x, px + 1, py - 1, g[3]); P(x, px + 2, py, g[3])
		P(x, px + 1, py - 2, g[2]); P(x, px - 1, py - 1, g[2]); P(x, px + 3, py - 1, g[2])
		P(x, px + 1, py - 3, tip); P(x, px - 1, py - 2, tip)
	if season == "spring" and v == 3:
		P(x, 4, 5, PAL.spring.flower[0]); P(x, 11, 10, PAL.spring.flower[1]); P(x, 7, 12, PAL.spring.flower[2])
	if season == "summer" and v == 3:
		P(x, 9, 4, PAL.summer.flower[0]); P(x, 3, 11, PAL.summer.flower[2])
	if season == "autumn" and v >= 2:
		P(x, 5, 6, "#c8642a"); P(x, 12, 12, "#e0903a"); P(x, 9, 3, "#d87a3a")
	return x

## Detailed oak: overlapping leaf clumps, each lit from the top left, over a shaded trunk with roots.
func _oak_hd(season: String, v: int) -> Image:
	var x := img(32, 48)
	var leaf: Array = (PAL.get(season, PAL.spring) as Dictionary).leaf
	R(x, 13, 26, 6, 19, "#6a4a2e"); R(x, 13, 26, 2, 19, "#8a6a44"); R(x, 17, 26, 2, 19, "#4e3620")
	for i in 6: P(x, 15 + i % 2, 29 + i * 3, "#4e3620")
	R(x, 10, 44, 4, 2, "#6a4a2e"); R(x, 18, 44, 5, 2, "#4e3620"); R(x, 9, 45, 2, 1, "#6a4a2e"); R(x, 22, 45, 2, 1, "#4e3620")
	if v % 2 == 0: R(x, 13, 38, 2, 3, "#5a7a3a")    # a bit of moss
	# back clumps first, front ones over them; each is lit from the top left
	var clumps := [[16, 7, 6.5], [9, 12, 6.0], [23, 12, 6.0], [16, 14, 7.5], [6, 20, 5.5], [26, 20, 5.5], [11, 22, 7.0], [21, 22, 7.0], [16, 25, 6.5]]
	var ramp := [shade(leaf[3], 0.16), leaf[3], leaf[2], leaf[1], leaf[0], col(leaf[0]).darkened(0.25)]
	for yy in 34:
		for xx in 32:
			var hit := -1
			var tone := 0.0
			for ci in clumps.size():
				var c: Array = clumps[ci]
				var dx: float = xx - c[0]; var dy: float = yy - c[1]
				var r: float = c[2]
				var dist := sqrt(dx * dx + dy * dy) / r
				if dist < 1.0:
					hit = ci
					tone = (dx * 0.8 + dy) / r + (yy - 6) * 0.03 + (hash2(xx, yy, v + 61) - 0.5) * 0.18
					if dist > 0.82 and dy > 0: tone += 0.6          # a dark rim under each clump
			if hit >= 0:
				P(x, xx, yy, ramp[clampi(int(round(tone * 1.5 + 2.0)), 0, 5)])
	for i in 14:
		var a := hash2(i, v, 71) * TAU
		var px := 16 + int(cos(a) * (12 + hash2(i, v, 73) * 3)); var py := 16 + int(sin(a) * (13 + hash2(i, v, 75) * 3))
		if px > 0 and px < 31 and py > 0 and py < 34 and x.get_pixel(px, py).a == 0: P(x, px, py, leaf[1])
	if season == "spring" and v % 2 == 0:
		for i in 7:
			var fx := 6 + int(hash2(i, v, 2) * 20); var fy := 5 + int(hash2(i, v, 3) * 22)
			if x.get_pixel(fx, fy).a > 0: P(x, fx, fy, (PAL.spring.flower as Array)[1])
	return x

## A light texture pass for flat tiles: sparse light and dark speckles.
func texture_pass(src: Image, v: int) -> Image:
	var im: Image = src.duplicate()
	for yy in im.get_height():
		for xx in im.get_width():
			var c := src.get_pixel(xx, yy)
			var n := hash2(xx, yy, 83 + v)
			if n < 0.08: im.set_pixel(xx, yy, c.darkened(0.06))
			elif n > 0.93: im.set_pixel(xx, yy, c.lightened(0.06))
	return im

## The shading pass for sprites: light from the top left on every edge, shadow
## on the bottom right, and a little texture on flat areas. Outlines stay put.
func shade_pass(src: Image, strength := 1.0) -> Image:
	var im: Image = src.duplicate()
	var w = im.get_width(); var h = im.get_height()
	var edge := func(px, py): return px < 0 or py < 0 or px >= w or py >= h or src.get_pixel(px, py).a < 0.5 or src.get_pixel(px, py).get_luminance() < 0.12
	for yy in h:
		for xx in w:
			var c := src.get_pixel(xx, yy)
			if c.a < 0.5 or c.get_luminance() < 0.12:
				continue
			var f := 0.0
			if edge.call(xx, yy - 1): f += 0.16
			if edge.call(xx - 1, yy): f += 0.07
			if edge.call(xx, yy + 1): f -= 0.15
			if edge.call(xx + 1, yy): f -= 0.07
			if f == 0.0:
				var n := hash2(xx, yy, 91)
				if n < 0.07: f = -0.06
				elif n > 0.94: f = 0.06
			f *= strength
			if f > 0: im.set_pixel(xx, yy, c.lightened(f))
			elif f < 0: im.set_pixel(xx, yy, c.darkened(-f))
	return im

func _draw_tile(type: String, season: String, v: int, frame: int) -> Image:
	var x := img(16, 16)
	var pal: Dictionary = PAL.get(season, PAL.spring)
	var s := v * 97 + 13
	match type:
		"grass":
			R(x, 0, 0, 16, 16, pal.g[0])
			for i in 10:
				var px := int(hash2(i, v, 3) * 16); var py := int(hash2(i, v, 7) * 16)
				P(x, px, py, pal.g[1 + i % 2])
			if season != "winter":
				# little blade tufts: a dark "v" with a bright tip, the classic farm-game grass
				for i in 4:
					var px := 1 + int(hash2(i, v, 11) * 12); var py := 3 + int(hash2(i, v, 13) * 12)
					P(x, px, py, pal.g[3]); P(x, px + 1, py - 1, pal.g[3]); P(x, px + 2, py, pal.g[3])
					P(x, px + 1, py - 2, pal.g[2]); P(x, px - 1, py - 1, pal.g[1])
			else:
				for i in 5:
					P(x, int(hash2(i, v, 11) * 16), int(hash2(i, v, 13) * 16), pal.g[3])
			if season == "spring" and v == 3:
				P(x, 4, 5, pal.flower[0]); P(x, 11, 10, pal.flower[1]); P(x, 7, 12, pal.flower[2])
			if season == "summer" and v == 3:
				P(x, 9, 4, pal.flower[0]); P(x, 3, 11, pal.flower[2])
			if season == "autumn" and v >= 2:
				P(x, 5, 6, "#c8642a"); P(x, 12, 12, "#e0903a")
		"dirt":
			R(x, 0, 0, 16, 16, pal.dirt[0])
			for i in 9:
				P(x, int(hash2(i, s, 1) * 16), int(hash2(i, s, 2) * 16), pal.dirt[1 + i % 3])
			if season == "winter":
				for i in 10:
					P(x, int(hash2(i, s, 9) * 16), int(hash2(i, s, 8) * 16), "#eef3f8")
		"road":
			R(x, 0, 0, 16, 16, "#55555c")
			for i in 10:
				P(x, int(hash2(i, s, 1) * 16), int(hash2(i, s, 2) * 16), "#4a4a50" if i % 2 else "#606068")
			if v == 1:
				for i in 7:
					P(x, 3 + i, 6 + i % 2, "#3a3a40")
			if v == 2:
				P(x, 10, 3, pal.g[2]); P(x, 10, 2, pal.g[1]); P(x, 11, 3, pal.g[1])
			if season == "winter" and v >= 2:
				R(x, 1, 10, 6, 3, "#e6edf3")
		"pave":
			R(x, 0, 0, 16, 16, "#9a958a"); R(x, 0, 15, 16, 1, "#847e72"); R(x, 15, 0, 1, 16, "#847e72")
			R(x, 7, 0, 1, 8, "#8e897e"); R(x, 0, 7, 16, 1, "#8e897e")
			if v == 2:
				P(x, 4, 3, "#7a7468"); P(x, 5, 4, "#7a7468"); P(x, 6, 4, "#7a7468")
			if season == "winter" and v == 1:
				R(x, 2, 2, 5, 3, "#eef3f8")
		"sand":
			R(x, 0, 0, 16, 16, "#e0e4e8" if season == "winter" else "#d8c890")
			for i in 8:
				P(x, int(hash2(i, s, 1) * 16), int(hash2(i, s, 2) * 16), "#cad2da" if season == "winter" else "#c8b47a")
		"water":
			var w: Array = WATER.winter if season == "winter" else WATER.normal
			R(x, 0, 0, 16, 16, w[0])
			for i in 6:
				P(x, int(hash2(i, s, 4) * 16), int(hash2(i, s, 5) * 16), w[2])
			for i in 2:
				var wx := (int(hash2(i, v, 6) * 12) + frame * 2) % 14
				var wy := int(hash2(i, v, 8) * 14)
				R(x, wx, wy, 3, 1, w[1])
			if (v + frame) % 4 == 0:
				P(x, 3 + v * 3, 4 + frame, w[3])
		"floor":
			R(x, 0, 0, 16, 16, "#8a6a48")
			for r in 4:
				R(x, 0, r * 4 + 3, 16, 1, "#6e5236")
				R(x, (r * 7 + v * 5) % 16, r * 4, 1, 3, "#76583a")
			P(x, 5 + v, 1 + v * 2, "#9a7a56")
		"wall":
			R(x, 0, 0, 16, 16, "#b8a888")
			for i in range(0, 16, 4):
				R(x, i, 0, 1, 13, "#ac9c7c")
			R(x, 0, 13, 16, 3, "#5a4636"); R(x, 0, 13, 16, 1, "#6e5644")
			if v == 2:
				P(x, 6, 5, "#9a8a6a"); P(x, 7, 6, "#9a8a6a"); P(x, 7, 7, "#9a8a6a"); P(x, 8, 8, "#9a8a6a")
		"walltop":
			R(x, 0, 0, 16, 16, "#3a2e26"); R(x, 0, 14, 16, 2, "#4a3c30")
		"floor_oak":
			R(x, 0, 0, 16, 16, "#b08a5a")
			for r in 4:
				R(x, 0, r * 4 + 3, 16, 1, "#94703f")
				R(x, (r * 5 + v * 3) % 16, r * 4, 1, 3, "#9c7a4a")
				P(x, (r * 9 + v * 7) % 16, r * 4 + 1, "#c49e6c")
		"floor_tile":
			R(x, 0, 0, 16, 16, "#d8d4c8")
			R(x, 0, 0, 8, 8, "#a8a49a"); R(x, 8, 8, 8, 8, "#a8a49a")
			R(x, 0, 15, 16, 1, "#8a867c"); R(x, 15, 0, 1, 16, "#8a867c")
			if v == 2: P(x, 3, 11, "#7a766c"); P(x, 4, 12, "#7a766c")    # a scuff
		"floor_carpet":
			R(x, 0, 0, 16, 16, "#6a3a3a")
			for i in 4:
				P(x, 2 + i * 4, 2 + (i % 2) * 8, "#8a5242"); P(x, 4 + i * 4, 6 + (i % 2) * 8, "#5a3030")
			if v == 1: R(x, 5, 9, 4, 2, "#5a3030")    # a worn patch
		"floor_concrete":
			R(x, 0, 0, 16, 16, "#8a8a86")
			for i in 8:
				P(x, int(hash2(i, s, 1) * 16), int(hash2(i, s, 2) * 16), "#7a7a76" if i % 2 else "#969690")
			if v == 3:
				for i in 6: P(x, 3 + i, 8 + i % 2, "#6a6a66")    # a crack
		"floor_lab":
			R(x, 0, 0, 16, 16, "#e4e8e8")
			R(x, 0, 7, 16, 1, "#c8d0d0"); R(x, 7, 0, 1, 16, "#c8d0d0"); R(x, 0, 15, 16, 1, "#c8d0d0"); R(x, 15, 0, 1, 16, "#c8d0d0")
			if v == 2: R(x, 9, 9, 4, 3, "#a8c8a0")    # an old stain
		"wall_paper", "wall_rose":
			var paper := "#8aa890" if type == "wall_paper" else "#c8a0a0"
			R(x, 0, 0, 16, 16, paper)
			if type == "wall_paper":
				for i in range(1, 16, 4): R(x, i, 0, 2, 13, shade(paper, -0.1))
			else:
				for i in 4: P(x, 2 + i * 4, 3 + (i % 2) * 5, "#e8c8c8"); P(x, 3 + i * 4, 4 + (i % 2) * 5, "#a87070")
			R(x, 0, 11, 16, 2, "#e8e0d0")                              # chair rail
			R(x, 0, 13, 16, 3, "#5a4636"); R(x, 0, 13, 16, 1, "#6e5644")
			if v == 2: R(x, 10, 2, 3, 6, shade(paper, 0.15))           # a peeled strip
		"wall_panel":
			R(x, 0, 0, 16, 16, "#7a5a3a")
			for i in range(0, 16, 4): R(x, i, 0, 1, 13, "#6a4a2e")
			R(x, 0, 6, 16, 1, "#8a6a48"); R(x, 0, 13, 16, 3, "#4a3220"); R(x, 0, 13, 16, 1, "#5a4028")
		"wall_brick":
			R(x, 0, 0, 16, 16, "#9a5a42")
			for r in 4:
				R(x, 0, r * 4 + 3, 16, 1, "#7a4a38")
				for c in 2: R(x, (c * 8 + (4 if r % 2 else 0)) % 16, r * 4, 1, 3, "#7a4a38")
			R(x, 0, 13, 16, 3, "#4a3a32")
			if v == 1: P(x, 5, 5, "#b06a52"); P(x, 12, 9, "#b06a52")
		"wall_concrete":
			R(x, 0, 0, 16, 16, "#9a9a96"); R(x, 0, 6, 16, 1, "#8a8a86")
			for i in 5: P(x, int(hash2(i, s, 3) * 16), int(hash2(i, s, 4) * 12), "#86867f")
			R(x, 0, 13, 16, 3, "#5a5a56")
			if v == 3: R(x, 0, 8, 16, 2, "#c8a020")                    # a hazard stripe
		"wall_lab":
			R(x, 0, 0, 16, 16, "#d8e0e0")
			for r in 3: R(x, 0, r * 4 + 3, 16, 1, "#c0cccc")
			R(x, 7, 0, 1, 13, "#c0cccc")
			R(x, 0, 13, 16, 3, "#6a7a80")
		"mfloor", "mfloor2", "mfloor3", "mfloor4", "mfloor5", "mfloor6", "mfloor7":
			var deep := type != "mfloor"
			R(x, 0, 0, 16, 16, "#4a4654" if deep else "#6a5a4a")
			for i in 10:
				var c2 = ("#35313c" if i % 2 else "#565262") if deep else ("#5e4e40" if i % 2 else "#7a6a58")
				P(x, int(hash2(i, s, 1) * 16), int(hash2(i, s, 2) * 16), c2)
		"mwall", "mwall2", "mwall3", "mwall4", "mwall5", "mwall6", "mwall7":
			var p4: Array = ["#1e1b24", "#2a2632", "#3a3644", "#4a4656"] if type != "mwall" else ["#2a221c", "#3a3028", "#4e4236", "#62543e"]
			R(x, 0, 0, 16, 16, p4[1])
			for i in 18:
				P(x, int(hash2(i, s, 1) * 16), int(hash2(i, s, 2) * 16), p4[i % 4])
			R(x, 0, 15, 16, 1, p4[0])
		"cliff":
			R(x, 0, 0, 16, 16, "#7a7068"); R(x, 0, 4, 16, 1, "#5a524c"); R(x, 0, 10, 16, 1, "#5a524c")
			for i in 8:
				P(x, int(hash2(i, s, 1) * 16), int(hash2(i, s, 2) * 16), "#948a80" if i % 2 else "#665e56")
			if season == "winter":
				R(x, 0, 0, 16, 2, "#eef3f8"); P(x, 3, 2, "#eef3f8"); P(x, 11, 2, "#eef3f8")
		"bridge":
			R(x, 0, 0, 16, 16, "#8a6a48")
			for i in range(0, 16, 4):
				R(x, 0, i + 3, 16, 1, "#6e5236")
			R(x, 0, 0, 2, 16, "#5a4430"); R(x, 14, 0, 2, 16, "#5a4430")
			if season == "winter":
				R(x, 3, 5, 4, 2, "#eef3f8")
		_:
			R(x, 0, 0, 16, 16, "#0c0a0a")
	return x

func get_soil(wet: bool, season: String) -> ImageTexture:
	return cached("soil|%s|%s" % [wet, season], func():
		var ov: Texture2D = override("tiles/soil_%s.png" % ("wet" if wet else "dry"))
		if ov != null:
			var oi: Image = ov.get_image().duplicate()
			if oi.is_compressed(): oi.decompress()
			oi.convert(Image.FORMAT_RGBA8)
			if season == "winter":
				oi.set_pixel(3, 3, Color("#e6edf3")); oi.set_pixel(12, 9, Color("#e6edf3"))
			return oi
		var x := img(16, 16)
		var b: Array = ["#4a3220", "#3a2616", "#5a3e28"] if wet else ["#6e4c2e", "#5a3e24", "#82603e"]
		R(x, 0, 0, 16, 16, b[0])
		for r in 4:
			R(x, 1, r * 4 + 2, 14, 1, b[1]); R(x, 2, r * 4 + 1, 12, 1, b[2])
		R(x, 0, 0, 16, 1, b[1]); R(x, 0, 0, 1, 16, b[1])
		if season == "winter":
			P(x, 3, 3, "#e6edf3"); P(x, 12, 9, "#e6edf3")
		return x)

# ---------------------------------------------------------------- objects
## Returns {"tex": ImageTexture, "ox": int, "oy": int} (offset from the tile's top-left corner)
var _obj := {}
func get_obj(o: Dictionary, season: String, frame: int = 0, nb: int = 0) -> Dictionary:
	var t: String = o.type
	var v: int = int(o.get("v", 0))
	var k := "%s|%s|%d" % [t, season, v]
	if t == "forage": k += "|" + str(o.get("item", ""))
	if t == "ore_rock": k += "|" + str(o.get("ore", ""))
	if t in ["rock", "ore_rock", "geode_rock"]: k += "|" + str(o.get("palette", "field"))
	if t in ["torch_post", "furnace", "crystal"]: k += "|%d" % (frame % 4)
	if t == "window": k += "|%d" % (1 if frame > 0 else 0)
	k += obj_state_key(o, nb, frame)
	var jo := joined_override(o, nb)
	if not jo.is_empty():
		return jo
	var ov := obj_override(o, season)
	if not ov.is_empty():
		return ov
	if not _obj.has(k):
		var r := _draw_obj(o, season, frame, nb)
		if detail:
			if t == "tree" and season != "winter":
				r = [outline(_oak_hd(season, v), "#1e1a14"), -8, -32]
			else:
				r[0] = shade_pass(r[0])
		_obj[k] = {"tex": to_tex(r[0]), "ox": r[1], "oy": r[2]}
	return _obj[k]

func rock_pal(p) -> Array:
	if p == "upper": return ["#4a4038", "#6a5a4a", "#8a7a64", "#a89880"]
	if p == "ancient": return ["#5a4028", "#8a6a44", "#b08a5a", "#d0ae7a"]
	if p == "living": return ["#1e3a2a", "#2e5a3e", "#4a7a56", "#6a9a6e"]
	if p == "crumbling": return ["#3e3226", "#5e4e3a", "#7e6a50", "#9e8a6a"]
	if p == "pristine": return ["#4a5260", "#6a7484", "#8e98a8", "#b8c2d0"]
	if p == "lower": return ["#38343e", "#4e4a58", "#686474", "#8a8698"]
	return ["#5a5a5e", "#7a7a80", "#9a9aa0", "#bcbcc2"]

func _draw_obj(o: Dictionary, season: String, frame: int, nb: int) -> Array:
	var t: String = o.type
	var dd: Dictionary = Data.obj_defs.get(t, {})
	if dd.get("generic", false) or t == "fruit_tree":
		return _draw_generic(o, dd, season, frame)
	if dd.get("district_art", false):
		return DistrictArt.draw(self, o, season, frame)
	if dd.get("barrier", false) or dd.get("turret", false) or dd.has("power") or dd.has("power_source") or dd.get("machine", false) or dd.has("sprinkler") or dd.has("bomb") or t in ["ammo_bench", "armory_bench", "oil_lantern"]:
		return _draw_defense(o, season, frame, nb)
	var v: int = int(o.get("v", 0))
	var pal: Dictionary = PAL.get(season, PAL.spring)
	var x := img(16, 16)
	match t:
		"tree":
			x = img(32, 48)
			R(x, 13, 28, 6, 20, "#6a4a2e"); R(x, 17, 28, 2, 20, "#4e3620"); R(x, 11, 45, 2, 3, "#6a4a2e"); R(x, 19, 45, 2, 3, "#4e3620")
			if season == "winter":
				for br in [[15, 28, -1, -1, 10], [17, 26, 1, -1, 9], [16, 22, 0, -1, 10], [14, 20, -1, -1, 6], [18, 18, 1, -1, 6]]:
					for i in br[4]:
						R(x, br[0] + br[2] * i, br[1] + br[3] * i, 2, 1, "#5a3e26")
						if i % 3 == 0:
							P(x, br[0] + br[2] * i, br[1] + br[3] * i - 1, "#f4f8fc")
			else:
				var mask := func(px, py):
					return (px - 16) * (px - 16) + (py - 14) * (py - 14) < 121 or (px - 9) * (px - 9) + (py - 22) * (py - 22) < 56 \
						or (px - 23) * (px - 23) + (py - 22) * (py - 22) < 56 or (px - 16) * (px - 16) + (py - 25) * (py - 25) < 64
				shaded_mask(x, 32, 34, mask, pal.leaf, 16, 18, v + 5)
				if season == "spring" and v % 2 == 0:
					for i in 7:
						var px := 7 + int(hash2(i, v, 2) * 18); var py := 6 + int(hash2(i, v, 3) * 20)
						if mask.call(px, py): P(x, px, py, pal.flower[1])
				if season == "summer" and v == 1:
					for i in 5:
						var px := 8 + int(hash2(i, v, 4) * 16); var py := 8 + int(hash2(i, v, 5) * 18)
						if mask.call(px, py): P(x, px, py, "#e8503a")
			return [outline(x, "#1e1a14"), -8, -32]
		"pine":
			x = img(32, 48)
			R(x, 14, 36, 4, 12, "#5a3e26"); R(x, 16, 36, 2, 12, "#432c1a")
			var tiers := [[4, 14, 4], [12, 24, 7], [20, 32, 10], [28, 40, 12]]
			var mask := func(px, py):
				for tr in tiers:
					if py >= tr[0] and py <= tr[1]:
						var f := float(py - tr[0]) / float(tr[1] - tr[0])
						if abs(px - 16) <= 2 + tr[2] * f:
							return true
				return false
			shaded_mask(x, 32, 42, mask, PINE, 14, 20, v + 9)
			if season == "winter":
				for tr in tiers:
					R(x, 15, tr[0], 2, 1, "#f4f8fc")
					for i in range(0, tr[2], 2):
						P(x, 16 - i, tr[0] + int(i * 0.9) + 2, "#f4f8fc"); P(x, 16 + i, tr[0] + int(i * 0.9) + 2, "#e6eef6")
			return [outline(x, "#0f1a12"), -8, -32]
		"stump", "big_stump":
			if t == "big_stump":
				R(x, 1, 6, 14, 9, "#6a4a2e"); R(x, 11, 6, 4, 9, "#4e3620"); R(x, 0, 13, 3, 2, "#6a4a2e"); R(x, 13, 13, 3, 2, "#4e3620")
				R(x, 2, 4, 12, 4, "#b08a5a"); R(x, 4, 5, 8, 2, "#8a6a40"); R(x, 6, 5, 4, 1, "#b08a5a")
			else:
				R(x, 4, 8, 8, 6, "#6a4a2e"); R(x, 9, 8, 3, 6, "#4e3620"); R(x, 4, 7, 8, 2, "#b08a5a"); R(x, 6, 7, 4, 1, "#8a6a40")
			if season == "winter":
				R(x, 4, 3 if t == "big_stump" else 6, 8, 1, "#f4f8fc")
			return [outline(x, "#1e1a14"), 0, 0]
		"rock", "ore_rock", "geode_rock", "boulder", "rubble":
			var rp: Array
			if t == "boulder": rp = ["#4a4a4e", "#66666c", "#84848a", "#a4a4aa"]
			elif t == "rubble": rp = ["#4a4038", "#6a5a4a", "#7e6e5a", "#9a8a74"]
			else: rp = rock_pal(o.get("palette", "field"))
			var big := t == "boulder" or t == "rubble"
			var mask: Callable
			if big: mask = func(px, py): return pow(px - 8, 2) / 56.0 + pow(py - 9, 2) / 42.0 < 1.0
			else: mask = func(px, py): return pow(px - 8, 2) / 30.0 + pow(py - 10, 2) / 20.0 < 1.0
			shaded_mask(x, 16, 16, mask, rp, 8, 9, v + 21)
			if t == "ore_rock":
				var ore: String = o.get("ore", "copper_ore")
				var od: Array
				if ore == "coal": od = ["#141414", "#2a2a2a"]
				elif ore == "iron_ore": od = ["#d8b0a0", "#a87a6a"]
				elif ore == "copper_ore": od = [Data.metals.copper.c, Data.metals.copper.c2]
				else:
					var ic: Dictionary = Data.items.get(ore, {}).get("icon", {})
					od = [ic.get("c", "#ffffff"), ic.get("c2", "#888888")]
				for pt in [[5, 8], [9, 7], [7, 11], [11, 10], [4, 11]]:
					P(x, pt[0], pt[1], od[0]); P(x, pt[0] + 1, pt[1], od[1])
			if t == "geode_rock":
				for a in 6: P(x, 5 + a, 9 + a % 2, "#c8b8a0")
				P(x, 7, 10, "#9a6ad0"); P(x, 9, 10, "#9a6ad0")
			if t == "boulder":
				R(x, 6, 5, 1, 4, "#3a3a3e"); R(x, 7, 8, 3, 1, "#3a3a3e"); R(x, 10, 9, 1, 3, "#3a3a3e")
			if season == "winter" and not o.has("palette"):
				R(x, 5, 3 if big else 6, 6, 1, "#f4f8fc")
			return [outline(x, "#1a1616"), 0, 0]
		"weeds":
			for b in [[4, 9, 5], [6, 7, 7], [8, 8, 6], [10, 10, 4], [12, 9, 5], [7, 11, 3]]:
				R(x, b[0] + v % 2, b[1], 1, b[2], pal.weed[0]); P(x, b[0] + v % 2, b[1], pal.weed[1])
		"twig":
			for i in 9: P(x, 3 + i, 9 + i / 3 - v % 2, "#6a4a2e")
			for i in 5: P(x, 7 + i, 12 - i, "#7a5a3a")
			P(x, 9, 9, "#4e3620")
		"dig_spot":
			for b in [[4, 8], [8, 6], [11, 10]]:
				P(x, b[0], b[1], "#4e3620"); P(x, b[0] + 1, b[1] - 1, "#6a4a2e"); P(x, b[0] + 1, b[1] + 1, "#4e3620"); P(x, b[0] + 2, b[1], "#6a4a2e")
		"dead_crop":
			R(x, 7, 6, 1, 8, "#7a6a4a"); P(x, 6, 7, "#7a6a4a"); P(x, 5, 8, "#8a7a5a"); P(x, 8, 9, "#7a6a4a"); P(x, 9, 10, "#8a7a5a")
		"forage":
			R(x, 4, 12, 8, 2, Color(0, 0, 0, 0.25))
			var ic := icon_image(str(o.get("item", "")), 0)
			ic.resize(12, 12, Image.INTERPOLATE_NEAREST)
			x.blend_rect(ic, Rect2i(0, 0, 12, 12), Vector2i(2, 0))
		"chest":
			R(x, 2, 4, 12, 10, "#8a5a2e"); R(x, 2, 4, 12, 4, "#a06a36"); R(x, 2, 8, 12, 1, "#5e3c1e")
			R(x, 4, 4, 1, 10, "#4a4a52"); R(x, 11, 4, 1, 10, "#4a4a52"); R(x, 7, 7, 2, 3, "#d8b040")
			return [outline(x, "#1e1410"), 0, -2]
		"torch_post":
			x = img(16, 24)
			R(x, 7, 8, 2, 16, "#6a4a2e"); R(x, 5, 7, 6, 2, "#4a4a52")
			var f := frame % 4
			R(x, 6, 3 + f % 2, 4, 4 - f % 2, "#f08a2a"); R(x, 7, 2 + (1 if f == 2 else 0), 2, 4, "#f8e070")
			return [x, 0, -8]
		"stone_path":
			R(x, 1, 1, 6, 6, "#8a8a90"); R(x, 9, 2, 6, 5, "#7e7e86"); R(x, 2, 9, 5, 6, "#7e7e86"); R(x, 9, 9, 6, 6, "#8a8a90")
			P(x, 2, 2, "#a4a4aa"); P(x, 10, 10, "#a4a4aa")
		"shipping_box":
			R(x, 1, 4, 14, 11, "#9a6a3a"); R(x, 1, 7, 14, 1, "#6e4a26"); R(x, 1, 11, 14, 1, "#6e4a26")
			R(x, 0, 2, 16, 3, "#b07c46"); R(x, 0, 4, 16, 1, "#6e4a26")
			R(x, 6, 8, 4, 2, "#e8e0c0"); P(x, 5, 9, "#e8e0c0"); P(x, 10, 8, "#e8e0c0")
			return [outline(x, "#1e1410"), 0, -2]
		"bed":
			x = img(16, 32)
			R(x, 1, 0, 14, 4, "#6a4a2e"); R(x, 1, 4, 14, 26, "#7a5636"); R(x, 2, 4, 12, 24, "#e8e0d0")
			R(x, 3, 5, 10, 5, "#f4f0e6"); R(x, 2, 11, 12, 17, "#6a8a5a"); R(x, 2, 11, 12, 2, "#7e9e6e")
			R(x, 9, 18, 4, 4, "#8a6a4a"); P(x, 10, 19, "#6a4a2e"); R(x, 1, 28, 14, 4, "#5a3e24")
			return [outline(x, "#1e1410"), 0, 0]
		"fridge":
			x = img(16, 26)
			R(x, 1, 0, 14, 25, "#dcdcd4"); R(x, 12, 0, 3, 25, "#c0c0b6"); R(x, 1, 9, 14, 1, "#a0a098")
			R(x, 3, 3, 1, 4, "#8a8a84"); R(x, 3, 12, 1, 6, "#8a8a84"); R(x, 9, 20, 3, 2, "#b07a4a")
			return [outline(x, "#22201c"), 0, -10]
		"stove":
			x = img(16, 20)
			R(x, 1, 2, 14, 17, "#3a3a40"); R(x, 1, 2, 14, 4, "#4e4e56"); R(x, 3, 3, 3, 2, "#1a1a1a"); R(x, 10, 3, 3, 2, "#1a1a1a")
			R(x, 3, 9, 10, 7, "#26262c"); R(x, 4, 12, 8, 2, "#c85a2a"); P(x, 13, 7, "#c0504d")
			return [outline(x, "#121214"), 0, -4]
		"sink":
			R(x, 0, 3, 16, 12, "#a08a6a"); R(x, 0, 3, 16, 3, "#bca684"); R(x, 3, 4, 10, 2, "#9ab0c0"); R(x, 7, 1, 2, 3, "#8a8a90")
			return [outline(x, "#22201c"), 0, -2]
		"table":
			R(x, 1, 3, 14, 7, "#8a5a32"); R(x, 1, 3, 14, 2, "#a06e40"); R(x, 2, 10, 2, 5, "#5e3c1e"); R(x, 12, 10, 2, 5, "#5e3c1e"); R(x, 5, 1, 3, 3, "#e8e0d0")
			return [outline(x, "#1e1410"), 0, 0]
		"chair":
			R(x, 4, 2, 8, 6, "#7a5030"); R(x, 4, 8, 8, 3, "#8a6038"); R(x, 4, 11, 2, 4, "#5e3c1e"); R(x, 10, 11, 2, 4, "#5e3c1e")
			return [outline(x, "#1e1410"), 0, 0]
		"lamp":
			x = img(16, 26)
			R(x, 4, 23, 8, 3, "#3a3a40"); R(x, 7, 8, 2, 15, "#4a4a52"); R(x, 3, 1, 10, 8, "#e8d8a0"); R(x, 3, 7, 10, 2, "#c8b880")
			return [outline(x, "#22201c"), 0, -10]
		"mirror":
			R(x, 4, 1, 8, 12, "#8a6a40"); R(x, 5, 2, 6, 10, "#b8d0e0"); P(x, 6, 3, "#ffffff"); P(x, 7, 4, "#e8f4fc"); P(x, 9, 9, "#8aa8c0")
		"window":
			var night := frame > 0
			R(x, 2, 2, 12, 10, "#6e5644"); R(x, 3, 3, 10, 8, "#1e2a4a" if night else "#9cc8e8"); R(x, 7, 3, 1, 8, "#6e5644"); R(x, 3, 6, 10, 1, "#6e5644")
			if not night: P(x, 4, 4, "#e8f4fc")
		"rug":
			R(x, 0, 0, 16, 16, "#8a3a3a"); R(x, 1, 1, 14, 14, "#9a4a42"); R(x, 3, 3, 10, 10, "#8a3a3a")
			for i in range(4, 12, 3): P(x, i, 7, "#d8b070")
		"counter":
			R(x, 0, 2, 16, 13, "#6e5236"); R(x, 0, 2, 16, 4, "#a8825a"); R(x, 0, 6, 16, 1, "#5a4430"); R(x, 2, 9, 12, 4, "#5e4630")
			return [x, 0, -2]
		"shelf":
			x = img(16, 22)
			R(x, 0, 0, 16, 22, "#6e5236"); R(x, 1, 1, 14, 20, "#4e3a26")
			var goods := ["#c0504d", "#3f6fb5", "#d9a43a", "#3f8f4f", "#e4e4e4"]
			for sh in 3:
				R(x, 1, 7 + sh * 7, 14, 1, "#8a6a48")
				for i in 4: R(x, 2 + i * 3, 3 + sh * 7, 2, 4, goods[(i + sh + v) % 5])
			return [x, 0, -6]
		"anvil":
			R(x, 5, 10, 6, 5, "#6a4a2e"); R(x, 2, 5, 12, 3, "#3e3e46"); R(x, 4, 8, 8, 2, "#2e2e34"); R(x, 0, 5, 3, 2, "#3e3e46"); R(x, 3, 5, 9, 1, "#5a5a64")
			return [outline(x, "#121214"), 0, 0]
		"furnace":
			x = img(16, 24)
			R(x, 1, 2, 14, 22, "#7a6a62")
			for r in 6: R(x, 1, 2 + r * 4, 14, 1, "#625650")
			R(x, 4, 12, 8, 8, "#2a1a12")
			var f := frame % 4
			R(x, 5, 15 + f % 2, 6, 5 - f % 2, "#e86a2a"); R(x, 6, 17, 4, 3, "#f8c840"); R(x, 5, 0, 6, 3, "#5a4e48")
			return [outline(x, "#121214"), 0, -8]
		"pump":
			R(x, 6, 3, 4, 11, "#4a5a6a"); R(x, 6, 3, 4, 1, "#6a7a8a"); R(x, 10, 4, 4, 1, "#4a5a6a"); R(x, 13, 4, 1, 3, "#4a5a6a")
			R(x, 3, 6, 3, 2, "#4a5a6a"); R(x, 2, 12, 12, 3, "#7a5a3a"); R(x, 3, 12, 10, 1, "#5a8ab0")
			return [outline(x, "#121418"), 0, -2]
		"notice_board":
			x = img(16, 22)
			R(x, 2, 10, 2, 12, "#5e3c1e"); R(x, 12, 10, 2, 12, "#5e3c1e"); R(x, 0, 2, 16, 11, "#8a6a40"); R(x, 1, 3, 14, 9, "#a8825a")
			R(x, 2, 4, 5, 4, "#e8e0c0"); R(x, 8, 5, 5, 5, "#f0e8d0"); R(x, 3, 9, 4, 2, "#e8e0c0"); P(x, 4, 4, "#c0504d"); P(x, 10, 5, "#c0504d")
			return [outline(x, "#1e1410"), 0, -6]
		"lamp_post":
			x = img(16, 34)
			R(x, 7, 6, 2, 26, "#3a3a40"); R(x, 5, 31, 6, 3, "#2a2a30"); R(x, 4, 1, 8, 6, "#2a2a30"); R(x, 5, 2, 6, 4, "#f0e0a0")
			return [outline(x, "#121214"), 0, -18]
		"car_wreck":
			x = img(32, 20)
			R(x, 1, 8, 30, 9, "#8a5a3a"); R(x, 6, 2, 18, 7, "#7a4e32"); R(x, 8, 3, 6, 5, "#2a3038"); R(x, 16, 3, 6, 5, "#2a3038")
			P(x, 10, 4, "#5a6878"); R(x, 1, 13, 30, 1, "#6a4430"); R(x, 4, 16, 5, 4, "#2a2a2a"); R(x, 23, 16, 5, 4, "#2a2a2a")
			for i in 6: P(x, 3 + int(hash2(i, 3, 3) * 26), 9 + int(hash2(i, 5, 5) * 7), "#a87048")
			if season != "winter":
				R(x, 27, 6, 1, 3, pal.weed[0]); R(x, 28, 5, 1, 4, pal.weed[1]); R(x, 2, 6, 1, 3, pal.weed[0])
			else:
				R(x, 6, 1, 18, 2, "#f4f8fc")
			return [outline(x, "#1a1410"), 0, -4]
		"barrel":
			R(x, 3, 2, 10, 13, "#7a5a3a"); R(x, 3, 4, 10, 1, "#4a4a52"); R(x, 3, 11, 10, 1, "#4a4a52"); R(x, 4, 2, 8, 2, "#5e4630")
			return [outline(x, "#1e1410"), 0, -2]
		"crate":
			R(x, 2, 3, 12, 12, "#9a7a4a"); R(x, 2, 3, 12, 1, "#b8946a")
			for i in 10:
				P(x, 3 + i, 4 + i, "#6e5232"); P(x, 12 - i, 4 + i, "#6e5232")
			return [outline(x, "#1e1410"), 0, -2]
		"supply_crate":
			var opened: bool = DistrictArt.searched(o)
			R(x, 1, 5, 14, 10, "#4a5a3a"); R(x, 1, 5, 14, 1, "#6a7a4a"); R(x, 1, 9, 14, 1, "#3a4a2a")
			R(x, 6, 7, 4, 4, "#e8e0c8"); R(x, 7, 7, 2, 4, "#c83a2a"); R(x, 6, 8, 4, 2, "#c83a2a")
			if opened: R(x, 1, 3, 14, 2, "#3a4a2a")
			else: R(x, 1, 4, 14, 1, "#2a3420")
			return [outline(x, "#121410"), 0, -2]
		"bench":
			R(x, 0, 5, 16, 3, "#8a6a40"); R(x, 0, 9, 16, 3, "#9a7a50"); R(x, 1, 12, 2, 3, "#4a4a52"); R(x, 13, 12, 2, 3, "#4a4a52")
			return [outline(x, "#1e1410"), 0, 0]
		"sign":
			R(x, 7, 8, 2, 8, "#5e3c1e"); R(x, 1, 2, 14, 7, "#a8825a"); R(x, 1, 2, 14, 1, "#c8a47a"); R(x, 3, 4, 10, 1, "#5a4430"); R(x, 3, 6, 7, 1, "#5a4430")
			return [outline(x, "#1e1410"), 0, 0]
		"sandbags":
			for j in 3:
				R(x, j * 5, 10, 6, 5, "#c8b484"); R(x, j * 5, 10, 6, 1, "#ddc99a"); R(x, j * 5, 14, 6, 1, "#9a8a64"); P(x, j * 5 + 1, 12, "#9a8a64")
			for j in 2:
				R(x, 2 + j * 6, 5, 7, 5, "#d0bc8c"); R(x, 2 + j * 6, 5, 7, 1, "#e4d2a4"); R(x, 2 + j * 6, 9, 7, 1, "#9a8a64")
			R(x, 5, 1, 6, 4, "#c8b484"); R(x, 5, 1, 6, 1, "#ddc99a")
			return [outline(x, "#2a2214"), 0, 0]
		"barricade":
			# spiked log barricade
			x = img(16, 20)
			for i in 12:
				R(x, 1 + i, 4 + i, 2, 2, "#7a5432"); R(x, 13 - i, 4 + i, 2, 2, "#8a6038")
			R(x, 0, 11, 16, 3, "#6a4a2a"); R(x, 0, 11, 16, 1, "#8a6a40")
			for tp in [[0, 3], [14, 3], [0, 16], [14, 16]]: R(x, tp[0], tp[1], 2, 2, "#d8c098")
			R(x, 2, 13, 12, 1, "#4a4a50")
			return [outline(x, "#1e1410"), 0, -4]
		"tire_stack":
			for j in 3:
				var ty := 11 - j * 4
				R(x, 2, ty, 12, 4, "#2a2a2c"); R(x, 2, ty, 12, 1, "#4a4a4e"); R(x, 6, ty + 1, 4, 2, "#151516")
			if season != "winter": R(x, 13, 9, 1, 6, pal.weed[1]); R(x, 1, 11, 1, 4, pal.weed[0])
			return [outline(x, "#0e0e10"), 0, -2]
		"suitcase":
			R(x, 2, 7, 12, 8, "#7a4a2a"); R(x, 2, 7, 12, 1, "#9a6a3a"); R(x, 6, 5, 4, 2, "#3a2a1a"); R(x, 2, 10, 12, 1, "#5a3a1e")
			P(x, 4, 10, "#c8a040"); P(x, 11, 10, "#c8a040")
			R(x, 13, 13, 3, 2, "#e8e0d0")
			if season != "winter": P(x, 1, 13, pal.weed[0]); P(x, 1, 12, pal.weed[1])
			return [outline(x, "#1e1410"), 0, 0]
		"toppled_sign":
			R(x, 0, 12, 12, 2, "#8a8a90"); R(x, 0, 12, 12, 1, "#a8a8b0")
			var cx := 11
			for dy in range(-4, 5):
				var w = 4 - abs(dy)
				R(x, cx - w, 9 + dy, w * 2 + 1, 1, "#d8a828")
			R(x, cx - 1, 7, 3, 4, "#3a2a1a")
			R(x, 3, 13, 1, 2, "#6a6a70")
			if season != "winter": R(x, 5, 9, 1, 4, pal.weed[0]); R(x, 6, 10, 1, 3, pal.weed[1])
			return [outline(x, "#1a1410"), 0, 0]
		"road_crack":
			for i in 7:
				P(x, 2 + i * 2, 6 + int(sin(i * 1.3) * 2), "#1e1e22"); P(x, 3 + i * 2, 6 + int(sin(i * 1.3 + 0.5) * 2), "#1e1e22")
			for i in 4:
				P(x, 5 + i, 9 + i, "#1e1e22")
			if season != "winter":
				R(x, 6, 5, 1, 2, pal.weed[1]); R(x, 7, 4, 1, 3, pal.weed[0]); R(x, 11, 7, 1, 2, pal.weed[1])
			return [x, 0, 0]
		"hay_hopper":
			x = img(16, 24)
			R(x, 2, 2, 12, 14, "#8a6a40"); R(x, 2, 2, 12, 1, "#a8865a"); R(x, 3, 3, 10, 6, "#e0c070")
			for i in 5: P(x, 4 + i * 2, 4 + i % 2, "#c8a050")
			R(x, 4, 16, 8, 6, "#6e5232"); R(x, 5, 17, 6, 3, "#e0c070")
			return [outline(x, "#1e1410"), 0, -8]
		"nest_box":
			R(x, 1, 5, 14, 10, "#8a6a40"); R(x, 1, 5, 14, 1, "#a8865a"); R(x, 3, 8, 10, 5, "#e0c070")
			for i in 4: P(x, 4 + i * 2, 8, "#c8a050")
			return [outline(x, "#1e1410"), 0, -2]
		"water_trough":
			R(x, 1, 7, 14, 7, "#7a7a84"); R(x, 1, 7, 14, 1, "#9a9aa4"); R(x, 2, 8, 12, 3, "#5aa0d8"); P(x, 4, 8, "#c8e8f8")
			return [outline(x, "#121214"), 0, 0]
		"hay_bale":
			R(x, 1, 4, 14, 11, "#e0c070"); R(x, 1, 4, 14, 2, "#f0d890"); R(x, 1, 13, 14, 2, "#c8a050")
			R(x, 5, 4, 1, 11, "#a8803a"); R(x, 10, 4, 1, 11, "#a8803a")
			for i in 6: P(x, 2 + i * 2, 8 + i % 3, "#c8a050")
			return [outline(x, "#2a1e0a"), 0, -1]
		"animal_product":
			var ic := icon_image(o.get("item", "egg"), 0)
			var small := ic.duplicate()
			small.resize(12, 12, Image.INTERPOLATE_NEAREST)
			x.blit_rect(small, Rect2i(0, 0, 12, 12), Vector2i(2, 3))
			return [x, 0, 0]
		"ladder_down":
			R(x, 2, 2, 12, 12, "#0e0a08"); R(x, 4, 2, 2, 12, "#8a6a40"); R(x, 10, 2, 2, 12, "#8a6a40")
			for r in range(3, 14, 3): R(x, 4, r, 8, 1, "#a8825a")
		"ladder_up":
			x = img(16, 28)
			R(x, 4, 0, 2, 28, "#8a6a40"); R(x, 10, 0, 2, 28, "#8a6a40")
			for r in range(2, 28, 4): R(x, 4, r, 8, 1, "#a8825a")
			return [x, 0, -12]
		"mine_lift":
			x = img(16, 28)
			R(x, 7, 0, 2, 10, "#2a2a30"); R(x, 1, 9, 14, 18, "#5a5a62"); R(x, 2, 10, 12, 16, "#2a2a30")
			for i in range(3, 14, 3): R(x, i, 10, 1, 16, "#5a5a62")
			R(x, 1, 17, 14, 1, "#7a7a84")
			return [outline(x, "#121214"), 0, -12]
		"crystal":
			var f := frame % 4
			R(x, 6, 4, 3, 10, "#4a90c0"); R(x, 9, 7, 3, 7, "#6ab0e0"); R(x, 3, 8, 3, 6, "#6ab0e0"); P(x, 7, 5 + f, "#e8fcff")
	return [x, 0, 0]

# ---------------------------------------------------------------- crops
func get_crop(crop_id: String, stage: int) -> Dictionary:
	var k := "crop|%s|%d" % [crop_id, stage]
	if not _obj.has(k):
		# growth stages from the packs: 16 px wide, standing on the bottom of the tile
		var ct := override("crops/%s_%d.png" % [crop_id, stage])
		if ct != null:
			_obj[k] = {"tex": ct, "ox": 0, "oy": 16 - ct.get_height()}
			return _obj[k]
		var cr: Dictionary = Data.crops[crop_id]
		var tall: bool = cr.shape == "tall" or cr.shape == "vine"
		var x := img(16, 28 if tall else 16)
		var oy := 12 if tall else 0
		var g1 := "#3f8a2f"; var g2 := "#62b04a"; var g3 := "#2a6a22"
		if stage == 0:
			P(x, 5, oy + 9, "#3a2616"); P(x, 9, oy + 8, "#3a2616"); P(x, 7, oy + 11, "#3a2616")
		elif stage == 1:
			R(x, 7, oy + 8, 1, 4, g1); P(x, 6, oy + 8, g2); P(x, 8, oy + 7, g2)
		else:
			var grown := stage >= 3
			var ripe := stage == 4
			var c = cr.color
			match cr.shape:
				"root", "leafy":
					var hh := 4 if stage == 2 else 6
					for i in range(-2, 3):
						R(x, 7 + i * 2, oy + 12 - hh + abs(i), 1, hh - abs(i), g1 if i % 2 else g2)
					if cr.shape == "leafy" and grown:
						R(x, 4, oy + 7, 8, 6, c if ripe else g2); R(x, 5, oy + 8, 6, 4, shade(c, 0.25) if ripe else col(g1))
					elif ripe:
						R(x, 5, oy + 11, 6, 3, c); P(x, 6, oy + 11, shade(c, 0.3))
				"bush":
					var r := 3 if stage == 2 else 5
					for yy in range(-r, r + 1):
						for xx in range(-r, r + 1):
							if xx * xx + yy * yy <= r * r:
								P(x, 8 + xx, oy + 9 + yy, g1 if hash2(xx, yy, 3) > 0.5 else g2)
					R(x, 7, oy + 12, 2, 3, g3)
					if ripe:
						for fp in [[5, 7], [10, 8], [7, 11], [9, 5]]:
							R(x, fp[0], oy + fp[1], 2, 2, c); P(x, fp[0], oy + fp[1], shade(c, 0.35))
				"tall":
					var hh := 12 if stage == 2 else 22
					R(x, 7, 28 - hh - 2, 2, hh, g1)
					for i in range(0, hh, 4):
						R(x, 4, 28 - hh + i, 3, 1, g2); R(x, 9, 28 - hh + i + 2, 3, 1, g2)
					if ripe:
						R(x, 9, 10, 3, 6, c); P(x, 10, 9, "#e8e0a0"); R(x, 9, 10, 1, 6, shade(c, -0.2))
				"vine":
					var top := 6 if grown else 16
					R(x, 3, 28 - (24 if grown else 14), 1, 22 if grown else 12, "#8a6a40"); R(x, 12, 28 - (24 if grown else 14), 1, 22 if grown else 12, "#8a6a40")
					for yy in range(top, 26):
						P(x, 4 + (yy * 3) % 8, yy, g1); P(x, 5 + (yy * 5) % 7, yy, g2)
					if ripe:
						for fp in [[5, 10], [9, 14], [6, 18], [10, 21]]:
							R(x, fp[0], fp[1], 1, 3, c); P(x, fp[0] + 1, fp[1] + 1, shade(c, -0.2))
				"big":
					for i in 5:
						R(x, 3 + i * 2, oy + 10 - (i % 2) * 2, 2, 3, g1 if i % 2 else g2)
					if grown: R(x, 2, oy + 8, 12, 2, g1)
					if ripe:
						for yy in range(-4, 5):
							for xx in range(-6, 7):
								if (xx * xx) / 36.0 + (yy * yy) / 16.0 <= 1.0:
									P(x, 8 + xx, oy + 10 + yy, shade(c, -0.15) if (xx + 7) % 4 == 0 else col(c))
						P(x, 6, oy + 8, shade(c, 0.4)); R(x, 8, oy + 5, 1, 2, "#5a4430")
		_obj[k] = {"tex": to_tex(outline(x, "#16200e")), "ox": 0, "oy": -oy}
	return _obj[k]


# ================================================================ art overrides
# Any PNG in res://art/ replaces the generated art for that thing (see tools/art_map.py).
const ART_DIR := "res://art/"
var _ov := {}

func override(path: String) -> Texture2D:
	if _ov.has(path):
		return _ov[path]
	var full := ART_DIR + path
	var tex: Texture2D = null
	if ResourceLoader.exists(full):
		tex = load(full)
	elif FileAccess.file_exists(full):
		var im := Image.load_from_file(ProjectSettings.globalize_path(full))
		if im != null: tex = ImageTexture.create_from_image(im)
	_ov[path] = tex
	return tex

func has_override(path: String) -> bool:
	return override(path) != null

## Where the hands and muzzle are on a gun's held picture (art/held/index.json, written by
## tools/starbound_guns.py): {"grip": [x, y], "fore": [x, y] or null, "muzzle": [x, y]}, or {} if not listed.
var _held_pts = null
func held_points(wid: String) -> Dictionary:
	if _held_pts == null:
		_held_pts = {}
		var f := ART_DIR + "held/index.json"
		if FileAccess.file_exists(f):
			var d = JSON.parse_string(FileAccess.get_file_as_string(f))
			if d is Dictionary: _held_pts = d
	return _held_pts.get(wid, {})

## A weapon's held picture (pointing right, grip on the left) with where the grip is and the angle from the
## grip to the tip, so a swing can line the grip up with the hand and turn the weapon to the swing's angle.
## Returns {} when the weapon has no held picture.
var _held_axis := {}
func held_axis(wid: String) -> Dictionary:
	if _held_axis.has(wid):
		return _held_axis[wid]
	var r := {}
	var tex := override("held/%s.png" % wid)
	if tex != null:
		var im := tex.get_image()
		if im.is_compressed(): im.decompress()
		var used := im.get_used_rect()
		var grip := Vector2.ZERO
		var n := 0
		for y in range(used.position.y, used.end.y):
			for x in range(used.position.x, mini(used.position.x + 4, used.end.x)):
				if im.get_pixel(x, y).a > 0.5:
					grip += Vector2(x, y); n += 1
		grip = (grip / maxf(n, 1)).round() + Vector2(1, 0)
		var tip := grip
		for y in range(used.position.y, used.end.y):
			for x in range(used.position.x, used.end.x):
				if im.get_pixel(x, y).a > 0.5 and Vector2(x, y).distance_squared_to(grip) > tip.distance_squared_to(grip):
					tip = Vector2(x, y)
		r = {"tex": tex, "grip": grip, "angle": (tip - grip).angle()}
	_held_axis[wid] = r
	return r

## Ground tiles with hand-made art: tiles/<type>_<season>_<v>.png, tiles/<type>_<v>.png,
## tiles/<type>_<season>.png or tiles/<type>.png, first one found wins. Returns null when there is none.
func tile_override(type: String, season: String, v: int) -> Image:
	for p in ["tiles/%s_%s_%d.png" % [type, season, v], "tiles/%s_%d.png" % [type, v], "tiles/%s_%s.png" % [type, season], "tiles/%s.png" % type]:
		var tex := override(p)
		if tex != null:
			var im: Image = tex.get_image().duplicate()
			if im.is_compressed(): im.decompress()
			im.convert(Image.FORMAT_RGBA8)
			return im
	return null

var _ovobj := {}

## Objects that have hand-made art. Returns {} when there is none.
## Looks for objects/<type>_<season>_<v>.png, then <type>_<v>, <type>_<season>, <type>.
## A searched container uses <type>_open.png if there is one, or a dimmed copy of its art.
## Walls and fences from the packs: one picture per way they join their neighbours
## (objects/<type>_c<mask>.png, mask 1 west, 2 east, 4 north, 8 south), with cracks as they wear.
var _ovjoin := {}
func joined_override(o: Dictionary, nb: int) -> Dictionary:
	var t: String = o.type
	var d: Dictionary = Data.obj_defs.get(t, {})
	if d.get("barrier", false) and (o.get("broken", false) or o.get("open", false)):
		return {}
	var dmg := damage_level(o) if d.get("barrier", false) else 0
	var jv: int = int(o.get("v", 0)) % 4
	var key := "%s|%d|%d|%d" % [t, nb, dmg, jv]
	if _ovjoin.has(key):
		return _ovjoin[key]
	var res := {}
	# some walls come in patches: objects/<type>_c<mask>_<v>.png
	var tex := override("objects/%s_c%d_%d.png" % [t, nb, jv])
	if tex == null: tex = override("objects/%s_c%d.png" % [t, nb])
	if tex != null:
		if dmg > 0:
			var im: Image = tex.get_image().duplicate()
			if im.is_compressed(): im.decompress()
			im.convert(Image.FORMAT_RGBA8)
			var cracked := img(im.get_width(), im.get_height())
			cracked.blit_rect(im, Rect2i(0, 0, im.get_width(), im.get_height()), Vector2i.ZERO)
			_crack(cracked, dmg, int(o.get("x", 0)) * 31 + int(o.get("y", 0)), im.get_height() - 14, im.get_height() - 3)
			# cracks only where there's wall
			for yy in im.get_height():
				for xx in im.get_width():
					if im.get_pixel(xx, yy).a == 0: cracked.set_pixel(xx, yy, Color(0, 0, 0, 0))
			tex = ImageTexture.create_from_image(cracked)
		res = {"tex": tex, "ox": int((16 - tex.get_width()) / 2), "oy": 16 - tex.get_height()}
	_ovjoin[key] = res
	return res

## Dec 12 (Daniel: "There isn't enough variety in the cars littered through the world"): car_wreck_0-3 weathered
## cars, 4-6 rusted, 7-12 on their roofs, 13-16 stacked (only where asked for, "wv"), 17-22 more weathered models
## (tools/limezu_swap.py). Other things with more than four looks, picked by where they stand.
const WRECKS := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 17, 18, 19, 20, 21, 22]
## Dec 12: the trees a "tree" or "pine" can be, picked by where it stands (Pixel Crawler first, then LimeZu's
## Modern Farm and Modern Exteriors trees from tools/limezu_trees.py). A kind with no picture falls back to tree / pine.
## Dec 12, 19:03 ("IF LIMEZU HAS IT, USE IT"): LimeZu's trees only now.
const TREE_KINDS := ["lzoak", "lzoak2", "lzbirch", "lzbirch2", "lzelm", "lzwide"]
const PINE_KINDS := ["lzpine", "lzpine2", "lzpine3", "lzpine4", "lzpine5"]
const MANY_LOOKS := {"sea_rock": 10, "dune_grass": 8, "big_sea_rock": 2, "sea_arch": 4, "twig": 12, "dead_tree": 8, "tavern_bar": 8, "rg_mush": 6, "supply_crate": 16}
func obj_override(o: Dictionary, season: String) -> Dictionary:
	var t: String = o.type
	if t == "rock_cave" and o.get("screened", false) and Game.map != null and MapBuilder.cave_screened(Game.map):
		return {"tex": cached("nothing", func(): return img(1, 1)), "ox": 0, "oy": 0}
	# Dec 21: the old pines in front of the farm's cave have their own, bigger pictures (objects/cave_pine_<season>_<v>)
	var d: Dictionary = Data.obj_defs.get(t, {})
	if d.get("barrier", false) and (o.get("broken", false) or o.get("open", false)):
		return {}
	var v: int = int(o.get("v", 0)) % 4
	if t == "car_wreck":      # Dec 12: many more kinds of wreck (a map can ask for one with "wv", e.g. stacked ones)
		v = int(o.wv) if o.has("wv") else WRECKS[int(hash2(int(o.x), int(o.y), 91) * WRECKS.size()) % WRECKS.size()]
	elif t == "tree" or t == "pine":   # Dec 12: LimeZu trees mixed in (Daniel: "even more diversity")
		# Dec 13: down by the warm southern sea most of the conifers give way to broad oaks and elms
		if t == "pine" and not o.has("tk") and Game.screen == "game" and Climate.lat(Game.map) > 0.8 and hash2(int(o.x), int(o.y), 97) < 0.6: t = "tree"
		var kinds: Array = TREE_KINDS if t == "tree" else PINE_KINDS
		if not o.has("tk") and t == "tree" and Game.screen == "game":      # Dec 13: birch up north, oak and elm down south
			var rk: Array = Climate.tree_kinds(Game.map, false)
			v = TREE_KINDS.find(rk[int(hash2(int(o.x), int(o.y), 93) * rk.size()) % rk.size()])
		else:
			v = (int(o.tk) if o.has("tk") else int(hash2(int(o.x), int(o.y), 93) * kinds.size())) % kinds.size()      # "tk": a kind on purpose
	elif t == "rock" and str(o.get("palette", "field")) == "field":      # nine LimeZu rocks
		v = int(hash2(int(o.x), int(o.y), 94) * 9.0) % 9
	elif MANY_LOOKS.has(t):
		v = int(o.wv) if o.has("wv") else int(hash2(int(o.x), int(o.y), 92) * int(MANY_LOOKS[t])) % int(MANY_LOOKS[t])
	var searched: bool = (d.get("container", false) or t in ["supply_crate", "car_wreck"]) and DistrictArt.searched(o)
	var state := ""
	if t == "display_case":
		state = str(Game.state.has("day") and Restoration.museum().size() > int(o.get("v", 0)) % 6)
	elif t in ["curio_cabinet", "curio_wide"]:
		state = str(Relics.cabinet_full(o)) + str(int(o.get("i", 0)))
	elif t == "curio_wall":
		state = str(Relics.wall().size()) if Game.state.has("day") else "0"
	elif t == "maze_candle":
		state = str(o.get("lit", false))
	elif t == "stolen_goods":
		state = str(Game.state.get("stolen") is Array and not Game.state.stolen.is_empty())
	# Dec 13: outdoors in winter, things without a winter picture of their own get snow on their tops
	var out_snow: bool = season == "winter" and Game.screen == "game" and Game.map != null and Game.map.outdoor and not NO_SNOWCAP.has(t)
	var key := "%s|%s|%d|%s|%d|%d|%s|%s|%s|%s" % [t, season, v, searched, int(o.get("w", 1)), int(o.get("h", 1)), o.get("ore", ""), o.get("palette", ""), state, out_snow]
	if _ovobj.has(key):
		return _ovobj[key]
	var names: Array = []
	match t:
		"tree":
			var tn: String = TREE_KINDS[v]
			names = ["trees/%s_%s.png" % [tn, season], "trees/tree_%s.png" % season]
		"pine":
			var pn: String = PINE_KINDS[v]
			names = ["trees/%s_%s.png" % [pn, season], "trees/pine_%s.png" % season, "trees/pine.png"]
		"rock":
			var pal_name: String = str(o.get("palette", "field"))
			if pal_name != "field": names = ["objects/rock_%s_%d.png" % [pal_name, v % 6], "objects/rock_%s_%d.png" % [pal_name, v % 2], "objects/rock_upper_%d.png" % (v % 2)]
			else: names = ["objects/rock_field_%d.png" % v, "objects/rock.png"]      # LimeZu's camping rocks
		"ore_rock": names = ["objects/ore_rock_%s.png" % str(o.get("ore", "")), "objects/ore_rock.png"]
		"geode_rock": names = ["objects/geode_rock.png"]
		"display_case": names = ["objects/display_case_%d.png" % (int(o.get("v", 0)) % 4 + 1)] if state == "true" else ["objects/display_case.png"]
		"curio_cabinet": names = ["objects/curio_cabinet_full_%d.png" % (int(o.get("i", 0)) % 3)] if Relics.cabinet_full(o) else ["objects/curio_cabinet_empty.png"]
		"curio_wide": names = ["objects/curio_wide_full.png"] if Relics.cabinet_full(o) else ["objects/curio_wide_empty.png"]
		"curio_vase": names = ["objects/curio_vase_%d.png" % (int(o.get("v", 0)) % 3)]
		"maze_candle": names = ["objects/maze_candle_lit.png", "objects/maze_candle.png"] if o.get("lit", false) else ["objects/maze_candle.png"]
		"stolen_goods": names = ["objects/stolen_goods_full.png", "objects/stolen_goods.png"] if state == "true" else ["objects/stolen_goods.png"]
		_: names = ["objects/%s_%s_%d.png" % [t, season, v], "objects/%s_%d.png" % [t, v], "objects/%s_%s.png" % [t, season], "objects/%s.png" % t]
	var tex: Texture2D = null
	if t == "curio_wall" and Game.state.has("day"):
		var base := override("objects/curio_wall.png")
		if base != null: tex = ImageTexture.create_from_image(Relics.wall_image(base.get_image()))
	if searched:
		tex = override("objects/%s_open.png" % t)
	var dim := false
	var got := ""
	for n in names:
		if tex != null: break
		tex = override(n)
		dim = searched and tex != null
		if tex != null: got = n
	if tex != null and out_snow and not got.contains("winter") and not got.contains("snow"):
		tex = ImageTexture.create_from_image(snowcap(tex.get_image()))
	var res := {}
	if tex != null:
		if dim:
			# no "opened" picture: show the same art a little darker and greyer, so searched things read as done
			# (a copy: get_image() can hand back the texture's own image)
			var im: Image = tex.get_image().duplicate()
			if im.is_compressed(): im.decompress()
			im.convert(Image.FORMAT_RGBA8)
			for yy in im.get_height():
				for xx in im.get_width():
					var c := im.get_pixel(xx, yy)
					if c.a > 0:
						var g := c.get_luminance()
						im.set_pixel(xx, yy, Color(lerp(c.r, g, 0.45) * 0.72, lerp(c.g, g, 0.45) * 0.72, lerp(c.b, g, 0.45) * 0.72, c.a))
			tex = ImageTexture.create_from_image(im)
		var fw: int = int(o.get("w", 1))
		var fh: int = int(o.get("h", 1))
		res = {"tex": tex, "ox": int((fw * 16 - tex.get_width()) / 2), "oy": fh * 16 - tex.get_height() + (1 if t in ["tree", "pine"] else 0)}
	_ovobj[key] = res
	return res

## Dec 13: pond ice in LimeZu's water and snow colours: pale blue, soft lighter streaks, a crack now and then, a dusting
## of snow. Four looks that sit side by side without seams (everything stays off the tile edges but the colour).
func ice_tile(v: int) -> ImageTexture:
	return cached("ice|%d" % v, func():
		var im := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		for y in 16:
			for x in 16:
				var n := hash2(x + v * 17, y, 81)
				var c := Color("#bdd6e6") if n > 0.12 else Color("#b2cee0")
				if (x + y * 2 + v * 5) % 13 == 0 and n > 0.5: c = Color("#d6e8f3")
				im.set_pixel(x, y, c)
		# a faint streak where the wind polished it
		var sy := 3 + v * 3
		for x in range(2, 13):
			im.set_pixel(x, (sy + x / 4) % 16, Color("#d9eaf5"))
		if v == 1 or v == 3:      # a hairline crack
			var cx := 4 + v; var cy := 5
			for i in 7:
				im.set_pixel(cx, cy, Color("#8eb0c6"))
				cx += 1; cy += (1 if hash2(i, v, 83) > 0.5 else 0)
				if cx > 14 or cy > 14: break
		for i in 9:      # snow dusting
			var px := 1 + int(hash2(i, v, 85) * 14); var py := 1 + int(hash2(i, v, 86) * 14)
			im.set_pixel(px, py, Color("#f0f6fb"))
			if i % 3 == 0 and px < 15: im.set_pixel(px + 1, py, Color("#e4eef6"))
		return im)

## Things that never get a snow cap: underfoot, already wintry, glowing or moving
const NO_SNOWCAP := ["tall_grass", "dig_spot", "detector_mark", "part", "forage", "weeds", "twig", "rg_mush", "rg_pebbles", "rg_sunflower",
	"flower_patch", "sea_buoy_0", "sea_buoy_1", "sea_buoy_2", "camp_bonfire", "watch_fire", "campfire", "campfire_ring", "fest_lantern"]

## Snow on the top surface of a picture: in each column the topmost pixel with open air above it goes snow white and
## the one under it pale blue-grey; a one-pixel lip hangs over the edge here and there.
func snowcap(src: Image) -> Image:
	var im: Image = src.duplicate()
	if im.is_compressed(): im.decompress()
	im.convert(Image.FORMAT_RGBA8)
	var W := im.get_width(); var H := im.get_height()
	var top := PackedInt32Array(); top.resize(W)
	for x in W:
		top[x] = -1
		for y in H:
			if im.get_pixel(x, y).a > 0.5:
				top[x] = y; break
	for x in W:
		var y := top[x]
		if y < 0: continue
		im.set_pixel(x, y, Color("#f2f6fc"))
		if y + 1 < H and im.get_pixel(x, y + 1).a > 0.5: im.set_pixel(x, y + 1, Color("#d4dde9"))
		if y > 0 and hash2(x, y, 51) < 0.18 and (x == 0 or top[x - 1] < 0 or top[x - 1] >= y) and (x == W - 1 or top[x + 1] < 0 or top[x + 1] >= y):
			im.set_pixel(x, y - 1, Color("#e4ebf4"))      # a little mound
	return im

## People and infected drawn from the sprite sheets. look.sprite names them.
func char_override(look: Dictionary, dir: String, frame: int) -> Image:
	var sp: String = look.get("sprite", "")
	if sp == "":
		return null
	var base := "characters/" if not look.get("infected", false) else "enemies/"
	var flip := false
	var name := ""
	if sp == "player":
		var d := "right" if dir == "left" else dir
		flip = dir == "left"
		var f := frame % 4
		if d == "down" or d == "up":
			name = "player_%s_%d.png" % [d, 1 if f == 1 or f == 3 else 0]
		else:
			name = "player_%s_%d.png" % [d, f]
	elif sp == "zv":
		return infected_variant(look, dir, frame)
	elif look.get("infected", false):
		if dir == "down" or dir == "up":
			name = sp + "_down.png"
		else:
			name = "%s_right_%d.png" % [sp, 1 if frame % 4 >= 2 else 0]
			flip = dir == "left"
	else:
		# directional sprites when the sheet has them, else one front view
		var dname := "%s_%s.png" % [sp, dir]
		if dir == "down" and (frame == 1 or frame == 3) and has_override(base + sp + "_down_1.png"):
			dname = sp + "_down_1.png"
		if has_override(base + dname):
			name = dname
		elif dir == "left" and has_override(base + sp + "_right.png"):
			name = sp + "_right.png"
			flip = true
		elif has_override(base + sp + "_down.png"):
			name = sp + "_down.png"
		else:
			name = sp + ".png"
			flip = dir == "left"
	var tex := override(base + name)
	if tex == null:
		return null
	var im := tex.get_image()
	if im.is_compressed(): im.decompress()
	im.convert(Image.FORMAT_RGBA8)
	if sp == "player":
		im = recolor_player(im, look)
	if flip:
		im.flip_x()
	# a small bob on step frames for sprites without walk cycles
	if sp != "player" and (frame == 1 or frame == 3) and not look.get("infected", false):
		var bob := Image.create(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8)
		bob.blit_rect(im, Rect2i(0, 0, im.get_width(), im.get_height() - 1), Vector2i(0, 1))
		im = bob
	return im

## Objects from the item sheet: drawn from a simple shape and a colour.
func _draw_generic(o: Dictionary, dd: Dictionary, season: String, frame: int) -> Array:
	var c = dd.get("color", "#8a7a6a")
	var cd := shade(c, -0.3)
	var cl := shade(c, 0.25)
	var wood := "#8a6a40"; var woodd := "#5e4428"; var metal := "#7a7e88"; var metald := "#4a4e58"
	if o.type == "fruit_tree":
		var age := int(o.get("age", 0))
		var grown: bool = age >= Balance.trees.grow_days
		# Modern Farm pictures: a young tree, then the grown tree with 0 to 3 rounds of fruit
		var pic := override("objects/fruit_tree_%s_%s_%s.png" % [o.get("fruit", "apple"), str(clampi(int(o.get("fruit_n", 0)), 0, 3)) if grown else "young", season])
		if pic != null:
			var pim: Image = pic.get_image()
			if pim.is_compressed(): pim.decompress()
			pim.convert(Image.FORMAT_RGBA8)
			return [pim, (16 - pim.get_width()) / 2, 16 - pim.get_height()]
		if not grown:
			var x0 := img(16, 16)
			var hgt: int = 6 + int(age / 4)
			R(x0, 7, 16 - hgt, 2, hgt, woodd)
			R(x0, 4, 16 - hgt - 3, 8, 4, "#5a9a3a" if season != "winter" else "#8a8a7a")
			return [outline(x0, "#1a1410"), 0, -1]
		var x := img(24, 32)
		R(x, 10, 18, 4, 14, woodd); R(x, 11, 18, 1, 14, wood)
		var leaf = {"spring": "#6ab84a", "summer": "#3a8a3a", "autumn": "#c8822a", "winter": "#9aa0a0"}.get(season, "#3a8a3a")
		for k in [[3, 4, 18, 14], [1, 8, 22, 9], [6, 1, 12, 6]]:
			R(x, k[0], k[1], k[2], k[3], leaf)
		R(x, 5, 6, 6, 3, shade(leaf, 0.2))
		var fr: String = o.get("fruit", "apple")
		var fc: String = Data.items[fr].get("icon", {}).get("c", "#d03a2a")
		for i in int(o.get("fruit_n", 0)) * 2:
			P(x, 5 + (i * 5) % 14, 6 + (i * 3) % 10, fc); P(x, 6 + (i * 5) % 14, 6 + (i * 3) % 10, fc)
		return [outline(x, "#121a10"), -4, -16]
	var x := img(16, 16)
	match dd.get("shape", "box"):
		"bench":
			R(x, 0, 6, 16, 3, wood); R(x, 0, 6, 16, 1, shade(wood, 0.2)); R(x, 1, 9, 2, 7, woodd); R(x, 13, 9, 2, 7, woodd)
			R(x, 3, 11, 10, 1, woodd); R(x, 3, 2, 10, 4, c); R(x, 4, 3, 3, 2, cl); R(x, 9, 3, 3, 2, cd)
		"anvil":
			R(x, 2, 5, 12, 3, metal); R(x, 0, 5, 3, 2, metal); R(x, 5, 8, 6, 3, metald); R(x, 3, 11, 10, 4, woodd); R(x, 3, 5, 12, 1, "#a0a4ac")
		"barrel":
			R(x, 3, 2, 10, 13, c); R(x, 3, 4, 10, 1, metald); R(x, 3, 11, 10, 1, metald); R(x, 4, 2, 8, 2, cd)
		"fire":
			R(x, 2, 11, 12, 3, "#6a6a6a"); R(x, 4, 10, 8, 2, woodd)
			R(x, 5, 5 + frame % 2, 6, 5, "#f08a30"); R(x, 6, 3 + frame % 2, 4, 4, "#f8c040"); P(x, 8, 2, "#fff0a0")
		"hive":
			R(x, 3, 3, 10, 12, "#e8d080"); R(x, 3, 6, 10, 1, "#c8a050"); R(x, 3, 10, 10, 1, "#c8a050"); R(x, 2, 2, 12, 2, wood); R(x, 7, 12, 2, 2, "#3a2a1a")
			if o.get("ready", "") != "": P(x, 12, 1, "#f0c030")
		"log":
			R(x, 1, 8, 14, 6, woodd); R(x, 1, 8, 14, 1, wood); R(x, 1, 8, 3, 6, "#c8a070")
			R(x, 5, 5, 3, 3, "#d8c8b0"); R(x, 10, 6, 3, 2, "#d8c8b0")
		"trellis":
			x = img(16, 26)
			R(x, 2, 2, 2, 24, wood); R(x, 12, 2, 2, 24, wood)
			for i in 6:
				R(x, 2, 4 + i * 4, 12, 1, woodd)
			for i in 5:
				for j in 3: P(x, 4 + j * 4, 5 + i * 4, "#c8a870")
			return [outline(x, "#1e140e"), 0, -10]
		"cold_frame":
			x = img(16, 18)
			R(x, 1, 6, 14, 11, Color(0.8, 0.9, 1.0, 0.28)); R(x, 1, 6, 14, 1, Color(1, 1, 1, 0.7))
			for i in 3: R(x, 2 + i * 5, 3 + i, 4, 1, Color(1, 1, 1, 0.5))
			R(x, 0, 2, 16, 1, wood); R(x, 0, 2, 1, 15, wood); R(x, 15, 2, 1, 15, wood); R(x, 0, 16, 16, 2, woodd)
			R(x, 7, 2, 2, 15, Color(0.55, 0.42, 0.25, 0.8))
			return [x, 0, -2]
		"doghouse":
			x = img(20, 22)
			for i in 7: R(x, 10 - i - 1, 2 + i, 2 * i + 2, 1, "#8a3a2a" if i % 3 else "#6e2a1e")
			R(x, 2, 9, 16, 12, "#b8864a"); R(x, 2, 9, 16, 1, "#d0a060")
			for i in 4: R(x, 2, 11 + i * 3, 16, 1, "#9a6e3a")
			R(x, 7, 13, 6, 8, "#2a1e16"); R(x, 8, 12, 4, 1, "#2a1e16")
			R(x, 3, 20, 14, 2, "#7a5432"); R(x, 13, 18, 4, 2, "#c8c8d0")
			if season == "winter": R(x, 3, 2, 14, 2, "#f4f8fc")
			return [outline(x, "#1e140e"), -2, -6]
		"well":
			R(x, 2, 7, 12, 8, "#8a8a8a"); R(x, 2, 7, 12, 1, "#a8a8a8"); R(x, 4, 9, 8, 3, "#3a5a8a"); R(x, 2, 1, 2, 7, wood); R(x, 12, 1, 2, 7, wood); R(x, 1, 0, 14, 2, "#8a3a2a")
		"scarecrow":
			R(x, 7, 4, 2, 12, wood); R(x, 2, 6, 12, 2, wood); R(x, 5, 1, 6, 5, "#e8d080"); R(x, 4, 0, 8, 2, "#6a4a2a"); R(x, 5, 7, 6, 5, c)
			if dd.get("alarm", false): P(x, 3, 9, "#a8a8b0"); P(x, 12, 9, "#a8a8b0")
		"frame":
			R(x, 1, 3, 14, 12, woodd); R(x, 2, 4, 12, 10, "#5a3a22"); R(x, 2, 4, 12, 1, wood)
			if o.type == "cold_frame": R(x, 2, 4, 12, 4, Color(0.7, 0.9, 1.0, 0.6))
		"pot":
			R(x, 4, 7, 8, 7, c); R(x, 3, 6, 10, 2, cd)
			if o.type == "crab_pot":
				R(x, 3, 6, 10, 8, "#5a5040")
				for i in 4:
					R(x, 4 + i * 2, 7, 1, 6, "#8a8070")
			if o.get("catch", "") != "": P(x, 8, 4, "#e85a3a")
		"wall":
			var broken: bool = o.get("broken", false)
			var hpf: float = float(o.get("hp", dd.get("max_hp", 1))) / float(dd.get("max_hp", 1))
			var wc := "#9a9a9a" if o.type == "concrete_wall" else ("#6a6e78" if o.type == "metal_gate" else wood)
			if broken: R(x, 2, 11, 12, 4, shade(wc, -0.3))
			elif o.type == "metal_gate" and o.get("open", false): R(x, 0, 6, 3, 10, wc)
			else:
				R(x, 0, 3, 16, 12, wc); R(x, 0, 3, 16, 1, shade(wc, 0.2))
				if o.type == "metal_gate":
					for i in 4:
						R(x, 1 + i * 4, 4, 1, 10, metald)
				if o.type == "spiked_barricade":
					for i in 5:
						P(x, 1 + i * 3, 2, "#c8c8d0")
				if hpf < 0.6: P(x, 5, 7, "#2a2a2a"); P(x, 6, 8, "#2a2a2a")
				if hpf < 0.3: P(x, 10, 10, "#2a2a2a"); P(x, 11, 9, "#2a2a2a")
		"trap":
			match o.type:
				"bear_trap":
					R(x, 3, 10, 10, 3, metal)
					for i in 5:
						P(x, 3 + i * 2, 9, "#c8c8d0")
				"landmine", "nail_mine": R(x, 5, 10, 6, 3, "#4a5030"); P(x, 8, 9, "#c83a2a")
				"punji_pit":
					R(x, 2, 8, 12, 6, "#3a2a1a")
					for i in 5:
						P(x, 3 + i * 2, 9, "#c8a070")
				"tripwire_alarm": R(x, 0, 11, 16, 1, "#c8c8c0"); R(x, 2, 8, 3, 3, "#a8a8b0"); R(x, 11, 8, 3, 3, "#a8a8b0")
				_: R(x, 2, 11, 12, 3, woodd); for i in 6: P(x, 2 + i * 2, 10, "#c8c8d0")
		"turret":
			R(x, 4, 9, 8, 6, metald); R(x, 3, 5, 10, 5, c); R(x, 12, 6, 4, 2, metal); R(x, 4, 5, 2, 2, cl)
			if dd.get("flame", false): P(x, 15, 6, "#f08a30")
		"turbine":
			R(x, 7, 6, 2, 10, metal); R(x, 6, 4, 4, 3, metald)
			var a := frame % 2
			R(x, 2 if a == 0 else 7, 5 if a == 0 else 0, 12 if a == 0 else 2, 2 if a == 0 else 11, "#e8e8e8")
		"chest":
			R(x, 1, 5, 14, 10, c); R(x, 1, 5, 14, 3, cl); R(x, 7, 8, 2, 3, "#d8b040"); R(x, 1, 9, 14, 1, cd)
		"path":
			var pc = {"brick_path": "#a85a3a", "gravel_path": "#9a948a", "wood_floor": "#a8804a"}.get(o.type, "#8a8a8a")
			R(x, 0, 0, 16, 16, pc)
			for i in 4: R(x, 0, i * 4, 16, 1, shade(pc, -0.2))
			return [x, 0, 0]
		"lamp":
			R(x, 7, 4, 2, 12, metald); R(x, 5, 1, 6, 4, "#e8e0a0" if o.get("powered", false) else "#8a8a7a")
		"table":
			R(x, 1, 6, 14, 3, wood); R(x, 2, 9, 2, 6, woodd); R(x, 12, 9, 2, 6, woodd)
		"shelf":
			R(x, 2, 1, 12, 14, woodd); for i in 3: R(x, 3, 3 + i * 4, 10, 2, ["#c83a2a", "#3a6ac8", "#d8b040"][i])
		"gnome":
			R(x, 6, 8, 4, 6, "#3a6ac8"); R(x, 6, 5, 4, 3, "#f0c8a0"); R(x, 6, 1, 4, 4, "#d02a2a"); R(x, 7, 7, 2, 2, "#f0f0f0")
		"sign":
			R(x, 7, 8, 2, 8, woodd); R(x, 2, 2, 12, 7, wood); R(x, 4, 4, 8, 1, woodd); R(x, 4, 6, 6, 1, woodd)
		_:
			R(x, 2, 4, 12, 11, c); R(x, 2, 4, 12, 2, cl); R(x, 3, 8, 10, 1, cd); R(x, 6, 10, 4, 3, cd)
			if o.get("job") != null and frame % 2 == 0: P(x, 12, 5, "#f8e080")
	return [outline(x, "#1a1410"), 0, -2]

## An infected built from one of the atlas bodies, recoloured and dressed for its type.
func infected_variant(look: Dictionary, dir: String, frame: int) -> Image:
	var b: int = int(look.get("body", 0))
	var name := ""
	var flip := false
	if look.get("lying", false):
		name = "zv_lying_%d.png" % (b % 4)
		flip = dir == "right"
	elif dir == "down" or dir == "up":
		name = "zv%d_down.png" % b
	else:
		name = "zv%d_right_%d.png" % [b, 1 if frame % 4 >= 2 else 0]
		flip = dir == "left"
	var tex := override("enemies/" + name)
	if tex == null:
		return null
	var im := tex.get_image()
	if im.is_compressed(): im.decompress()
	im.convert(Image.FORMAT_RGBA8)
	im = recolor_infected(im, look)
	if flip:
		im.flip_x()
	var sc: float = float(look.get("scale", 1.0))
	if sc > 1.01:
		im = grow_body(im, sc, false)
	return im

func recolor_infected(src: Image, look: Dictionary) -> Image:
	var im: Image = src.duplicate()
	var W = im.get_width()
	var H = im.get_height()
	var lying: bool = look.get("lying", false)
	var skin := Color(look.get("skin", "#8fa58a"))
	var shirt := Color(look.get("shirt", "#6a6a7a"))
	var pants := Color(look.get("pants", "#4a4a40"))
	var extra: String = look.get("extra", "")
	var top = H
	var head_l = W
	var head_r := 0
	for y in H:
		for x in W:
			var c: Color = im.get_pixel(x, y)
			if c.a < 0.5: continue
			if y < top: top = y
			var h: float = c.h * 360.0
			var head: bool = (x > W * 0.62) if lying else (y < H * 0.4)
			var legs: bool = (x < W * 0.38) if lying else (y > H * 0.62)
			var part := ""
			if h >= 30 and h <= 115 and c.s > 0.15 and c.v > 0.25:
				part = "skin"
			elif not head and h >= 185 and h <= 265 and c.s > 0.12:
				part = "pants" if legs else "shirt"
			elif not head and c.s > 0.22 and ((h > 265 and h < 345) or (h >= 12 and h < 30)):
				part = "shirt"
			if part == "": continue
			var t: Color = skin if part == "skin" else (shirt if part == "shirt" else pants)
			var ref_v: float = 0.55 if part == "skin" else (0.42 if part == "shirt" else 0.3)
			im.set_pixel(x, y, Color.from_hsv(t.h, clampf(t.s * (0.6 + c.s), 0.0, 1.0), clampf(c.v * t.v / ref_v, 0.0, 1.0), c.a))
			if head and not lying:
				head_l = min(head_l, x)
				head_r = max(head_r, x)
	if lying or extra == "":
		return im
	var hcx := int((head_l + head_r) / 2.0)
	match extra:
		"riot", "soldier":
			var hc := Color("#1c1e26") if extra == "riot" else Color("#4a5630")
			for y in range(top, min(top + 5, H)):
				for x in range(head_l, head_r + 1):
					if im.get_pixel(x, y).a > 0.5 or y == top + 4:
						im.set_pixel(x, y, hc.lightened(0.15) if y == top else hc)
			if extra == "riot":
				for x in range(head_l + 1, head_r):
					if im.get_pixel(x, min(top + 5, H - 1)).a > 0.5: im.set_pixel(x, min(top + 5, H - 1), Color("#7a9ab8"))
			# vest over the chest
			var vest := Color("#262c40") if extra == "riot" else Color("#3e4a2a")
			for y in range(int(H * 0.42), int(H * 0.6)):
				for x in W:
					var c2: Color = im.get_pixel(x, y)
					if c2.a > 0.5 and abs(x - hcx) <= 4 and c2.v > 0.18:
						im.set_pixel(x, y, vest.lightened(0.1) if (x + y) % 5 == 0 else vest)
		"embers":
			for y in H:
				for x in W:
					if im.get_pixel(x, y).a > 0.5 and hash2(x, y, 9) < 0.07:
						im.set_pixel(x, y, Color("#f08a30") if hash2(x, y, 3) < 0.6 else Color("#ffd060"))
		"drool":
			var my = top + 9
			for k in 3:
				if my + k < H: im.set_pixel(clampi(hcx, 0, W - 1), my + k, Color("#b8f040"))
		"mouth":
			var my2 = top + 8
			for dy in 2:
				for dx in [-1, 0]:
					var xx := clampi(hcx + dx, 0, W - 1)
					if my2 + dy < H: im.set_pixel(xx, my2 + dy, Color("#2a0606"))
	return im

## The atlas farmer wears a red shirt, blue overalls and brown hair. Swap those for the player's choices.
func recolor_player(src: Image, look: Dictionary) -> Image:
	var im: Image = src.duplicate()
	var targets := {"shirt": Color(look.get("shirt", "#b5442f")), "pants": Color(look.get("pants", "#3f6fb5")), "hair": Color(look.get("hair", "#5a3a22")), "skin": Color(look.get("skin", "#e8b48f"))}
	var refs := {"shirt": Color("#a83a2c"), "pants": Color("#3a5aa8"), "hair": Color("#5a3a22"), "skin": Color("#e0a878")}
	for y in im.get_height():
		for x in im.get_width():
			var c: Color = im.get_pixel(x, y)
			if c.a < 0.5: continue
			var h: float = c.h * 360.0
			var head: bool = y < im.get_height() * 0.42
			var part := ""
			if head:
				# the head: dark warm pixels are hair, light warm pixels are skin
				if (h <= 45 or h > 330) and c.s > 0.2:
					part = "hair" if c.v < 0.55 else "skin"
			else:
				if (h < 14 or h > 335) and c.s > 0.4 and c.v > 0.3: part = "shirt"
				elif h > 195 and h < 255 and c.s > 0.22: part = "pants"
				elif h >= 14 and h <= 45 and c.s > 0.2 and c.v >= 0.6: part = "skin"
			if part == "": continue
			var t: Color = targets[part]
			var r: Color = refs[part]
			var nv: float = clampf(c.v * (t.v / maxf(r.v, 0.05)), 0.0, 1.0)
			im.set_pixel(x, y, Color.from_hsv(t.h, clampf(t.s * (c.s / maxf(r.s, 0.05)), 0.0, 1.0), nv, c.a))
	return im

# ---------------------------------------------------------------- characters (16x32, Stardew-like proportions)
# Feet sit on row 31. The world draws a character at pos - (8, 31).
const CHAR_W := 16
const CHAR_H := 32

func look_key(l: Dictionary) -> String:
	var parts := []
	for k in ["skin", "hair", "hair_style", "eyes", "face", "shirt_style", "shirt", "pants", "acc", "acc_color"]:
		parts.append(str(l.get(k, "")))
	parts.append("1" if l.get("infected", false) else "0")
	if l.get("grimy", false): parts.append("grimy")
	parts.append(str(l.get("sprite", "")))
	if l.has("wear"): parts.append("wear=" + str(l.wear))
	for k in ["pose", "stuck"]:
		if l.has(k): parts.append(k + "=" + str(l[k]))
	if l.has("rot"): parts.append("gore=" + ZombieDecay.gore())      # Dec 8: the Gore setting changes how they're drawn
	for k in ["rot", "dseed", "wounds", "body", "extra", "scale", "lying", "crawl", "raider", "mi_body", "mi_eyes", "mi_outfit", "mi_hair", "mi_acc", "mi_hair_style", "mi_outfit_style", "mi_outfit_color", "mi_acc_style", "mi_acc_color", "mi_acc2", "mi_hair_tint", "mi_acc_tint", "mi_acc2_tint", "child", "face_id"]:
		if l.has(k): parts.append(k + "=" + str(l[k]))
	return ",".join(parts)

func char_image(look: Dictionary, dir: String, frame: int, anim := "walk") -> Image:
	# Crawlers are drawn crawling (Nov 23), not as a person turned on its side
	if look.get("crawl", false):
		return crawler_image(look, dir, frame)
	var ovr := char_override(look, dir, frame)
	if ovr != null:
		return ovr
	# people from the Modern Interiors generator when its parts are installed
	var im: Image = MiChars.compose(look, dir, frame, anim)
	if im != null:
		pass
	elif dir == "right":
		im = _draw_character(look, "left", frame)
		im.flip_x()
	else:
		im = _draw_character(look, dir, frame)
	# the infected's hair and hats don't stand taller than a person's head (Nov 23)
	if look.get("infected", false) and not look.get("lying", false):
		im = _cap_height(im, 8)
	# knocked-down infected lie on the ground
	if look.get("lying", false):
		var used := im.get_used_rect()
		if used.size.x > 0:
			im = im.get_region(used)
		im.rotate_90(CLOCKWISE if dir != "right" else COUNTERCLOCKWISE)
	var sc: float = float(look.get("scale", 1.0))
	if sc > 1.01:
		im = grow_body(im, sc, look.get("lying", false))
	return im

## A Crawler (Nov 23, Daniel's idea): the ordinary infected, in its own clothes and its own four directions, cut
## off at the waist with a torn hem, pulling itself along the ground arm over arm. Frames: 0 one arm reaches out
## ahead, 1 it pulls (the body comes forward a pixel), 2 the other arm reaches, 3 it pulls. A faint scrape on the
## ground shows where it dragged itself. Infected._move moves it in lurches to match.
func crawler_image(look: Dictionary, dir: String, frame: int) -> Image:
	var l2: Dictionary = look.duplicate()
	l2.erase("crawl")
	l2.lying = false
	l2.scale = 1.0
	var full: Image = char_image(l2, dir, 0)      # standing frame: its own swinging arms would fight ours
	var used := full.get_used_rect()
	var W := 24
	var H := full.get_height()
	var im := Image.create(W, H, false, Image.FORMAT_RGBA8)
	if used.size.x == 0:
		return im
	var f := frame % 4
	var pull := 1 if f % 2 == 1 else 0
	var first := f < 2
	var S := Color(str(look.get("skin", "#8fa58a")))
	var C := Color(str(look.get("shirt", "#4a4a5a")))
	var O := Color("#26242c")
	# cut: keep the head and chest, lose the legs (the bottom fifth of the figure, plus one row for the hem)
	var bottom := used.position.y + used.size.y      # first empty row under the feet
	var cut := bottom - maxi(6, used.size.y * 3 / 10)  # first row that is gone (legs and belly)
	var ground := H - 2                               # where the hem rests
	var side := dir == "left" or dir == "right"
	var fwd := (1 if dir == "right" else -1) if side else 0
	# where the upper body goes: hem on the ground; facing you it sits a little higher so the hands reach past it
	var dy := ground - cut
	if dir == "down": dy -= 4
	var dx := (W - full.get_width()) / 2 + fwd * pull
	if dir == "up": dy -= pull
	if dir == "down": dy += pull
	# the scrape it leaves behind (dirt, faint)
	var scrape := Color(0.24, 0.2, 0.16, 0.35)
	var cx := used.position.x + used.size.x / 2 + dx
	if side:
		for k in 6:
			var x := cx - fwd * (4 + k)
			for y in [ground - 1, ground]:
				if x >= 0 and x < W and (k < 4 or y == ground): im.set_pixel(x, y, Color(scrape, scrape.a * (1.0 - k * 0.12)))
	elif dir == "up":
		for y in range(cut + dy + 1, H):
			for x in [cx - 2, cx - 1, cx, cx + 1]:
				im.set_pixel(x, y, Color(scrape, scrape.a * (1.0 - float(y - cut - dy) * 0.25)))
	# arms on their own layer: shoulder to elbow in the shirt colour, then the forearm and a clawing hand
	var arms := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var line := func(a: Vector2i, b: Vector2i, c: Color) -> void:
		var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
		for k in steps + 1:
			var t := float(k) / maxf(1.0, float(steps))
			var q := Vector2i(roundi(lerpf(a.x, b.x, t)), roundi(lerpf(a.y, b.y, t)))
			if q.x >= 0 and q.y >= 0 and q.x < W and q.y < H: arms.set_pixel(q.x, q.y, c)
	var sleeve := C if C.get_luminance() > 0.12 else C.lightened(0.15)
	var arm := func(sh: Vector2i, el: Vector2i, hand: Vector2i) -> void:
		# two pixels thick all the way, so it reads as an arm and not a thread
		for o: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1)]:
			line.call(sh + o, el + o, sleeve.darkened(0.2 if o.y == 1 else 0.0))
		for o: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1)]:
			line.call(el + o, hand + o, S.darkened(0.18 if o.y == 1 else 0.0))
		for q: Vector2i in [hand, hand + Vector2i(1, 0), hand + Vector2i(0, 1), hand + Vector2i(1, 1)]:
			if q.x >= 0 and q.x < W and q.y < H: arms.set_pixel(q.x, q.y, S.darkened(0.08))
	var sy := cut + dy - 5        # shoulder height on the canvas
	var L := cx - used.size.x / 2 + 1
	var R := cx + used.size.x / 2 - 2
	var hy := H - 1               # the hands are on the ground
	if dir == "down":
		# reaching toward you, one hand planted ahead, the other drawn in by the chest
		if first:
			arm.call(Vector2i(L, sy + 2), Vector2i(L - 2, sy + 4), Vector2i(L - 1, hy - 1))
			arm.call(Vector2i(R - 1, sy + 2), Vector2i(R + 1, sy + 3), Vector2i(R, sy + 5))
		else:
			arm.call(Vector2i(L, sy + 2), Vector2i(L - 2, sy + 3), Vector2i(L - 1, sy + 5))
			arm.call(Vector2i(R - 1, sy + 2), Vector2i(R + 1, sy + 4), Vector2i(R, hy - 1))
	elif dir == "up":
		# reaching away up the screen, out beside the head
		if first:
			arm.call(Vector2i(L, sy), Vector2i(L - 2, sy - 2), Vector2i(L - 2, sy - 6))
			arm.call(Vector2i(R - 1, sy), Vector2i(R + 1, sy - 1), Vector2i(R + 1, sy - 2))
		else:
			arm.call(Vector2i(L, sy), Vector2i(L - 2, sy - 1), Vector2i(L - 2, sy - 2))
			arm.call(Vector2i(R - 1, sy), Vector2i(R + 1, sy - 2), Vector2i(R + 1, sy - 6))
	else:
		# side on: the arm reaches out ahead to the ground, or is bent with the elbow up, pulling
		var shx := cx + fwd * 2
		if first:
			arm.call(Vector2i(shx, sy + 1), Vector2i(cx + fwd * 5, sy + 3), Vector2i(cx + fwd * 8 - (1 if fwd > 0 else 0), hy - 1))
		else:
			arm.call(Vector2i(shx, sy + 1), Vector2i(cx + fwd * 5, sy), Vector2i(cx + fwd * 5 - (1 if fwd > 0 else 0), hy - 1))
	# outline the arms (only where they don't already touch something solid)
	var arms_o := arms.duplicate()
	for y in H:
		for x in W:
			if arms.get_pixel(x, y).a > 0.5: continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < W and q.y < H and arms.get_pixel(q.x, q.y).a > 0.5:
					arms_o.set_pixel(x, y, O)
					break
	# up: arms go behind the head; otherwise in front of the body
	if dir == "up":
		im.blend_rect(arms_o, Rect2i(0, 0, W, H), Vector2i.ZERO)
	# the upper body, cut at the waist with a ragged hem
	for y in range(used.position.y, cut):
		# side on, the body leans forward over its arms: higher rows sit further ahead
		var lean := fwd * ((cut - y) / 6)
		for x in range(used.position.x, used.position.x + used.size.x):
			var c := full.get_pixel(x, y)
			if c.a < 0.5: continue
			var tx := x + dx + lean
			var ty := y + dy
			if tx < 0 or tx >= W or ty < 0 or ty >= H: continue
			im.set_pixel(tx, ty, c)
	# torn hem: under each column of the body, a strip of rag hanging one or two pixels, then the outline
	for x in range(used.position.x, used.position.x + used.size.x):
		var y := cut - 1
		if full.get_pixel(x, y).a < 0.5: continue
		var tx := x + dx
		if tx < 0 or tx >= W: continue
		var hang := 1 + int(hash(Vector2i(x, int(look.get("seed", 0)))) % 3 == 0)
		var rag: Color = full.get_pixel(x, y).darkened(0.25)
		if rag.get_luminance() < 0.08: rag = C.darkened(0.35)
		var ty := y + dy
		if x == used.position.x or x == used.position.x + used.size.x - 1 or full.get_pixel(x - 1, y).a < 0.5 or full.get_pixel(x + 1, y).a < 0.5:
			hang = 0
		for k in hang:
			if ty + 1 + k < H: im.set_pixel(tx, ty + 1 + k, rag)
		if ty + 1 + hang < H: im.set_pixel(tx, ty + 1 + hang, O)
	if dir != "up":
		im.blend_rect(arms_o, Rect2i(0, 0, W, H), Vector2i.ZERO)
	# trim empty rows at the top so the health bar sits just above the head
	var u2 := im.get_used_rect()
	if u2.size.y > 0 and u2.position.y > 0:
		im = im.get_region(Rect2i(0, u2.position.y, W, H - u2.position.y))
	return im

## Takes rows out of the top of a sprite's hair or hat (just under its outline) until nothing stands above
## `top`, so a tall hairdo or helmet doesn't make the wearer look taller. The feet stay where they are.
func _cap_height(im: Image, top: int) -> Image:
	var used := im.get_used_rect()
	var k := top - used.position.y
	if k <= 0 or used.size.y < 12: return im
	var out := Image.create(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8)
	var y0 := used.position.y
	# the outline row on top moves down k rows; the k rows under it are dropped
	out.blit_rect(im, Rect2i(0, y0, im.get_width(), 1), Vector2i(0, y0 + k))
	out.blit_rect(im, Rect2i(0, y0 + 1 + k, im.get_width(), im.get_height() - y0 - 1 - k), Vector2i(0, y0 + 1 + k))
	return out

## Big infected (Brutes, bosses) are made bigger the pixel-art way (Nov 23): instead of stretching the whole
## sprite by an odd factor (which doubles some pixels and not others, eyes and all), columns through the middle
## of the body are repeated to make it broader and rows through the chest and legs to make it taller, and the
## head grows only a little. Every pixel stays one pixel.
func grow_body(im: Image, sc: float, lying := false) -> Image:
	if lying:
		# lying down: broader across the body, the other way round
		im.rotate_90(CLOCKWISE)
		var r := grow_body(im, sc, false)
		r.rotate_90(COUNTERCLOCKWISE)
		return r
	var used := im.get_used_rect()
	if used.size.x < 4 or used.size.y < 8: return im
	var ew := int(round(used.size.x * (sc - 1.0)))
	var eh := int(round(used.size.y * (sc - 1.0) * 0.6))
	var head_end := used.position.y + int(used.size.y * 0.4)
	var ehead := int(round(ew * 0.25))
	var W := im.get_width()
	var H := im.get_height()
	# which columns to repeat: spread through the middle half of the figure
	var cols := func(n: int) -> Dictionary:
		var dd := {}
		var a := used.position.x + int(used.size.x * 0.25)
		var b := used.position.x + int(used.size.x * 0.75)
		for i in n:
			var c := a + int((b - a) * (i + 0.5) / maxf(1.0, float(n)))
			dd[c] = int(dd.get(c, 0)) + 1
		return dd
	var body_cols: Dictionary = cols.call(ew)
	var head_cols: Dictionary = cols.call(ehead)
	var wide := Image.create(W + ew, H, false, Image.FORMAT_RGBA8)
	for y in H:
		var head := y < head_end
		var dup: Dictionary = head_cols if head else body_cols
		var x2 := (ew - ehead) / 2 if head else 0
		for x in W:
			var c := im.get_pixel(x, y)
			for rep in 1 + int(dup.get(x, 0)):
				if x2 < W + ew: wide.set_pixel(x2, y, c)
				x2 += 1
	# which rows to repeat: most through the chest, the rest through the legs
	var rows := {}
	var et := int(round(eh * 0.6))
	var bands := [[0.45, 0.7, et], [0.74, 0.9, eh - et]]
	for bnd in bands:
		var a := used.position.y + int(used.size.y * float(bnd[0]))
		var b := used.position.y + int(used.size.y * float(bnd[1]))
		for i in int(bnd[2]):
			var r := a + int((b - a) * (i + 0.5) / maxf(1.0, float(bnd[2])))
			rows[r] = int(rows.get(r, 0)) + 1
	var out := Image.create(W + ew, H + eh, false, Image.FORMAT_RGBA8)
	var y2 := 0
	for y in H:
		for rep in 1 + int(rows.get(y, 0)):
			out.blit_rect(wide, Rect2i(0, y, W + ew, 1), Vector2i(0, y2))
			y2 += 1
	return out

func get_char(look: Dictionary, dir: String, frame: int, anim := "walk") -> ImageTexture:
	frame = char_frame(look, frame, anim)
	return cached("ch|%s|%s|%d|%s" % [look_key(look), dir, frame, anim], func(): return shade_pass(char_image(look, dir, frame, anim), 0.7) if detail else char_image(look, dir, frame, anim))

## Dec 5 (Daniel: "the game still lags a ton and sometimes crashes"): callers pass running counters (standing still
## passes anim_t / 0.16, which goes up forever), and the picture cache was keyed on the raw number. Every new
## number built a new person picture (several sheets layered and shaded) and kept it for good: about 6 a second for
## you standing still, more for every standing neighbour. That was steady extra work and memory that grew until the
## game ran out. The number is folded onto the frames the animation really has first, so each picture is built once.
func char_frame(look: Dictionary, frame: int, anim: String) -> int:
	if look.get("crawl", false): return posmod(frame, 4)
	if MiChars.FARM_ANIMS.has(anim):
		var P := MiChars.farm_poses()
		if P.has("anims") and P.anims.has(anim): return posmod(frame, maxi(1, int(P.anims[anim].n)))
	if MiChars.ANIMS.has(anim): return posmod(frame, int(MiChars.ANIMS[anim][1]))
	return posmod(frame, 4)

## Head and shoulders, used in dialogue boxes, shops and the social tab.
func get_portrait(look: Dictionary, frame := 0, mood := "neutral") -> ImageTexture:
	if look.has("face_id") and not look.get("infected", false):
		var face := Faces.texture(str(look.face_id), mood)      # Dec 14: these don't blink
		if face != null: return face
	if MiChars.pg_available() and not look.get("infected", false):
		var pg := cached("pg|%d|%s" % [frame, look_key(look)], func(): return MiChars.portrait(look, frame))
		if pg != null: return pg
	return cached("pt|" + look_key(look), func():
		var im := char_image(look, "down", 0)
		if MiChars.available() and im.get_width() == 16:
			# generator people are shorter: frame the head and shoulders from the top of the sprite
			var top := im.get_used_rect().position.y
			return im.get_region(Rect2i(0, maxi(0, top - 1), 16, 18))
		return im.get_region(Rect2i(0, 0, im.get_width(), 18 if im.get_width() > 16 else 18)) if im.get_width() > 16 else im.get_region(Rect2i(0, 1, 16, 18)))

func _draw_character(L: Dictionary, dir: String, frame: int) -> Image:
	var x := img(CHAR_W, CHAR_H)
	var infected: bool = L.get("infected", false)
	var skin = L.skin; var hair = L.hair; var shirt = L.shirt; var pants = L.pants
	var skinD := shade(skin, -0.16); var skinL := shade(skin, 0.1)
	var hairD := shade(hair, -0.28); var hairL := shade(hair, 0.18)
	var shirtD := shade(shirt, -0.25); var shirtL := shade(shirt, 0.12)
	var pantsD := shade(pants, -0.28)
	var shoe := "#3a2a22"; var shoeL := "#5a4436"
	var side := dir == "left"
	var st: String = L.hair_style
	var by := 1 if (frame == 1 or frame == 3) else 0      # body bob on step frames
	var hunch := 2 if infected else 0                       # the infected stoop forward
	var hx := -1 if (infected and side) else 0              # and lean their head out
	var ty := 15 + by + hunch / 2                           # torso top
	var hy := 2 + by + hunch                                # hair top
	var head_y := 4 + by + hunch                            # face top

	# ---- legs and shoes (rows 24-31)
	if side:
		match frame:
			1:
				R(x, 4, 23, 3, 6, pants); R(x, 9, 23, 3, 5, pantsD); R(x, 2, 29, 5, 2, shoe); R(x, 9, 28, 4, 2, shoe)
			3:
				R(x, 9, 23, 3, 6, pants); R(x, 5, 23, 3, 5, pantsD); R(x, 9, 29, 5, 2, shoe); R(x, 4, 28, 4, 2, shoe)
			_:
				R(x, 6, 23, 4, 6, pants); R(x, 6, 23, 1, 6, shade(pants, 0.08)); R(x, 4, 29, 6, 2, shoe); R(x, 4, 29, 2, 1, shoeL)
	else:
		var l_up := 1 if frame == 1 else 0
		var r_up := 1 if frame == 3 else 0
		R(x, 4, 23, 8, 1, pantsD)
		R(x, 4, 24, 3, 5 - l_up, pants); R(x, 9, 24, 3, 5 - r_up, pants)
		R(x, 6, 24, 1, 5 - l_up, pantsD); R(x, 11, 24, 1, 5 - r_up, pantsD)
		R(x, 4, 29 - l_up, 3, 2, shoe); R(x, 9, 29 - r_up, 3, 2, shoe)
		P(x, 4, 29 - l_up, shoeL); P(x, 9, 29 - r_up, shoeL)

	# ---- long hair behind the head and body
	if dir == "down":
		if st == "Long": R(x, 2, hy + 3, 12, 15, hairD)
		if st == "Bob": R(x, 2, hy + 3, 12, 9, hairD)

	# ---- torso (rows 15-22)
	var tx := 5 if side else 4
	var tw := 6 if side else 8
	R(x, tx, ty, tw, 8, shirt)
	R(x, tx, ty, 1, 8, shirtL)                       # light from the upper left
	R(x, tx + tw - 1, ty, 1, 8, shirtD)
	R(x, tx, ty + 7, tw, 1, shirtD)                  # hem
	if not side: R(x, 5, ty, 6, 1, shirtL)           # shoulders
	match L.shirt_style:
		"Jacket":
			if dir == "down":
				R(x, 7, ty, 2, 8, "#e8e0d0"); R(x, 7, ty + 2, 2, 6, shade("#e8e0d0", -0.12))
				P(x, 6, ty, shirtD); P(x, 9, ty, shirtD); P(x, 6, ty + 4, "#d8c070")
			elif side:
				R(x, 5, ty, 1, 8, shirtD); P(x, 6, ty + 4, "#d8c070")
			else:
				R(x, 7, ty, 2, 1, shirtD)
		"Hoodie":
			if dir == "down":
				R(x, 6, ty + 4, 4, 2, shirtD); P(x, 7, ty + 1, "#e8e0d0"); P(x, 8, ty + 1, "#e8e0d0"); P(x, 7, ty + 2, "#e8e0d0"); P(x, 8, ty + 3, "#e8e0d0")
			elif dir == "up":
				R(x, 5, ty - 1, 6, 3, shirtD); R(x, 6, ty, 4, 1, shirt)
			else:
				R(x, 9, ty - 1, 3, 3, shirtD)
		"Overalls":
			if not side:
				R(x, 5, ty + 3, 6, 5, pants); R(x, 5, ty, 1, 3, pants); R(x, 10, ty, 1, 3, pants)
				R(x, 5, ty + 3, 6, 1, shade(pants, 0.1))
				if dir == "down": P(x, 5, ty + 3, "#d8c040"); P(x, 10, ty + 3, "#d8c040"); R(x, 7, ty + 5, 2, 1, pantsD)
			else:
				R(x, 5, ty + 3, 6, 5, pants); R(x, 8, ty, 1, 3, pants)
		"Vest":
			if not side:
				R(x, 6, ty, 4, 8, "#e8e0d0"); R(x, 6, ty, 1, 8, shade("#e8e0d0", -0.12))
				R(x, 4, ty, 2, 8, shirt); R(x, 10, ty, 2, 8, shirtD)
				if dir == "down": P(x, 5, ty + 3, "#d8c070"); P(x, 5, ty + 5, "#d8c070")
			else:
				R(x, 5, ty, 3, 8, shirtD)
		_:
			if dir == "down": R(x, 6, ty, 4, 1, shirtD); P(x, 7, ty + 1, shirtD); P(x, 8, ty + 1, shirtD)
	R(x, tx, ty + 8, tw, 1, shade(pants, -0.35))     # belt line
	if infected:
		# torn, stained clothing: ragged hem, holes and grime (no gore)
		for i in tw:
			if hash2(i, 3, 17) < 0.45: x.set_pixel(tx + i, ty + 7, Color(0, 0, 0, 0))
		for i in 4:
			P(x, tx + 1 + int(hash2(i, 1, 9) * (tw - 2)), ty + 1 + int(hash2(i, 2, 9) * 5), shade(shirt, -0.5))
		P(x, tx + 2, ty + 3, skinD); P(x, tx + tw - 3, ty + 5, skinD)

	# ---- arms
	var swing := 1 if frame == 1 else (-1 if frame == 3 else 0)
	if side:
		if infected:
			R(x, 1, ty + 2, 7, 2, shirt); R(x, 1, ty + 3, 7, 1, shirtD); R(x, 0, ty + 2, 2, 2, skin)
		else:
			R(x, 7, ty + 1 + swing, 2, 6, shirtD); R(x, 7, ty + 1 + swing, 1, 6, shirt); R(x, 7, ty + 7 + swing, 2, 1, skin)
	else:
		if infected and dir == "down":
			R(x, 2, ty + 1, 2, 3, shirt); R(x, 12, ty + 1, 2, 3, shirt)
			R(x, 2, ty + 4, 2, 1, skin); R(x, 12, ty + 4, 2, 1, skin)
		else:
			R(x, 2, ty + 1 + swing, 2, 6, shirt); R(x, 12, ty + 1 - swing, 2, 6, shirtD)
			R(x, 2, ty + 1 + swing, 1, 6, shirtL)
			R(x, 2, ty + 7 + swing, 2, 1, skin); R(x, 12, ty + 7 - swing, 2, 1, skin)

	# ---- head (10 wide, rows 4-13) and neck
	R(x, 6, head_y + 10, 4, 1, skinD)
	if side:
		R(x, 4 + hx, head_y, 9, 10, skin); R(x, 5 + hx, head_y + 9, 7, 1, skinD)
		P(x, 3 + hx, head_y + 6, skin)                     # nose
		P(x, 4 + hx, head_y + 8, skinD)
	else:
		R(x, 3, head_y + 1, 10, 8, skin); R(x, 4, head_y, 8, 10, skin)
		R(x, 4, head_y + 9, 8, 1, skinD); R(x, 3, head_y + 8, 1, 1, skinD); R(x, 12, head_y + 1, 1, 8, skinD)
		R(x, 4, head_y + 1, 1, 3, skinL)
	if infected:
		for i in 3:
			P(x, 4 + int(hash2(i, 5, 21) * 8), head_y + 2 + int(hash2(i, 6, 21) * 6), skinD)

	# ---- face
	var face: String = L.face
	var eye = L.eyes
	var eye_top := shade(eye, -0.35)
	if infected:
		eye = shade(L.eyes, 0.25); eye_top = L.eyes
	var ey := head_y + 5
	if dir == "down":
		P(x, 5, ey, eye_top); P(x, 5, ey + 1, eye); P(x, 10, ey, eye_top); P(x, 10, ey + 1, eye)
		if not infected:
			P(x, 6, ey + 1, "#f4f4f0"); P(x, 9, ey + 1, "#f4f4f0")
			P(x, 7, ey + 4, shade(skin, -0.3)); P(x, 8, ey + 4, shade(skin, -0.3))
		else:
			P(x, 5, ey + 2, skinD); P(x, 10, ey + 2, skinD)          # tired shadows
			P(x, 7, ey + 4, shade(skin, -0.45)); P(x, 8, ey + 4, shade(skin, -0.45)); P(x, 9, ey + 4, shade(skin, -0.45))
		if face == "Freckles": P(x, 4, ey + 3, skinD); P(x, 6, ey + 3, skinD); P(x, 9, ey + 3, skinD); P(x, 11, ey + 3, skinD)
		if face == "Rosy": R(x, 4, ey + 2, 2, 1, "#e88a8a"); R(x, 10, ey + 2, 2, 1, "#e88a8a")
		if face == "Stubble": R(x, 5, ey + 3, 6, 2, Color(0.16, 0.12, 0.08, 0.3))
		if face == "Beard":
			R(x, 4, ey + 3, 8, 3, hair); R(x, 5, ey + 6, 6, 1, hairD); R(x, 7, ey + 4, 2, 1, shade(skin, -0.3))
	elif side:
		P(x, 5 + hx, ey, eye_top); P(x, 5 + hx, ey + 1, eye)
		if not infected: P(x, 6 + hx, ey + 1, "#f4f4f0")
		P(x, 5 + hx, ey + 4, shade(skin, -0.3))
		if face == "Beard": R(x, 4 + hx, ey + 3, 6, 3, hair)
		if face == "Freckles": P(x, 6 + hx, ey + 3, skinD); P(x, 8 + hx, ey + 3, skinD)
		if face == "Rosy": R(x, 6 + hx, ey + 2, 2, 1, "#e88a8a")
		if face == "Stubble": R(x, 4 + hx, ey + 3, 5, 2, Color(0.16, 0.12, 0.08, 0.3))

	# ---- hair
	if dir == "up":
		if st == "Buzz":
			R(x, 4, hy + 2, 8, 9, hairD); R(x, 3, hy + 3, 10, 6, hairD)
		else:
			R(x, 4, hy, 8, 12, hair); R(x, 3, hy + 1, 10, 10, hair); R(x, 4, hy + 1, 3, 1, hairL)
			R(x, 4, hy + 11, 8, 1, hairD)
		if st == "Long": R(x, 2, hy + 3, 12, 15, hair); R(x, 2, hy + 17, 12, 1, hairD)
		if st == "Bob": R(x, 2, hy + 3, 12, 10, hair); R(x, 2, hy + 12, 12, 1, hairD)
		if st == "Ponytail": R(x, 7, hy + 10, 2, 7, hair); R(x, 7, hy + 9, 2, 1, "#c8402a")
		if st == "Curly":
			R(x, 2, hy, 12, 10, hair)
			for i in 6: P(x, 2 + i * 2, hy + 10, hair)
		if st == "Spiky":
			for sx in [4, 7, 10]: P(x, sx, hy - 1, hair); P(x, sx + 1, hy - 2, hair)
	elif side:
		R(x, 4 + hx, hy, 9, 4, hair); R(x, 8 + hx, hy, 5, 9, hair)
		R(x, 5 + hx, hy, 4, 1, hairL); R(x, 4 + hx, hy + 3, 3, 1, hairD)
		if st == "Long": R(x, 9 + hx, hy, 5, 16, hair); R(x, 13 + hx, hy + 2, 1, 14, hairD)
		if st == "Bob": R(x, 8 + hx, hy, 6, 11, hair); R(x, 13 + hx, hy + 2, 1, 9, hairD)
		if st == "Ponytail": R(x, 13 + hx, hy + 4, 2, 7, hair); P(x, 13 + hx, hy + 3, "#c8402a")
		if st == "Curly":
			R(x, 3 + hx, hy - 1, 10, 5, hair); R(x, 9 + hx, hy, 5, 10, hair)
			for i in 4: P(x, 13 + hx, hy + 2 + i * 2, hairD)
		if st == "Spiky":
			for sx in [5, 8, 11]: P(x, sx + hx, hy - 1, hair); P(x, sx + 1 + hx, hy - 2, hair)
		if st == "Buzz":
			R(x, 4 + hx, hy, 9, 4, Color(0, 0, 0, 0)); R(x, 8 + hx, hy, 5, 9, Color(0, 0, 0, 0))
			R(x, 4 + hx, hy + 2, 9, 2, hairD); R(x, 9 + hx, hy + 2, 4, 6, hairD)
	else:
		if st == "Buzz":
			R(x, 4, hy + 2, 8, 2, hairD); R(x, 3, hy + 3, 1, 3, hairD); R(x, 12, hy + 3, 1, 3, hairD)
		else:
			R(x, 4, hy, 8, 1, hair); R(x, 3, hy + 1, 10, 3, hair); R(x, 2, hy + 2, 1, 4, hair); R(x, 13, hy + 2, 1, 4, hair)
			R(x, 5, hy + 1, 3, 1, hairL)
			R(x, 3, hy + 4, 1, 3, hair); R(x, 12, hy + 4, 1, 3, hair)    # sideburns
			# fringe
			R(x, 4, hy + 4, 8, 1, hair); P(x, 6, hy + 5, hair); P(x, 10, hy + 5, hair)
			if st == "Short": R(x, 4, hy + 4, 8, 1, hairD)
			if st == "Long": R(x, 2, hy + 4, 2, 13, hair); R(x, 12, hy + 4, 2, 13, hair); R(x, 2, hy + 16, 2, 1, hairD); R(x, 12, hy + 16, 2, 1, hairD)
			if st == "Bob": R(x, 2, hy + 4, 2, 8, hair); R(x, 12, hy + 4, 2, 8, hair)
			if st == "Ponytail": R(x, 13, hy + 4, 2, 6, hair); P(x, 13, hy + 3, "#c8402a")
			if st == "Curly":
				R(x, 1, hy + 1, 14, 4, hair); R(x, 2, hy + 5, 2, 4, hair); R(x, 12, hy + 5, 2, 4, hair)
				for i in 7: P(x, 1 + i * 2, hy, hair)
				for i in 3: P(x, 3 + i * 4, hy + 2, hairL)
			if st == "Spiky":
				for sx in [4, 7, 10]: P(x, sx, hy - 1, hair); P(x, sx + 1, hy - 2, hair)
				P(x, 7, hy + 5, hair)
	if infected:
		for i in 3: x.set_pixel(3 + int(hash2(i, 9, 33) * 10), hy + 1, Color(0, 0, 0, 0))   # patchy hair

	# ---- accessories
	var ac = L.get("acc_color", "#b5442f")
	var acD := shade(ac, -0.3)
	var acL := shade(ac, 0.15)
	match L.get("acc", "None"):
		"Cap":
			if side:
				R(x, 4 + hx, hy - 1, 9, 4, ac); R(x, 5 + hx, hy - 1, 4, 1, acL); R(x, 1 + hx, hy + 3, 6, 1, acD)
			else:
				R(x, 3, hy - 1, 10, 4, ac); R(x, 4, hy - 2, 8, 1, ac); R(x, 4, hy - 1, 3, 1, acL)
				if dir == "down": R(x, 2, hy + 3, 12, 1, acD); P(x, 7, hy, acD)
		"Beanie":
			if side: R(x, 4 + hx, hy - 1, 9, 4, ac); R(x, 4 + hx, hy + 3, 9, 1, acD)
			else: R(x, 3, hy - 1, 10, 4, ac); R(x, 3, hy + 3, 10, 1, acD); R(x, 4, hy - 2, 8, 1, ac); P(x, 7, hy - 3, acL); P(x, 8, hy - 3, acL)
		"Glasses":
			if dir == "down":
				R(x, 4, ey - 1, 3, 1, "#222222"); R(x, 9, ey - 1, 3, 1, "#222222")
				P(x, 4, ey, "#222222"); P(x, 6, ey, "#222222"); P(x, 9, ey, "#222222"); P(x, 11, ey, "#222222"); R(x, 7, ey - 1, 2, 1, "#555555")
				R(x, 4, ey + 2, 3, 1, "#222222"); R(x, 9, ey + 2, 3, 1, "#222222")
			elif side:
				R(x, 4 + hx, ey - 1, 3, 1, "#222222"); R(x, 7 + hx, ey - 1, 4, 1, "#555555"); R(x, 4 + hx, ey + 2, 3, 1, "#222222")
		"Bandana":
			# worn over the mouth and nose against dust and worse
			if dir == "down": R(x, 3, ey + 2, 10, 4, ac); R(x, 5, ey + 6, 6, 1, ac); P(x, 7, ey + 7, acD); R(x, 3, ey + 2, 10, 1, acD)
			elif side: R(x, 3 + hx, ey + 2, 7, 4, ac); R(x, 3 + hx, ey + 2, 7, 1, acD)
			else: R(x, 4, ey + 3, 8, 1, ac)
		"Headband":
			R(x, 4 + hx if side else 2, hy + 3, 9 if side else 12, 1, ac)
			if side or dir == "up": R(x, 12 + hx if side else 9, hy + 3, 2, 3, acD)
		"Scarf":
			R(x, 5 if side else 4, ty - 1, 6 if side else 8, 2, ac); R(x, 5 if side else 4, ty, 6 if side else 8, 1, acD)
			if dir == "down": R(x, 9, ty + 1, 2, 4, acD); P(x, 9, ty + 5, ac)
			elif side: R(x, 10, ty + 1, 2, 4, acD)
	return outline(x, "#22161a")

# ---------------------------------------------------------------- item icons (16x16)
func get_icon(id: String, tier: int = 0) -> ImageTexture:
	return cached("ic|%s|%d" % [id, tier], func(): return icon_image(id, tier))

func icon_image(id: String, tier: int) -> Image:
	var x := img(16, 16)
	var it: Dictionary = Data.items.get(id, {})
	if tier > 0 and has_override("icons/%s_t%d.png" % [id, tier]):
		var ti: Image = override("icons/%s_t%d.png" % [id, tier]).get_image().duplicate()
		if ti.is_compressed(): ti.decompress()
		ti.convert(Image.FORMAT_RGBA8)
		return ti
	if has_override("icons/%s.png" % id) and (tier == 0 or Data.tool_defs.has(id)):
		var oi: Image = override("icons/%s.png" % id).get_image().duplicate()
		if oi.is_compressed(): oi.decompress()
		oi.convert(Image.FORMAT_RGBA8)
		if tier > 0:
			# upgraded tools: the grey metal takes the tier's colour, shading kept
			var tc := Color(Data.tool_tiers[clampi(tier, 0, 5)].color)
			for yy in oi.get_height():
				for xx in oi.get_width():
					var c := oi.get_pixel(xx, yy)
					if c.a > 0 and c.s < 0.22 and c.v > 0.3:
						var k := c.v / 0.75
						oi.set_pixel(xx, yy, Color(minf(1.0, tc.r * k), minf(1.0, tc.g * k), minf(1.0, tc.b * k), c.a))
		return oi
	if it.has("icon") and it.icon.s == "obj":
		return outline(obj_icon(it.icon.obj), "#1a1414")
	if it.has("icon") and it.icon.s == "weapon":
		IconGen.weapon(x, Data.weapons[it.icon.id])
	elif it.has("icon") and it.icon.s == "gear":
		IconGen.gear(x, Data.gear[it.icon.id])
	elif it.has("icon") and (str(it.icon.s).begins_with("a_") or str(it.icon.s).begins_with("m_")):
		IconGen.small(x, it.icon)
	elif it.has("icon"):
		_draw_icon(x, it.icon, tier)
	else:
		R(x, 4, 4, 8, 8, "#ff00ff")
	return outline(x, "#1a1414")

func _diag(x: Image, x0: int, y0: int, n: int, w: int, c) -> void:
	for i in n:
		R(x, x0 + i, y0 - i, w, w, c)

func _draw_icon(x: Image, ic: Dictionary, tier: int) -> void:
	var c = ic.get("c", "#c0c0c0")
	var c2 = ic.get("c2", shade(c, -0.35))
	var hi := shade(c, 0.4)
	var T2: Dictionary = Data.tool_tiers[clamp(tier, 0, 5)]
	var handle := "#8a6040"; var handleD := "#5e3c1e"
	match ic.s:
		"tool_hoe": _diag(x, 3, 14, 9, 2, handle); R(x, 9, 2, 6, 3, T2.color); R(x, 13, 2, 2, 5, T2.dark)
		"tool_pickaxe": _diag(x, 3, 14, 9, 2, handle); R(x, 6, 3, 9, 2, T2.color); R(x, 5, 4, 2, 2, T2.dark); R(x, 14, 4, 1, 3, T2.dark)
		"tool_axe": _diag(x, 3, 14, 9, 2, handle); R(x, 10, 1, 4, 6, T2.color); R(x, 13, 1, 2, 6, T2.dark)
		"tool_watering_can":
			R(x, 2, 6, 9, 8, T2.color); R(x, 2, 12, 9, 2, T2.dark); R(x, 11, 7, 4, 2, T2.color); R(x, 13, 5, 2, 2, T2.color); R(x, 4, 3, 5, 2, T2.dark); P(x, 3, 7, shade(T2.color, 0.4))
		"tool_scythe": R(x, 11, 2, 2, 13, handle); R(x, 9, 9, 3, 1, handleD); R(x, 3, 2, 8, 2, T2.color); R(x, 1, 3, 3, 2, T2.color); R(x, 0, 5, 2, 2, T2.color); R(x, 4, 4, 7, 1, T2.dark)
		"tool_fishing_rod":
			_diag(x, 2, 15, 13, 1, "#a07a48"); R(x, 3, 12, 3, 3, "#4a4a52")
			for i in 6: P(x, 14, 3 + i * 2, "#e8e8e8")
			P(x, 14, 14, "#c0504d")
		"club": _diag(x, 3, 14, 10, 2, "#9a7a50"); R(x, 9, 2, 5, 5, "#a8865a"); R(x, 10, 4, 4, 1, "#c8c8d0"); R(x, 9, 6, 2, 1, "#c8c8d0")
		"seed": R(x, 3, 2, 10, 12, "#e8dcc0"); R(x, 3, 2, 10, 2, "#c8b890"); R(x, 5, 6, 6, 5, c); P(x, 6, 7, hi); R(x, 6, 12, 4, 1, "#a89870")
		"crop_root": R(x, 4, 7, 8, 7, c); R(x, 5, 6, 6, 1, c); P(x, 5, 8, hi); P(x, 7, 14, c2); R(x, 6, 2, 1, 4, "#4a9a3a"); R(x, 9, 2, 1, 4, "#62b04a"); R(x, 7, 1, 2, 5, "#3f8a2f")
		"crop_vine":
			for i in 10: R(x, 3 + i, 12 - int(i * 0.8), 2, 2, c)
			P(x, 6, 9, hi); R(x, 12, 2, 2, 3, "#3f8a2f")
		"crop_bush": R(x, 3, 4, 10, 10, c); R(x, 4, 3, 8, 12, c); R(x, 2, 6, 12, 6, c); P(x, 5, 6, hi); P(x, 6, 5, hi); R(x, 6, 2, 4, 2, "#3f8a2f"); R(x, 4, 12, 9, 2, c2)
		"crop_tall":
			R(x, 5, 2, 6, 12, c)
			for r in range(3, 13, 2): R(x, 6, r, 4, 1, shade(c, -0.15))
			R(x, 3, 8, 2, 7, "#62b04a"); R(x, 11, 9, 2, 6, "#3f8a2f")
		"crop_big":
			R(x, 2, 5, 12, 9, c); R(x, 3, 4, 10, 11, c)
			for i in range(4, 13, 3): R(x, i, 5, 1, 9, c2)
			P(x, 4, 6, hi); R(x, 7, 2, 2, 3, "#5a4430")
		"crop_leafy": R(x, 2, 4, 12, 10, "#62b04a"); R(x, 4, 5, 8, 8, c); R(x, 5, 6, 6, 6, shade(c, 0.2)); R(x, 7, 7, 1, 5, "#e8f4e0")
		"leaf":
			R(x, 7, 9, 1, 6, "#3f8a2f")
			for i in 4: R(x, 4 + i, 3 + i, 2, 6 - i, c); R(x, 9, 4 + i, 3 - i / 2, 4, c2)
		"flower": R(x, 7, 8, 2, 7, "#3f8a2f"); R(x, 5, 3, 6, 6, c); R(x, 4, 4, 8, 4, c); R(x, 7, 5, 2, 2, "#c08a20")
		"berry":
			for b in [[4, 6], [8, 5], [6, 9], [10, 9], [3, 10]]: R(x, b[0], b[1], 3, 3, c); P(x, b[0], b[1], hi)
			R(x, 7, 2, 1, 4, "#3f8a2f"); R(x, 8, 2, 3, 1, "#3f8a2f")
		"nut": R(x, 4, 5, 8, 9, c); R(x, 5, 4, 6, 11, c); R(x, 4, 3, 8, 3, "#c8a070"); P(x, 6, 8, hi)
		"mushroom": R(x, 3, 4, 10, 4, c); R(x, 4, 3, 8, 1, c); R(x, 6, 8, 4, 6, "#f0e8d8"); P(x, 5, 5, "#a08a70"); P(x, 10, 5, "#a08a70")
		"fish": R(x, 2, 6, 10, 5, c); R(x, 3, 5, 8, 7, c); R(x, 11, 5, 3, 2, c2); R(x, 11, 10, 3, 2, c2); R(x, 12, 7, 2, 3, c2); P(x, 4, 7, "#1a1a1a"); R(x, 4, 10, 7, 1, c2); P(x, 6, 6, hi)
		"paper": R(x, 3, 3, 10, 11, "#c8c0a8"); R(x, 4, 5, 8, 1, "#8a8478"); R(x, 4, 8, 6, 1, "#8a8478"); R(x, 4, 11, 7, 1, "#8a8478"); R(x, 9, 3, 4, 4, "#a8a088")
		"can": R(x, 4, 3, 8, 11, c); R(x, 4, 3, 8, 2, "#c0c0c8"); R(x, 4, 12, 8, 2, "#a0a0a8"); R(x, 5, 6, 6, 4, "#e8e0c0")
		"log": R(x, 2, 5, 12, 7, "#8a6040"); R(x, 2, 5, 12, 2, "#a07a50"); R(x, 12, 5, 3, 7, "#c8a070"); P(x, 13, 8, "#8a6040"); R(x, 4, 9, 6, 1, "#6a4428")
		"stone": R(x, 3, 6, 10, 7, "#8a8a90"); R(x, 4, 5, 8, 9, "#8a8a90"); R(x, 5, 6, 4, 2, "#acacb2"); R(x, 4, 12, 9, 1, "#66666c")
		"fiber":
			for i in 5: R(x, 4 + i * 2, 3 + i % 2, 1, 11, "#7aa04a" if i % 2 else "#9ac06a")
			R(x, 3, 9, 10, 2, "#c8a870")
		"clay": R(x, 3, 6, 10, 8, "#b06a4a"); R(x, 4, 5, 8, 2, "#c88060"); P(x, 6, 7, "#d89a7a")
		"scrap": R(x, 3, 8, 7, 5, "#8a8a92"); R(x, 7, 4, 6, 6, "#6a6a72"); R(x, 4, 9, 3, 1, "#b8b8c0"); R(x, 10, 5, 2, 2, "#a8783a")
		"cloth": R(x, 3, 4, 10, 9, "#9a8a7a"); R(x, 3, 4, 10, 2, "#b8a898"); R(x, 6, 7, 1, 4, "#7a6a5a"); P(x, 11, 12, "#7a6a5a")
		"coal": R(x, 3, 6, 10, 7, "#222226"); R(x, 4, 5, 7, 9, "#222226"); P(x, 5, 7, "#5a5a64"); P(x, 9, 9, "#4a4a54")
		"ore":
			R(x, 3, 5, 10, 8, "#6a6a70"); R(x, 4, 4, 8, 10, "#6a6a70")
			for p in [[5, 6], [9, 7], [7, 10], [10, 11]]: R(x, p[0], p[1], 2, 2, c); P(x, p[0], p[1], hi)
		"bar": R(x, 2, 7, 12, 5, c); R(x, 4, 5, 10, 3, hi); R(x, 2, 11, 12, 1, c2); R(x, 13, 6, 1, 6, c2)
		"gem": R(x, 5, 3, 6, 2, hi); R(x, 3, 5, 10, 3, c); R(x, 4, 8, 8, 2, c); R(x, 5, 10, 6, 2, c2); R(x, 7, 12, 2, 2, c2); P(x, 5, 5, "#ffffff")
		"fossil":
			R(x, 2, 3, 12, 11, "#b0a490"); R(x, 7, 5, 1, 8, "#6a5e4a")
			for i in 4: P(x, 6 - i, 6 + i, "#6a5e4a"); P(x, 8 + i, 6 + i, "#6a5e4a")
		"geode": R(x, 3, 4, 10, 9, c); R(x, 2, 6, 12, 5, c); P(x, 5, 6, shade(c, 0.3)); R(x, 4, 11, 8, 1, shade(c, -0.3)); P(x, 9, 8, shade(c, -0.25))
		"artifact_old_phone":
			R(x, 5, 2, 7, 12, "#2a2a30"); R(x, 6, 3, 5, 9, "#4a6a8a")
			for i in 4: P(x, 7 + i % 3, 4 + i * 2, "#a8c8e0")
		"artifact_rusted_key": R(x, 3, 4, 5, 5, "#a8683a"); R(x, 4, 5, 3, 3, "#5a3a22"); R(x, 7, 6, 7, 2, "#a8683a"); R(x, 11, 8, 1, 2, "#a8683a"); R(x, 13, 8, 1, 2, "#a8683a")
		"artifact_faded_postcard": R(x, 2, 4, 12, 9, "#e8dcc0"); R(x, 3, 5, 6, 7, "#7ab0d0"); R(x, 3, 9, 6, 3, "#e0c890"); P(x, 7, 6, "#f0d040"); R(x, 10, 6, 3, 1, "#a89878"); R(x, 10, 8, 3, 1, "#a89878")
		"artifact_toy_robot": R(x, 5, 3, 6, 5, "#a0a8b0"); R(x, 4, 8, 8, 5, "#c0504d"); P(x, 6, 5, "#f0e060"); P(x, 9, 5, "#f0e060"); R(x, 5, 13, 2, 2, "#606870"); R(x, 9, 13, 2, 2, "#606870"); R(x, 7, 1, 2, 2, "#606870")
		"artifact_radio_dial":
			R(x, 3, 3, 10, 10, "#3a3a40"); R(x, 4, 4, 8, 8, "#d8c890"); R(x, 7, 5, 2, 4, "#c0504d")
			for i in 4: P(x, 5 + i * 2, 11, "#5a5040")
		"bottle": R(x, 5, 5, 6, 9, "#8ac8e8"); R(x, 6, 2, 4, 3, "#c8e8f8"); R(x, 6, 1, 4, 1, "#3f6fb5"); R(x, 5, 9, 6, 5, "#5aa0d8"); P(x, 6, 6, "#ffffff")
		"bread":
			R(x, 2, 6, 12, 7, "#c8904a"); R(x, 3, 5, 10, 2, "#d8a45a")
			for i in range(4, 13, 3): P(x, i, 6, "#a8703a")
		"dish": R(x, 1, 10, 14, 3, "#e8e8e0"); R(x, 2, 12, 12, 1, "#b8b8b0"); R(x, 3, 6, 10, 5, c); P(x, 5, 7, shade(c, 0.4)); R(x, 9, 5, 3, 2, "#62b04a")
		"bowl": R(x, 2, 8, 12, 5, "#a8825a"); R(x, 4, 13, 8, 1, "#8a6a40"); R(x, 3, 6, 10, 3, c); P(x, 5, 6, shade(c, 0.4)); P(x, 9, 7, "#62b04a"); R(x, 6, 2, 1, 3, Color(1, 1, 1, 0.6)); R(x, 9, 3, 1, 2, Color(1, 1, 1, 0.6))
		"hay":
			R(x, 2, 5, 12, 9, "#e0c070"); R(x, 2, 5, 12, 2, "#f0d890"); R(x, 5, 5, 1, 9, "#a8803a"); R(x, 10, 5, 1, 9, "#a8803a")
			for i in 4:
				P(x, 3 + i * 3, 9, "#c8a050")
		"egg":
			var big: bool = ic.get("big", false)
			var ew := 8 if big else 6
			var eh := 10 if big else 8
			var ex := 8 - ew / 2
			var ey := 14 - eh
			R(x, ex + 1, ey, ew - 2, eh, c); R(x, ex, ey + 2, ew, eh - 3, c); P(x, ex + 2, ey + 2, "#ffffff"); R(x, ex + 1, ey + eh - 1, ew - 2, 1, shade(c, -0.15))
		"fur":
			R(x, 3, 5, 10, 8, c); R(x, 2, 7, 12, 4, c); R(x, 4, 4, 8, 1, shade(c, 0.15))
			for i in 5:
				P(x, 3 + i * 2, 12 + i % 2, shade(c, -0.2)); P(x, 6, 7, shade(c, 0.25))
		"kit": R(x, 2, 6, 12, 8, "#c8a070"); R(x, 2, 6, 12, 1, "#e0c090"); R(x, 2, 9, 12, 1, "#a8804a"); R(x, 5, 3, 6, 3, "#8a3a2a"); R(x, 4, 4, 8, 2, "#8a3a2a"); R(x, 7, 10, 2, 3, "#6a4a2e")
		"machete": _diag(x, 3, 13, 10, 2, "#c8ccd4"); _diag(x, 4, 13, 9, 1, "#eef2f8"); R(x, 1, 12, 4, 3, "#5a3a22"); R(x, 2, 13, 2, 1, "#7a5a3a"); P(x, 13, 2, "#9aa0a8")
		"cup": R(x, 3, 6, 9, 8, "#e8e0d0"); R(x, 4, 7, 7, 3, c); R(x, 12, 8, 2, 4, "#e8e0d0"); R(x, 3, 14, 9, 1, "#b8b0a0"); R(x, 6, 2, 1, 3, Color(1, 1, 1, 0.6)); R(x, 9, 3, 1, 2, Color(1, 1, 1, 0.6))
		"pie":
			R(x, 1, 9, 14, 4, "#c89050"); R(x, 2, 8, 12, 1, "#e0b070"); R(x, 3, 9, 10, 2, c)
			for i in 3:
				R(x, 3 + i * 4, 9, 1, 2, "#e0b070"); R(x, 1, 13, 14, 1, "#e8e8e0")
		"bar_snack": R(x, 2, 6, 12, 6, c); R(x, 2, 6, 12, 1, shade(c, 0.3)); P(x, 4, 8, "#e8d8a0"); P(x, 8, 9, "#8a2a4a"); P(x, 11, 8, "#e8d8a0"); R(x, 2, 12, 12, 1, shade(c, -0.3))
		"nails":
			R(x, 2, 6, 12, 8, "#5a6a3e"); R(x, 2, 6, 12, 2, "#7a8a56")
			for i in 5:
				R(x, 3 + i * 2, 2, 1, 5, "#a8a8b0"); P(x, 3 + i * 2, 2, "#d8d8e0")
		"shells":
			for i in 3: R(x, 2 + i * 4, 4, 3, 8, "#c83a2a"); R(x, 2 + i * 4, 4, 3, 1, "#e85a4a"); R(x, 2 + i * 4, 12, 3, 2, "#d8b040")
		"bolts":
			for i in 3: _diag(x, 2 + i * 3, 14, 10, 1, "#8a6a40"); P(x, 12 + i * 1, 4 - i, "#a8a8b0"); P(x, 2 + i * 3, 14, "#e8e0d0")
		"crossbow": _diag(x, 2, 14, 11, 2, "#8a6a40"); R(x, 6, 3, 9, 2, "#6a6a74"); R(x, 3, 5, 2, 7, "#6a6a74"); _diag(x, 4, 11, 8, 1, "#e8e0d0")
		"bandage": R(x, 3, 4, 10, 9, "#f0ece0"); R(x, 3, 7, 10, 3, "#d8d0c0"); R(x, 7, 5, 2, 7, "#c83a3a"); R(x, 5, 7, 6, 2, "#c83a3a")
		"medkit": R(x, 2, 4, 12, 10, "#e8e0d0"); R(x, 2, 4, 12, 2, "#c8c0b0"); R(x, 6, 2, 4, 2, "#5a5a62"); R(x, 7, 6, 2, 6, "#c83a3a"); R(x, 5, 8, 6, 2, "#c83a3a")
		"pipebomb": R(x, 3, 6, 10, 5, "#7a7a84"); R(x, 3, 6, 10, 1, "#9a9aa4"); R(x, 2, 5, 2, 7, "#5a5a62"); R(x, 12, 5, 2, 7, "#5a5a62"); R(x, 7, 2, 1, 4, "#c8b080")
		"canister": R(x, 4, 4, 8, 11, "#c83a2a"); R(x, 4, 4, 8, 1, "#e85a4a"); R(x, 4, 8, 8, 2, "#e8c030"); R(x, 6, 2, 4, 2, "#5a5a62")
		"sack": R(x, 3, 5, 10, 10, c); R(x, 4, 4, 8, 1, c); R(x, 5, 2, 6, 2, shade(c, -0.2)); R(x, 4, 8, 8, 1, shade(c, 0.2)); P(x, 6, 10, "#3f8a2f"); P(x, 9, 11, "#3f8a2f")
		"tonic": R(x, 5, 6, 6, 9, "#8ad86a"); R(x, 6, 3, 4, 3, "#c8e8c0"); R(x, 6, 2, 4, 1, "#8a6a40"); P(x, 6, 7, "#e8ffe0")
		"bait":
			R(x, 3, 6, 10, 8, "#8a6a40"); R(x, 3, 6, 10, 2, "#a8865a")
			for i in 3:
				P(x, 5 + i * 3, 10, "#d87a8a"); P(x, 6 + i * 3, 11, "#d87a8a")
		"jar": R(x, 4, 4, 8, 11, "#c8e0e8"); R(x, 4, 7, 8, 8, c); R(x, 4, 2, 8, 2, "#8a6a40"); P(x, 5, 5, "#ffffff")
		"chest": R(x, 2, 5, 12, 9, "#8a5a2e"); R(x, 2, 5, 12, 3, "#a06a36"); R(x, 4, 5, 1, 9, "#4a4a52"); R(x, 11, 5, 1, 9, "#4a4a52"); R(x, 7, 8, 2, 2, "#d8b040")
		"fence": R(x, 2, 3, 3, 11, "#9a7a50"); R(x, 11, 3, 3, 11, "#9a7a50"); R(x, 1, 6, 14, 2, "#8a6a40"); R(x, 1, 10, 14, 2, "#8a6a40")
		"torch": R(x, 7, 6, 2, 9, "#6a4a2e"); R(x, 6, 4, 4, 3, "#f08a2a"); R(x, 7, 2, 2, 3, "#f8e070")
		"path": R(x, 2, 2, 5, 5, "#8a8a90"); R(x, 9, 3, 5, 4, "#7e7e86"); R(x, 3, 9, 4, 5, "#7e7e86"); R(x, 9, 9, 5, 5, "#8a8a90")
		_: R(x, 4, 4, 8, 8, c)

# ---------------------------------------------------------------- defenses, machines and survival gear
## Extra cache key for objects whose look depends on their state.
func obj_state_key(o: Dictionary, nb: int, frame: int) -> String:
	var d: Dictionary = Data.obj_defs.get(o.type, {})
	var k := ""
	if o.type == "display_case":
		k += "|m%d" % mini(Restoration.museum().size(), 6) if Game.state.has("day") else ""
	if o.type in ["curio_cabinet", "curio_wide"]:
		k += "|c%s" % Relics.cabinet_full(o)
	if o.type == "curio_wall":
		k += "|w%d" % Relics.wall().size() if Game.state.has("day") else ""
	if o.type == "sapling":
		k += "|g%d%s" % [Woodland.stage(o), o.get("kind", "tree")]
	if o.type == "stolen_goods":
		k += "|s%s" % (Game.state.get("stolen") is Array and not Game.state.stolen.is_empty())
	if d.get("barrier", false):
		k += "|%d|%d|%s" % [nb, damage_level(o), o.get("open", false)]
	if d.has("power") or d.has("power_source"):
		var live: bool = o.get("powered", false) or (d.has("power_source") and (int(o.get("fuel", 0)) > 0 or d.get("solar", false)))
		k += "|p%s|%d" % [live, frame % 4 if live else 0]
	if d.get("machine", false):
		var j = o.get("job")
		k += "|j%d|%d" % [0 if j == null else 1, frame % 4 if j != null else 0]
		if o.type == "rain_collector": k += "|w%d" % int(o.get("water", 0))
	if d.has("bomb"): k += "|%d" % (frame % 4)
	if d.get("container", false) or o.type in ["supply_crate", "car_wreck"]: k += "|s%s" % DistrictArt.searched(o)
	if o.type == "district_gate": k += "|%s|%s|%s" % [o.get("region", ""), o.get("open", false), DistrictArt.gate_role(o)]
	if o.type == "overpass_flare": k += "|%s" % (Game.event.get("id", "") == "overpass")
	return k

func damage_level(o: Dictionary) -> int:
	if o.get("broken", false): return 3
	var mx: int = Data.obj_defs.get(o.type, {}).get("max_hp", 1)
	var f: float = float(o.get("hp", mx)) / mx
	return 0 if f > 0.66 else (1 if f > 0.33 else 2)

func _crack(x: Image, level: int, seed_v: int, y0: int, y1: int) -> void:
	for i in level * 4:
		var px := 2 + int(hash2(i, seed_v, 61) * 12)
		var py := y0 + int(hash2(i, seed_v, 62) * (y1 - y0))
		x.set_pixel(px, py, Color(0, 0, 0, 0) if i % 3 == 0 else Color("#2a2018"))
		if level >= 2: P(x, px + 1, py + 1, "#2a2018")

func _draw_defense(o: Dictionary, season: String, frame: int, nb: int) -> Array:
	var t: String = o.type
	var x := img(16, 16)
	var dmg := damage_level(o) if Data.obj_defs.get(t, {}).get("barrier", false) else 0
	var sd := int(o.get("x", 0)) * 7 + int(o.get("y", 0)) * 13
	var snow := season == "winter"
	var weed: Array = PAL.get(season, PAL.spring).weed
	var powered: bool = o.get("powered", false)
	var f := frame % 4
	if dmg == 3:
		# broken: a low heap of whatever it was made of
		var heap = {"log_wall": "#7a5a3a", "fence": "#8a6a40", "wood_gate": "#8a6a40", "sandbag_wall": "#c8b484", "stone_wall": "#8a8a90", "barbed_fence": "#7a5a3a", "electric_fence": "#7a7a84", "reinforced_wall": "#a8a8a0"}.get(t, "#8a6a40")
		R(x, 2, 11, 12, 4, heap); R(x, 4, 10, 6, 1, shade(heap, 0.15)); R(x, 2, 14, 12, 1, shade(heap, -0.3))
		R(x, 1, 12, 3, 1, shade(heap, -0.15)); R(x, 11, 9, 2, 3, shade(heap, -0.1))
		if t in ["barbed_fence", "electric_fence"]:
			for i in 6: P(x, 3 + i * 2, 9 + i % 2, "#a8a8b0")
		return [outline(x, "#1a1410"), 0, 0]
	match t:
		"fence":
			var rail := "#8a6a40"
			if nb & 1: R(x, 0, 5, 7, 2, rail); R(x, 0, 10, 7, 2, rail)
			if nb & 2: R(x, 9, 5, 7, 2, rail); R(x, 9, 10, 7, 2, rail)
			if nb & 4: R(x, 7, 0, 2, 3, rail)
			if nb & 8: R(x, 7, 14, 2, 2, rail)
			R(x, 6, 2, 4, 13, "#9a7a50"); R(x, 6, 2, 4, 1, "#b8946a"); R(x, 9, 3, 1, 12, "#6e5232")
			if snow: R(x, 6, 1, 4, 1, "#f4f8fc")
			_crack(x, dmg, sd, 3, 14)
			return [x, 0, -2]
		"wood_gate":
			R(x, 0, 2, 3, 13, "#9a7a50"); R(x, 13, 2, 3, 13, "#9a7a50"); R(x, 0, 2, 3, 1, "#b8946a"); R(x, 13, 2, 3, 1, "#b8946a")
			if o.get("open", false):
				R(x, 3, 4, 2, 10, "#a8865a"); R(x, 3, 4, 2, 1, "#c8a47a")
			else:
				for py in [4, 7, 10]: R(x, 3, py, 10, 2, "#a8865a"); R(x, 3, py, 10, 1, "#c8a47a")
				for i in 8: P(x, 4 + i, 11 - i, "#7a5a3a")
				P(x, 11, 8, "#4a4a52")
			_crack(x, dmg, sd, 4, 13)
			return [outline(x, "#1e1410"), 0, -2]
		"sandbag_wall":
			x = img(16, 18)
			for row in 3:
				var off := 0 if row % 2 == 0 else -4
				for j in 3:
					var bx := off + j * 8 + (0 if nb & 1 or row % 2 == 0 else 0)
					R(x, bx, 13 - row * 5, 9, 5, "#c8b484"); R(x, bx, 13 - row * 5, 9, 1, "#ddc99a"); R(x, bx, 17 - row * 5, 9, 1, "#9a8a64"); P(x, bx + 2, 15 - row * 5, "#9a8a64")
			if not (nb & 1): R(x, 0, 0, 2, 18, Color(0, 0, 0, 0))
			if not (nb & 2): R(x, 14, 0, 2, 18, Color(0, 0, 0, 0))
			for yy in 18:
				for xx in 16:
					if x.get_pixel(xx, yy).a > 0 and x.get_pixel(xx, yy).a < 0.5: x.set_pixel(xx, yy, Color(0, 0, 0, 0))
			_crack(x, dmg, sd, 4, 16)
			return [outline(x, "#2a2214"), 0, -2]
		"stone_wall":
			x = img(16, 20)
			R(x, 0, 2, 16, 18, "#8a8a92")
			for row in 5:
				var py := 2 + row * 4
				R(x, 0, py, 16, 1, "#6a6a72")
				var off := 0 if row % 2 == 0 else 4
				for bx in range(off, 16, 8): R(x, bx, py, 1, 4, "#6a6a72")
				for bx in range(off + 1, 16, 8): R(x, bx, py + 1, 5, 1, "#a2a2aa")
			R(x, 0, 0, 16, 3, "#9a9aa2"); R(x, 0, 0, 16, 1, "#b2b2ba")
			if not (nb & 1): R(x, 0, 0, 1, 20, Color(0, 0, 0, 0))
			if not (nb & 2): R(x, 15, 0, 1, 20, Color(0, 0, 0, 0))
			if season in ["spring", "summer"]: P(x, 3 + int(hash2(1, sd, 3) * 10), 17, weed[0]); P(x, 4 + int(hash2(2, sd, 3) * 10), 16, weed[1])
			if snow: R(x, 0, 0, 16, 2, "#f4f8fc")
			_crack(x, dmg, sd, 4, 18)
			return [outline(x, "#1a1a1e"), 0, -4]
		"barbed_fence":
			R(x, 6, 2, 3, 13, "#7a5a3a"); R(x, 6, 2, 3, 1, "#9a7a50")
			for py in [5, 8, 11]:
				var x0 := 0 if nb & 1 else 6
				var x1 := 16 if nb & 2 else 9
				R(x, x0, py, x1 - x0, 1, "#8a8a92")
				for bx in range(x0 + 1, x1, 3): P(x, bx, py - 1, "#b8b8c0"); P(x, bx, py + 1, "#6a6a72")
			if nb & 4: R(x, 7, 0, 1, 3, "#8a8a92")
			if nb & 8: R(x, 7, 14, 1, 2, "#8a8a92")
			_crack(x, dmg, sd, 3, 14)
			return [x, 0, -2]
		"electric_fence":
			R(x, 7, 1, 2, 14, "#6a6a74"); R(x, 7, 1, 2, 1, "#9a9aa4")
			for py in [4, 7, 10]:
				var x0 := 0 if nb & 1 else 6
				var x1 := 16 if nb & 2 else 10
				R(x, x0, py, x1 - x0, 1, "#c89a3a")
				P(x, 6, py, "#f0f0f0"); P(x, 9, py, "#f0f0f0")
			if int(o.get("v", 0)) == 0:
				R(x, 9, 11, 5, 4, "#e8c030"); P(x, 11, 12, "#1a1a1a"); P(x, 11, 13, "#1a1a1a")
			if powered:
				var sx := 2 + f * 3
				P(x, sx, 4 + f % 3 * 3, "#a8e8ff"); P(x, sx + 1, 3 + f % 3 * 3, "#ffffff")
			_crack(x, dmg, sd, 3, 14)
			return [x, 0, -2]
		"reinforced_wall":
			x = img(16, 18)
			for yy in 16:
				var inset := int(yy * 0.15)
				R(x, 3 - inset, 2 + yy, 10 + inset * 2, 1, "#b0aea4" if yy < 12 else "#9a988e")
			R(x, 1, 13, 14, 2, "#e8c030")
			for i in 4: R(x, 2 + i * 4, 13, 2, 2, "#2a2a2a")
			R(x, 5, 4, 6, 5, "#6a7060"); P(x, 6, 5, "#9aa090"); P(x, 9, 7, "#3a3e34")
			if nb & 1: R(x, 0, 6, 3, 10, "#a2a096")
			if nb & 2: R(x, 13, 6, 3, 10, "#a2a096")
			if snow: R(x, 3, 1, 10, 2, "#f4f8fc")
			_crack(x, dmg, sd, 3, 15)
			return [outline(x, "#1a1a1a"), 0, -2]
		# ---- turrets: homemade low tiers, restored military high tiers
		"nail_turret":
			x = img(16, 22)
			R(x, 3, 14, 2, 8, "#8a6a40"); R(x, 11, 14, 2, 8, "#8a6a40"); R(x, 7, 15, 2, 7, "#7a5a36")
			R(x, 4, 8, 9, 7, "#c06a2a"); R(x, 4, 8, 9, 1, "#d8823a"); R(x, 5, 10, 7, 1, "#8a8a92")
			R(x, 12, 9, 4, 2, "#7a7a84"); R(x, 15, 9, 1, 2, "#3a3a40")
			R(x, 6, 12, 5, 2, "#a8a8b0")                                  # tape
			R(x, 2, 15, 4, 4, "#5a6a3a"); P(x, 3, 16, "#d8c040")          # ammo tin
			return [outline(x, "#1a1410"), 0, -6]
		"shotgun_turret":
			x = img(16, 22)
			R(x, 1, 17, 14, 5, "#2a2a2c"); R(x, 1, 17, 14, 1, "#4a4a4e"); R(x, 5, 18, 6, 3, "#151516")
			R(x, 6, 12, 4, 6, "#5a5a62")
			R(x, 2, 6, 12, 8, "#9a6a48"); R(x, 2, 6, 12, 1, "#b8865a")
			for p in [[3, 7], [12, 7], [3, 12], [12, 12]]: P(x, p[0], p[1], "#e0c8a0")
			R(x, 10, 3, 6, 2, "#4a4a52"); R(x, 10, 5, 6, 1, "#3a3a40"); R(x, 6, 4, 5, 3, "#6a4a2a")
			return [outline(x, "#121212"), 0, -6]
		"sentry_turret":
			x = img(16, 22)
			R(x, 2, 17, 2, 5, "#3e4a2e"); R(x, 12, 17, 2, 5, "#3e4a2e"); R(x, 7, 16, 2, 6, "#3e4a2e")
			R(x, 3, 8, 10, 9, "#5a6a3e"); R(x, 3, 8, 10, 1, "#7a8a56"); R(x, 3, 16, 10, 1, "#3e4a2e")
			R(x, 5, 11, 4, 1, "#e8e8d8"); R(x, 5, 13, 2, 1, "#e8e8d8")   # stencil marks
			R(x, 12, 9, 4, 3, "#3a3a40"); R(x, 15, 10, 1, 1, "#1a1a1a")
			R(x, 4, 4, 8, 4, "#4a5a34"); R(x, 6, 5, 3, 2, "#202820")
			P(x, 11, 5, "#50e050" if powered else "#a03030")
			return [outline(x, "#121410"), 0, -6]
		"arc_pylon":
			x = img(16, 30)
			R(x, 3, 26, 10, 4, "#4a4a50"); for i in 5: R(x, 3 + i * 2, 26, 1, 4, "#e8c030")
			R(x, 7, 8, 2, 18, "#7a7a84"); R(x, 7, 8, 1, 18, "#9a9aa4")
			for ry in [12, 16, 20]: R(x, 4, ry, 8, 2, "#c87a3a"); R(x, 4, ry, 8, 1, "#e09a5a")
			var orb := "#7ae0ff" if powered else "#6a7078"
			R(x, 4, 2, 8, 7, orb); R(x, 5, 1, 6, 9, orb); P(x, 6, 3, "#e8fcff" if powered else "#9aa0a8")
			if powered: P(x, 2 + f * 3, 4 + f % 2 * 3, "#c8f8ff")
			return [outline(x, "#121418"), 0, -14]
		# ---- power
		"generator":
			R(x, 1, 5, 14, 9, "#c8a030"); R(x, 1, 5, 14, 1, "#e0b848"); R(x, 2, 7, 6, 5, "#3a3a40"); R(x, 3, 8, 4, 1, "#6a6a74"); R(x, 3, 10, 4, 1, "#6a6a74")
			R(x, 10, 7, 3, 3, "#5a5a62"); R(x, 12, 1, 2, 5, "#4a4a52")
			R(x, 2, 14, 3, 2, "#202020"); R(x, 11, 14, 3, 2, "#202020")
			var on: bool = int(o.get("fuel", 0)) > 0
			P(x, 11, 8, "#50e050" if on else "#a03030")
			if on and f % 2 == 0: P(x, 12, 0, "#8a8a8a"); P(x, 13, 0, "#aaaaaa")
			return [outline(x, "#1a1608"), 0, -2]
		"solar_panel":
			R(x, 7, 9, 2, 6, "#5a5a62"); R(x, 4, 14, 8, 2, "#4a4a52")
			for yy in 8:
				R(x, 1 + yy / 2, 2 + yy, 14 - yy / 2, 1, "#2f5a9a" if yy % 3 else "#8ab0d8")
			for xx in range(3, 15, 4): R(x, xx, 2, 1, 8, "#8ab0d8")
			P(x, 3, 3, "#e8f4ff")
			return [outline(x, "#121620"), 0, -2]
		"floodlight":
			x = img(16, 28)
			R(x, 7, 8, 2, 18, "#4a4a52"); R(x, 4, 25, 8, 3, "#3a3a40")
			R(x, 3, 2, 10, 7, "#3a3a40"); R(x, 4, 3, 8, 5, "#f8f0c0" if powered else "#8a8a80")
			if powered: P(x, 5, 4, "#ffffff")
			return [outline(x, "#121214"), 0, -12]
		"oil_lantern":
			x = img(16, 26)
			R(x, 7, 6, 2, 20, "#5a3e26"); R(x, 7, 6, 7, 2, "#5a3e26"); R(x, 4, 24, 8, 2, "#4a3a2a")
			R(x, 11, 8, 4, 6, "#3a3a40"); R(x, 12, 9, 2, 4, "#f8c040" if f % 2 == 0 else "#f8d860"); R(x, 11, 14, 4, 1, "#2a2a30")
			return [outline(x, "#1a1410"), 0, -10]
		# ---- sprinklers
		"bucket_sprinkler":
			R(x, 4, 7, 8, 7, "#c87a3a"); R(x, 4, 7, 8, 1, "#e09a5a"); R(x, 5, 9, 6, 1, "#8a4a22"); R(x, 7, 3, 2, 4, "#7a7a84"); R(x, 5, 3, 6, 1, "#9a9aa4")
			return [outline(x, "#1a1410"), 0, -1]
		"pressure_sprinkler":
			R(x, 4, 7, 8, 7, "#a8a8b4"); R(x, 4, 7, 8, 1, "#c8c8d0"); R(x, 6, 9, 4, 3, "#f0f0f0"); P(x, 8, 10, "#c83a3a"); R(x, 7, 3, 2, 4, "#7a7a84"); R(x, 4, 3, 8, 1, "#9a9aa4")
			return [outline(x, "#121214"), 0, -1]
		"drip_array":
			R(x, 1, 7, 14, 2, "#6a6a74"); R(x, 7, 1, 2, 14, "#6a6a74"); R(x, 5, 5, 6, 6, "#8a8a94"); R(x, 6, 6, 4, 4, "#b070e0"); P(x, 7, 7, "#e0c8f8")
			for p in [[1, 9], [14, 9], [7, 0], [8, 15]]: P(x, p[0], p[1], "#8ac8e8")
			return [outline(x, "#121214"), 0, 0]
		# ---- stations and machines
		"ammo_bench":
			R(x, 0, 6, 16, 3, "#9a7a50"); R(x, 0, 6, 16, 1, "#b8946a"); R(x, 1, 9, 2, 7, "#6e5232"); R(x, 13, 9, 2, 7, "#6e5232"); R(x, 3, 11, 10, 1, "#6e5232")
			R(x, 2, 3, 4, 3, "#4a4a52"); R(x, 3, 2, 2, 1, "#6a6a74")             # vise
			R(x, 8, 4, 2, 2, "#c83a3a"); R(x, 10, 4, 2, 2, "#c83a3a"); R(x, 8, 4, 4, 1, "#d8b040")   # shells
			R(x, 4, 12, 6, 3, "#5a6a3e"); P(x, 5, 13, "#d8c040")
			return [outline(x, "#1a1410"), 0, -1]
		"armory_bench":
			R(x, 0, 6, 16, 3, "#6a5a4a"); R(x, 0, 6, 16, 1, "#8a7a64"); R(x, 1, 9, 2, 7, "#4a3a2a"); R(x, 13, 9, 2, 7, "#4a3a2a"); R(x, 3, 11, 10, 1, "#4a3a2a")
			R(x, 2, 2, 2, 4, "#5a5a62"); R(x, 1, 2, 4, 1, "#7a7a84")          # grinder
			_diag(x, 7, 5, 6, 1, "#b0b4bc"); R(x, 6, 4, 2, 2, "#5a3a22")       # a blade on the bench
			R(x, 11, 2, 4, 1, "#3a3a40"); R(x, 11, 3, 1, 3, "#3a3a40")       # a pistol frame
			R(x, 4, 12, 7, 3, "#7a3a2a"); P(x, 6, 13, "#d8c040")
			return [outline(x, "#1a1410"), 0, -1]
		"recycler":
			R(x, 3, 3, 10, 12, "#4a7a5a"); R(x, 3, 3, 10, 2, "#5a9a6a"); R(x, 2, 2, 12, 2, "#3a5a44")
			R(x, 6, 7, 4, 4, "#e8e8d8"); R(x, 7, 8, 2, 2, "#4a7a5a")
			R(x, 13, 6, 2, 1, "#7a7a84"); R(x, 14, 6, 1, 4, "#7a7a84")
			if o.get("job") != null: P(x, 5 + f, 13, "#e8e8d8")
			return [outline(x, "#121a14"), 0, -1]
		"charcoal_kiln":
			x = img(16, 18)
			for yy in 14:
				var w: int = int(14 - abs(yy - 9) * 0.6) if yy < 9 else 14
				R(x, 8 - w / 2, 4 + yy, w, 1, "#9a5a3a" if yy % 3 else "#7a4a2e")
			R(x, 6, 12, 5, 6, "#2a1a12")
			if o.get("job") != null: R(x, 7, 14, 3, 3, "#e86a2a" if f % 2 else "#f8a040"); P(x, 8, 2 - f % 2, "#8a8a8a")
			R(x, 7, 1, 3, 3, "#6a4a2e")
			return [outline(x, "#1a1008"), 0, -2]
		"brick_furnace":
			x = img(16, 22)
			R(x, 2, 6, 12, 16, "#a85a3a")
			for row in 8:
				R(x, 2, 6 + row * 2, 12, 1, "#8a4a2e")
			R(x, 5, 0, 6, 7, "#9a5236"); R(x, 4, 0, 8, 2, "#7a4228")
			R(x, 5, 13, 6, 6, "#2a1a12")
			if o.get("job") != null: R(x, 6, 15, 4, 4, "#f8c040" if f % 2 else "#e86a2a")
			return [outline(x, "#1a1008"), 0, -6]
		"rain_collector":
			x = img(16, 20)
			R(x, 3, 7, 10, 13, "#6a5236"); R(x, 3, 9, 10, 1, "#4a4a52"); R(x, 3, 16, 10, 1, "#4a4a52"); R(x, 4, 7, 2, 13, "#7a6246")
			R(x, 0, 3, 16, 3, "#3f6a8a"); R(x, 0, 3, 16, 1, "#5a88a8"); R(x, 6, 6, 4, 2, "#3f6a8a")
			var w := int(o.get("water", 0))
			for i in w: P(x, 12, 18 - i * 2, "#8ac8e8")
			return [outline(x, "#121418"), 0, -4]
		"smoker":
			x = img(16, 20)
			R(x, 2, 8, 12, 11, "#4a4a52"); R(x, 2, 8, 12, 1, "#6a6a74"); R(x, 4, 11, 8, 5, "#2a2a30"); R(x, 4, 13, 8, 1, "#5a5a62")
			R(x, 10, 2, 2, 6, "#3a3a40")
			if o.get("job") != null: P(x, 10 + f % 2, 1, "#9a9a9a"); P(x, 11, 0, "#bababa"); R(x, 5, 14, 6, 2, "#a8602a")
			R(x, 3, 19, 2, 1, "#2a2a30"); R(x, 11, 19, 2, 1, "#2a2a30")
			return [outline(x, "#121214"), 0, -4]
		"tanning_rack":
			x = img(16, 20)
			R(x, 1, 2, 2, 18, "#6e5232"); R(x, 13, 2, 2, 18, "#6e5232"); R(x, 1, 2, 14, 2, "#8a6a40"); R(x, 1, 15, 14, 2, "#8a6a40")
			var hide := "#a8703a" if o.get("job") != null else "#c8b8a0"
			R(x, 4, 5, 8, 9, hide); R(x, 3, 6, 10, 7, hide); P(x, 5, 7, shade(hide, 0.2))
			for i in 4: P(x, 3 + i * 3, 4, "#c8b080"); P(x, 3 + i * 3, 14, "#c8b080")
			return [outline(x, "#1e1410"), 0, -4]
		"preserves_jar":
			x = img(16, 18)
			R(x, 2, 15, 12, 3, "#8a6a40"); R(x, 3, 4, 10, 11, "#c8e0e8"); R(x, 4, 3, 8, 1, "#c8e0e8"); R(x, 4, 2, 8, 2, "#8a6a40")
			if o.get("job") != null: R(x, 4, 8, 8, 7, "#c8402a"); R(x, 4, 8, 8, 1, "#e06a4a")
			P(x, 4, 5, "#ffffff"); R(x, 4, 6, 1, 3, "#e8f4fc")
			return [outline(x, "#1a1410"), 0, -2]
		"pipe_charge_lit":
			R(x, 4, 8, 8, 5, "#7a7a84"); R(x, 4, 8, 8, 1, "#9a9aa4"); R(x, 3, 7, 2, 7, "#5a5a62"); R(x, 11, 7, 2, 7, "#5a5a62")
			R(x, 7, 5, 1, 3, "#c8b080"); P(x, 7, 4 - f % 2, "#f8e070"); P(x, 6 + f % 3, 3, "#f08a2a")
			return [outline(x, "#121214"), 0, 0]
		"blast_canister_lit":
			R(x, 4, 5, 8, 10, "#c83a2a"); R(x, 4, 5, 8, 1, "#e85a4a"); R(x, 4, 9, 8, 2, "#e8c030"); R(x, 6, 3, 4, 2, "#5a5a62")
			R(x, 8, 1, 1, 2, "#c8b080"); P(x, 8, 0, "#f8e070" if f % 2 else "#f08a2a")
			return [outline(x, "#121214"), 0, 0]
	return [x, 0, 0]

# ---------------------------------------------------------------- farm animals (16x16, feet at row 15)
const ANIMAL_FACING := {"chicken_0": "left", "chicken_1": "right", "rabbit_0": "left"}

var _anim_index = null
func _animal_meta(nm: String) -> Dictionary:
	if _anim_index == null:
		_anim_index = {}
		var f := FileAccess.open("res://art/animals/index.json", FileAccess.READ)
		if f != null:
			var j = JSON.parse_string(f.get_as_text())
			if j is Dictionary: _anim_index = j
	return _anim_index.get(nm, {})

func get_animal(type: String, color_i: int, dir: String, frame: int, adult: bool) -> ImageTexture:
	var nm := "%s_%d" % [type, color_i % 2]
	if not has_override("animals/%s.png" % nm): nm = "%s_0" % type
	# young animals have their own pictures in the Modern Farm pack
	var baby := "%s_baby_%d" % [type, color_i % 2]
	if not adult and has_override("animals/%s.png" % baby) and not _animal_meta(baby).is_empty():
		nm = baby
		adult = true
	var meta := _animal_meta(nm)
	if not meta.is_empty() and has_override("animals/%s.png" % nm):
		# a strip of walk frames: rows for side / down / up
		return cached("anstrip|%s|%s|%d|%s" % [nm, dir, frame, adult], func():
			var sheet: Image = override("animals/%s.png" % nm).get_image()
			if sheet.is_compressed(): sheet.decompress()
			sheet.convert(Image.FORMAT_RGBA8)
			var fw: int = int(meta.fw); var fh: int = int(meta.fh)
			var rows: Dictionary = meta.get("rows", {"side": 0})
			var row: int = int(rows.get(dir, rows.get("side", 0))) if dir in ["up", "down"] else int(rows.get("side", 0))
			var fi: int = posmod(frame, int(meta.get("n", 1)))
			var im := sheet.get_region(Rect2i(fi * fw, row * fh, fw, fh))
			if not (dir in ["up", "down"] and rows.has(dir)):
				var face: String = str(meta.get("face", "left"))
				if (dir == "right" and face == "left") or (dir == "left" and face == "right"):
					im.flip_x()
			var used := im.get_used_rect()
			if used.size.x > 0: im = im.get_region(Rect2i(used.position.x, 0, used.size.x, used.end.y))
			if not adult:
				var k := minf(1.0, maxf(0.65, 9.0 / maxf(1.0, im.get_width())))    # young: smaller, but still readable from the front
				im.resize(maxi(1, int(im.get_width() * k)), maxi(1, int(im.get_height() * k)), Image.INTERPOLATE_NEAREST)
			var out := img(maxi(16, im.get_width()), maxi(16, im.get_height()))
			out.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i((out.get_width() - im.get_width()) / 2, out.get_height() - im.get_height()))
			return out)
	if has_override("animals/%s.png" % nm):
		return cached("anov|%s|%s|%d|%s" % [nm, dir, frame, adult], func():
			var im: Image = override("animals/%s.png" % nm).get_image()
			if im.is_compressed(): im.decompress()
			im.convert(Image.FORMAT_RGBA8)
			var face: String = ANIMAL_FACING.get(nm, "left")
			if (dir == "right" and face == "left") or (dir == "left" and face == "right"):
				im.flip_x()
			var out := img(16, 16)
			var w := im.get_width()
			var h := im.get_height()
			if not adult:
				im.resize(int(w * 0.7), int(h * 0.7), Image.INTERPOLATE_NEAREST)
				w = im.get_width(); h = im.get_height()
			out.blit_rect(im, Rect2i(0, 0, w, h), Vector2i((16 - w) / 2, 16 - h - (frame % 2)))
			return out)
	return cached("an|%s|%d|%s|%d|%s" % [type, color_i, dir, frame, adult], func(): return _draw_animal(type, color_i, dir, frame, adult))

## Cows, goats, sheep, pigs, dogs and cats. Drawn side-on (front and back views reuse it).
func _draw_big_animal(type: String, color_i: int, dir: String, frame: int, adult: bool) -> Image:
	var cols: Array = Data.animals[type].colors
	var c = cols[color_i % cols.size()]
	var cd := shade(c, -0.22)
	var cl := shade(c, 0.12)
	var hop := frame % 2
	var W = {"cow": 30, "goat": 24, "sheep": 26, "pig": 26, "guard_dog": 22, "barn_cat": 16}[type]
	var H = {"cow": 24, "goat": 22, "sheep": 20, "pig": 18, "guard_dog": 18, "barn_cat": 14}[type]
	var x := img(W, H)
	var base = H - 1
	match type:
		"cow":
			for lx in [6, 10, 20, 24]: R(x, lx, base - 6 + (hop if lx in [10, 24] else 0), 3, 6 - (hop if lx in [10, 24] else 0), cd)
			R(x, 5, base - 16, 22, 11, c); R(x, 5, base - 16, 22, 1, cl)
			if color_i % 3 == 0:
				R(x, 10, base - 14, 5, 4, "#2a2a2e"); R(x, 18, base - 12, 6, 5, "#2a2a2e"); R(x, 7, base - 9, 3, 3, "#2a2a2e")
			R(x, 15, base - 6, 5, 2, "#e8a8a8")
			R(x, 0, base - 20, 7, 8, c); R(x, 0, base - 15, 5, 3, "#e8c8b0"); P(x, 2, base - 18, "#1a1a1a")
			R(x, 0, base - 22, 1, 3, "#e8e0c8"); R(x, 6, base - 22, 1, 3, "#e8e0c8"); R(x, 6, base - 19, 2, 2, cd)
			R(x, 27, base - 15, 1, 8, cd); R(x, 27, base - 8, 2, 2, "#2a2a2e")
		"goat":
			for lx in [5, 8, 16, 19]: R(x, lx, base - 6 + (hop if lx in [8, 19] else 0), 2, 6 - (hop if lx in [8, 19] else 0), cd)
			R(x, 4, base - 14, 18, 9, c); R(x, 4, base - 14, 18, 1, cl)
			R(x, 0, base - 19, 6, 7, c); P(x, 2, base - 17, "#1a1a1a"); R(x, 1, base - 12, 2, 3, cl)   # head and beard
			R(x, 3, base - 21, 1, 3, "#8a7a5a"); R(x, 4, base - 22, 2, 1, "#8a7a5a")
			R(x, 6, base - 18, 3, 2, cd); R(x, 22, base - 15, 2, 2, cl)
		"sheep":
			for lx in [6, 9, 17, 20]: R(x, lx, base - 5 + (hop if lx in [9, 20] else 0), 2, 5 - (hop if lx in [9, 20] else 0), "#3a3438")
			R(x, 4, base - 14, 20, 10, c)
			for i in 9: R(x, 4 + i * 2 + (i % 2), base - 15 - (i % 2), 3, 2, cl)
			for i in 6: P(x, 6 + i * 3, base - 9 + (i % 2), shade(c, -0.1))
			R(x, 0, base - 15, 6, 6, "#3a3438"); P(x, 2, base - 13, "#e8e0d0"); R(x, 4, base - 16, 3, 2, c)
		"pig":
			for lx in [6, 9, 17, 20]: R(x, lx, base - 4 + (hop if lx in [9, 20] else 0), 3, 4 - (hop if lx in [9, 20] else 0), cd)
			R(x, 4, base - 13, 20, 10, c); R(x, 4, base - 13, 20, 1, cl); R(x, 6, base - 5, 16, 2, cd)
			R(x, 0, base - 12, 6, 7, c); R(x, 0, base - 9, 2, 3, "#d88a80"); P(x, 0, base - 8, "#7a4a44"); P(x, 3, base - 11, "#1a1a1a")
			R(x, 4, base - 14, 2, 2, cd); R(x, 24, base - 12, 2, 1, cd); P(x, 25, base - 13, cd)
			if color_i % 3 == 1: R(x, 12, base - 11, 5, 4, "#4a3a38")
		"guard_dog":
			for lx in [4, 7, 15, 18]: R(x, lx, base - 5 + (hop if lx in [7, 18] else 0), 2, 5 - (hop if lx in [7, 18] else 0), cd)
			R(x, 4, base - 11, 16, 7, c); R(x, 4, base - 11, 16, 1, cl); R(x, 5, base - 7, 12, 2, "#c8a878" if color_i != 2 else "#e8d8b8")
			R(x, 0, base - 16, 7, 6, c); R(x, 0, base - 13, 3, 3, cd); P(x, 0, base - 13, "#1a1a1a"); P(x, 3, base - 15, "#1a1a1a")
			R(x, 4, base - 17, 2, 4, cd)
			R(x, 20, base - 14 + hop, 2, 5, c)
			R(x, 5, base - 11, 2, 2, "#c83a2a")   # collar
		"barn_cat":
			for lx in [3, 5, 10, 12]: R(x, lx, base - 3 + (hop if lx in [5, 12] else 0), 1, 3 - (hop if lx in [5, 12] else 0), cd)
			R(x, 3, base - 7, 11, 5, c); R(x, 3, base - 7, 11, 1, cl)
			R(x, 0, base - 10, 5, 5, c); P(x, 0, base - 11, c); P(x, 4, base - 11, c); P(x, 1, base - 8, "#3a8a3a"); P(x, 3, base - 8, "#3a8a3a")
			R(x, 14, base - 12 + hop, 1, 6, c); P(x, 15, base - 12 + hop, c)
			if color_i == 0:
				for i in 3: R(x, 6 + i * 3, base - 7, 1, 4, cd)
	if not adult:
		var small := x.duplicate()
		small.resize(int(W * 0.7), int(H * 0.7), Image.INTERPOLATE_NEAREST)
		x = img(W, H)
		x.blit_rect(small, Rect2i(Vector2i.ZERO, small.get_size()), Vector2i((W - small.get_width()) / 2, H - small.get_height()))
	if dir == "right":
		x.flip_x()
	return outline(x, "#22161a")

func _draw_animal(type: String, color_i: int, dir: String, frame: int, adult: bool) -> Image:
	if Data.animals[type].get("big", false) or Data.animals[type].get("pet", false):
		return _draw_big_animal(type, color_i, dir, frame, adult)
	var x := img(16, 16)
	var cols: Array = Data.animals[type].colors
	var c = cols[color_i % cols.size()]
	var cd := shade(c, -0.18)
	var cl := shade(c, 0.12)
	var flip := dir == "right"
	var side := dir == "left" or dir == "right"
	var hop := frame % 2
	match type:
		"chicken":
			if side:
				R(x, 4, 7 - hop, 8, 6, c); R(x, 4, 7 - hop, 8, 1, cl); R(x, 10, 6 - hop, 3, 4, cd)        # body and tail
				R(x, 2, 3 - hop, 4, 5, c); P(x, 3, 4 - hop, "#1a1a1a"); R(x, 0, 5 - hop, 2, 1, "#e8a030")   # head, eye, beak
				R(x, 3, 2 - hop, 2, 1, "#d83a2a"); P(x, 3, 8 - hop, "#d83a2a")                              # comb, wattle
				R(x, 6, 13, 1, 2, "#e8a030"); R(x, 9, 13 - hop, 1, 2, "#e8a030")
				R(x, 6, 9 - hop, 4, 2, cd)
			else:
				R(x, 4, 6 - hop, 8, 7, c); R(x, 5, 6 - hop, 6, 1, cl); R(x, 5, 2 - hop, 6, 5, c)
				R(x, 7, 1 - hop, 2, 1, "#d83a2a")
				if dir == "down":
					P(x, 6, 4 - hop, "#1a1a1a"); P(x, 9, 4 - hop, "#1a1a1a"); R(x, 7, 5 - hop, 2, 1, "#e8a030"); P(x, 7, 6 - hop, "#d83a2a")
				R(x, 3, 8 - hop, 1, 3, cd); R(x, 12, 8 - hop, 1, 3, cd)
				R(x, 6, 13, 1, 2, "#e8a030"); R(x, 9, 13, 1, 2, "#e8a030")
		"rabbit":
			if side:
				R(x, 4, 8 - hop, 9, 5, c); R(x, 4, 8 - hop, 9, 1, cl); R(x, 12, 9 - hop, 2, 2, "#f4f0ec")    # body, tail
				R(x, 1, 6 - hop, 5, 5, c); P(x, 2, 7 - hop, "#1a1a1a"); P(x, 0, 9 - hop, "#e88a9a")
				R(x, 3, 1 - hop, 1, 5, c); R(x, 5, 1 - hop, 1, 5, cd); P(x, 3, 2 - hop, "#e8b0b8")
				R(x, 5, 13, 2, 2, cd); R(x, 10, 13, 3, 2, cd)
			else:
				R(x, 4, 7 - hop, 8, 7, c); R(x, 5, 7 - hop, 6, 1, cl); R(x, 5, 3 - hop, 6, 5, c)
				R(x, 5, 0 - hop + 1, 2, 4, c); R(x, 9, 0 - hop + 1, 2, 4, c); P(x, 6, 1, "#e8b0b8"); P(x, 9, 1, "#e8b0b8")
				if dir == "down":
					P(x, 6, 5 - hop, "#1a1a1a"); P(x, 9, 5 - hop, "#1a1a1a"); P(x, 7, 6 - hop, "#e88a9a"); P(x, 8, 6 - hop, "#e88a9a")
				else:
					R(x, 7, 12 - hop, 2, 2, "#f4f0ec")
				R(x, 5, 13, 2, 2, cd); R(x, 9, 13, 2, 2, cd)
	if not adult:
		# babies are smaller: shrink toward the feet
		var small := x.duplicate()
		small.resize(11, 11, Image.INTERPOLATE_NEAREST)
		x = img(16, 16)
		x.blit_rect(small, Rect2i(0, 0, 11, 11), Vector2i(3, 5))
	if flip:
		x.flip_x()
	return outline(x, "#22161a")

## Icon from an object's art: cropped and fitted into 16x16.
func obj_icon(type: String) -> Image:
	var r := _draw_obj({"type": type, "x": 0, "y": 0, "v": 0, "powered": true, "fuel": 1, "hp": Data.obj_defs.get(type, {}).get("max_hp", 1)}, "spring", 0, 3)
	var src: Image = r[0]
	var used := src.get_used_rect()
	if used.size.x <= 0:
		return img(16, 16)
	var part := src.get_region(used)
	var sc: float = min(1.0, 16.0 / max(used.size.x, used.size.y))
	if sc < 1.0:
		part.resize(max(1, int(used.size.x * sc)), max(1, int(used.size.y * sc)), Image.INTERPOLATE_NEAREST)
	var out := img(16, 16)
	out.blit_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), Vector2i((16 - part.get_width()) / 2, (16 - part.get_height()) / 2))
	return out

# ---------------------------------------------------------------- buildings
# Every structure has a condition from 0 to 4 (see Data.CONDITIONS):
# 0 ruined, 1 abandoned, 2 weathered, 3 patched, 4 maintained.
# Lived-in places look cared for; empty ones decay. Hostile settlements in later
# phases reuse the same scale.
func building_condition(s: Dictionary) -> int:
	if s.kind == "greenhouse":
		return 4 if Game.state.get("flags", {}).get("greenhouse", false) else 0
	if s.kind == "farmhouse" and Game.state.has("flags"):
		return int(Game.state.flags.get("house_condition", Data.buildings.farmhouse.condition))
	return int(s.get("condition", Data.buildings[s.kind].get("condition", 2)))

func building_override(s: Dictionary) -> Texture2D:
	var cond := building_condition(s)
	var t := override("buildings/%s_%d.png" % [s.kind, cond])
	if t == null: t = override("buildings/%s.png" % s.kind)
	return t

## A building picture from the packs, weathered by the building's condition (a ruin is greyer, darker and
## grimier than a kept-up house) and with snow on its roofs and ledges in winter.
func building_art(s: Dictionary, season: String) -> Texture2D:
	var cond := building_condition(s)
	var exact := override("buildings/%s_%d.png" % [s.kind, cond])
	var base := exact if exact != null else override("buildings/%s.png" % s.kind)
	if base == null:
		return null
	var winter := season == "winter"
	if exact != null and not winter:
		return exact
	return cached("bo|%s|%d|%s" % [s.kind, cond, winter], func():
		var im: Image = base.get_image().duplicate()
		if im.is_compressed(): im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		var W := im.get_width()
		var H := im.get_height()
		if exact == null and cond < 4:
			_wear(im, cond, hash(str(s.kind)))
		# the building's name on a wooden board over its door, as on the drawn buildings
		var B: Dictionary = Data.buildings.get(s.kind, {})
		if B.has("sign") and not MapScale.building_meta().get(str(s.kind), {}).get("nosign", false):
			var meta: Dictionary = MapScale.building_meta().get(str(s.kind), {})
			var tw := text_px_width(B.sign) + 6
			var sx: int = clampi(int(meta.get("door", W / 2)) - tw / 2, 1, maxi(1, W - tw - 1))
			var sy := maxi(1, int(meta.get("sign_y", int(meta.get("base", H)) - 40)))
			R(im, sx, sy, tw, 9, "#5a4430"); R(im, sx + 1, sy + 1, tw - 2, 7, "#c8a47a" if cond >= 2 else "#a89478")
			draw_text_px(im, B.sign, sx + 3, sy + 2, "#3a2a1a")
		if winter:
			var src := im.duplicate()
			for x in W:
				for y in range(1, H):
					var c3 = src.get_pixel(x, y)
					var up = src.get_pixel(x, y - 1)
					if c3.a > 0.5 and up.a < 0.5:
						im.set_pixel(x, y, Color("#eef3f8"))
						if y + 1 < H and src.get_pixel(x, y + 1).a > 0.5: im.set_pixel(x, y + 1, Color("#d6dee8"))
			_icicles(im, src, hash(str(s.kind)))
		return im)

## Dec 13 (winter): icicles under the eaves. The eave is the lowest row in the top two thirds of the picture where a
## dark outline runs across most of the building (LimeZu draws the roof's front edge that way); icicles of 2 to 6
## pixels hang below it every few pixels, pale blue-white with a bright tip at the root.
func _icicles(im: Image, src: Image, seed: int) -> void:
	var W := im.get_width(); var H := im.get_height()
	var eave := -1
	for y in range(4, int(H * 0.68)):
		var dark := 0; var solid := 0
		for x in W:
			var c := src.get_pixel(x, y)
			if c.a > 0.5:
				solid += 1
				if c.get_luminance() < 0.24: dark += 1
		if solid > W * 0.5 and dark > solid * 0.62: eave = y
	if eave < 0: return
	for x in range(1, W - 1):
		if src.get_pixel(x, eave).a < 0.5 or eave + 1 >= H or src.get_pixel(x, eave + 1).a < 0.5: continue
		var h := hash2(x, eave, seed)
		if h > 0.42: continue
		var ln := 2 + int(hash2(x, eave, seed + 1) * 5.0)
		for k in ln:
			var yy := eave + 1 + k
			if yy >= H: break
			var t := float(k) / float(ln)
			im.set_pixel(x, yy, Color("#f4f8ff") if k == 0 else Color(0.78 - t * 0.1, 0.86 - t * 0.08, 0.96, 1.0 - t * 0.35))

## Disrepair drawn onto a pack building picture by condition (Nov 23; it used to be greyed and darkened, which
## made run-down buildings look like they came from another game). The building keeps its own colours and gets:
## boarded and broken windows, rain stains running down from ledges, cracks, moss along the bottom and vines
## climbing the walls, and a touch of fading on the worst. 3 patched: a little grime; 2 weathered: stains, some
## cracks and moss, the odd boarded window; 1 abandoned: half the windows boarded, vines; 0 ruined: most boarded
## or broken, more of everything.
func _wear(im: Image, cond: int, seed: int) -> void:
	var W := im.get_width()
	var H := im.get_height()
	var rnd := RandomNumberGenerator.new()
	rnd.seed = seed * 31 + cond
	var fade: float = [0.12, 0.06, 0.02, 0.0][cond]
	if fade > 0.0:
		for y in H:
			for x in W:
				var c := im.get_pixel(x, y)
				if c.a == 0: continue
				var g := c.get_luminance()
				im.set_pixel(x, y, Color(lerpf(c.r, g, fade), lerpf(c.g, g, fade), lerpf(c.b, g, fade), c.a))
	var src := im.duplicate()
	var solid := func(x: int, y: int) -> bool: return x >= 0 and y >= 0 and x < W and y < H and src.get_pixel(x, y).a > 0.9
	# windows: patches of light glass
	var glass := func(c: Color) -> bool: return c.a > 0.9 and c.b > c.r + 0.1 and c.b >= c.g and c.get_luminance() > 0.55
	var seen := {}
	var wins := []
	for y in H:
		for x in W:
			if seen.has(y * W + x) or not glass.call(src.get_pixel(x, y)): continue
			var q := [Vector2i(x, y)]
			seen[y * W + x] = true
			var r := Rect2i(x, y, 1, 1)
			var n := 0
			while not q.is_empty():
				var p: Vector2i = q.pop_back()
				n += 1
				r = r.expand(p)
				for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var np: Vector2i = p + dd
					if np.x < 0 or np.y < 0 or np.x >= W or np.y >= H or seen.has(np.y * W + np.x): continue
					if glass.call(src.get_pixel(np.x, np.y)):
						seen[np.y * W + np.x] = true
						q.append(np)
			# a window is a small, mostly filled patch (roof slates and long glass strips are not)
			var box := r.size + Vector2i(1, 1)
			if n >= 6 and box.x >= 3 and box.y >= 3 and box.x <= 22 and box.y <= 18 and float(n) / float(box.x * box.y) > 0.3:
				wins.append(Rect2i(r.position, box))
	var board_p: float = [0.75, 0.5, 0.18, 0.0][cond]
	var broke_p: float = [0.2, 0.15, 0.05, 0.0][cond]
	var plank := [Color("#a8804e"), Color("#8a6438"), Color("#6a4a28")]
	for wr in wins:
		var roll := rnd.randf()
		if roll < board_p:
			# two planks across, one a little crooked, nail heads at the ends
			for k in 2:
				var py: int = wr.position.y + int(wr.size.y * (0.3 if k == 0 else 0.68)) - 1
				var tilt := 1 if (k == 1 and rnd.randf() < 0.6) else 0
				for x in range(wr.position.x - 1, wr.end.x + 1):
					var yy: int = py + (tilt if x > wr.position.x + wr.size.x / 2 else 0)
					if x < 0 or x >= W: continue
					if yy >= 0 and yy < H: im.set_pixel(x, yy, plank[0])
					if yy + 1 >= 0 and yy + 1 < H: im.set_pixel(x, yy + 1, plank[1])
					if yy + 2 >= 0 and yy + 2 < H and not glass.call(src.get_pixel(x, yy + 2)): im.set_pixel(x, yy + 2, plank[2].darkened(0.2))
				for nx in [wr.position.x, wr.end.x - 1]:
					if nx >= 0 and nx < W and py >= 0 and py < H: im.set_pixel(nx, py, Color("#4a4a50"))
		elif roll < board_p + broke_p:
			# broken: dark inside, a few shards left in the corners
			for y in range(wr.position.y, wr.end.y):
				for x in range(wr.position.x, wr.end.x):
					if glass.call(src.get_pixel(x, y)):
						var corner: bool = (x - wr.position.x) + (y - wr.position.y) < 2 or (wr.end.x - 1 - x) + (y - wr.position.y) < 2
						im.set_pixel(x, y, src.get_pixel(x, y) if corner else Color("#26242c"))
	if cond >= 3:
		# patched: just a little grime
		for i in int(W * H / 400.0):
			var gx := rnd.randi_range(0, W - 1); var gy := rnd.randi_range(0, H - 1)
			if solid.call(gx, gy): im.set_pixel(gx, gy, im.get_pixel(gx, gy).darkened(0.12))
		return
	var lvl := 3 - cond      # 1 weathered, 2 abandoned, 3 ruined
	# rain stains under ledges: soft darker streaks running down
	for i in int(W / 14.0) * lvl:
		var sx := rnd.randi_range(1, W - 2)
		var sy := rnd.randi_range(int(H * 0.25), int(H * 0.75))
		var ln := rnd.randi_range(4, 10)
		for k in ln:
			if solid.call(sx, sy + k) and not glass.call(src.get_pixel(sx, sy + k)):
				im.set_pixel(sx, sy + k, im.get_pixel(sx, sy + k).darkened(0.1 * (1.0 - float(k) / ln) + 0.04))
	# cracks: short jagged dark lines in the walls
	for i in int(W * H / 1600.0) * lvl:
		var cx := rnd.randi_range(2, W - 3)
		var cy := rnd.randi_range(int(H * 0.3), H - 4)
		for k in rnd.randi_range(3, 7):
			if not solid.call(cx, cy) or glass.call(src.get_pixel(cx, cy)): break
			im.set_pixel(cx, cy, src.get_pixel(cx, cy).darkened(0.45))
			cx += rnd.randi_range(-1, 1); cy += 1
	# moss along the bottom, vines up the walls
	var greens := [Color("#4e6e34"), Color("#5e8240"), Color("#3e5a2a"), Color("#6e9448")]
	var foot := PackedInt32Array()
	foot.resize(W)
	for x in W:
		foot[x] = -1
		for y in range(H - 1, -1, -1):
			if src.get_pixel(x, y).a > 0.9:
				foot[x] = y
				break
	for i in int(W / 9.0) * lvl:
		var mx := rnd.randi_range(0, W - 1)
		if foot[mx] < 0: continue
		var tall := rnd.randi_range(1, 2 + lvl)
		for dx in range(-1, 2):
			var xx := mx + dx
			if xx < 0 or xx >= W or foot[xx] < 0: continue
			for k in tall - absi(dx):
				var yy: int = foot[xx] - k
				if solid.call(xx, yy): im.set_pixel(xx, yy, greens[rnd.randi() % greens.size()])
	if cond <= 1:
		for i in int(W / 28.0) * lvl:
			var vx := rnd.randi_range(1, W - 2)
			if foot[vx] < 0: continue
			var vy: int = foot[vx]
			for k in rnd.randi_range(8, 10 + 8 * lvl):
				if not solid.call(vx, vy): break
				im.set_pixel(vx, vy, greens[2])
				if k % 3 == 1 and solid.call(vx + (1 if k % 2 == 0 else -1), vy):
					im.set_pixel(vx + (1 if k % 2 == 0 else -1), vy, greens[3])
				vy -= 1
				if rnd.randf() < 0.25: vx = clampi(vx + rnd.randi_range(-1, 1), 0, W - 1)

## The little animal door drawn over a farm building picture (12 x 12): planks with a latch when shut, dark with a
## ramp when open. On the coop it is a gate in the run fence.
func animal_hatch(kind: String, open: bool) -> Texture2D:
	return cached("hatch|%s|%s" % [kind, open], func():
		var im := Image.create(12, 12, false, Image.FORMAT_RGBA8)
		if kind == "coop":   # a wooden gate in the run fence, swung back against the post when open
			if open:
				R(im, 11, 0, 1, 11, "#8a5e36"); R(im, 10, 1, 1, 10, "#b28050")
			else:
				R(im, 0, 1, 12, 1, "#b28050"); R(im, 0, 2, 12, 1, "#8a5e36")
				R(im, 0, 9, 12, 1, "#b28050"); R(im, 0, 10, 12, 1, "#8a5e36")
				for i in 8: P(im, 1 + i, 9 - i, "#9a6a3e"); P(im, 2 + i, 9 - i, "#b28050")
				P(im, 10, 6, "#4a4a52")
			return im
		R(im, 0, 1, 12, 11, "#5a3a22")
		if open:
			R(im, 1, 2, 10, 9, "#1a1210")
			R(im, 0, 10, 12, 2, "#a8865a")
		else:
			R(im, 1, 2, 10, 9, "#a8865a"); R(im, 1, 5, 10, 1, "#8a6a40"); R(im, 1, 8, 10, 1, "#8a6a40")
			P(im, 9, 6, "#4a4a52")
		return im)

func get_building(s: Dictionary, season: String, night: bool) -> Texture2D:
	var ovb := building_art(s, season)
	if ovb != null:
		return ovb
	var cond := building_condition(s)
	var k := "b|%s|%dx%d|%s|%d|%s|%d|%d,%d|%s" % [s.kind, s.w, s.h, season, s.door_x - s.x, night, cond, s.x, s.y, s.get("door_open", false)]
	return cached(k, func(): return _building_hd(_draw_building(s, season, night, cond), s) if detail else _draw_building(s, season, night, cond))

## Detailed buildings: the shading pass plus a soft shadow under the eaves.
func _building_hd(src: Image, s: Dictionary) -> Image:
	var im := shade_pass(src, 0.8)
	var roof_h := int(round(int(s.h) * 16 * 0.5))
	for i in 4:
		var yy := roof_h + 3 + i
		if yy >= im.get_height(): break
		for xx in range(3, im.get_width() - 3):
			var c := im.get_pixel(xx, yy)
			if c.a > 0.5 and c.get_luminance() > 0.12: im.set_pixel(xx, yy, c.darkened(0.2 - i * 0.05))
	return im

func _draw_building(s: Dictionary, season: String, night: bool, cond: int) -> Image:
	var W: int = s.w * 16
	var H: int = s.h * 16
	var x := img(W, H)
	var B: Dictionary = Data.buildings[s.kind]
	var dx: int = (s.door_x - s.x) * 16
	var sd: int = s.x * 31 + s.y * 7          # per-building variation seed
	var winter := season == "winter"
	var vine := "#7a8a6a" if winter else ("#a8702a" if season == "autumn" else "#3f7a32")
	var vineL := "#9aa88a" if winter else ("#c8903a" if season == "autumn" else "#5a9a42")
	if B.get("special", "") == "mine":
		# Dec 2: no grey box any more; the Ridge's cliff shows round a timbered opening with a rough rock rim
		if override("terrain/earth_f2.png") == null:
			R(x, 0, 0, W, H, "#7a7068")
			for i in 30: P(x, int(hash2(i, 1, 1) * W), int(hash2(i, 2, 2) * H), "#948a80" if i % 2 else "#5a524c")
		for i in 40:
			var a := float(i) / 40.0 * PI
			P(x, dx + 8 + int(cos(a) * 19), 12 + int(-sin(a) * 6) + 4, "#3a2c24")
		R(x, dx - 9, 12, 34, H - 12, "#2a201a")
		R(x, dx - 6, 10, 28, H - 10, "#0e0a08")
		for i in 6: R(x, dx - 6, H - 6 + i, 28, 1, Color(0.16 + i * 0.03, 0.12 + i * 0.02, 0.09 + i * 0.015))
		for yy in range(10, H, 5):      # grain on the timber
			P(x, dx - 7, yy, "#5a422a"); P(x, dx + 22, yy + 2, "#5a422a")
		R(x, dx - 8, 8, 4, H - 8, "#7a5a3a"); R(x, dx + 20, 8, 4, H - 8, "#7a5a3a"); R(x, dx - 10, 6, 36, 4, "#8a6a48")
		R(x, dx - 2, 1, 20, 7, "#a8825a"); draw_text_px(x, "MINE", dx + 1, 2, "#3a2a1a")
		# a warning plank nailed across the beam
		R(x, dx - 9, 12, 8, 2, "#c8a050"); P(x, dx - 8, 12, "#3a2a1a"); P(x, dx - 3, 13, "#3a2a1a")
		for i in 6: R(x, int(hash2(i, 3, 5) * W), H - 3 - int(hash2(i, 4, 5) * 4), 1, 3, vine)
		if winter: R(x, 0, 0, W, 3, "#eef3f8")
		return outline(x, "#1a1414")

	# ---- paint fades as a building is neglected
	var wall := col(B.wall)
	var roof := col(B.roof)
	var roof2 := col(B.roof2)
	var fade: float = [0.38, 0.28, 0.14, 0.04, 0.0][cond]
	var grey := Color("#8a8478")
	wall = wall.lerp(grey, fade)
	roof = roof.lerp(Color("#5a5450"), fade)
	roof2 = roof2.lerp(Color("#4a4440"), fade)
	if cond == 4:
		wall = wall.lightened(0.04)
	var trim := col(B.trim)
	var roof_h := int(round(H * 0.5))

	# ---- walls
	R(x, 1, roof_h, W - 2, H - roof_h, wall)
	for yy in range(roof_h + 3, H, 4): R(x, 1, yy, W - 2, 1, wall.darkened(0.08))
	R(x, 1, H - 2, W - 2, 2, trim); R(x, 1, roof_h, 2, H - roof_h, trim); R(x, W - 3, roof_h, 2, H - roof_h, trim)
	if cond <= 2:
		# peeling paint: pale streaks of bare wood
		for i in (3 - cond) * 4:
			var px := 4 + int(hash2(i, sd, 11) * (W - 10))
			var py := roof_h + 3 + int(hash2(i, sd, 12) * (H - roof_h - 8))
			R(x, px, py, 2 + int(hash2(i, sd, 13) * 4), 1, "#b8a888")
		# grime along the bottom
		R(x, 3, H - 5, W - 6, 3, Color(0.2, 0.18, 0.1, 0.18 * (3 - cond)))

	# ---- roof
	for yy in roof_h + 2:
		var inset: int = max(0, 6 - yy)
		R(x, inset, yy, W - inset * 2, 1, roof if (yy / 3) % 2 else roof2)
	for yy in range(3, roof_h, 6):
		for xx in range(0 if yy % 12 else 4, W, 8):
			R(x, xx, yy, 1, 3, roof2)
	R(x, 0, roof_h + 1, W, 2, roof2.darkened(0.3))
	if cond >= 3:
		R(x, 6, 0, W - 12, 1, roof.lightened(0.15))     # clean ridge cap
	if B.get("chimney", false):
		R(x, W - 18, 0, 7, 10, "#6a5a52"); R(x, W - 19, 0, 9, 2, "#4a3e38")
		if cond >= 3: R(x, W - 17, 2, 5, 1, "#7a6a62")

	match cond:
		0:
			# collapsed section: open to the sky, rafters showing
			var c0 := int(W * 0.35)
			var c1 := int(W * 0.85)
			for xx in range(c0, c1):
				var d := int(roof_h * 0.6 + 4 * sin(xx * 0.5) + hash2(xx, sd, 3) * 3)
				for yy in d:
					x.set_pixel(xx, yy, Color(0, 0, 0, 0))
				for yy in range(d, min(d + 3, roof_h + 2)):
					x.set_pixel(xx, yy, Color("#1a1210"))
			for rx in range(c0 + 4, c1 - 2, 7):
				R(x, rx, int(roof_h * 0.35), 2, int(roof_h * 0.7), "#6a4a2a")
			for i in 4:
				var hx := 6 + int(hash2(i, sd, 21) * (W - 18))
				var hyy := roof_h + 4 + int(hash2(i, sd, 22) * (H - roof_h - 12))
				R(x, hx, hyy, 5, 4, "#1a1210"); P(x, hx + 5, hyy + 1, wall.darkened(0.3))
		1:
			for i in 7:
				var hx := 6 + int(hash2(i, sd, 3) * (W - 14))
				var hyy := 4 + int(hash2(i, sd, 4) * (roof_h - 8))
				R(x, hx, hyy, 4, 2, "#2a2020"); P(x, hx + 1, hyy + 2, roof2.darkened(0.2))
			# a sagging eave
			for xx in range(int(W * 0.6), W - 2):
				P(x, xx, roof_h + 3, roof2.darkened(0.3))
		2:
			for i in 3:
				R(x, 8 + int(hash2(i, sd, 3) * (W - 18)), 4 + int(hash2(i, sd, 4) * (roof_h - 8)), 3, 2, "#2a2020")
		3:
			# patched: nailed boards and a tied-down tarp
			for i in 2:
				var px := 6 + int(hash2(i, sd, 5) * (W * 0.45))
				var py := 3 + int(hash2(i, sd, 6) * (roof_h - 10))
				R(x, px, py, 9, 5, "#b08a58"); R(x, px, py + 2, 9, 1, "#8a6a40")
				P(x, px + 1, py + 1, "#3a3030"); P(x, px + 7, py + 1, "#3a3030"); P(x, px + 1, py + 3, "#3a3030"); P(x, px + 7, py + 3, "#3a3030")
			var tx := int(W * 0.6)
			var tpy := 4 + int(hash2(9, sd, 7) * 4)
			R(x, tx, tpy, 14, 8, "#3f6a8a"); R(x, tx, tpy, 14, 1, "#5a88a8"); R(x, tx + 4, tpy + 1, 1, 7, "#2f5068")
			R(x, tx - 1, tpy + 2, 1, 6, "#c8b080"); R(x, tx + 14, tpy + 2, 1, 6, "#c8b080")
	# moss and vines on neglected buildings
	if cond <= 2:
		for i in (3 - cond) * 5:
			P(x, 4 + int(hash2(i, sd, 7) * (W - 8)), 4 + int(hash2(i, sd, 8) * (roof_h - 4)), vine)
	if cond <= 1:
		for i in 3 - cond:
			var vx := 4 + int(hash2(i, sd, 9) * (W - 10))
			var vh := int((H - roof_h) * (0.5 + hash2(i, sd, 10) * 0.45))
			for yy in vh:
				var wob := int(sin(yy * 0.7 + i) * 1.2)
				P(x, vx + wob, H - 3 - yy, vine)
				if yy % 3 == 0: P(x, vx + wob + 1, H - 3 - yy, vineL); P(x, vx + wob - 1, H - 4 - yy, vine)
	if winter and cond > 0:
		for yy in 5:
			var inset: int = max(0, 6 - yy)
			R(x, inset, yy, W - inset * 2, 1, "#e6eef6" if yy % 2 else "#f6f9fc")
		for xx in range(4, W - 4, 7): R(x, xx, 5, 2, 2 + xx % 3, "#f6f9fc")

	# ---- windows
	var boarded: bool = B.get("boarded", false)
	var lived_in: bool = cond >= 3 or s.kind == "farmhouse"
	var n_win: int = B.get("windows", 2)
	var win_y := roof_h + 4
	for i in n_win:
		var wx := int(round(float(W) / (n_win + 1) * (i + 1))) - 5
		if abs(wx + 5 - (dx + 8)) < 14:
			wx = dx - 16 if wx < dx else dx + 22
		if wx < 4 or wx > W - 14:
			continue
		var lit: bool = night and lived_in and not boarded
		var glass := "#f0d890" if lit else ("#8ab8d8" if cond >= 2 else "#6a8494")
		R(x, wx, win_y, 10, 8, trim); R(x, wx + 1, win_y + 1, 8, 6, glass)
		R(x, wx + 5, win_y + 1, 1, 6, trim)
		if not lit and cond >= 2: P(x, wx + 2, win_y + 2, "#e8f4fc")
		var broken := cond == 0 or (cond == 1 and i == 0)
		if broken:
			R(x, wx + 1, win_y + 1, 8, 6, "#1a1614")
			P(x, wx + 1, win_y + 1, "#8ab8d8"); P(x, wx + 2, win_y + 1, "#8ab8d8"); P(x, wx + 8, win_y + 6, "#8ab8d8"); P(x, wx + 7, win_y + 1, "#8ab8d8")
		elif cond == 2 and i == n_win - 1:
			for j in 4: P(x, wx + 2 + j, win_y + 1 + j, "#2a3a44")
		if cond == 3 and i == 0 and not boarded:
			for j in 6: P(x, wx + 2 + j, win_y + 1 + j * 6 / 6, "#e8dcb0"); P(x, wx + 7 - j, win_y + 1 + j * 6 / 6, "#e8dcb0")
		if cond == 4:
			R(x, wx + 1, win_y + 1, 2, 6, B.get("curtain", "#c86a5a")); R(x, wx + 7, win_y + 1, 2, 6, B.get("curtain", "#c86a5a"))
			# flower box
			R(x, wx - 1, win_y + 8, 12, 3, "#7a4a2a"); R(x, wx - 1, win_y + 8, 12, 1, "#9a6a3a")
			var fc: Array = {"spring": ["#e86a8a", "#f0d040", "#ffffff"], "summer": ["#e84a4a", "#f0a030", "#a060d0"], "autumn": ["#e8902a", "#c8402a", "#f0c040"], "winter": ["#2f6a3a", "#c83a3a", "#2f6a3a"]}[season]
			for j in 5:
				P(x, wx + j * 2, win_y + 7, fc[j % 3]); P(x, wx + j * 2 + 1, win_y + 7, "#3f7a32")
		if boarded or (cond == 1 and i == n_win - 1):
			R(x, wx - 1, win_y + 2, 12, 2, "#8a6a40"); R(x, wx - 1, win_y + 5, 12, 2, "#7a5a36")
			P(x, wx, win_y + 2, "#3a3030"); P(x, wx + 9, win_y + 5, "#3a3030")
		if B.has("awning") and cond >= 2:
			for j in 12: R(x, wx - 1 + j, win_y - 3, 1, 3, B.awning if j % 4 < 2 else "#f0e8d8")

	# ---- door
	if cond == 0:
		R(x, dx + 3, H - 15, 10, 13, "#120c0a"); R(x, dx + 3, H - 15, 10, 1, "#3a2a20")
		for i in 5: R(x, dx + int(hash2(i, sd, 30) * 14), H - 3 - int(hash2(i, sd, 31) * 2), 3, 2, "#6a5a4a")
	else:
		var door_c: Color = col(B.get("door", "#6e4c2e")) if cond == 4 else col("#6e4c2e").lerp(grey, fade)
		R(x, dx + 3, H - 15, 10, 13, door_c.darkened(0.25)); R(x, dx + 4, H - 14, 8, 12, door_c)
		R(x, dx + 4, H - 14, 1, 12, door_c.lightened(0.12)); P(x, dx + 10, H - 8, "#d8b040")
		if cond == 3:
			# reinforced against the infected: iron straps and rivets
			for yy in [H - 12, H - 6]:
				R(x, dx + 4, yy, 8, 1, "#4a4a50"); P(x, dx + 5, yy, "#9a9aa0"); P(x, dx + 10, yy, "#9a9aa0")
		if cond == 1:
			for j in 3: P(x, dx + 6 + j, H - 10 + j, "#3a2a1a"); P(x, dx + 7 + j, H - 10 + j, "#3a2a1a")
		if cond >= 3 and not boarded:
			# lantern beside the door
			R(x, dx + 14, H - 13, 3, 4, "#2a2a2a"); P(x, dx + 15, H - 12, "#ffd860" if night else "#d8c070"); P(x, dx + 15, H - 14, "#2a2a2a")
		if boarded:
			R(x, dx + 1, H - 12, 14, 2, "#8a6a40"); R(x, dx + 1, H - 7, 14, 2, "#7a5a36")
			for j in 10: P(x, dx + 3 + j, H - 14 + j, "#8a6a40")
	# sandbags at the corner of patched buildings
	if cond == 3:
		var sbx := 3 if dx > W / 2 else W - 15
		for j in 3:
			R(x, sbx + j * 4, H - 4, 4, 3, "#c8b484"); R(x, sbx + j * 4, H - 2, 4, 1, "#9a8a64")
		for j in 2:
			R(x, sbx + 2 + j * 4, H - 7, 4, 3, "#d0bc8c"); R(x, sbx + 2 + j * 4, H - 5, 4, 1, "#9a8a64")
	# weeds at the base of neglected buildings
	if cond <= 1:
		for i in 9:
			var gx := 2 + int(hash2(i, sd, 40) * (W - 4))
			if abs(gx - (dx + 8)) < 6: continue
			R(x, gx, H - 4 - int(hash2(i, sd, 41) * 3), 1, 4, vine); P(x, gx + 1, H - 3, vineL)

	# ---- the coop's little animal door (bottom row, second tile)
	if s.kind == "coop":
		var ax := 18
		R(x, ax, H - 11, 10, 9, trim)
		if s.get("door_open", false):
			R(x, ax + 1, H - 10, 8, 8, "#1a1210")
			for i in 4: R(x, ax - 1 + i, H - 2 - i / 2, 1, 2, "#a8865a")
			R(x, ax - 2, H - 2, 12, 2, "#a8865a")
		else:
			R(x, ax + 1, H - 10, 8, 8, "#a8865a"); R(x, ax + 1, H - 7, 8, 1, "#8a6a40"); R(x, ax + 1, H - 4, 8, 1, "#8a6a40")
			P(x, ax + 7, H - 6, "#4a4a52")
	# ---- sign
	if B.has("sign"):
		var tw := text_px_width(B.sign) + 6
		var sx: int = clamp(dx + 8 - tw / 2, 2, W - tw - 2)
		var sy := roof_h - 6
		var board := col("#c8a47a").lerp(grey, fade)
		R(x, sx, sy, tw, 9, "#5a4430"); R(x, sx + 1, sy + 1, tw - 2, 7, board)
		draw_text_px(x, B.sign, sx + 3, sy + 2, "#3a2a1a" if cond >= 2 else "#5a4a3a")
		if cond <= 1:
			x.set_pixel(sx + tw - 1, sy, Color(0, 0, 0, 0)); R(x, sx + tw - 4, sy + 7, 3, 2, Color(0, 0, 0, 0))
	return outline(x, "#1a1414")
