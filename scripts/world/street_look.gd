class_name StreetLook
## Dec 12, 19:45 (Daniel: "the cobble stone is so sharp and straight ... where is the indication of dimension? so
## many things still look like it was painted on instead of being in a real world"). Laid over the ground tiles:
## - sidewalks (pave): edging stones where they meet grass, sand or dirt, and a raised curb where they meet the road
##   (a lit curb top, its face where it drops to the road, a dark gutter); grass reaching over the edging in spring
##   and summer, a few leaves in autumn; in winter snow in the joints (shovelled clear down the middle) and banked
##   up against the edging;
## - roads: grit and tar seams, wheel paths worn lighter with darker oil down the middle of each lane, a faded and
##   broken centre line, the shadow of the curb on the road; in winter packed snow with slushy wheel ruts and a
##   ploughed bank along each curb (Daniel is from Minnesota);
## - grass beside a sidewalk: a soft shadow line, and in winter the bank of shovelled snow;
## - LimeZu manhole covers down the lanes (steaming in winter) and storm drains in the gutters.
## Pictures only. Each map's tile classes are worked out once (and again when a tile changes).

const GroundSheet = preload("res://scripts/world/ground_sheet.gd")
static var enabled := true
static var _m: GameMap = null
static var _rev := -1
static var _case := {}
static var _pics := {}

const SOFT := ["grass", "sand", "dirt"]
const OUTLINE := Color(0.2, 0.2, 0.27)
const CURB_TOP := Color(0.84, 0.84, 0.88)
const CURB_FACE := Color(0.6, 0.61, 0.67)
const CURB_FACE2 := Color(0.47, 0.48, 0.55)
const EDGE_STONE := Color(0.7, 0.7, 0.75)
const EDGE_LIT := Color(0.82, 0.82, 0.86)
const SNOW := Color(0.95, 0.96, 0.99)
const SNOW_SH := Color(0.74, 0.79, 0.89)
const SLUSH := Color(0.36, 0.34, 0.33)

static func _cls(m: GameMap, x: int, y: int, lv: int) -> String:
	if not m.in_bounds(x, y): return "pave"
	var t := str(m.tile_at(x, y))
	if m.level(x, y) != lv: return "other"
	if t == "pave" or t == "bridge": return "pave"
	if t == "road": return "road"
	if SOFT.has(t): return "soft"
	return "other"

## [kind, ...] for one tile, or [] when nothing is drawn. Kept per map until a tile changes.
static func tile_case(m: GameMap, x: int, y: int) -> Array:
	if _m != m or _rev != m.tile_rev:
		_m = m; _rev = m.tile_rev; _case = {}
	var kk := y * m.w + x
	if _case.has(kk): return _case[kk]
	var res := []
	var t := str(m.tile_at(x, y))
	if m.outdoor and (t == "pave" or t == "road" or t == "grass"):
		var lv := m.level(x, y)
		var n := _cls(m, x, y - 1, lv); var s := _cls(m, x, y + 1, lv)
		var w := _cls(m, x - 1, y, lv); var e := _cls(m, x + 1, y, lv)
		if t == "pave":
			res = ["p", n, s, w, e]
		elif t == "grass":
			if n == "pave" or s == "pave" or w == "pave" or e == "pave":
				res = ["g", n == "pave", s == "pave", w == "pave", e == "pave"]
		else:
			# which way the road runs, how wide it is and where this tile sits across it
			var up := _run(m, x, y, 0, -1); var dn := _run(m, x, y, 0, 1)
			var lf := _run(m, x, y, -1, 0); var rt := _run(m, x, y, 1, 0)
			var vspan := up + dn + 1; var hspan := lf + rt + 1
			var o := "j"; var off := 0; var wd := 1; var along := 0
			if vspan <= 6 and hspan >= vspan + 2: o = "h"; off = up; wd = vspan; along = x
			elif hspan <= 6 and vspan >= hspan + 2: o = "v"; off = lf; wd = hspan; along = y
			res = ["r", n, s, w, e, o, off, wd, along, dn, rt, vspan, hspan]
	_case[kk] = res
	return res

static func _run(m: GameMap, x: int, y: int, dx: int, dy: int) -> int:
	var k := 0
	while k < 10 and m.in_bounds(x + dx * (k + 1), y + dy * (k + 1)) and str(m.tile_at(x + dx * (k + 1), y + dy * (k + 1))) == "road":
		k += 1
	return k

## The picture to lay over this tile (null for nothing).
static func overlay(m: GameMap, x: int, y: int, season: String, v: int) -> Texture2D:
	if not enabled: return null
	var c := tile_case(m, x, y)
	if c.is_empty(): return null
	if str(c[0]) == "p" and season != "winter" and c[1] == "pave" and c[2] == "pave" and c[3] == "pave" and c[4] == "pave": return null
	var key := ""
	match str(c[0]):
		"p": key = "p|%s|%s|%s|%s|%s|%d|%d" % [c[1], c[2], c[3], c[4], season, v % 4, int(Art.hash2(x, y, 71) * 4)]
		"g":
			key = "g|%s|%s|%s|%s|%s" % [c[1], c[2], c[3], c[4], season]
		"r":
			key = "r|%d|%d|%d|%s" % [m.get_instance_id(), x, y, season]
	if _pics.has(key): return _pics[key]
	var im: Image
	match str(c[0]):
		"p": im = _pave(c, season, v % 4, int(Art.hash2(x, y, 71) * 4))
		"g": im = _grass(c, season)
		_: im = _road(c, season, x, y)
	var tex: Texture2D = GroundSheet.keep(im) if im != null else null
	if _pics.size() > 3000: _pics.clear()
	_pics[key] = tex
	return tex

static func _blend(im: Image, x: int, y: int, c: Color, a: float) -> void:
	if x < 0 or y < 0 or x > 15 or y > 15 or a <= 0.0: return
	var o := im.get_pixel(x, y)
	if o.a <= 0.0: im.set_pixel(x, y, Color(c, a)); return
	var na := a + o.a * (1.0 - a)
	var col := (c * a + o * o.a * (1.0 - a)) / na
	im.set_pixel(x, y, Color(col.r, col.g, col.b, na))

## ---------------------------------------------------------------- sidewalks
static func _pave(c: Array, season: String, v: int, hv: int) -> Image:
	var im := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var n: String = c[1]; var s: String = c[2]; var w: String = c[3]; var e: String = c[4]
	var winter := season == "winter"
	# winter first: snow in the joints between the cobbles, thicker toward the edges, the middle shovelled
	if winter:
		var base: Image = GroundSheet.image_of(Art.get_tile("pave", season, v, 0)).duplicate()
		base.convert(Image.FORMAT_RGBA8)
		var lum := 0.0
		for py in 16:
			for px in 16: lum += base.get_pixel(px, py).get_luminance()
		lum /= 256.0
		for py in 16:
			for px in 16:
				var edge := 0.0
				if n != "pave": edge = maxf(edge, 1.0 - py / 6.0)
				if s != "pave": edge = maxf(edge, 1.0 - (15 - py) / 6.0)
				if w != "pave": edge = maxf(edge, 1.0 - px / 6.0)
				if e != "pave": edge = maxf(edge, 1.0 - (15 - px) / 6.0)
				var h := Art.hash2(px + hv * 17, py + v * 29, 74)
				var joint := base.get_pixel(px, py).get_luminance() < lum * 0.82
				if joint and h < 0.35 + 0.55 * edge: _blend(im, px, py, SNOW, 0.85)
				elif h < 0.08 + 0.35 * edge: _blend(im, px, py, SNOW, 0.45)
	# edging stones where the sidewalk meets grass, sand or dirt
	var sides := [[n, 0, 1, 0], [s, 0, -1, 15], [w, 1, 0, 0], [e, -1, 0, 15]]
	for i in 4:
		var sd: Array = sides[i]
		var horiz: bool = i < 2      # the edging runs along x
		var cls: String = sd[0]
		for a in 16:
			var px0 := a if horiz else (0 if i == 2 else 15)
			var py0 := (0 if i == 0 else 15) if horiz else a
			var dx := 0 if horiz else (1 if i == 2 else -1)
			var dy := (1 if i == 0 else -1) if horiz else 0
			if cls == "soft":
				var joint := (a + hv * 3) % 7 == 0
				_blend(im, px0, py0, OUTLINE, 0.9)
				_blend(im, px0 + dx, py0 + dy, EDGE_STONE.darkened(0.35) if joint else EDGE_LIT, 1.0)
				_blend(im, px0 + 2 * dx, py0 + 2 * dy, EDGE_STONE.darkened(0.35) if joint else EDGE_STONE, 1.0)
				_blend(im, px0 + 3 * dx, py0 + 3 * dy, Color(0, 0, 0), 0.22)      # it stands a little proud of the cobbles
			elif cls == "road":
				# the curb: where the road is below (south) you see its face drop to the road
				if i == 1:
					_blend(im, px0, 15, OUTLINE, 0.95)
					_blend(im, px0, 14, CURB_FACE2, 1.0)
					_blend(im, px0, 13, CURB_FACE, 1.0)
					_blend(im, px0, 12, CURB_TOP, 1.0)
					_blend(im, px0, 11, Color(0, 0, 0), 0.18)
				elif i == 0:
					_blend(im, px0, 0, OUTLINE, 0.6)
					_blend(im, px0, 1, CURB_TOP, 1.0)
					_blend(im, px0, 2, EDGE_STONE, 1.0)
					_blend(im, px0, 3, Color(0, 0, 0), 0.18)
				else:
					_blend(im, px0, py0, OUTLINE, 0.8)
					_blend(im, px0 + dx, py0, CURB_TOP, 1.0)
					_blend(im, px0 + 2 * dx, py0, EDGE_STONE, 1.0)
					_blend(im, px0 + 3 * dx, py0, Color(0, 0, 0), 0.16)
		# what grows or lies over the edging
		if cls == "soft":
			for a in 16:
				var h := Art.hash2(a + i * 31, hv + v * 7, 75)
				var px0 := a if horiz else (0 if i == 2 else 15)
				var py0 := (0 if i == 0 else 15) if horiz else a
				var dx := 0 if horiz else (1 if i == 2 else -1)
				var dy := (1 if i == 0 else -1) if horiz else 0
				if winter:
					# snow banked up over the edging, lumpy, with a blue shadow where it meets the cobbles
					var depth := 2 + int(h * 3.0) + (1 if Art.hash2(a / 3 + i * 5, hv, 76) > 0.5 else 0)
					for k in depth: _blend(im, px0 + k * dx, py0 + k * dy, SNOW, 1.0)
					_blend(im, px0 + depth * dx, py0 + depth * dy, SNOW_SH, 0.8)
					_blend(im, px0 + (depth + 1) * dx, py0 + (depth + 1) * dy, SNOW_SH, 0.3)
				elif season == "autumn":
					if h < 0.09: _blend(im, px0 + 3 * dx + (1 if horiz else 0), py0 + 3 * dy, [Color("#c8682e"), Color("#d8a040"), Color("#9a4a2a")][int(h * 100) % 3], 1.0)
				elif h < 0.32:
					# a blade or two of grass leaning over the edging stones
					var g := Color("#4e8a3e") if h < 0.2 else Color("#6aa64c")
					var reach := 1 + int(h * 9.0) % 3
					for k in reach: _blend(im, px0 + k * dx, py0 + k * dy, g, 1.0)
	return im

## ---------------------------------------------------------------- grass beside a sidewalk
static func _grass(c: Array, season: String) -> Image:
	var im := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var winter := season == "winter"
	var sides := [[c[1], 0], [c[2], 1], [c[3], 2], [c[4], 3]]
	for sd in sides:
		if not sd[0]: continue
		var i: int = sd[1]
		for a in 16:
			for k in 6:
				var px := a if i < 2 else (k if i == 2 else 15 - k)
				var py := (k if i == 0 else 15 - k) if i < 2 else a
				if winter:
					# the bank of snow shovelled off the sidewalk: bright on top, a blue shadow on its far slope
					var top := 3 + int(Art.hash2(a / 2 + i * 11, 3, 77) * 2.5)
					if k < top: _blend(im, px, py, SNOW, 0.9 if k > 0 else 0.6)
					elif k == top: _blend(im, px, py, SNOW_SH, 0.55)
					elif k == top + 1: _blend(im, px, py, SNOW_SH, 0.2)
				else:
					if k == 0: _blend(im, px, py, Color(0.05, 0.12, 0.06), 0.28)
					elif k == 1: _blend(im, px, py, Color(0.05, 0.12, 0.06), 0.12)
	return im

## ---------------------------------------------------------------- roads
## Smooth value noise in world pixels (cell px apart), 0..1, so patches run on from tile to tile.
static func _vn(wx: float, wy: float, cell: float, sd: int) -> float:
	var gx := floorf(wx / cell); var gy := floorf(wy / cell)
	var fx := wx / cell - gx; var fy := wy / cell - gy
	fx = fx * fx * (3.0 - 2.0 * fx); fy = fy * fy * (3.0 - 2.0 * fy)
	var a := Art.hash2(int(gx), int(gy), sd); var b := Art.hash2(int(gx) + 1, int(gy), sd)
	var c := Art.hash2(int(gx), int(gy) + 1, sd); var d := Art.hash2(int(gx) + 1, int(gy) + 1, sd)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)

static func _road(c: Array, season: String, tx: int, ty: int) -> Image:
	var im := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var n: String = c[1]; var s: String = c[2]; var w: String = c[3]; var e: String = c[4]
	var o: String = c[5]; var off: int = c[6]; var wd: int = c[7]; var along_t: int = c[8]
	var winter := season == "winter"
	# lanes are 32 px wide, counted from the south (or east) curb, so the wheel paths and the centre line run
	# straight on where the road narrows (a sidewalk bump-out on the far side)
	var dn: int = c[9]; var rt: int = c[10]
	var span := wd * 16
	var dash_gone := o != "j" and Art.hash2(along_t / 2, 7 if o == "h" else 9, 73) < 0.22
	for py in 16:
		for px in 16:
			var wx := tx * 16 + px; var wy := ty * 16 + py
			var al := wx if o == "h" else wy      # along the road, in world pixels
			var h := Art.hash2(wx, wy, 78)
			var patch := _vn(wx, wy, 22.0, 85)        # slow patches: old repairs, wear, drifts
			var fine := _vn(wx, wy, 6.0, 86)
			# how far this pixel is from the nearest curb or verge
			var dc := 99
			if n != "road": dc = mini(dc, py)
			if s != "road": dc = mini(dc, 15 - py)
			if w != "road": dc = mini(dc, px)
			if e != "road": dc = mini(dc, 15 - px)
			var lane_pos := -1.0      # 0 at a lane's middle, 1 at its edge
			var rut := 9.0            # how far from the nearest wheel rut's middle
			var dfar := -1            # px from the south / east curb
			var dirs := []
			if o == "h": dirs = [[dn * 16 + 15 - py, wx, int(c[11]) * 16]]
			elif o == "v": dirs = [[rt * 16 + 15 - px, wy, int(c[12]) * 16]]
			else: dirs = [[dn * 16 + 15 - py, wx, int(c[11]) * 16], [rt * 16 + 15 - px, wy, int(c[12]) * 16]]
			for dd in dirs:
				var d: int = dd[0]
				var li := d / 32
				var mid := li * 32 + 16
				var lp := absf(d - mid) / 16.0
				var wob := sin(float(dd[1]) * 0.045 + li * 2.1) * 1.3 + (_vn(float(dd[1]), li * 40.0, 14.0, 87) - 0.5) * 2.4
				var r := absf(absf(d - mid + wob) - 8.6)
				if r < rut: rut = r
				if o != "j": lane_pos = lp; dfar = d
			var across := dfar
			if winter:
				# packed snow, ruts worn through to wet asphalt and slush, a ploughed bank against the curb
				var bank := 3 + int(_vn(al, dc, 7.0, 79) * 4.0)
				if dc < bank:
					var lit := 1.0 if dc < bank - 1 else 0.9
					_blend(im, px, py, SNOW.darkened(0.04 * fine), lit)
					continue
				if dc == bank: _blend(im, px, py, SNOW_SH, 0.8); continue
				if dc == bank + 1: _blend(im, px, py, SNOW_SH.darkened(0.3), 0.3); continue
				var cover := 0.58 + 0.32 * patch + 0.12 * (fine - 0.5)
				if o == "j": cover -= 0.18 * _vn(wx, wy, 10.0, 88)       # churned up where cars turned
				var snowc := SNOW.darkened(0.1 + 0.08 * fine).lerp(Color(0.72, 0.68, 0.62), 0.25 * (1.0 - patch))
				if o == "j" and rut < 2.2: _blend(im, px, py, SLUSH.lerp(snowc, 0.5), 0.45 + 0.2 * fine)      # turning traffic smears the ruts
				elif rut < 1.0: _blend(im, px, py, SLUSH, 0.62 + 0.2 * fine)
				elif rut < 2.2: _blend(im, px, py, SLUSH.lerp(snowc, 0.45), 0.6 + 0.2 * fine)
				elif rut < 3.2: _blend(im, px, py, snowc.darkened(0.12), clampf(cover, 0.3, 0.95))
				else: _blend(im, px, py, snowc, clampf(cover + (0.08 if lane_pos < 0.3 else 0.0), 0.25, 0.95))
				if h < 0.04: _blend(im, px, py, Color(1, 1, 1), 0.5)
				continue
			# old repairs and wear: darker and lighter patches drifting across the asphalt
			if patch > 0.6: _blend(im, px, py, Color(0, 0, 0), (patch - 0.6) * 0.3)
			elif patch < 0.3: _blend(im, px, py, Color(0.8, 0.8, 0.85), (0.3 - patch) * 0.22)
			# grit and the odd pale fleck
			if h < 0.05: _blend(im, px, py, Color(1, 1, 1), 0.1)
			elif h > 0.95: _blend(im, px, py, Color(0, 0, 0), 0.14)
			if rut < 1.6 and o == "j": _blend(im, px, py, Color(0.85, 0.85, 0.9), 0.05)
			if across >= 0:
				if rut < 1.6: _blend(im, px, py, Color(0.85, 0.85, 0.9), 0.06)       # tyres polish the wheel paths
				elif lane_pos < 0.16: _blend(im, px, py, Color(0.05, 0.04, 0.04), 0.08 * fine + 0.03)   # oil down the lane's middle
				# the faded centre line
				if span >= 48 and (across == 31 or across == 32) and not dash_gone:
					if (al % 32) < 14 and Art.hash2(wx, wy, 80) > 0.3:
						_blend(im, px, py, Color(0.86, 0.74, 0.36), 0.5)
			# the curb's shadow falls on the road (light from the top left), and a dark gutter
			if n == "pave" or n == "soft":
				if py == 0: _blend(im, px, py, Color(0, 0, 0), 0.38)
				elif py <= 3: _blend(im, px, py, Color(0, 0, 0), 0.24 - py * 0.06)
			if w == "pave" or w == "soft":
				if px == 0: _blend(im, px, py, Color(0, 0, 0), 0.3)
				elif px <= 2: _blend(im, px, py, Color(0, 0, 0), 0.16 - px * 0.05)
			if s == "pave" and py == 15: _blend(im, px, py, Color(0, 0, 0), 0.3)
			if e == "pave" and px == 15: _blend(im, px, py, Color(0, 0, 0), 0.22)
	return im

## ---------------------------------------------------------------- manholes, drains, steam
## Drawn after the overlay. Manholes down the middle of a lane every so often, storm drains in the gutter.
static func decor(ci: CanvasItem, m: GameMap, x: int, y: int, pos: Vector2, season: String, t: float) -> void:
	if not enabled: return
	var c := tile_case(m, x, y)
	if c.is_empty() or str(c[0]) != "r" or str(c[5]) == "j": return
	var o: String = c[5]; var off: int = c[6]; var wd: int = c[7]; var along: int = c[8]
	var winter := season == "winter"
	# a manhole in the middle of the near lane (16 px from the south / east curb) every 19 tiles or so
	if along % 19 == 7 and ((o == "h" and int(c[9]) == 0) or (o == "v" and int(c[10]) == 0)) and wd >= 2:
		var tex: Texture2D = Art.override("street/manhole.png")
		if tex != null:
			var ctr := pos + (Vector2(8, -1) if o == "h" else Vector2(-1, 8))
			var p := (ctr - tex.get_size() / 2.0).round()
			ci.draw_texture(tex, p, Color(1, 1, 1, 0.75) if winter else Color.WHITE)
			if winter:      # steam rising off the warm sewer into the cold
				for i in 4:
					var ph := fmod(t * 0.45 + i * 0.25 + x * 0.13, 1.0)
					var sp := ctr + Vector2(sin(t * 1.3 + i * 2.0) * (2.0 + ph * 4.0), -ph * 18.0)
					ci.draw_circle(sp, 1.5 + ph * 3.5, Color(0.95, 0.96, 1.0, 0.32 * (1.0 - ph)))
	# a storm drain in the gutter every 13 tiles, not under the winter bank
	if not winter and along % 13 == 5:
		var gut := ""
		if o == "h":
			if str(c[1]) == "pave": gut = "n"
			elif str(c[2]) == "pave": gut = "s"
		else:
			if str(c[3]) == "pave": gut = "w"
			elif str(c[4]) == "pave": gut = "e"
		if gut != "":
			var tex: Texture2D = Art.override("street/drain.png")
			if tex != null:
				var tw := tex.get_width(); var th := tex.get_height()
				var p: Vector2 = pos + {"n": Vector2((16 - tw) / 2, 1), "s": Vector2((16 - tw) / 2, 15 - th), "w": Vector2(1, (16 - th) / 2), "e": Vector2(15 - tw, (16 - th) / 2)}[gut]
				ci.draw_texture(tex, p, Color(0.8, 0.8, 0.84))
	# a crack here and there
	if not winter and Art.hash2(x, y, 83) < 0.016:
		var tex2: Texture2D = Art.override("street/crack_%d.png" % (int(Art.hash2(x, y, 84) * 5) % 5))
		if tex2 != null: ci.draw_texture(tex2, pos + Vector2((16 - tex2.get_width()) / 2, (16 - tex2.get_height()) / 2))

## Winter on sand (the riverbank, the beach): a thin, wind-blown cover of snow in patches, not a clean strip.
static func sand_snow(m: GameMap, x: int, y: int) -> Texture2D:
	if not enabled or not m.outdoor: return null
	var key := "s|%d|%d|%d" % [m.get_instance_id(), x, y]
	if _pics.has(key): return _pics[key]
	var im := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for py in 16:
		for px in 16:
			var wx := x * 16 + px; var wy := y * 16 + py
			var p := _vn(wx, wy, 18.0, 89) * 0.7 + _vn(wx, wy, 5.0, 90) * 0.3
			# Dec 13: inland (pond and lake shores) the sand lies under the snow; the sea's beach stays patchy
			if m.id != "coast": p += 0.32 - Climate.lat(m) * 0.2
			if p > 0.46: _blend(im, px, py, SNOW.darkened(0.05 * _vn(wx, wy, 4.0, 91)), clampf((p - 0.46) * 2.6, 0.0, 0.92))
			elif Art.hash2(wx, wy, 92) < 0.06: _blend(im, px, py, SNOW, 0.6)      # loose flakes caught in the sand
	var tex := GroundSheet.keep(im)
	_pics[key] = tex
	return tex
