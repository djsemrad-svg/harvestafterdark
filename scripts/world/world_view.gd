extends Node2D
## Draws the current map: tiles, tilled soil, objects, crops, buildings and
## characters (sorted by depth), plus Godot 2D lights for night, the mine
## and lamps, weather effects, and the fishing and charge meters.

var world
var cam: Camera2D
var darkness: CanvasModulate
var lights_root: Node2D
var light_pool: Array[PointLight2D] = []
# Dec 2: light shadows. Walls, buildings, trees and big rocks get occluders (built per map, LightShadows), the
# nearest SHADOW_LIGHTS lamps and fires cast shadows, and the flashlight throws a beam where you aim.
var occ_root: Node2D
var occ_key := ""
var beam: PointLight2D
const SHADOW_LIGHTS := 10
var overlay: Node2D
var weather_node: Node2D
var anim_t := 0.0
var cam_pos := Vector2.ZERO
var title_map: GameMap
var title_t := 0.0
var _was_cine := false
var drops_fx := []
var flash := 0.0
var font: Font
var grade: ColorRect
var grade_now := Vector4(1.0, 1.0, 1.0, 1.0)   # saturation, r, g, b tint

const MOODS := {
	"warm": Vector4(1.15, 1.03, 1.0, 0.96),
	"cold": Vector4(0.9, 0.95, 0.99, 1.04),
	"deep": Vector4(0.72, 0.92, 0.97, 1.06),
}

class Painter extends Node2D:
	var callback: Callable
	func _draw() -> void:
		callback.call(self)

func _ready() -> void:
	font = UIKit.ui_font()
	cam = Camera2D.new()
	cam.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	add_child(cam)
	cam.make_current()
	darkness = CanvasModulate.new()
	add_child(darkness)
	lights_root = Node2D.new()
	add_child(lights_root)
	for i in 64:
		var l := PointLight2D.new()
		l.texture = Art.light_texture
		l.visible = false
		l.blend_mode = Light2D.BLEND_MODE_ADD
		l.shadow_filter = Light2D.SHADOW_FILTER_PCF5
		l.shadow_filter_smooth = 1.5
		l.shadow_color = Color(0, 0, 0, 0.0)
		lights_root.add_child(l)
		light_pool.append(l)
	occ_root = Node2D.new()
	add_child(occ_root)
	beam = PointLight2D.new()
	beam.texture = LightShadows.beam_texture()
	beam.visible = false
	beam.blend_mode = Light2D.BLEND_MODE_ADD
	beam.shadow_enabled = true
	beam.shadow_filter = Light2D.SHADOW_FILTER_PCF5
	beam.color = Color(1.0, 0.95, 0.82)
	lights_root.add_child(beam)
	# colour grading: warm and saturated where it's safe, grey and cold where it isn't
	var gl := CanvasLayer.new()
	gl.layer = 1
	add_child(gl)
	grade = ColorRect.new()
	grade.set_anchors_preset(Control.PRESET_FULL_RECT)
	grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/world/grade.gdshader")
	grade.material = mat
	gl.add_child(grade)
	var ol := CanvasLayer.new()
	ol.layer = 2
	ol.follow_viewport_enabled = true
	add_child(ol)
	overlay = Painter.new()
	overlay.callback = draw_overlay
	ol.add_child(overlay)
	var wl := CanvasLayer.new()
	wl.layer = 3
	add_child(wl)
	weather_node = Painter.new()
	weather_node.callback = draw_weather
	wl.add_child(weather_node)

func view_size() -> Vector2:
	return get_viewport_rect().size

# ---------------------------------------------------------------- camera
func clamp_cam(m: GameMap, c: Vector2) -> Vector2:
	var vs := view_size()
	var mw := m.w * 16.0
	var mh := m.h * 16.0
	var x = -(vs.x - mw) / 2.0 if mw <= vs.x else clamp(c.x, 0.0, mw - vs.x)
	var y = -(vs.y - mh) / 2.0 if mh <= vs.y else clamp(c.y, 0.0, mh - vs.y)
	return Vector2(round(x), round(y))

func snap_camera() -> void:
	if Game.map == null:
		return
	cam_pos = clamp_cam(Game.map, Game.player.pos - Vector2(0, 16) - view_size() / 2.0)
	cam.position = cam_pos

## Dec 25: while the opening is told (Ruth on the radio), the farm is shown at dusk behind the words, the camera
## drifting slowly along it, as on the title screen.
func cinematic() -> bool:
	return Game.screen == "game" and Game.ui != null and str(Game.ui.overlay.get("type", "")) == "story_card" and not Game.ui.overlay.has("pages")

func env() -> Dictionary:
	if cinematic():
		return {"season": "spring", "time": mini(1400, 1290 + int(title_t * 2.0)), "weather": "sun"}
	if Game.screen != "game" or Game.state.is_empty():
		# Dec 25 (polish for a playtest): the title farm lives through a day, from late afternoon through dusk and a
		# lamplit night to dawn, about a minute each, and the season (and its weather) changes every day
		var clock := 600.0 + title_t * 12.0
		var season: String = ["spring", "summer", "autumn", "winter"][int(clock / 1200.0) % 4]
		return {"season": season, "time": 360 + int(fmod(clock, 1200.0)), "weather": {"autumn": "rain", "winter": "snow"}.get(season, "sun")}
	return {"season": Game.season(), "time": int(Game.state.time), "weather": Game.state.weather}

func current_map() -> GameMap:
	if Game.screen == "game" and Game.map != null and not cinematic():
		return Game.map
	if title_map == null:
		title_map = MapBuilder.homestead(9177)
		title_map.soil = {}
		for x in range(MapBuilder.HOME_GARDEN.position.x + 1, MapBuilder.HOME_GARDEN.end.x - 1):      # the garden by the house
			for y in range(MapBuilder.HOME_GARDEN.position.y + 1, MapBuilder.HOME_GARDEN.end.y - 1):
				title_map.objects.erase(GameMap.k(x, y))
				title_map.soil[GameMap.k(x, y)] = {"w": 1 if (x + y) % 3 else 0, "crop": {"id": ["potato", "radish", "snapbean"][x % 3], "g": (x * 7 + y) % 9}}
	return title_map

var _dt := 0.016
var _drawn_open := false      # the world has been drawn once since a window opened

func _process(dt: float) -> void:
	anim_t += dt
	_dt = dt
	var m := current_map()
	if Game.screen == "game" and Game.map != null and not cinematic():
		var target := clamp_cam(m, Game.player.pos - Vector2(0, 16) - view_size() / 2.0)
		cam_pos = cam_pos.lerp(target, min(1.0, dt * 12.0))
		if cam_pos.distance_to(target) < 0.5:
			cam_pos = target
		var c := cam_pos
		if Game.shake > 0:
			Game.shake -= dt
			c += Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))
		cam.position = c.round()
	else:
		title_t += dt
		if cinematic() and _was_cine == false: title_t = 0.0
		_was_cine = cinematic()
		var max_x := m.w * 16.0 - view_size().x
		cam.position = Vector2(round((sin(title_t * 0.05) * 0.5 + 0.5) * max(max_x, 0.0)), min(6 * 16.0, m.h * 16.0 - view_size().y))
	update_lighting(m)
	update_grade(m, dt)
	update_weather(dt)
	ground_sheet.step(self, m, env().season, Rect2(cam.position, view_size()))
	# Dec 5: while a window is open the world stands still (World.step stops), so the last picture is kept instead of
	# drawing every tile and object again each frame behind the menu
	if Game.screen == "game" and Game.overlay_open() and _drawn_open and not cinematic():
		return
	_drawn_open = Game.screen == "game" and Game.overlay_open()
	queue_redraw()
	overlay.queue_redraw()
	weather_node.queue_redraw()

func is_night(e: Dictionary) -> bool:
	return e.time >= (1080 if e.season == "winter" else 1170) or e.time < 390

# ---------------------------------------------------------------- mine walls (Dec 2)
## Rock walls drawn as a raised mass with a two-tile face above every floor (tools/mine_art.py): f2 right above the
## floor, f1 above that, then the lip (s) and the dark top (m), with a rim (n) where floor lies above. _w / _e are the
## ends where floor lies to the side. Returns false when the pictures aren't installed.
func _mine_wall(m: GameMap, t: String, x: int, y: int, v: int, pos: Vector2) -> bool:
	var fl := func(i: int, j: int) -> bool: return m.in_bounds(i, j) and m.tile_at(i, j).begins_with("mfloor")
	var piece := "m"
	if fl.call(x, y + 1): piece = "f2"
	elif fl.call(x, y + 2): piece = "s"
	elif fl.call(x, y - 1): piece = "n"
	var side := "_w" if fl.call(x - 1, y) else ("_e" if fl.call(x + 1, y) else "")
	var tex: Texture2D = Art.override("mine/wall_%s_%s%s.png" % [t, piece, side])
	if tex == null: return false
	var under := false
	for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		if fl.call(x + d.x, y + d.y): under = true
	if under: draw_texture(Art.get_tile(t.replace("mwall", "mfloor"), "", v, 0), pos)
	else: draw_rect(Rect2(pos, Vector2(16, 16)), Color("#0c0a0a"))
	draw_texture(tex, pos)
	if piece != "n" and fl.call(x, y - 1):      # a thin wall: put the rim along its top too
		var rim: Texture2D = Art.override("mine/wall_%s_n%s.png" % [t, side])
		if rim != null: draw_texture_rect_region(rim, Rect2(pos, Vector2(16, 5)), Rect2(0, 0, 16, 5))
	return true

## The Ridge's rock wall (Dec 2): LimeZu's earth cliff (the raised-ground pieces) with grass on top instead of the
## flat grey bands.
func _cliff(m: GameMap, x: int, y: int, v: int, pos: Vector2, season: String) -> bool:
	var open := func(i: int, j: int) -> bool:
		if not m.in_bounds(i, j) or m.tile_at(i, j) == "cliff": return false
		for st in m.structures:      # the ground under the mine mouth counts as rock
			if i >= int(st.x) and i < int(st.x) + int(st.w) and j >= int(st.y) and j < int(st.y) + int(st.h): return false
		return true
	var piece := "m"
	if open.call(x, y + 1): piece = "f2"
	elif open.call(x, y + 2): piece = "f1"
	elif open.call(x, y + 3): piece = "s"
	elif open.call(x, y - 1): piece = "n"
	var side := "_w" if open.call(x - 1, y) else ("_e" if open.call(x + 1, y) else "")
	var nm := "terrain/%s_%s%s" % ["stone" if m.id == "highlands" else "earth", piece, side]      # Dec 13: grey rock high up, brown low down
	if Art.override("terrain/earth_f2.png") == null: return false
	draw_texture(Art.get_tile("grass", season, v, 0), pos)
	var tex: Texture2D = Art.override(nm + ("_winter.png" if season == "winter" else ".png"))
	if tex == null: tex = Art.override(nm + ".png")
	if tex != null: draw_texture(tex, pos)
	return true

# ---------------------------------------------------------------- less work each frame (Dec 14)
var _kmap: GameMap = null
var _kk := PackedStringArray()      # every tile's "x,y" key, made once per map instead of over and over each frame

func _keys(m: GameMap) -> PackedStringArray:
	if _kmap != m or _kk.size() != m.w * m.h:
		_kmap = m
		_kk.resize(m.w * m.h)
		for y in m.h:
			for x in m.w: _kk[y * m.w + x] = GameMap.k(x, y)
	return _kk

## Where each still object's picture landed the last time it was drawn (tile number -> [object, type, rect]).
## One that lies wholly outside the view is then left out of the frame. Forgotten on a new map, season or day.
const CULL_PAD := 24.0
var _ext := {}
var _ext_for := ""

func _out_of_view(o: Dictionary, i: int, seen: Rect2) -> bool:
	var e = _ext.get(i)
	if e == null or not is_same(e[0], o) or e[1] != o.type: return false
	if o.has("job") or o.has("shake") or o.has("flash") or o.has("wear"): return false
	return not seen.intersects(e[2])

# ---------------------------------------------------------------- the still ground
const GroundSheet = preload("res://scripts/world/ground_sheet.gd")
var ground_sheet := GroundSheet.new()

## The tile itself, for the ground types in GroundSheet.TYPES (shorelines are drawn apart).
func _ground_base(m: GameMap, t: String, x: int, y: int, season: String) -> Texture2D:
	var v := int(Art.hash2(x, y, 5) * 4)
	if t == "grass" and Art.hash2(x, y, 11) < 0.14: v += 4   # wildflowers or mushrooms
	var dc: Array = _dirt_case(m, x, y, t)
	if not dc.is_empty():      # Dec 12, 17:22: round, meandering dirt edges with grass tufts and a dark rim
		return _dirt_pic(m, x, y, dc, season, v % 4)
	if t == "dirt":            # eight LimeZu dirt tiles: plain grains, pebbles, a tuft, a damp patch
		return Art.get_tile(t, season, int(Art.hash2(x, y, 6) * 997.0) % 8, 0)
	return Art.get_tile(t, season, v, 0)

## What lies over the tile: street detail (Dec 12, 19:45: curbs, edging, wheel paths, snow banks) and grass shading.
func _ground_extras(m: GameMap, t: String, x: int, y: int, season: String) -> Array:
	var out := []
	var v := int(Art.hash2(x, y, 5) * 4)
	if t == "grass" and Art.hash2(x, y, 11) < 0.14: v += 4
	if t == "pave" or t == "road" or t == "grass":
		var so: Texture2D = StreetLook.overlay(m, x, y, season, v)
		if so != null: out.append(so)
	elif t == "sand" and season == "winter":
		var ss: Texture2D = StreetLook.sand_snow(m, x, y)
		if ss != null: out.append(ss)
	if t == "grass" and m.outdoor:
		var gdc: Array = _dirt_case(m, x, y, t)
		var gdt: Texture2D = _grass_detail_tex(m, x, y, season) if gdc.is_empty() else _grass_detail_tex(m, x, y, season, _dirt_pic(m, x, y, gdc, season, v % 4), Art.get_tile("grass", season, v % 4, 0))
		if gdt != null: out.append(gdt)
	return out

# ---------------------------------------------------------------- world drawing
func _draw() -> void:
	var _t := Time.get_ticks_usec()
	var m := current_map()
	var e := env()
	var season: String = e.season
	var c := cam.position
	var vs := view_size()
	if Game.map == m: Wildlife.screen = Rect2(c, vs)      # Dec 8: animals come and go off the screen
	var x0: int = max(0, int(floor(c.x / 16)))
	var y0: int = max(0, int(floor(c.y / 16)))
	var x1: int = min(m.w - 1, int(floor((c.x + vs.x) / 16)))
	var y1: int = min(m.h - 1, int(floor((c.y + vs.y) / 16)))
	draw_rect(Rect2(c - Vector2(8, 8), vs + Vector2(16, 16)), Color("#0c0a0a") if m.mine else Color("#1a1a1a"))
	var wf := int(anim_t / 0.42) % 4
	var bd: Texture2D = Art.override(m.backdrop) if m.backdrop != "" else null
	if bd != null:
		draw_texture(bd, Vector2.ZERO)
	ground_sheet.begin(m, season)
	var keys := _keys(m)
	var wd: Array = []     # water tiles with details, drawn once all the ground is down (a log spans two tiles)
	for y in range(y0, y1 + 1) if bd == null else []:
		for x in range(x0, x1 + 1):
			var t := m.tile_at(x, y)
			var v := int(Art.hash2(x, y, 5) * 4)
			if t == "grass" and Art.hash2(x, y, 11) < 0.14: v += 4   # wildflowers or mushrooms
			var pos := Vector2(x * 16, y * 16)
			var still := ground_sheet.draw_tile(self, x, y, pos)      # Dec 13: tile, street detail and grass shading in one
			if still: pass
			elif t == "cliff" and _cliff(m, x, y, v, pos, season): pass
			elif not (m.mine and t.begins_with("mwall") and _mine_wall(m, t, x, y, v, pos)):
				var sc: Array = _shore_case(m, x, y, t)
				if not sc.is_empty():      # Dec 12: a smooth shoreline with an earth bank, over the moving water
					if t == "water" and Climate.is_ice(m, x, y): draw_texture(Art.ice_tile(int(Art.hash2(x, y, 5) * 4)), pos)
					else: draw_texture(Art.get_tile("water", season, int(Art.hash2(x, y, 5) * 4), (wf + int(Art.hash2(x, y, 5) * 4)) % 4), pos)
					draw_texture(Art.shore_tile(int(sc[0]), str(sc[1]), season, v % 4 if t == "water" else v), pos)
				elif t in GroundSheet.TYPES:
					draw_texture(_ground_base(m, t, x, y, season), pos)
				elif t == "water" and Climate.is_ice(m, x, y):      # Dec 13: a frozen pond
					draw_texture(Art.ice_tile(v % 4), pos)
				else:
					draw_texture(Art.get_tile(t, season, v, (wf + v) % 4 if t == "water" else 0), pos)
			if not still:
				for layer in _ground_extras(m, t, x, y, season): draw_texture(layer, pos)
			if t == "road": StreetLook.decor(self, m, x, y, pos, season, anim_t)
			if m.mine and t.begins_with("mfloor") and m.tile_at(x, y - 1).begins_with("mwall"):
				for i in 4: draw_rect(Rect2(pos + Vector2(0, i), Vector2(16, 1)), Color(0, 0, 0, 0.34 - i * 0.08))
			if t == "road" or t == "dirt" or t == "sand":
				_ground_edges(m, t, x, y, pos, season)
			elif t == "walltop" and not m.outdoor and Dresser.enabled:
				_room_edge(m, x, y, pos)
			elif not m.outdoor and y >= 2 and _is_wall_face(t) and Dresser.enabled:
				_divider(m, t, x, y, pos)
			elif t.begins_with("mwall") and m.in_bounds(x, y + 1) and m.tile_at(x, y + 1).begins_with("mfloor") and Art.override("mine/wall_%s_m.png" % t) == null:
				var face: Texture2D = Art.override("tiles/%s_face_%d.png" % [t, v % 2])
				if face != null: draw_texture(face, pos)      # the rock face above a floor
			if m.mine and m.decor.has(GameMap.k(x, y)):
				var dname: String = m.decor[GameMap.k(x, y)]
				var dt: Texture2D = Art.override("mine/%s.png" % dname)
				if dname in ["wall_torch", "wall_lantern"]:      # Dec 7: they flicker
					var ft: Texture2D = Art.override("mine/%s_f%d.png" % [dname, (int(anim_t / (0.11 if dname == "wall_torch" else 0.2)) + x * 3 + y) % 4])
					if ft != null: dt = ft
				if dt != null: draw_texture(dt, pos + Vector2(0, 16 - dt.get_height()) if t.begins_with("mwall") else pos)
			if t == "water":
				var above := m.tile_at(x, y - 1)
				if above != "water" and above != "bridge" and _shore_case(m, x, y, t).is_empty():
					draw_rect(Rect2(pos, Vector2(16, 1)), Color(1, 1, 1, 0.35))
					draw_rect(Rect2(pos + Vector2(0, 1), Vector2(16, 2)), Color(0, 0, 0, 0.18))
				if m.outdoor: wd.append(Vector2i(x, y))
			var s = null if m.soil.is_empty() else m.soil.get(keys[y * m.w + x])
			if s != null:
				SoilLook.draw(self, m, x, y, s, season, pos, keys[y * m.w + x])      # Dec 21: farmland with depth
				_soil_extras(s, pos)
			if not m.height.is_empty() or (m.mine and not m.tov.is_empty()):
				_terrain(m, x, y, pos, season)
	_t = Prof.add("ground", _t)
	for w in wd:
		_water_detail(m, w.x, w.y, Vector2(w.x * 16, w.y * 16), season)
	_fall_spray(m, x0, y0, x1, y1)
	FishSpots.draw(self, m, x0, y0, x1, y1)      # Dec 12: bubbles and fish shadows where the fish are biting
	_t = Prof.add("water", _t)
	for dd in m.dress_flat:      # Dresser (Dec 2): rugs on the floor, pictures on the back wall
		var dtx: Texture2D = Art.override("decor/%s.png" % dd.n)
		if dtx == null: continue
		if dd.has("size"): _nine(dtx, Rect2(dd.p, dd.size), 6)      # a rug stretched to fit its group
		else: draw_texture(dtx, dd.p)
	if not m.outdoor and not m.mine: _contact_shadows(m)
	for bs in Bridges.spans(m):      # bridges drawn as one detailed picture over their tiles
		var bp: Array = Bridges.picture(bs, season)
		draw_texture(bp[0], bp[1])
	if bd != null:
		for kk in m.soil:
			var tt := GameMap.unk(kk)
			SoilLook.draw(self, m, tt.x, tt.y, m.soil[kk], season, Vector2(tt.x * 16, tt.y * 16))
			_soil_extras(m.soil[kk], Vector2(tt.x * 16, tt.y * 16))
	var sorted := []
	# objects are drawn upward from their base and can be wider than a tile (pack trees are up to 4 tiles
	# tall and 3 wide), so look well past the screen edges or they pop in and out as the camera moves
	var ext_for := "%d|%s|%d" % [m.get_instance_id(), season, int(Game.state.get("day", 0))]
	if ext_for != _ext_for:
		_ext_for = ext_for
		_ext = {}
	var seen := Rect2(c, vs).grow(CULL_PAD)
	for y in range(max(0, y0 - 1), min(m.h - 1, y1 + 11) + 1):      # Dec 7: Cedar Hollow's giant trees are 10 tiles tall
		for x in range(max(0, x0 - 6), min(m.w - 1, x1 + 6) + 1):
			var i := y * m.w + x
			var o = m.objects.get(keys[i])
			if o == null or o.type == "part" or _out_of_view(o, i, seen):
				continue
			var od: Dictionary = Data.obj_defs.get(o.type, {})
			if od.get("invisible", false):
				continue
			if od.get("floor", false):
				_draw_obj(o, m, e)
				continue
			var low: bool = o.type in ["forage", "weeds", "twig", "dig_spot"]
			sorted.append([(int(o.y) + int(o.get("h", 1))) * 16 - (6 if low else 0), 0, o])
	if Game.map == m: Prints.draw(self); Prints.update(_dt)      # Dec 13: footprints, under everyone
	if Game.map == m: Gore.draw_ground(self, _dt)      # Dec 8: bodies, blood pools and drops, under everyone
	for df in m.dress_floor:
		sorted.append([(int(df.y) + 1) * 16 - 1, 10, df])
	for y in range(y0, min(m.h - 1, y1 + 2) + 1):
		for x in range(x0, x1 + 1):
			var s = null if m.soil.is_empty() else m.soil.get(keys[y * m.w + x])
			if s != null and s.get("crop") != null:
				sorted.append([y * 16 + 12, 1, [s.crop, x, y]])
	var night := is_night(e)
	for st in m.structures:
		if st.x * 16 > c.x + vs.x or (st.x + st.w) * 16 < c.x or st.y * 16 > c.y + vs.y or (st.y + st.h) * 16 < c.y - 10:
			continue
		var sk: float = (st.y + st.h) * 16 - 1
		# Dec 7: on a porch (inside the footprint, in front of the back rows) you stand in front of the house
		if Game.map == m and st.get("porch", false):
			var pt: Vector2i = Vector2i(int(Game.player.pos.x / 16), int(Game.player.pos.y / 16))
			if pt.x >= st.x and pt.x < st.x + st.w and pt.y >= st.y + GameMap.back_rows(st) and pt.y < st.y + st.h:
				sk = Game.player.pos.y - 0.5
		sorted.append([sk, 2, st])
	if Game.screen == "game" and Game.map == m:
		for id in Game.npcs:
			var n: Dictionary = Game.npcs[id]
			if n.map == m.id:
				sorted.append([n.pos.y, 3, n])
		for en in Game.enemies:
			sorted.append([en.pos.y, 4, en])
		if Townsfolk.map_id == m.id:
			for f in Townsfolk.folk:
				if Townsfolk.present(f): sorted.append([float(f.get("sort_y", f.pos.y)), 8, f])
		for cr in Wildlife.critters:
			if not Wildlife.is_airborne(cr): sorted.append([cr.pos.y, 9, cr])
		for a in Game.state.get("animals", []):
			var r = Game.animals_rt.get(int(a.uid))
			if r != null and r.map == m.id:
				sorted.append([r.pos.y, 7, [a, r]])
		for d in m.drops:
			sorted.append([d.pos.y, 5, d])
		sorted.append([(int(Game.player.sit.y) + 1) * 16 + 0.5 if Game.player.has("sit") and Game.player.sit.dir != "up" else Game.player.pos.y, 6, Game.player])
	for dw in _doorways(m):      # Dec 12, 20:24: LimeZu's animated doors in doorways between rooms
		if int(dw[1]) >= y0 - 1 and int(dw[1]) <= y1 + 3: sorted.append([(int(dw[1]) + 1) * 16 - 0.25, 11, dw])
	# ties (things on the same row, like a stand of trees) are broken left to right, so overlapping
	# neighbours always draw in the same order instead of swapping as the camera moves
	_t = Prof.add("gather", _t)
	var order := []      # Dec 14: plain lists sort many times faster than a comparing function
	order.resize(sorted.size())
	for n in sorted.size(): order[n] = [float(sorted[n][0]), _tie(sorted[n]), int(sorted[n][1]), n]      # all the same number types: a list compare ranks by type first
	order.sort()
	_t = Prof.add("sort", _t)
	for place in order:
		var it: Array = sorted[place[3]]
		match it[1]:
			0: _draw_obj(it[2], m, e)
			1: _draw_crop(it[2][0], it[2][1], it[2][2])
			2:
				var bt: Texture2D = Art.get_building(it[2], season, night)
				var bst: Dictionary = it[2]
				var bx: float = float(bst.art_x) if bst.has("art_x") and Art.building_override(bst) != null else bst.x * 16 + (bst.w * 16 - bt.get_width()) / 2
				var drop: int = int(bst.get("art_drop", 0)) if bst.has("art_x") and Art.building_override(bst) != null else 0
				_draw_building(bst, bt, Vector2(bx, (bst.y + bst.h) * 16 - bt.get_height() + drop), m)
				if Livestock.ANIMAL_COL.has(bst.kind) and Art.building_override(bst) != null:
					var at: Vector2i = Game.animal_door_tile(bst)
					draw_texture(Art.animal_hatch(bst.kind, bool(bst.get("door_open", false))), Vector2(at.x * 16 + 2, at.y * 16 + 4))
			3:
				var nn: Dictionary = it[2]
				if nn.get("moving", false):
					_draw_char(Data.npcs[nn.id].look, nn.pos, nn.dir, int(nn.frame), 1.0, "walk6")
				else:   # standing: breathing idle, each neighbour a little out of step with the others
					_draw_char(Data.npcs[nn.id].look, nn.pos, nn.dir, int(anim_t / 0.18 + float(hash(nn.id) % 6)), 1.0, "idle")
				_draw_emote(it[2], 32)
			4: _draw_enemy(it[2])
			5: _draw_drop(it[2])
			6:
				_draw_player()
				if Game.player.has("sled") and Game.player.dir in ["down", "up"]:      # Dec 13: sat in the sled, its front over your legs
					draw_texture(Winter.sled_texture(), (Game.player.pos + Vector2(-9, -9)).round())
			9:
				_draw_critter(it[2], false)
			10:
				var df: Dictionary = it[2]
				var ft: Texture2D = Art.override("decor/%s.png" % df.n)
				if ft != null: draw_texture(ft, Vector2(int(df.x) * 16 + (int(df.get("w", 1)) * 16 - ft.get_width()) / 2, (int(df.y) + 1) * 16 - ft.get_height() - (1 if df.get("solid", false) else 2)))
			11:
				_draw_doorway(m, it[2])
			8:
				var f: Dictionary = it[2]
				var fa := Townsfolk.anim(f, anim_t)
				if f.has("gun") and f.dir == "up": _draw_folk_gun(f)       # held in front, so behind them from here
				_draw_char(f.look, f.pos, f.dir, int(fa[1]), 1.0, str(fa[0]))
				if f.has("gun") and f.dir != "up": _draw_folk_gun(f)
				_draw_emote(f, 32)
				if f.get("group") is Dictionary and is_same(f.group.kids[0], f) and str(f.group.game) == "ball": _draw_play_ball(f.group)
			7:
				var a: Dictionary = it[2][0]
				var r: Dictionary = it[2][1]
				var tex: Texture2D = Art.get_animal(a.type, int(a.color), r.dir, int(r.frame), Game.animal_mature(a))
				var tl: Vector2 = (r.pos - Vector2(tex.get_width() / 2, tex.get_height() - 1)).round()
				draw_texture(tex, tl)
				_draw_emote(r, tex.get_height())
				if a.get("ready", false):
					# ready for the milk pail or shears
					var bob = round(sin(anim_t * 4.0))
					var mk := tl + Vector2(tex.get_width() / 2 - 2, -6 + bob)
					draw_rect(Rect2(mk, Vector2(5, 5)), Color("#fff8e8"))
					draw_rect(Rect2(mk + Vector2(1, 1), Vector2(3, 3)), Color("#7ab0e0") if Data.animals[a.type].product != "wool" else Color("#f0ece0"))
	_t = Prof.add("things", _t)
	if Decorate.on and Game.screen == "game":
		_draw_decorate(m, e)
	for cr in Wildlife.critters if Game.screen == "game" else []:
		if Wildlife.is_airborne(cr): _draw_critter(cr, true)
	for q in Game.particles if Game.screen == "game" else []:
		var qs: float = float(q.get("size", 1.0))
		if qs > 1.0:
			draw_circle(q.pos.round(), qs, q.color)      # an impact flash
		else:
			draw_rect(Rect2(q.pos.round(), Vector2.ONE), q.color)
	if Game.screen == "game":
		for f in Game.fires:
			var fa: float = clampf(f.t / maxf(f.dur, 0.01), 0.0, 1.0)
			var fc := Color("#f07a20") if f.kind == "fire" else (Color("#9ad030") if f.kind == "acid" else Color("#b8d890"))
			draw_circle(f.pos, f.r * (0.85 + 0.1 * sin(anim_t * 9.0)), Color(fc, 0.22 * fa + 0.08))
		for pr in Game.projectiles:
			_draw_projectile(pr)
		for a in Game.arcs:
			var pts := PackedVector2Array()
			for i in 6:
				var t := i / 5.0
				pts.append(a.a.lerp(a.b, t) + (Vector2(randf_range(-3, 3), randf_range(-3, 3)) if i > 0 and i < 5 else Vector2.ZERO))
			draw_polyline(pts, Color("#c8f4ff"), 1.0)
	if Game.screen == "game" and Game.settings.show_target and not Game.overlay_open() and Game.player.swing == null and Game.fishing == null:
		var s = Game.selected_stack()
		if s != null:
			var it: Dictionary = Data.items[s.id]
			if it.has("building") and m.id == "homestead":
				var rr: Rect2i = Game.building_rect(it.building, world.facing_tile(), Game.player.dir)
				var ok: bool = Game.building_fits(m, rr)
				var col := Color(0.4, 1.0, 0.4, 0.28) if ok else Color(1.0, 0.3, 0.3, 0.28)
				draw_rect(Rect2(rr.position * 16, rr.size * 16), col)
				draw_rect(Rect2(rr.position * 16, rr.size * 16), Color(col, 0.9), false, 1.0)
				draw_rect(Rect2(Vector2(rr.position.x + 3, rr.end.y - 1) * 16 + Vector2(4, 4), Vector2(8, 12)), Color(1, 1, 1, 0.5))
			elif it.has("place") and Game.place_rect(str(it.place), world.target_preview(), Game.player.dir).size != Vector2i.ONE:
				var fr: Rect2i = Game.place_rect(str(it.place), world.target_preview(), Game.player.dir)
				var ok2: bool = Game.place_fits(m, fr, world.player_tile())
				var col2 := Color(0.4, 1.0, 0.4, 0.28) if ok2 else Color(1.0, 0.3, 0.3, 0.28)
				draw_rect(Rect2(fr.position * 16, fr.size * 16), col2)
				draw_rect(Rect2(fr.position * 16, fr.size * 16), Color(col2, 0.9), false, 1.0)
			elif it.has("tool") or it.cat == "seed" or it.has("place") or it.has("fert"):
				var t: Vector2i = world.target_preview()
				var tiles: Array = world.area_tiles(t, world.charge_level()) if Game.charge != null else [t]
				for tt in tiles:
					draw_rect(Rect2(tt.x * 16 + 0.5, tt.y * 16 + 0.5, 15, 15), Color(1, 1, 1, 0.55), false, 1.0)
	Prof.add("rest", _t)

## Dec 12: the smooth shoreline for a tile (Art.shore_tile): [pattern, ground type], or [] where there's no shore.
## Grass, dirt and sand meet ponds, lakes, rivers and the sea; anything else next to water (paving, cliff faces,
## waterfalls, ground on another level) counts as whatever the tile itself is, so it gets no edge. Kept per map.
## Dec 12, 17:22: a tile where dirt or sand meets grass on the same level: [pattern, fill, wobble] for Art.dirt_tile,
## or [] (kept per map). Only grass counts as "the other side": next to a road, paving or water the dirt just runs on.
var _dirt := {}
var _dirt_map: GameMap = null
var _dirt_rev := -1
func _dirt_case(m: GameMap, x: int, y: int, t: String) -> Array:
	if not m.outdoor or not (t == "grass" or t == "dirt" or t == "sand"): return []
	if _dirt_map != m or _dirt_rev != m.tile_rev:
		_dirt_map = m
		_dirt_rev = m.tile_rev
		_dirt = {}
	var kk := y * m.w + x
	if _dirt.has(kk): return _dirt[kk]
	var res := []
	if not _tov_solid(m, x, y) and not m.ramp.has(GameMap.k(x, y)):
		var fill := t
		if t == "grass":      # which path is next door (the one with more tiles round here)
			var nd := 0; var ns := 0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var tt := m.tile_at(x + dx, y + dy) if m.in_bounds(x + dx, y + dy) else ""
					if tt == "dirt": nd += 1
					elif tt == "sand": ns += 1
			fill = "dirt" if nd >= ns else "sand"
			if nd + ns == 0: fill = ""
		if fill != "":
			var lv := m.level(x, y)
			var pat := 0
			var mixed := false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var on := t != "grass"
					if m.in_bounds(x + dx, y + dy) and (dx != 0 or dy != 0):
						var tt := m.tile_at(x + dx, y + dy)
						if m.level(x + dx, y + dy) == lv and not _tov_solid(m, x + dx, y + dy):
							if tt == "grass": on = false
							elif tt == fill: on = true
					if on != (t != "grass"): mixed = true
					if on: pat |= 1 << ((dy + 1) * 3 + dx + 1)
			if mixed: res = [pat, fill, int(Art.hash2(x, y, 23) * 4)]
	_dirt[kk] = res
	return res

## The noise that bends dirt edges: a lattice every 8 pixels (and a coarser one every 24 for slow bends), per map,
## smoothly interpolated; and the finished edge pictures, per map and season.
var _dn_map: GameMap = null
var _dn_lat := PackedFloat32Array()
var _dn_lat2 := PackedFloat32Array()
var _dn_pics := {}
func _dirt_noise_setup(m: GameMap) -> void:
	if _dn_map == m: return
	_dn_map = m
	_dn_pics = {}
	var lw := m.w * 2 + 3
	var lh := m.h * 2 + 3
	_dn_lat.resize(lw * lh)
	var sd := hash(m.id) % 1000
	for j in lh:
		for i in lw: _dn_lat[j * lw + i] = Art.hash2(i, j, 300 + sd) * 2.0 - 1.0
	var lw2 := m.w * 16 / 24 + 3
	var lh2 := m.h * 16 / 24 + 3
	_dn_lat2.resize(lw2 * lh2)
	for j in lh2:
		for i in lw2: _dn_lat2[j * lw2 + i] = Art.hash2(i, j, 700 + sd) * 2.0 - 1.0

func _dn_at(lat: PackedFloat32Array, lw: int, step: float, wx: float, wy: float) -> float:
	var gx := wx / step + 1.0
	var gy := wy / step + 1.0
	var ix := int(floor(gx)); var iy := int(floor(gy))
	var fx := gx - ix; var fy := gy - iy
	fx = fx * fx * (3.0 - 2.0 * fx); fy = fy * fy * (3.0 - 2.0 * fy)
	var a := lat[iy * lw + ix]; var b := lat[iy * lw + ix + 1]
	var c := lat[(iy + 1) * lw + ix]; var d := lat[(iy + 1) * lw + ix + 1]
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)

func _dirt_pic(m: GameMap, x: int, y: int, dc: Array, season: String, v: int) -> Texture2D:
	_dirt_noise_setup(m)
	var key := "%d|%d|%s|%d|%d" % [x, y, season, int(dc[0]), m.tile_rev]
	if _dn_pics.has(key): return _dn_pics[key]
	if _dn_pics.size() > 6000: _dn_pics = {}
	var lw := m.w * 2 + 3
	var lw2 := m.w * 16 / 24 + 3
	var nz := PackedFloat32Array()
	nz.resize(22 * 22)
	for py in range(-3, 19):
		for px in range(-3, 19):
			var wx := float(x * 16 + px); var wy := float(y * 16 + py)
			nz[(py + 3) * 22 + px + 3] = 0.55 * _dn_at(_dn_lat, lw, 8.0, wx, wy) + 0.45 * _dn_at(_dn_lat2, lw2, 24.0, wx, wy)
	var tex := Art.dirt_tile(int(dc[0]), str(dc[1]), "grass", season, v, nz, int(dc[2]))
	_dn_pics[key] = tex
	return tex

const SHORE_LAND := ["grass", "dirt", "sand"]
var _shore := {}
var _shore_map: GameMap = null
func _shore_case(m: GameMap, x: int, y: int, t: String) -> Array:
	if not m.outdoor: return []
	if _shore_map != m:
		_shore_map = m
		_shore = {}
	var kk := y * m.w + x
	if _shore.has(kk): return _shore[kk]
	var res := []
	var me_wet := t == "water"
	if (me_wet or t in SHORE_LAND) and not _tov_solid(m, x, y):
		var lv := m.level(x, y)
		var pat := 0
		var mixed := false
		var lands := {}
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var wet := me_wet
				if m.in_bounds(x + dx, y + dy) and (dx != 0 or dy != 0):
					var tt := m.tile_at(x + dx, y + dy)
					var same_lv := m.level(x + dx, y + dy) == lv and not _tov_solid(m, x + dx, y + dy)
					if (tt == "water" or tt == "bridge") and same_lv: wet = true
					elif tt in SHORE_LAND and same_lv:
						wet = false
						lands[tt] = int(lands.get(tt, 0)) + 1
				if wet != me_wet: mixed = true
				if wet: pat |= 1 << ((dy + 1) * 3 + dx + 1)
		if mixed:
			var bt := t
			if me_wet:
				bt = "grass"
				var best := 0
				for k in lands:
					if int(lands[k]) > best: best = int(lands[k]); bt = k
			res = [pat, bt]
	_shore[kk] = res
	return res

## Dec 12, 14:21: the grass detail for a tile (Art.grass_detail): [shade corners, bare corners, bare ground type] or [].
## Two slow value-noise fields seeded by the map: shade (patches every few tiles) and bare (rare rounded patches of
## dirt, or sand on the coast). No bare ground in town (it's kept), on tilled soil, round doors and warps, or under
## steps and cliff pieces. Worked out once per tile and kept.
var _gdet := {}
var _gdet_ok := {}
var _gdet_season := ""
var _gdet_map: GameMap = null
func _gn(x: float, y: float, salt: int) -> float:
	var ix := int(floor(x)); var iy := int(floor(y))
	var fx := x - ix; var fy := y - iy
	fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy)
	var a := Art.hash2(ix, iy, salt); var b := Art.hash2(ix + 1, iy, salt)
	var c := Art.hash2(ix, iy + 1, salt); var d := Art.hash2(ix + 1, iy + 1, salt)
	return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy
## Dec 13 (Daniel: patches that "look a bit glitchy"): the soft darker and lighter patches over the grass and the odd
## bare patch, now worked out per pixel from two slow noise fields sampled every 4 pixels (no more corner values
## blended across a tile, which made straight diagonal edges and hard squares). Bare ground fades out near tilled
## soil, terrain, doors and in town, so patches never stop at a tile line. Edges: a dark LimeZu rim with grass
## tufts reaching over it, no checkerboard. One picture per tile, kept per map and season (null = plain grass).
## On a tile where a path's edge is drawn (edge_pic), only the shading, and only over its grass pixels (those that
## match the plain grass tile), so the patches run on up to the path.
func _grass_detail_tex(m: GameMap, x: int, y: int, season: String, edge_pic: Texture2D = null, grass_pic: Texture2D = null) -> Texture2D:
	if _gdet_map != m or _gdet_season != season:
		_gdet_map = m
		_gdet_season = season
		_gdet = {}
		_gdet_ok = {}
	var kk := y * m.w + x
	if _gdet.has(kk): return _gdet[kk]
	var salt := (hash(m.id) & 0xffff)
	var sf := PackedFloat32Array(); var bf := PackedFloat32Array()
	sf.resize(25); bf.resize(25)
	var any_s := false; var any_b := false
	for j in 5:
		for i in 5:
			var cx := float(x) + i * 0.25; var cy := float(y) + j * 0.25
			var sv := 0.65 * _gn(cx / 5.0, cy / 5.0, salt + 11) + 0.35 * _gn(cx / 2.3, cy / 2.3, salt + 12)
			var bv := 0.7 * _gn(cx / 4.0, cy / 4.0, salt + 21) + 0.3 * _gn(cx / 1.7, cy / 1.7, salt + 22)
			bv -= _bare_penalty(m, cx, cy)
			sf[j * 5 + i] = sv; bf[j * 5 + i] = bv
			if sv > 0.58 or sv < 0.3: any_s = true
			if bv > 0.72: any_b = true
	if season == "winter" or edge_pic != null: any_b = false
	if not any_s and not any_b:
		_gdet[kk] = null
		return null
	var dirt: Image = GroundSheet.image_of(Art.get_tile("sand" if m.id == Coast.OUT.id else "dirt", season, int(Art.hash2(x, y, 6) * 997.0) % 4, 0))
	var snow := season == "winter"
	var out := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var B := PackedFloat32Array(); B.resize(18 * 18)       # the bare field with a 1-pixel margin, for the rim
	for py in range(-1, 17):
		for px in range(-1, 17):
			B[(py + 1) * 18 + px + 1] = _bilin(bf, clampf(px + 0.5, 0.0, 16.0), clampf(py + 0.5, 0.0, 16.0)) + (Art.hash2(x * 16 + px, y * 16 + py, 77) - 0.5) * 0.03
	for py in 16:
		for px in 16:
			var b := B[(py + 1) * 18 + px + 1]
			if any_b and b > 0.75:
				var edge := false
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if B[(py + 1 + o.y) * 18 + px + 1 + o.x] <= 0.75: edge = true
				var dc := dirt.get_pixel(px, py)
				var h := Art.hash2(x * 16 + px, y * 16 + py, 91)
				if edge and h < 0.35: continue      # a grass tuft over the edge (plain grass shows through)
				if edge: dc = Color(dc.r * 0.62, dc.g * 0.5, dc.b * 0.52)
				elif b < 0.79: dc = Color(dc.r * 0.82, dc.g * 0.74, dc.b * 0.7)
				out.set_pixel(px, py, Color(dc, 1.0))
				continue
			if not any_s: continue
			var sv := _bilin(sf, px + 0.5, py + 0.5) + (Art.hash2(x * 16 + px, y * 16 + py, 78) - 0.5) * 0.025
			if sv > 0.62: out.set_pixel(px, py, Color(0.08, 0.19, 0.11, 0.24) if not snow else Color(0.5, 0.6, 0.75, 0.14))
			elif sv > 0.585: out.set_pixel(px, py, Color(0.08, 0.19, 0.11, 0.12) if not snow else Color(0.5, 0.6, 0.75, 0.07))
			elif sv < 0.26: out.set_pixel(px, py, Color(0.9, 1.0, 0.55, 0.11) if not snow else Color(1, 1, 1, 0.12))
			elif sv < 0.29: out.set_pixel(px, py, Color(0.9, 1.0, 0.55, 0.055) if not snow else Color(1, 1, 1, 0.06))
	if edge_pic != null:
		var ei: Image = GroundSheet.image_of(edge_pic); var gi: Image = GroundSheet.image_of(grass_pic)
		for py in 16:
			for px in 16:
				if not ei.get_pixel(px, py).is_equal_approx(gi.get_pixel(px, py)): out.set_pixel(px, py, Color(0, 0, 0, 0))
	var tex := GroundSheet.keep(out)
	_gdet[kk] = tex
	return tex

## One of the 5 x 5 samples (every 4 pixels) at a pixel position (0..16) inside the tile
func _bilin(f: PackedFloat32Array, px: float, py: float) -> float:
	var gx := clampf(px / 4.0, 0.0, 3.999); var gy := clampf(py / 4.0, 0.0, 3.999)
	var ix := int(gx); var iy := int(gy)
	var fx := gx - ix; var fy := gy - iy
	var a := f[iy * 5 + ix]; var b := f[iy * 5 + ix + 1]; var c := f[(iy + 1) * 5 + ix]; var d := f[(iy + 1) * 5 + ix + 1]
	return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy

## How much less likely bare ground is at a point (in tiles): none in town, fading out over 2 tiles round tilled soil,
## raised ground, doors and anything built.
func _bare_penalty(m: GameMap, cx: float, cy: float) -> float:
	if m.id == "town": return 1.0
	var best := 9.0
	for ty in range(int(floor(cy)) - 2, int(floor(cy)) + 3):
		for tx in range(int(floor(cx)) - 2, int(floor(cx)) + 3):
			if _bare_ok(m, tx, ty): continue
			var dx := maxf(0.0, maxf(tx - cx, cx - (tx + 1))); var dy := maxf(0.0, maxf(ty - cy, cy - (ty + 1)))
			best = minf(best, sqrt(dx * dx + dy * dy))
	return 0.0 if best >= 2.0 else 0.3 * (1.0 - best / 2.0)

func _bare_ok(m: GameMap, tx: int, ty: int) -> bool:
	var kk := ty * 10000 + tx
	if _gdet_ok.has(kk): return _gdet_ok[kk]
	var ok := m.in_bounds(tx, ty) and m.tile_at(tx, ty) == "grass" and not m.soil.has(GameMap.k(tx, ty)) and not m.tov.has(GameMap.k(tx, ty))
	if ok and not m.height.is_empty() and int(m.height[ty * m.w + tx]) != int(m.height[clampi(ty + 1, 0, m.h - 1) * m.w + tx]): ok = false
	if ok:
		for wp in m.warps:
			if absi(tx - int(wp.x)) <= 2 and absi(ty - int(wp.y)) <= 2: ok = false
	if ok:
		var o = m.get_obj(tx, ty)
		if o != null and not Terrain.NATURAL.has(str(o.type)) and str(o.type) != "part": ok = false
	_gdet_ok[kk] = ok
	return ok

## A tile with a cliff face, steps, a trail or a waterfall on it (lips round a rise's top and a fall's foam are fine).
func _tov_solid(m: GameMap, x: int, y: int) -> bool:
	for pth in m.tov.get(GameMap.k(x, y), []):
		var ps := str(pth)
		if ps.begins_with("terrain/fall_foam") or ps.begins_with("terrain/shadow"): continue
		if ps.begins_with("terrain/fall_") or ps.begins_with("terrain/steps_") or ps.begins_with("terrain/trail_"): return true
		if ps.contains("_f1") or ps.contains("_f2"): return true
	return false

## Rivers get rocks with a little white water round them; ponds and lakes get lily pads, reeds along the
## banks and one sunken log. Only pictures: nothing here gets in the way of fishing or swimming.
var _logs := {}

func _water_detail(m: GameMap, x: int, y: int, pos: Vector2, season: String) -> void:
	if Climate.is_ice(m, x, y): return
	if m.fish_zone == "ocean":
		_sea_detail(m, x, y, pos)
		return
	var river: bool = m.fish_zone == "river"
	var land := func(dx: int, dy: int) -> bool:
		var tt := m.tile_at(x + dx, y + dy)
		return m.in_bounds(x + dx, y + dy) and tt != "water" and tt != "bridge"
	var near_bridge := false
	for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-2, 0), Vector2i(2, 0)]:
		if m.tile_at(x + d.x, y + d.y) == "bridge": near_bridge = true
	if near_bridge: return
	# no rocks or reeds on a cliff face standing in the water, a waterfall's foam or the pond on top (Dec 8)
	if m.tov.has(GameMap.k(x, y)) or m.tov.has(GameMap.k(x, y - 1)) or m.level(x, y) > 0: return
	var h := Art.hash2(x, y, 31)
	if river:
		var bank: bool = land.call(0, -1) or land.call(0, 1)
		if h < (0.07 if bank else 0.025):
			var rk := Art.override("tiles/water_rock_%d.png" % int(Art.hash2(x, y, 32) * 4))
			if rk != null:
				var off := Vector2(int(Art.hash2(x, y, 33) * (16 - rk.get_width())), 16 - rk.get_height() - (1 if bank else 3))
				draw_texture(rk, pos + off)
				# water breaking round it, flickering with the current
				var fy := pos.y + off.y + rk.get_height()
				var ph := int(anim_t * 3.0 + h * 10.0) % 3
				draw_rect(Rect2(pos.x + off.x - 1 + ph, fy - 1, rk.get_width() - 1, 1), Color(1, 1, 1, 0.55))
				draw_rect(Rect2(pos.x + off.x + rk.get_width() + ph % 2, fy - 3, 2, 1), Color(1, 1, 1, 0.4))
		elif season != "winter" and land.call(0, -1) and Art.hash2(x, y, 34) < 0.12:
			var rd := Art.override("tiles/water_reeds.png")
			if rd != null: draw_texture(rd, pos + Vector2(int(Art.hash2(x, y, 35) * 8), -2))
		return
	if season == "winter": return
	# ponds and lakes
	if not _logs.has(m.id): _logs[m.id] = _pick_log(m)
	var lg: Vector2i = _logs[m.id]
	if lg.x == x and lg.y == y:
		var lt := Art.override("tiles/water_log.png")
		if lt != null: draw_texture(lt, pos + Vector2((32 - lt.get_width()) / 2, 13 - lt.get_height() + roundf(sin(anim_t * 1.3) * 0.6)))
		return
	if lg.y == y and (x == lg.x + 1): return
	var edge: bool = land.call(-1, 0) or land.call(1, 0) or land.call(0, 1)
	if edge and Art.hash2(x, y, 36) < 0.3:
		var rd2 := Art.override("tiles/water_reeds.png")
		if rd2 != null:
			var rx := 0 if land.call(-1, 0) else (8 if land.call(1, 0) else int(Art.hash2(x, y, 35) * 8))
			draw_texture(rd2, pos + Vector2(rx, 7))
	elif not land.call(0, -1) and h < 0.16:
		var ly := Art.override("tiles/water_lily_%d.png" % int(Art.hash2(x, y, 38) * 4))
		if ly != null:
			var bob := roundf(sin(anim_t * 0.9 + h * 20.0) * 0.5)
			draw_texture(ly, pos + Vector2(int(Art.hash2(x, y, 39) * (16 - ly.get_width())), int(Art.hash2(x, y, 40) * 8) + bob))

## The sea at Gull Point (Nov 29): darker further out, swells rolling in toward the beach, a foam line that
## washes up the sand and draws back, and ripples round the pier's posts.
func _sea_detail(m: GameMap, x: int, y: int, pos: Vector2) -> void:
	var shore := Coast.shore_y(x) if m.id == Coast.OUT.id else y
	var depth := y - shore
	if depth > 0:
		draw_rect(Rect2(pos, Vector2(16, 16)), Color(0.04, 0.12, 0.28, clampf(depth * 0.022, 0.0, 0.3)))
	var h := Art.hash2(x, y, 41)
	# swells: short light lines rolling up toward the beach
	if h < 0.42:
		var sp := 4.0 + h * 3.0
		var yy := pos.y + 15.0 - fmod(anim_t * sp + h * 37.0, 16.0)
		var len := 4 + int(Art.hash2(x, y, 42) * 6)
		var x0 := pos.x + int(Art.hash2(x, y, 43) * (16 - len))
		var a := 0.22 if depth < 6 else 0.14
		draw_rect(Rect2(x0, roundf(yy), len, 1), Color(0.85, 0.95, 1.0, a))
	# ripples where the pier's posts stand in the water
	var by_pier := false
	for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)]:
		if m.tile_at(x + d.x, y + d.y) == "bridge": by_pier = true
	if by_pier:
		var ph := 0.5 + 0.5 * sin(anim_t * 2.2 + h * 9.0)
		var cx := pos.x + (2.0 if m.tile_at(x - 1, y) == "bridge" else 11.0)
		draw_rect(Rect2(cx, pos.y + 4 + ph * 2, 4, 1), Color(1, 1, 1, 0.35 + ph * 0.25))
		draw_rect(Rect2(cx + 1, pos.y + 9 + ph * 2, 3, 1), Color(1, 1, 1, 0.25))
	# the waterline: foam that washes up over the sand and slides back
	if depth == 0:
		var w := 0.5 + 0.5 * sin(anim_t * 0.9 + x * 0.35)
		var reach := roundf(w * 6.0)
		draw_rect(Rect2(pos.x, pos.y - reach, 16, reach + 2), Color(0.55, 0.68, 0.72, 0.18))      # wet sand
		draw_rect(Rect2(pos.x, pos.y - reach, 16, 2), Color(0.96, 0.98, 1.0, 0.75))
		for i in 3:
			var fx := pos.x + int(Art.hash2(x, i, 44) * 14)
			draw_rect(Rect2(fx, pos.y - reach + 2, 2, 1), Color(1, 1, 1, 0.5))
		draw_rect(Rect2(pos.x, pos.y + 3 + roundf((1.0 - w) * 2.0), 16, 1), Color(1, 1, 1, 0.35))

## The pond's sunken log: a water tile with open water either side of it, two tiles long.
func _pick_log(m: GameMap) -> Vector2i:
	var best := Vector2i(-99, -99)
	var bh := 2.0
	for y in range(1, m.h - 1):
		for x in range(1, m.w - 2):
			if m.tile_at(x, y) != "water": continue
			var ok := true
			for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, -1), Vector2i(1, -1), Vector2i(0, 1), Vector2i(1, 1)]:
				if m.tile_at(x + d.x, y + d.y) != "water": ok = false; break
			if not ok: continue
			var hh := Art.hash2(x, y, 41)
			if hh < bh: bh = hh; best = Vector2i(x, y)
	return best

# ---------------------------------------------------------------- tools in hand
## A swing has three beats: the wind-up (tool drawn back and up), the strike (fast, with a faint smear) and
## the follow-through. The tool's grip sits in the player's hand, which moves along with it, and a little
## hand is drawn over the grip so it reads as held. Keyframes are [progress, hand offset from the feet,
## angle]; the icons point up and to the right, so angle 0 is up-right, -0.79 straight up, 0.79 right.
const SWING_KEYS := {
	"down": [[0.0, Vector2(4, -12), -0.5], [0.35, Vector2(3, -19), -1.7], [0.6, Vector2(3, -7), 2.1], [1.0, Vector2(4, -9), 1.7]],
	"up": [[0.0, Vector2(3, -11), 2.0], [0.35, Vector2(1, -21), 2.6], [0.6, Vector2(1, -19), 5.5], [1.0, Vector2(1, -17), 5.7]],
	"right": [[0.0, Vector2(-1, -12), -0.9], [0.35, Vector2(-3, -17), -1.9], [0.6, Vector2(6, -9), 1.3], [1.0, Vector2(5, -10), 0.9]],
	"left": [[0.0, Vector2(1, -12), -0.9], [0.35, Vector2(3, -17), -1.9], [0.6, Vector2(-6, -9), 1.3], [1.0, Vector2(-5, -10), 0.9]],
}
## The scythe sweeps across in front of you instead of chopping down.
const SWEEP_KEYS := {
	"down": [[0.0, Vector2(-6, -9), 3.4], [0.3, Vector2(-7, -10), 3.7], [0.65, Vector2(6, -8), 1.2], [1.0, Vector2(5, -9), 0.9]],
	"up": [[0.0, Vector2(6, -13), -0.1], [0.3, Vector2(7, -13), 0.3], [0.65, Vector2(-6, -15), -2.0], [1.0, Vector2(-5, -15), -2.3]],
	"right": [[0.0, Vector2(0, -15), -1.6], [0.3, Vector2(-1, -16), -1.9], [0.65, Vector2(5, -6), 1.9], [1.0, Vector2(4, -7), 1.6]],
	"left": [[0.0, Vector2(0, -15), -1.6], [0.3, Vector2(1, -16), -1.9], [0.65, Vector2(-5, -6), 1.9], [1.0, Vector2(-4, -7), 1.6]],
}

func _swing_pose(keys: Array, pr: float) -> Array:
	var a: Array = keys[0]
	var b: Array = keys[keys.size() - 1]
	for i in keys.size() - 1:
		if pr >= float(keys[i][0]) and pr <= float(keys[i + 1][0]):
			a = keys[i]; b = keys[i + 1]
			break
	var span := maxf(float(b[0]) - float(a[0]), 0.001)
	var k := clampf((pr - float(a[0])) / span, 0.0, 1.0)
	# ease out of the wind-up, snap through the strike, settle after
	if float(a[0]) == 0.0: k = 1.0 - pow(1.0 - k, 2.0)
	elif float(b[0]) <= 0.65: k = k * k
	return [(a[1] as Vector2).lerp(b[1], k), lerpf(float(a[2]), float(b[2]), k)]

## Curved blades sweep low instead of chopping or thrusting.
const SWEEPERS := ["scythe", "war_scythe", "balanced_scythe", "gleaner", "last_harvest", "sickle"]

## Axe, pickaxe, hoe and watering can use the farmer generator's chop, dig and water poses (see MiChars).
func _farm_anim(sw: Dictionary) -> String:
	if sw.has("weapon") or sw.get("shove", false): return ""
	var a: String = MiChars.FARM_TOOLS.get(str(sw.get("tool", "")), "")
	return a if a != "" and MiChars.farm_frames(a) > 0 and MiChars.available() else ""

var _farm_tool_tex := {}
## A tool strip (art/characters/farm/tool_<name>.png), its grey metal tinted to the tool's tier.
func _farm_tool_strip(anim: String, tier: int) -> Texture2D:
	var key := "%s|%d" % [anim, tier]
	if _farm_tool_tex.has(key): return _farm_tool_tex[key]
	var tex: Texture2D = Art.override("characters/farm/tool_%s.png" % anim)
	# Dec 12: basic axe, pickaxe and hoe have stone heads, so tier 0 takes the stone colour too (not the can or shovel)
	if tex != null and (tier > 0 or anim in ["chop", "pickaxe", "hoe"]):
		var im: Image = GroundSheet.image_of(tex).duplicate()
		if im.is_compressed(): im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		var tc := Color(Data.tool_tiers[clampi(tier, 0, 5)].color)
		for yy in im.get_height():
			for xx in im.get_width():
				var c := im.get_pixel(xx, yy)
				if c.a > 0 and c.s < 0.22 and c.v > 0.3 and c.v < 0.9:
					var k := c.v / 0.75
					im.set_pixel(xx, yy, Color(minf(1.0, tc.r * k), minf(1.0, tc.g * k), minf(1.0, tc.b * k), c.a))
		tex = GroundSheet.keep(im)
	_farm_tool_tex[key] = tex
	return tex

## The tool in a farmer pose: the pack's own axe and watering can pictures for each frame; the pickaxe and hoe are
## the pack's axe and shovel with a new head (tools/farm_poses.py). Upgraded tools take their tier's colour.
func _draw_farm_tool(p: Dictionary, anim: String, behind: bool) -> void:
	if (p.dir == "up") != behind: return      # facing away, the tool is on the far side of you
	var sw: Dictionary = p.swing
	var P := MiChars.farm_poses()
	var n := MiChars.farm_frames(anim)
	var f := clampi(int(clampf(sw.t / maxf(sw.dur, 0.01), 0.0, 0.999) * n), 0, n - 1)
	var d := int(MiChars.DIRS.get(p.dir, 3))
	var tl: Vector2 = (p.pos + Vector2(-8, -31)).round()      # the character's top-left, as _draw_char places it
	var off := Vector2(P.tool_off[0], P.tool_off[1])
	var tool := str(sw.tool)
	var strip := _farm_tool_strip({"axe": "chop", "watering_can": "water", "pickaxe": "pickaxe", "hoe": "hoe"}.get(tool, anim), int(sw.get("tier", 0)))
	if strip != null:
		draw_texture_rect_region(strip, Rect2(tl + off, Vector2(48, 48)), Rect2((d * n + f) * 48, 0, 48, 48))

# ---------------------------------------------------------------- melee weapons on the body's own frames (Nov 22)
## Melee swings play the character generator's (LimeZu) hit row for slashes and clubs and its stab row for knives
## and spears, 6 frames each. The weapon's grip sits on the hand in every one of those frames (found from the
## body's arm pixels) and points where these keys say: [hand x, hand y in the 16 x 32 cell, angle in degrees from
## grip to tip (0 right, -90 up)]. A slash winds up behind, strikes forward with a smear and follows through low.
const SLASH_KEYS := {
	"right": [[9, 24, -115], [8, 22, -140], [2, 20, -165], [15, 25, -15], [15, 24, 35], [11, 28, 75]],
	"left": [[6, 24, -65], [7, 22, -40], [13, 20, -15], [0, 25, -165], [0, 24, 145], [4, 28, 105]],
	"down": [[12, 25, -70], [15, 23, -60], [9, 27, 30], [2, 25, 120], [1, 24, 140], [4, 26, 110]],
	"up": [[12, 24, -60], [15, 23, -45], [8, 21, -95], [1, 24, -140], [0, 24, -160], [13, 24, -70]],
}
const STAB_KEYS := {
	"right": [[9, 25, 15], [7, 24, 5], [3, 23, 0], [15, 24, 0], [15, 24, 0], [11, 26, 15]],
	"left": [[6, 25, 165], [8, 24, 175], [12, 23, 180], [0, 24, 180], [0, 24, 180], [4, 26, 165]],
	"down": [[12, 24, 90], [12, 22, 90], [12, 21, 90], [12, 29, 90], [12, 28, 90], [12, 25, 90]],
	"up": [[12, 24, -90], [12, 25, -90], [12, 26, -90], [12, 17, -90], [12, 18, -90], [12, 22, -90]],
}

## Knives, the bayonet and spears thrust; swords, machetes, axes and clubs slash.
func is_stab(wid: String) -> bool:
	var wt: String = str(Data.weapons.get(wid, {}).get("type", ""))
	return wt == "Polearm" or (wt == "Blade" and ("knife" in wid or wid in ["bayonet", "hush"]))

func _draw_melee(p: Dictionary, wid: String, stab: bool, behind: bool) -> void:
	var sw: Dictionary = p.swing
	var keys: Array = (STAB_KEYS if stab else SLASH_KEYS)[p.dir]
	var pr: float = clampf(float(sw.t) / maxf(float(sw.dur), 0.01), 0.0, 0.999)
	var f := int(pr * 6)
	# facing away, the weapon is beyond you; facing you, it's raised behind your head only in the wind-up
	var back: bool = p.dir == "up" or (p.dir == "down" and not stab and f <= 1)
	if back != behind: return
	var ha: Dictionary = Art.held_axis(wid)
	var tex: Texture2D = ha.get("tex", Art.get_icon(wid, int(sw.get("tier", 0))))
	var grip: Vector2 = ha.grip if not ha.is_empty() else Vector2(2, 14)
	var base: float = float(ha.angle) if not ha.is_empty() else -PI / 4
	var tl: Vector2 = (p.pos + Vector2(-8, -31)).round()
	var k: Array = keys[f]
	var ang := deg_to_rad(float(k[2]))
	# a picture pointing left would be upside down: mirror it across its own axis instead
	var flip: bool = cos(ang) < -0.05
	var hand := tl + Vector2(float(k[0]), float(k[1]))
	# the smear: a pale arc swept by the head of the weapon from the last frame to this one, while striking
	if not stab and f in [3, 4] and Game.settings.get("effects", true):
		var pk: Array = keys[f - 1]
		var reach := maxf(8.0, tex.get_width() - grip.x - 1.0)
		var a0 := deg_to_rad(float(pk[2]))
		var h0 := tl + Vector2(float(pk[0]), float(pk[1]))
		var outer := PackedVector2Array(); var inner := PackedVector2Array()
		for i in 9:
			var q := i / 8.0
			var ga := lerp_angle(a0, ang, q)
			var gh := h0.lerp(hand, q)
			outer.append(gh + Vector2.from_angle(ga) * reach)
			inner.append(gh + Vector2.from_angle(ga) * reach * 0.55)
		var al := 0.5 if f == 3 else 0.25
		for i in 8:
			var fade := al * (i + 1) / 8.0
			draw_colored_polygon(PackedVector2Array([outer[i], outer[i + 1], inner[i + 1], inner[i]]), Color(1, 1, 1, fade * 0.5))
			draw_line(outer[i], outer[i + 1], Color(1, 1, 1, fade), 1.0)
	_draw_weapon_at(tex, grip, base, hand, ang, flip, Color.WHITE)
	var skin := Color(str(Game.state.character.look.get("skin", "#e8b48f")))
	var hp: Vector2 = hand.round() + Vector2(-1, -1)
	draw_rect(Rect2(hp + Vector2(0, 2), Vector2(3, 1)), skin.darkened(0.45))
	draw_rect(Rect2(hp, Vector2(3, 2)), skin)
	draw_rect(Rect2(hp, Vector2(1, 1)), skin.lightened(0.15))

## A shield is shoved straight out the way you face, held upright (Dec 2), not swung like a club.
## Dec 12 (Daniel: "add detail to that as long as it improves the game"): a punch shows the fist going out where you
## face, with the knuckle-duster on it (brass, or the dark iron of Brute Force), a short white streak behind it and a
## little burst at full stretch. A shove (V) shows the streak and burst with a bare hand.
func _draw_fist(p: Dictionary, wid: String, behind: bool) -> void:
	if behind != (p.dir == "up"): return       # facing away, the fist is hidden by your back: drawn before you
	var sw: Dictionary = p.swing
	var pr: float = clampf(float(sw.t) / maxf(float(sw.dur), 0.01), 0.0, 1.0)
	if pr < 0.42 or pr > 0.82: return          # the body's own punch frames show the wind-up and the pull back
	var dv: Vector2 = {"up": Vector2(0, -1), "down": Vector2(0, 1), "left": Vector2(-1, 0), "right": Vector2(1, 0)}[p.dir]
	# out fast, a moment at full stretch (the body's strike frame), then back
	var reach := lerpf(2.0, 6.0, (pr - 0.42) / 0.08) if pr < 0.5 else (6.0 if pr < 0.67 else lerpf(6.0, 1.0, (pr - 0.67) / 0.15))
	# where the hand leaves the body (the body sheet's strike frame has the hand at x +-7, y -8 side on)
	var base: Vector2 = p.pos.round() + {"up": Vector2(3, -17), "down": Vector2(-3, -7), "left": Vector2(-6, -9), "right": Vector2(6, -9)}[p.dir]
	var c: Vector2 = (base + dv * reach).round()
	var skin := Color(str(Game.state.character.look.get("skin", "#e8b48f")))
	var ink := Color("#3a3a50")
	# streak behind the fist while it flies out, from the body to the fist
	if pr < 0.6 and reach > 2.0:
		var a := 0.6 * (1.0 - absf(pr - 0.5) / 0.12)
		for i in [-1, 1]:
			var off: Vector2 = Vector2(-dv.y, dv.x) * float(i) * 2.0
			draw_line(base + off, c + off - dv * 3.0, Color(1, 1, 1, maxf(0.0, a)), 1.0)
	# the fist: a rounded 4x4 of skin with an outline and a lit top
	draw_rect(Rect2(c - Vector2(3, 3), Vector2(6, 6)), ink)
	draw_rect(Rect2(c - Vector2(2, 2), Vector2(4, 4)), skin)
	draw_rect(Rect2(c - Vector2(2, 2), Vector2(4, 1)), skin.lightened(0.18))
	if wid != "":
		var metal := Color("#c9a227") if wid == "brass_knuckles" else Color("#3c3a44")
		var shine := metal.lightened(0.35)
		var across := Vector2(-dv.y, dv.x)
		for k in range(-2, 2):      # the duster across the knuckles, on the side the fist points
			draw_rect(Rect2((c + dv * 2.0 + across * k).round(), Vector2(1, 1)), shine if k == -1 else metal)
		if wid == "brute_force":      # studs
			draw_rect(Rect2((c + dv * 3.0 - across).round(), Vector2(1, 1)), Color("#9a9aa8"))
			draw_rect(Rect2((c + dv * 3.0 + across).round(), Vector2(1, 1)), Color("#9a9aa8"))
	# a small burst at full stretch
	if pr >= 0.5 and pr < 0.64 and Game.settings.get("effects", true):
		var tip := c + dv * 5.0
		var a2 := 1.0 - absf(pr - 0.57) / 0.07
		for n in 8:
			var ang := n * PI * 0.25
			var ln := 3.0 if n % 2 == 0 else 2.0
			draw_line(tip + Vector2.from_angle(ang) * 1.5, tip + Vector2.from_angle(ang) * (1.5 + ln), Color(1, 0.96, 0.8, 0.8 * a2), 1.0)

func _draw_shield_push(p: Dictionary, wid: String, behind: bool) -> void:
	var sw: Dictionary = p.swing
	var pr: float = clampf(float(sw.t) / maxf(float(sw.dur), 0.01), 0.0, 1.0)
	# facing away the shield is beyond you, so drawn behind you; otherwise in front
	if (p.dir == "up") != behind: return
	var dv: Vector2 = {"up": Vector2(0, -1), "down": Vector2(0, 1), "left": Vector2(-1, 0), "right": Vector2(1, 0)}[p.dir]
	var push: float = sin(minf(pr / 0.6, 1.0) * PI) * 6.0
	var tex: Texture2D = Art.override("held/%s.png" % wid)
	if tex == null: tex = Art.get_icon(wid)
	var c: Vector2 = (p.pos + Vector2(0, -12) + dv * (5.0 + push)).round()
	draw_set_transform(c, 0.0, Vector2(-1, 1) if p.dir == "left" else Vector2.ONE)
	draw_texture(tex, -tex.get_size() / 2.0)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_weapon_at(tex: Texture2D, grip: Vector2, base: float, at: Vector2, ang: float, flip: bool, col: Color) -> void:
	var t := Transform2D(ang, at.round())
	if flip: t = t * Transform2D(0.0, Vector2(1, -1), 0.0, Vector2.ZERO)
	t = t * Transform2D(-base, Vector2.ZERO)
	draw_set_transform_matrix(t)
	draw_texture(tex, -grip, col)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_tool_swing(p: Dictionary, behind: bool) -> void:
	if p.swing == null or p.swing.get("shove", false):
		return
	var fa := _farm_anim(p.swing)
	if fa != "":
		_draw_farm_tool(p, fa, behind)
		return
	var sw0: Dictionary = p.swing
	if sw0.has("weapon") and Data.weapons.has(sw0.weapon):
		var wid0: String = sw0.weapon
		var wt0: String = str(Data.weapons[wid0].get("type", ""))
		if wt0 == "Shield":
			_draw_shield_push(p, wid0, behind)
			return
		if wt0 != "Fist" and not SWEEPERS.has(wid0):
			_draw_melee(p, wid0, is_stab(wid0), behind)
			return
	var sw: Dictionary = p.swing
	var wid: String = str(sw.get("weapon", sw.tool))
	var wt: String = str(Data.weapons.get(wid, {}).get("type", "")) if sw.has("weapon") else ""
	if wt == "Fist" or sw.get("shove", false):
		_draw_fist(p, wid if wt == "Fist" else "", behind)
		return
	var pr: float = clampf(float(sw.t) / maxf(float(sw.dur), 0.01), 0.0, 1.0)
	var flip: bool = p.dir == "left"
	var hand: Vector2
	var ang: float
	var stab: bool = wt in ["Blade", "Polearm"] and not SWEEPERS.has(wid)
	var watering := wid == "watering_can"
	if stab:
		# a thrust: drawn back, then straight out where you face
		var dv: Vector2 = {"up": Vector2(0, -1), "down": Vector2(0, 1), "left": Vector2(-1, 0), "right": Vector2(1, 0)}[p.dir]
		var reach := (-3.0 + 9.0 * (pr / 0.45)) if pr < 0.45 else (6.0 - 4.0 * (pr - 0.45) / 0.55)
		hand = Vector2(0, -9) + dv * reach + (Vector2(3, -1) if p.dir in ["up", "down"] else Vector2.ZERO)
		ang = {"up": -0.79, "down": 2.36, "right": 0.79, "left": 0.79}[p.dir]
	elif watering:
		# held out in front and tipped
		var tip := sin(minf(pr / 0.7, 1.0) * PI * 0.5) * 0.9
		hand = {"down": Vector2(4, -8), "up": Vector2(3, -14), "right": Vector2(5, -10), "left": Vector2(-5, -10)}[p.dir]
		ang = tip
	else:
		var keys: Array = (SWEEP_KEYS if SWEEPERS.has(wid) else SWING_KEYS)[p.dir]
		var pose := _swing_pose(keys, pr)
		hand = pose[0]; ang = pose[1]
	# facing away, the tool is in front of you and so behind you on screen; facing you, it's raised behind
	# your head during the wind-up and in front for the strike
	var back: bool = (p.dir == "up" and (stab or watering or pr >= 0.42)) or (p.dir == "down" and not stab and not watering and pr < 0.42)
	if back != behind:
		return
	var icon: Texture2D = Art.get_icon(wid, int(sw.get("tier", 0)))
	var sc := Vector2(-1, 1) if flip else Vector2.ONE
	var angd := -ang if flip else ang
	# weapons swing their held picture, turned so it lies where the diagonal icon would and with the grip in the hand
	var ha: Dictionary = Art.held_axis(wid) if sw.has("weapon") else {}
	var tex: Texture2D = ha.get("tex", icon)
	var off: Vector2 = -(ha.grip as Vector2) if not ha.is_empty() else Vector2(-2, -14)
	var turn: Transform2D = Transform2D(-PI / 4 - float(ha.angle), Vector2.ZERO) if not ha.is_empty() else Transform2D.IDENTITY
	# a faint smear behind the head of the tool through the strike
	if not stab and not watering and pr > 0.3 and pr < 0.7:
		var keys2: Array = (SWEEP_KEYS if SWEEPERS.has(wid) else SWING_KEYS)[p.dir]
		for gi in [2, 1]:
			var gp := _swing_pose(keys2, maxf(0.0, pr - 0.06 * gi))
			var ga: float = -float(gp[1]) if flip else float(gp[1])
			draw_set_transform_matrix(Transform2D(ga, sc, 0.0, (p.pos + (gp[0] as Vector2)).round()) * turn)
			draw_texture(tex, off, Color(1, 1, 1, 0.12 * (3 - gi)))
	draw_set_transform_matrix(Transform2D(angd, sc, 0.0, (p.pos + hand).round()) * turn)
	draw_texture(tex, off)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# the hand over the grip
	var skin := Color(str(Game.state.character.look.get("skin", "#e8b48f")))
	var hp: Vector2 = (p.pos + hand).round() + Vector2(-1, -1)
	draw_rect(Rect2(hp + Vector2(0, 2), Vector2(3, 1)), skin.darkened(0.45))
	draw_rect(Rect2(hp, Vector2(3, 2)), skin)
	draw_rect(Rect2(hp, Vector2(1, 1)), skin.lightened(0.15))
	if watering and pr > 0.35:
		# water pouring out of the spout
		var dv2: Vector2 = {"up": Vector2(0, -1), "down": Vector2(0, 1), "left": Vector2(-1, 0), "right": Vector2(1, 0)}[p.dir]
		var spout: Vector2 = p.pos + hand + Vector2(9 if not flip else -9, -4) + dv2 * 2.0
		for i in 4:
			var t := fmod(anim_t * 3.0 + i * 0.25, 1.0)
			draw_rect(Rect2((spout + Vector2(0, t * 9.0) + dv2 * t * 3.0).round(), Vector2(1, 2)), Color(0.62, 0.82, 1.0, 0.8 * (1.0 - t)))

## A guard's rifle, held across the body at the ready, muzzle up.
func _draw_folk_gun(f: Dictionary) -> void:
	var tex := Art.override("held/%s.png" % f.gun)
	if tex == null: return
	var flip: bool = f.dir == "left"
	var hand: Vector2 = f.pos + {"down": Vector2(0, -10), "up": Vector2(1, -12), "left": Vector2(-3, -11), "right": Vector2(3, -11)}[f.dir]
	if f.get("look", {}).get("child", false): hand.y += 4      # Dec 7: kids are shorter
	var ang: float = {"down": -0.9, "up": -0.9, "left": 0.55, "right": -0.55}[f.dir]
	draw_set_transform(hand.round(), ang, Vector2(-1, 1) if flip else Vector2.ONE)
	draw_texture(tex, Vector2(-roundf(tex.get_width() / 2.0), -roundf(tex.get_height() / 2.0)))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

## Fences placed by the map makers that join up like the ones you build.
const JOINED_FIXTURES := ["rail_fence", "salvage_wall", "post_fence", "palisade", "yard_fence", "maze_hedge", "chain_fence", "drill_wall"]

## Objects with frames: [frame count, seconds a frame]
const SPINNERS := {"ridge_turbine": 8, "wind_turbine": 4}      # frames; speed follows the wind (_spin)
const ANIMATED := {"sea_buoy_0": [8, 0.17], "sea_buoy_1": [8, 0.17], "sea_buoy_2": [8, 0.17], "mine_lamp": [4, 0.22], "camp_bonfire": [6, 0.12], "camp_cookpot": [6, 0.12], "laundry_line": [6, 0.2], "laundry_line_2": [6, 0.2],
	"watch_fire": [6, 0.12, "camp_bonfire"]}      # a third entry: use another type's frames (Dec 2: the town's watch fires)

## Dec 8: the trade crate's lid: up while its window is open (and just before), then down again.
var _lids := {}
func _draw_ship_crate(o: Dictionary) -> bool:
	var key := GameMap.k(int(o.x), int(o.y))
	var want := 1.0 if (Game.ui != null and Game.ui.overlay_type() == "ship") or Time.get_ticks_msec() < Tutorial.ship_open_until else 0.0
	var lid: float = move_toward(float(_lids.get(key, 0.0)), want, get_process_delta_time() / 0.3)
	_lids[key] = lid
	var fr := int(round(lid * 7.0))
	var t: Texture2D = Art.override("objects/shipping_box_f%d.png" % fr)
	if t == null: return false
	var w := int(o.get("w", 1)) * 16
	draw_texture(t, Vector2(int(o.x) * 16 + int((w - t.get_width()) / 2), int(o.y) * 16 + 16 - t.get_height()))
	return true

## Dec 14: the turrets turn. Each sweeps slowly from side to side while it waits and swings round to what it
## shoots; the arc pylon stands still and throws sparks. The pictures, objects/<turret>_scan.png (16 across,
## rows: ready, ready second frame, empty or unpowered), are made by tools/turret_art.py.
## muzzle: how far out the shot leaves, and how far down from the top of the picture. eye: the same for the
## red sensor beam, on the two that have one.
const TURRET_LOOK := {
	"nail_turret": {"muzzle": [13.0, 13.3], "eye": [3.0, 7.2]},
	"shotgun_turret": {"muzzle": [17.0, 17.0]},
	"crossbow_turret": {"muzzle": [14.0, 19.0], "shot": "bolt"},
	"flame_turret": {"muzzle": [14.0, 18.4], "shot": "flame"},
	"sentry_turret": {"muzzle": [16.0, 19.5], "eye": [3.0, 13.7]},
	"arc_pylon": {"muzzle": [0.0, 8.0], "still": true},
}
const TURRET_FACE := {"right": 0.0, "down": PI * 0.5, "left": PI, "up": PI * 1.5}
const TURRET_SWEEP := PI * 0.5      # how far each side of the way it was set down
const TURRET_MOVE := 3.2            # seconds from one side to the other
const TURRET_HOLD := 0.9            # and the rest at each end
var _turret_at := {}                # where each turret points right now, by map and tile
var _turret_cut := {}

## Where a waiting turret wants to point at time t: side to side around mid.
static func turret_sweep(mid: float, t: float) -> float:
	var leg := TURRET_MOVE + TURRET_HOLD
	var p := fposmod(t, leg * 2.0)
	var k := smoothstep(0.0, TURRET_MOVE, fmod(p, leg))
	if p >= leg: k = 1.0 - k
	return mid + TURRET_SWEEP * (k * 2.0 - 1.0)

## Ready to fire: loaded, or powered for the two that run off the grid.
static func turret_ready(o: Dictionary) -> bool:
	if Data.obj_defs.get(o.type, {}).has("ammo"): return int(o.get("ammo_n", 0)) > 0
	return bool(o.get("powered", false))

func _turret_sprite(o: Dictionary, m: GameMap, dt: float) -> Dictionary:
	var sheet: Texture2D = Art.override("objects/%s_scan.png" % o.type)
	if sheet == null: return {}
	var look: Dictionary = TURRET_LOOK[o.type]
	var fh := sheet.get_height() / 3
	var key := "%s:%d,%d" % [m.id, int(o.x), int(o.y)]
	var mid: float = TURRET_FACE.get(o.get("face", "down"), PI * 0.5)
	var ready := turret_ready(o)
	var live := ready and not Repairs.broken(o)      # empty or broken, it stays where it stopped
	var firing: bool = live and float(o.get("track", 0.0)) > 0.0
	var cur: float = _turret_at.get(key, mid)
	var col := 0
	if look.get("still", false):
		col = posmod(int(anim_t * 10.0) + int(o.x), 16) if live else 0
	else:
		if live:
			var goal: float = float(o.get("aim", mid)) if firing else turret_sweep(mid, anim_t + int(o.x) * 1.7 + int(o.y) * 0.9)
			var step: float = (14.0 if firing else 2.5) * dt
			cur += clampf(angle_difference(cur, goal), -step, step)
		_turret_at[key] = cur
		col = posmod(roundi(cur / (PI / 8.0)), 16)
	var row := 2 if not (live if look.get("still", false) else ready) else (int(anim_t * 8.0) % 2 if live else 0)
	var cell := row * 16 + col
	var id := "%s:%d" % [o.type, cell]
	var cut: AtlasTexture = _turret_cut.get(id)
	if cut == null or cut.atlas != sheet:
		cut = AtlasTexture.new()
		cut.atlas = sheet
		cut.region = Rect2(col * 40, row * fh, 40, fh)
		_turret_cut[id] = cut
	return {"tex": cut, "ox": -15, "oy": 16 - fh, "cell": cell, "aim": cur, "live": live, "firing": firing}

## Where the turret picture's gun ends, or its eye sits, in the world.
func _turret_point(o: Dictionary, t: Dictionary, spot: Array) -> Vector2:
	var d := Vector2.from_angle(t.aim)
	return Vector2(int(o.x) * 16 + 8, int(o.y) * 16 + t.oy + spot[1]) + Vector2(d.x * spot[0], d.y * spot[0] * 0.5)

func _draw_obj(o: Dictionary, m: GameMap, e: Dictionary) -> void:
	var nb := 0
	var is_bar: bool = Data.obj_defs.get(o.type, {}).get("barrier", false)
	if is_bar or JOINED_FIXTURES.has(o.type):
		var i := 0
		for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var n = m.objects.get(GameMap.k(int(o.x) + d.x, int(o.y) + d.y))
			if n != null and ((is_bar and Data.obj_defs.get(n.type, {}).get("barrier", false)) or n.type == o.type):
				nb |= 1 << i
			i += 1
	var fr := (1 if is_night(e) else 0) if o.type == "window" else int(anim_t / 0.15) % 4
	if o.type == "shipping_box" and _draw_ship_crate(o): return
	if o.type in SPINNERS:      # Dec 13: the Ridge turbines and the farm windmill turn as hard as the wind blows
		var nf: int = SPINNERS[o.type]
		var tt: Texture2D = Art.override("objects/%s_f%d.png" % [o.type, (int(_spin) + int(o.x) * 3) % nf])
		if tt != null:
			draw_texture(tt, Vector2(int(o.x) * 16 + int((int(o.get("w", 1)) * 16 - tt.get_width()) / 2), int(o.y) * 16 + 16 - tt.get_height()))
			return
	if ANIMATED.has(o.type):
		# animated pack sprites (the refugee camp's fire, cookpot and washing): objects/<type>_f<n>.png
		var an: Array = ANIMATED[o.type]
		var at: Texture2D = Art.override("objects/%s_f%d.png" % [str(an[2]) if an.size() > 2 else o.type, (int(anim_t / float(an[1])) + int(o.x)) % int(an[0])])
		if at != null:
			var fw: int = int(Data.obj_defs.get(o.type, {}).get("w", 1))
			draw_texture(at, Vector2(int(o.x) * 16 + int((fw * 16 - at.get_width()) / 2), int(o.y) * 16 + 16 - at.get_height()))
			return
	if o.type == "tall_grass":
		_draw_tall_grass(o, e)
		return
	var sp = Art.get_obj(o, e.season, fr, nb)
	var turned := {}
	if TURRET_LOOK.has(o.type):
		turned = _turret_sprite(o, m, get_process_delta_time())
		if not turned.is_empty(): sp = turned
	if o.type == "ham_radio" and Radio.news() and int(anim_t * 2.0) % 2 == 0:      # today's bulletin not heard yet: the light blinks red
		var nt: Texture2D = Art.override("objects/ham_radio_news.png")
		if nt != null: sp = {"tex": nt, "ox": sp.ox, "oy": sp.oy}
	var sx := 0.0
	if o.get("shake", 0.0) > 0:
		sx = round(sin(anim_t * 50.0) * 1.5)
		o.shake -= get_process_delta_time()
		if o.shake <= 0:
			o.erase("shake")
	var opos := Vector2(int(o.x) * 16 + sp.ox + sx, int(o.y) * 16 + sp.oy)
	if m == _kmap and m.in_bounds(int(o.x), int(o.y)) and not o.has("job") and not o.has("wear") and not m.dress_top.has(_kk[int(o.y) * m.w + int(o.x)]):
		_ext[int(o.y) * m.w + int(o.x)] = [o, o.type, Rect2(opos, sp.tex.get_size())]
	draw_texture(sp.tex, opos, _see_through(Rect2(opos, sp.tex.get_size()), (int(o.y) + int(o.get("h", 1))) * 16, m))
	if turned.get("live", false) and TURRET_LOOK[o.type].has("eye"):      # the sensor's thin red beam shows where it is looking
		var way := Vector2.from_angle(turned.aim)
		var eye := _turret_point(o, turned, TURRET_LOOK[o.type].eye)
		draw_line(eye, eye + Vector2(way.x * 14.0, way.y * 8.0), Color(1.0, 0.18, 0.18, 0.55), 1.0)
		draw_line(eye + Vector2(way.x * 14.0, way.y * 8.0), eye + Vector2(way.x * 30.0, way.y * 17.0), Color(1.0, 0.18, 0.18, 0.22), 1.0)
	if o.type == "flame_turret" and turned.get("firing", false) and float(o.get("track", 0.0)) > float(Data.obj_defs.flame_turret.rate) + 0.25:
		_draw_flame_jet(_turret_point(o, turned, TURRET_LOOK[o.type].muzzle), Vector2.from_angle(turned.aim))
	var dtop = m.dress_top.get(GameMap.k(int(o.x), int(o.y)))
	if dtop != null:      # Dresser (Dec 2): something set down on a table, counter or desk
		var tt: Texture2D = Art.override("decor/%s.png" % dtop.n)
		if tt != null:
			var ow: int = int(o.get("w", 1)) * 16
			var surf: float = int(o.y) * 16 + sp.oy + int(dtop.drop)
			draw_texture(tt, Vector2(int(o.x) * 16 + (ow - tt.get_width()) / 2 + int(dtop.dx), surf - tt.get_height() + 3).round())
	if o.get("job") != null and Game.screen == "game" and Game.machine_ready(o):
		# a finished machine shows what's waiting inside
		var bob := sin(anim_t * 4.0) * 1.5
		var bx := int(o.x) * 16 + 2
		var by = int(o.y) * 16 + sp.oy - 14 + bob
		draw_rect(Rect2(bx - 1, by - 1, 14, 14), Color(0.97, 0.9, 0.72, 0.9))
		draw_texture_rect(Art.get_icon(o.job.out), Rect2(bx, by, 12, 12), false)
	if int(o.get("wear", 0)) > 0 and Repairs.broken(o):
		# out of action after a raid: grey smoke drifting up and the odd spark (Repairs)
		var top := Vector2(int(o.x) * 16 + 8, int(o.y) * 16 + sp.oy + (10 if not turned.is_empty() else 2))
		for i in 3:
			var ph := fmod(anim_t * 0.6 + i / 3.0, 1.0)
			var pp := top + Vector2(sin(anim_t * 1.7 + i * 2.1) * 2.0 + (i - 1) * 2, -ph * 12.0)
			var r := 1.5 + ph * 2.5
			draw_circle(pp, r, Color(0.45, 0.45, 0.45, 0.55 * (1.0 - ph)))
		if fmod(anim_t * 1.3 + int(o.x) * 0.37, 1.0) < 0.12:
			var spk := top + Vector2(Art.hash2(int(anim_t * 8), int(o.x), 3) * 10 - 5, 4 + Art.hash2(int(o.y), int(anim_t * 8), 5) * 6)
			draw_rect(Rect2(spk.round(), Vector2(1, 1)), Color("#ffe27a"))
			draw_rect(Rect2(spk.round() + Vector2(1, -1), Vector2(1, 1)), Color("#ffb040"))
	if o.get("flash", 0.0) > 0:
		var mz := Vector2(int(o.x) * 16 + 8, int(o.y) * 16 + 2) + Vector2.from_angle(o.get("aim", 0.0)) * 8
		if not turned.is_empty():      # the flash sits at the end of the turned barrel
			mz = _turret_point(o, turned, TURRET_LOOK[o.type].muzzle)
		draw_rect(Rect2(mz.round() - Vector2(1, 1), Vector2(3, 3)), Color("#fff0a0"))

## The flame turret's jet: a short cone of fire that flickers.
func _draw_flame_jet(from: Vector2, way: Vector2) -> void:
	var across := way.orthogonal()
	for i in 14:
		var k := (i + fmod(anim_t * 30.0, 1.0)) / 14.0
		var p := from + Vector2(way.x, way.y * 0.6) * (k * 26.0) + across * (sin(i * 2.3 + anim_t * 25.0) * k * 5.0)
		var col := Color("#fff0a0") if k < 0.25 else (Color("#ffb040") if k < 0.6 else Color(0.9, 0.3, 0.15, 0.8 - (k - 0.6)))
		var sz := 1.0 + floorf(k * 3.0)
		draw_rect(Rect2((p - Vector2(sz, sz) * 0.5).round(), Vector2(sz, sz)), col)

## Raised-bed edging, fertilizer specks and a pest-spray tint on tilled soil.
func _soil_extras(s: Dictionary, pos: Vector2) -> void:
	var fl := FarmCare.fert_level(s)
	if fl > 0:
		var fc := Color("#9ab8e8") if fl == 1 else Color("#f0c850")
		for i in 4:
			draw_rect(Rect2(pos + Vector2(3 + (i * 5) % 11, 4 + (i * 7) % 9), Vector2(1, 1)), fc)
	if int(s.get("pest_until", -1)) >= int(Game.state.get("day", 0)):
		draw_rect(Rect2(pos + Vector2(1, 1), Vector2(14, 14)), Color(0.6, 0.9, 0.5, 0.12))

func _draw_crop(c: Dictionary, x: int, y: int) -> void:
	if c.get("dead", false):
		draw_texture(Art.get_obj({"type": "dead_crop", "v": 0}, "spring").tex, Vector2(x * 16, y * 16))
		return
	var stage: int = world.crop_stage(c)
	var sp = Art.get_crop(c.id, stage)
	if stage > 0: SoilLook.crop_shadow(self, x, y)
	draw_texture(sp.tex, Vector2(x * 16, y * 16 + sp.oy))
	if stage == 4 and int(anim_t / 0.5) % 2 == 0:
		draw_rect(Rect2(x * 16 + 13, y * 16 + sp.oy + 2, 1, 1), Color(1, 1, 0.8, 0.9))
	if c.has("pests"):
		# little bugs crawling on the leaves
		for i in 4:
			var bx := x * 16 + 3 + int(fposmod(i * 4.3 + anim_t * (1.5 + i * 0.3), 10.0))
			var by := y * 16 + 6 + (i * 3) % 8
			draw_rect(Rect2(bx, by, 1, 1), Color("#2a2418"))
	var s = Game.map.soil.get(GameMap.k(x, y)) if Game.map != null else null
	if s != null and int(s.get("frost_until", -1)) >= int(Game.state.get("day", 0)):
		draw_rect(Rect2(x * 16 + 1, y * 16 + 2, 14, 12), Color(0.95, 0.97, 1.0, 0.55))
		draw_rect(Rect2(x * 16 + 1, y * 16 + 2, 14, 1), Color(1, 1, 1, 0.8))

## A wildlife critter: on the ground among everything else, or up in the air with its shadow below.
func _draw_critter(c: Dictionary, air: bool) -> void:
	var alt: float = float(c.get("alt", 0.0)) if air else 0.0
	if c.kind == "firefly":
		var glow := 0.5 + 0.5 * sin(float(c.t) * 3.0 + float(c.home.x))
		var p: Vector2 = (c.pos - Vector2(0, alt)).round()
		draw_circle(p, 3.0, Color(1.0, 0.95, 0.4, 0.18 * glow))
		draw_rect(Rect2(p, Vector2.ONE), Color(1.0, 1.0, 0.6, 0.5 + 0.5 * glow))
		return
	var tex := Wildlife.texture(c)
	if tex == null: return
	if alt > 2.0: _shadow(c.pos, 6)
	elif c.kind != "butterfly": _shadow(c.pos, tex.get_width() * 0.7)
	var w := float(tex.get_width()); var h := float(tex.get_height())
	# rabbits, rats and squirrels are drawn facing right; pigeons and crows facing left; flyers either way
	var flip: bool = (int(c.face) < 0) if c.kind in ["rabbit", "rat", "squirrel", "hare"] + Wildlife.AMBLE else (int(c.face) > 0 and c.kind in ["pigeon", "crow", "gull"] and c.state != "fly")
	var tl: Vector2 = (c.pos - Vector2(w / 2, h + alt)).round()
	var tint: Color = c.get("tint", Color.WHITE)
	# Dec 6: flipped with a transform (a rect with a negative width was drawn a whole picture-width to the right,
	# off its own shadow; it showed with the wider foxes and raccoons)
	if flip:
		draw_set_transform(tl + Vector2(w, 0), 0, Vector2(-1, 1))
		draw_texture(tex, Vector2.ZERO, tint)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	else:
		draw_texture(tex, tl, tint)

func _shadow(at: Vector2, w: float) -> void:
	draw_rect(Rect2(round(at.x - w / 2), round(at.y - 1), w, 2), Color(0, 0, 0, 0.22))
	draw_rect(Rect2(round(at.x - w / 2 + 1), round(at.y - 2), w - 2, 4), Color(0, 0, 0, 0.12))

func _draw_char(look: Dictionary, pos: Vector2, dir: String, frame: int, alpha: float, anim := "walk") -> void:
	_shadow(pos, 10)
	var ct: Texture2D = Art.get_char(look, dir, frame, anim)
	draw_texture(ct, (pos - Vector2(ct.get_width() / 2, ct.get_height() - 1)).round(), Color(1, 1, 1, alpha))

## Blended pose changes: when the player switches to a different kind of movement (standing, walking, a swing,
## a tool pose, getting hurt) or turns, the last frame of the old pose fades out over the new one for a moment,
## so poses ease into each other instead of snapping.
const BLEND_SEC := 0.09
var _pose_prev := {}

func _blend_pose(p: Dictionary, pa: Array, lean: Vector2, alpha: float) -> void:
	var kind := str(pa[0]) + "|" + str(p.dir)
	var now := {"kind": kind, "anim": str(pa[0]), "frame": int(pa[1]), "dir": str(p.dir), "pos": p.pos + lean}
	if _pose_prev.is_empty():
		_pose_prev = {"cur": now, "old": null, "t": 0.0}
	var cur: Dictionary = _pose_prev.cur
	if cur.kind != kind and Game.settings.get("effects", true):
		_pose_prev.old = cur
		_pose_prev.t = BLEND_SEC
	_pose_prev.cur = now
	if _pose_prev.old != null and float(_pose_prev.t) > 0:
		var o: Dictionary = _pose_prev.old
		var ct: Texture2D = Art.get_char(Game.state.character.look, o.dir, int(o.frame), o.anim)
		var k: float = float(_pose_prev.t) / BLEND_SEC
		draw_texture(ct, (p.pos + lean - Vector2(ct.get_width() / 2, ct.get_height() - 1)).round(), Color(1, 1, 1, alpha * 0.55 * k))
		_pose_prev.t = float(_pose_prev.t) - get_process_delta_time()

var _lying_looks := {}

func _draw_enemy(en: Dictionary) -> void:
	var d: Dictionary = Data.enemies[en.type]
	if d.get("ai", "") == "nest":
		_draw_nest(en)
		return
	var jx = round(sin(anim_t * 40.0)) if en.state in ["telegraph", "scream"] else 0.0
	var look: Dictionary = en.get("look", d.look)
	if en.state == "down" and look.get("sprite", "") == "zv" and not look.get("lying", false):
		var key := Art.look_key(look)
		if not _lying_looks.has(key):
			var l2: Dictionary = look.duplicate()
			l2.lying = true
			_lying_looks[key] = l2
		look = _lying_looks[key]
	var alpha := 1.0
	if d.get("ai", "") == "stalker" and en.state in ["wander", "asleep"] and en.pos.distance_to(Game.player.pos) > 40.0:
		alpha = 0.22
	var mod := Color(1, 1, 1, alpha)
	if en.has("tint"): mod = Color(en.tint) * Color(1, 1, 1, alpha)      # deeper mine bands
	if en.flash > 0: mod = Color(2.6, 2.6, 2.6, alpha) if Game.settings.get("effects", true) else Color(1, 1, 1, 0.5)      # hit flash
	if en.get("turned", 0.0) > 0: mod = Color(0.6, 1.2, 0.6, alpha)
	elif en.has("fx") and en.fx.has("burn") and int(anim_t * 8) % 2 == 0: mod = Color(1.3, 0.9, 0.6, alpha)
	elif en.has("fx") and en.fx.has("corrode"): mod = Color(0.85, 1.15, 0.6, alpha)
	elif en.state == "stun" and en.get("stunned_fx", 0.0) > 0.5: mod = Color(1.1, 1.1, 1.4, alpha)
	_shadow(en.pos, 10 * float(look.get("scale", 1.0)))
	var ct: Texture2D = Art.get_char(look, en.dir, en.frame)
	draw_texture(ct, (en.pos + Vector2(jx, ZombieDecay.limp_dip(en)) - Vector2(ct.get_width() / 2, ct.get_height() - 1)).round(), mod)
	if alpha > 0.3: Gore.draw_enemy_fx(self, en, ct.get_height())      # Dec 8: flies and stink round the rotting ones
	# health bar once it's been hurt
	if float(en.hp) < float(en.get("max_hp", d.hp)) and alpha > 0.3:
		var bw := 14.0
		var top: Vector2 = en.pos - Vector2(bw / 2, ct.get_height() + 3)
		draw_rect(Rect2(top.round(), Vector2(bw, 2)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(top.round(), Vector2(bw * clampf(float(en.hp) / float(en.get("max_hp", d.hp)), 0, 1), 2)), Color("#e04a3a") if not en.get("boss", false) else Color("#e8a020"))
	if alpha > 0.3:
		if en.state == "asleep" and not en.has("emote") and Art.override("ui/emote_sleep.png") != null:
			# a slow "Z" bubble over sleepers, so stealth kills are easy to spot
			if int(anim_t * 1.2) % 3 != 2:
				_bubble("sleep", en.pos, ct.get_height(), 0.85)
		elif en.state == "asleep" and not en.has("emote") and int(anim_t * 2) % 2 == 0:
			draw_string(ThemeDB.fallback_font, en.pos + Vector2(4, -20), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color(1, 1, 1, 0.7))
		_draw_emote(en, ct.get_height())

func _tie(it: Array) -> float:
	match int(it[1]):
		0, 2: return float(it[2].x) * 16.0
		1: return float(it[2][1]) * 16.0
		7: return float(it[2][1].pos.x)
	return float(it[2].pos.x) if it[2] is Dictionary and it[2].has("pos") else 0.0

## Draws (and counts down) an emote set with Game.emote().
func _draw_emote(ent: Dictionary, h: float) -> void:
	if not ent.has("emote"):
		return
	ent.emote_t = float(ent.emote_t) - _dt
	if float(ent.emote_t) <= 0:
		ent.erase("emote")
		ent.erase("emote_t")
		return
	_bubble(String(ent.emote), ent.pos, h, minf(1.0, float(ent.emote_t) * 4.0))

func _bubble(id: String, pos: Vector2, h: float, alpha := 1.0) -> void:
	var t := Art.override("ui/emote_%s.png" % id)
	if t == null:
		return
	var bob := roundf(sin(anim_t * 5.0))
	draw_texture(t, (pos - Vector2(t.get_width() / 2.0 - 3, h + t.get_height() - 2 + bob)).round(), Color(1, 1, 1, alpha))

## A horde nest: junk the infected dragged together (a mattress, planks, a cart,
## tyres, rags) bound up in black, root-like growth with pods that glow faintly.
func _draw_nest(en: Dictionary) -> void:
	var c: Vector2 = en.pos.round()
	var awake: bool = en.get("awake", false)
	var hurt = en.flash > 0
	# stain on the ground and roots spreading out
	_ellipse(c + Vector2(0, -3), Vector2(30, 11), Color(0.07, 0.09, 0.05, 0.55))
	var root := Color("#1c2218")
	for i in 9:
		var a := -PI + i * PI / 8.0 + 0.15 * sin(i * 2.3)
		var ln = 20.0 + 10.0 * abs(sin(i * 1.7))
		var mid: Vector2 = c + Vector2(cos(a) * ln * 0.55, sin(a) * ln * 0.2 - 3) + Vector2(0, 2 * sin(i))
		var tip: Vector2 = c + Vector2(cos(a) * ln, sin(a) * ln * 0.38 - 2)
		draw_line(c + Vector2(0, -4), mid.round(), root, 2.0)
		draw_line(mid.round(), tip.round(), root, 1.0)
	# the junk
	draw_set_transform(c + Vector2(-9, -9), -0.35, Vector2.ONE)
	draw_rect(Rect2(-9, -4, 18, 8), Color("#b8ae94"))          # mattress
	for sx in [-6, -1, 4]:
		draw_rect(Rect2(sx, -4, 1, 8), Color("#8a7e66"))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	draw_line(c + Vector2(-16, -2), c + Vector2(4, -18), Color("#6a4a2a"), 2.0)   # planks
	draw_line(c + Vector2(14, -1), c + Vector2(-2, -20), Color("#5a3e22"), 2.0)
	draw_rect(Rect2(c + Vector2(6, -14), Vector2(11, 7)), Color("#8a9098"), false, 1.0)   # shopping cart
	draw_line(c + Vector2(6, -14), c + Vector2(4, -17), Color("#8a9098"), 1.0)
	draw_circle(c + Vector2(-15, -5), 4.0, Color("#232323"))   # tyres
	draw_circle(c + Vector2(-15, -5), 1.6, Color("#4a4a4a"))
	draw_rect(Rect2(c + Vector2(-4, -8), Vector2(7, 4)), Color("#5a4a6a"))   # rags
	draw_rect(Rect2(c + Vector2(9, -6), Vector2(6, 3)), Color("#6a3a2a"))
	# black growth over all of it
	var g := Color("#20261c") if not hurt else Color("#5a5a50")
	for blob in [[Vector2(0, -12), 10.0], [Vector2(-7, -9), 7.0], [Vector2(8, -10), 7.0], [Vector2(-2, -20), 6.0], [Vector2(4, -6), 6.0]]:
		draw_circle(c + blob[0], blob[1], g)
	for i in 5:
		var vx := -12 + i * 6
		draw_line(c + Vector2(vx, -2), c + Vector2(vx * 0.5, -18 + abs(vx) * 0.4), Color("#2c3426"), 1.0)
	# pods: a slow green pulse asleep, a fast orange one awake
	var speed := 7.0 if awake else 1.6
	for i in 5:
		var pp: Vector2 = c + [Vector2(-4, -15), Vector2(5, -18), Vector2(-9, -10), Vector2(9, -9), Vector2(1, -8)][i]
		var pulse := 0.5 + 0.5 * sin(anim_t * speed + i * 1.3)
		var col := Color("#b8e048") if not awake else Color("#ff8a3a")
		draw_circle(pp, 4.0, Color(col.r, col.g, col.b, 0.12 + 0.18 * pulse))
		_ellipse(pp, Vector2(2.0, 1.5), Color(col.r * 0.7, col.g * 0.7, col.b * 0.7, 1.0))
		draw_rect(Rect2(pp - Vector2(0.5, 1), Vector2(1, 1)), Color(col.r, col.g, col.b, 0.6 + 0.4 * pulse))
	if float(en.hp) < float(en.max_hp):
		var bw := 30.0
		var top: Vector2 = c - Vector2(bw / 2, 30)
		draw_rect(Rect2(top, Vector2(bw, 2)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(top, Vector2(bw * clampf(float(en.hp) / float(en.max_hp), 0, 1), 2)), Color("#e8a020"))

func _ellipse(at: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a := i * TAU / 16.0
		pts.append(at + Vector2(cos(a) * r.x, sin(a) * r.y))
	draw_colored_polygon(pts, col)

func _draw_projectile(pr: Dictionary) -> void:
	var k: String = pr.get("look", pr.get("kind", "round"))
	var dirv: Vector2 = pr.vel.normalized() if pr.vel != Vector2.ZERO else Vector2.RIGHT
	match k:
		"snowball":      # Dec 13
			draw_circle((pr.pos + Vector2(0, 9)).round(), 1.5, Color(0, 0, 0, 0.18))
			draw_circle(pr.pos.round(), 2.0, Color("#eef3fa"))
			draw_rect(Rect2(pr.pos.round(), Vector2(1, 1)), Color("#c4d2e2"))
		"bolt", "arrow", "harpoon", "javelin":
			var ln := 7.0 if k != "javelin" else 10.0
			draw_line((pr.pos - dirv * ln).round(), pr.pos.round(), Color("#a07a48") if k != "harpoon" else Color("#9aa0a8"), 1.0)
			draw_rect(Rect2(pr.pos.round() - Vector2(0.5, 0.5), Vector2(1, 1)), Color("#d8d8e0"))
		"stone":
			draw_rect(Rect2(pr.pos.round() - Vector2(1, 1), Vector2(2, 2)), Color("#b0b0b8"))
		"knife", "axe", "boomerang":
			var tex: Texture2D = Art.get_icon(pr.src)
			draw_set_transform(pr.pos.round(), anim_t * 22.0, Vector2(0.6, 0.6) * (16.0 / tex.get_width()))
			draw_texture(tex, -tex.get_size() / 2.0)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		"lob":
			var t: float = 1.0 - pr.life / maxf(pr.get("max_life", 1.0), 0.01)
			var up: float = sin(t * PI) * 18.0
			draw_rect(Rect2(pr.pos.round() - Vector2(1, 1), Vector2(2, 2)), Color(0, 0, 0, 0.3))
			var tex2: Texture2D = Art.get_icon(pr.src)
			draw_set_transform((pr.pos - Vector2(0, up)).round(), anim_t * 10.0, Vector2(0.6, 0.6) * (16.0 / tex2.get_width()))
			draw_texture(tex2, -tex2.get_size() / 2.0)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		"flame":
			draw_rect(Rect2(pr.pos.round() - Vector2(1, 1), Vector2(3, 3)), Color("#ffb040"))
		"acid":
			draw_circle(pr.pos, 2.0, Color("#a8e040"))
		"flare":
			draw_circle(pr.pos, 2.0, Color("#ff5030"))
			draw_circle(pr.pos, 4.0, Color(1, 0.4, 0.2, 0.25))
		"pellet":
			draw_rect(Rect2(pr.pos.round(), Vector2(1, 1)), Color("#fff0b0"))
		_:
			var tail: Vector2 = pr.pos - dirv * 4.0
			draw_line(tail.round(), pr.pos.round(), Color("#fff0b0"), 1.0)

func _draw_drop(d: Dictionary) -> void:
	var bob: float = d.z if d.z > 0 else sin(anim_t * 4.0 + d.pos.x) * 1.2
	draw_rect(Rect2(round(d.pos.x - 4), round(d.pos.y), 8, 2), Color(0, 0, 0, 0.2))
	draw_texture_rect(Art.get_icon(d.id), Rect2(round(d.pos.x - 5), round(d.pos.y - 11 - bob), 10, 10), false)

## Which generator animation the player shows now, and its frame.
## Mid-roll (Nov 30): the body ducked low (the pick-up pose) and squashed, leaning into the roll, with two fading
## copies behind where you were a moment ago.
func _draw_roll(p: Dictionary) -> void:
	var look: Dictionary = Game.state.character.look
	var pr: float = 1.0 - clampf(float(p.roll_t) / Balance.movement.roll_sec, 0.0, 1.0)
	var fr := mini(int(pr * 6.0), 5)
	var tex: Texture2D = Art.get_char(look, p.dir, 2 + fr % 2, "pickup")
	var trail: Array = p.get("roll_trail", [])
	var lean: float = 0.0
	if p.dir == "right": lean = 0.35
	elif p.dir == "left": lean = -0.35
	_shadow(p.pos, 9)
	for i in [4, 2]:
		if i < trail.size():
			draw_set_transform((trail[i] as Vector2).round(), lean * 0.6, Vector2(1, 0.72))
			draw_texture(tex, Vector2(-tex.get_width() / 2, -tex.get_height() + 1), Color(0.85, 0.9, 1.0, 0.16 if i == 4 else 0.3))
	draw_set_transform(p.pos.round(), lean, Vector2(1, 0.72))
	draw_texture(tex, Vector2(-tex.get_width() / 2, -tex.get_height() + 1))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func player_anim(p: Dictionary) -> Array:
	if p.has("sled"):      # Dec 13: sitting on the sled
		return ["sit", int(anim_t / 0.2)] if p.dir in ["left", "right"] else ["idle", 0]
	if p.has("sit"):      # Dec 2: sitting on the side (the generator's sitting row) or facing you or away (standing pose, lowered)
		return ["sit", int(anim_t / 0.2)] if p.sit.dir in ["left", "right"] else ["idle", int(anim_t / 0.16)]
	if p.get("hurt_t", 9.0) < 0.36:
		return ["hurt", int(p.hurt_t / 0.12)]
	if p.swing != null:
		var sw: Dictionary = p.swing
		var pr: float = clampf(sw.t / maxf(sw.dur, 0.01), 0.0, 0.999)
		var fa := _farm_anim(sw)
		if fa != "":
			return [fa, int(pr * MiChars.farm_frames(fa))]
		var kind := "hit"
		if sw.get("shove", false): kind = "punch"
		elif sw.has("weapon") and Data.weapons.has(sw.weapon):
			var wt: String = str(Data.weapons[sw.weapon].get("type", ""))
			if is_stab(sw.weapon): kind = "stab"
			elif wt == "Fist": kind = "punch"
		return [kind, int(pr * 6)]
	var fsh = Game.fishing
	if fsh != null and MiChars.farm_frames("fish_idle") > 0:      # Dec 2: the Modern Farm farmer's fishing poses
		match str(fsh.phase):
			"charge": return ["fish_throw", mini(2, int(float(fsh.get("power", 0.0)) * 3.0))]
			"cast": return ["fish_throw", 3 + int(clampf(float(fsh.get("t", 0.0)) / 0.3, 0.0, 0.999) * 6.0)]
			"wait": return ["fish_idle", int(anim_t / 0.18)]
			"bite", "mini": return ["fish_pull", int(anim_t / 0.15)]
			"result":
				if fsh.get("caught") != null: return ["fish_caught", mini(8, int((1.4 - float(fsh.get("t", 0.0))) / 1.4 * 9.0))]
	if p.get("pick_t", 9.0) < 0.6:
		if MiChars.farm_frames("harvest") > 0: return ["harvest", mini(8, int(p.pick_t / 0.6 * 9.0))]      # Dec 2: crouch and pull
		return ["pickup", int(p.pick_t / 0.05)]
	if p.get("moving", false):
		return ["walk6", int(p.frame)]
	return ["idle", int(anim_t / 0.16)]

## The gun or bow you're aiming, if any (the chainsaw keeps its four-way pose).
func _aimed_gun(p: Dictionary):
	var hs = Game.selected_stack()
	if p.swing != null or hs == null or not Data.weapons.has(hs.id) or not str(Data.weapons[hs.id].mode) in ["shoot", "throw", "boomerang", "consumable"] or Game.fishing != null:
		return null
	return hs

## Where the hands go on a held gun picture (it points right): the rear hand on the grip (the lowest part of
## the back half) and, on long guns, the front hand under the barrel. Found once per picture.
var _grips := {}
func _gun_grips(id: String, tex: Texture2D) -> Array:
	if _grips.has(id): return _grips[id]
	var out := [Vector2(1, 1), null]
	if tex != null:
		var im := tex.get_image()
		if im.is_compressed(): im.decompress()
		var w := im.get_width(); var h := im.get_height(); var cy := roundi(h / 2.0)
		var bottom := func(x: int) -> int:
			for y in range(h - 1, -1, -1):
				if im.get_pixel(x, y).a > 0.5: return y
			return -1
		var gx := 1; var gy := -1
		for x in range(0, maxi(2, int(w * 0.6))):
			var b: int = bottom.call(x)
			if b > gy: gy = b; gx = x
		out[0] = Vector2(gx - 1, clampi(gy - 3, cy - 1, cy + 3) - cy)
		if w >= 15:
			var fx := int(w * 0.55); var fy := -1
			for x in range(int(w * 0.4), int(w * 0.8)):
				var b: int = bottom.call(x)
				if b > fy: fy = b; fx = x
			out[1] = Vector2(fx - 1, clampi(fy - 1, cy - 2, cy + 2) - cy)
	_grips[id] = out
	return out

## A gun or bow turned to your aim (smoothed in World.update_aim): flipped so it's never upside down, kicked
## back and up by recoil, with your hands on the grip and under the barrel, and the muzzle flash at its end.
func _draw_held_gun(p: Dictionary, hs: Dictionary) -> void:
	var a: float = float(p.get("aim_a", 0.0))
	var rec: float = float(p.get("recoil", 0.0))
	var left: bool = cos(a) < -0.02
	var av := Vector2.from_angle(a)
	# a bow is held out at arm's length, its string near you (Dec 2)
	var arm: float = 8.0 if str(Data.weapons.get(hs.id, {}).get("type", "")) == "Bow" else 4.0
	var hand: Vector2 = p.pos + Vector2(0, -11) + av * arm - av * 2.5 * rec
	var ang: float = a + (0.25 * rec if left else -0.25 * rec)      # the muzzle climbs
	var held := Art.override("held/%s.png" % hs.id)
	var tex: Texture2D = held if held != null else Art.get_icon(hs.id)
	var sc := Vector2(1, -1) if left else Vector2.ONE
	var top := Vector2(-3, -roundf(tex.get_height() / 2.0)) if held != null else Vector2(-4, -8)
	var pts: Dictionary = Art.held_points(hs.id) if held != null else {}
	if not pts.is_empty():
		top = -Vector2(pts.grip[0], pts.grip[1])      # the grip sits in your hand, the stock reaches back past it
	draw_set_transform(hand.round(), ang, sc * (1.0 if held != null else 0.7))
	draw_texture(tex, top)
	if not pts.is_empty():
		var skin0 := Color(str(Game.state.character.look.get("skin", "#e8b48f")))
		for k in ["grip", "fore"]:
			if pts.get(k) == null: continue
			var hp0: Vector2 = top + Vector2(pts[k][0], pts[k][1]) + Vector2(-1, -1)
			draw_rect(Rect2(hp0 + Vector2(0, 2), Vector2(3, 1)), skin0.darkened(0.45))
			draw_rect(Rect2(hp0, Vector2(3, 2)), skin0)
	elif held != null:
		var skin := Color(str(Game.state.character.look.get("skin", "#e8b48f")))
		var gr := _gun_grips(hs.id, held)
		for g in gr:
			if g == null: continue
			var hp: Vector2 = top + Vector2(3, roundf(tex.get_height() / 2.0)) + (g as Vector2) + Vector2(-3, 0)
			draw_rect(Rect2(hp + Vector2(0, 2), Vector2(3, 1)), skin.darkened(0.45))
			draw_rect(Rect2(hp, Vector2(3, 2)), skin)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if p.get("flash", 0.0) > 0:
		# muzzle flash at the end of the barrel: a glow, a white-hot core, a cone of fire along the shot and a
		# short star across it, turned a little at random each shot; big for the first half, then shrinking
		var reach: float = (tex.get_width() - 3.0) if held != null else 10.0
		var fd := Vector2.from_angle(ang)
		var mz: Vector2 = hand + fd * (reach - 1.0)
		if not pts.is_empty():
			var loc := Vector2(float(pts.muzzle[0]) - float(pts.grip[0]) + 1.0, (float(pts.muzzle[1]) - float(pts.grip[1])) * sc.y)
			mz = hand + loc.rotated(ang)
		var life: float = clampf(float(p.flash) / Combat.FLASH_TIME, 0.0, 1.0)
		var sz: float = float(p.get("flash_size", 1.0)) * (0.55 + 0.45 * life)
		fd = fd.rotated(float(p.get("flash_rot", 0.0)) * 0.3)
		var side := Vector2(-fd.y, fd.x)
		var al: float = 0.35 + 0.65 * life
		draw_circle(mz + fd * 4.0 * sz, 6.5 * sz, Color(1, 0.6, 0.15, 0.18 * al))
		draw_circle(mz + fd * 2.0 * sz, 3.5 * sz, Color(1, 0.78, 0.3, 0.7 * al))
		draw_colored_polygon(PackedVector2Array([mz - side * 3.2 * sz, mz + fd * 15.0 * sz, mz + side * 3.2 * sz]), Color(1, 0.82, 0.35, 0.95 * al))
		draw_colored_polygon(PackedVector2Array([mz - side * 1.6 * sz, mz + fd * 8.0 * sz, mz + side * 1.6 * sz]), Color(1, 0.97, 0.75, al))
		var r2: float = float(p.get("flash_rot", 0.0))
		for sp in [side.rotated(r2), -side.rotated(-r2)]:
			draw_line(mz + fd * 2.0 * sz, mz + fd * 2.0 * sz + sp * 5.5 * sz, Color(1, 0.85, 0.4, 0.85 * al), 1.0)
		draw_circle(mz + fd * 1.5 * sz, 2.0 * sz, Color(1, 1, 0.92, 1))

func _draw_player() -> void:
	var p: Dictionary = Game.player
	if p.get("hidden_for_shot", false): return      # screenshots of a whole room
	if float(p.get("roll_t", 0.0)) > 0.0:
		_draw_roll(p)
		return
	if p.has("sled") and p.dir in ["left", "right"]:      # Dec 13: the sled under you
		var st := Winter.sled_texture()
		draw_texture(st, (p.pos + Vector2(-9, -6)).round())
	var blink: bool = p.iframes > 0 and p.get("hurt_t", 9.0) >= 0.36 and int(anim_t / 0.08) % 2 == 0
	var pa := player_anim(p)
	var gun = _aimed_gun(p)
	var aim_a: float = float(p.get("aim_a", 0.0))
	var gun_behind: bool = gun != null and sin(aim_a) < -0.45
	# leaning a pixel into a sideways aim, rocked back a pixel by a big shot
	var lean := Vector2.ZERO
	if gun != null and absf(cos(aim_a)) > 0.5 and not p.get("moving", false):
		lean.x = signf(cos(aim_a)) * (1.0 if float(p.get("recoil", 0.0)) < 0.5 else -1.0)
	if p.get("crouching", false):
		_shadow(p.pos, 10)
		if gun != null and gun_behind:
			_draw_held_gun(p, gun)
		var ct: Texture2D = Art.get_char(Game.state.character.look, p.dir, int(pa[1]), str(pa[0]))
		draw_set_transform(p.pos.round(), 0, Vector2(1, 0.8))
		draw_texture(ct, Vector2(-ct.get_width() / 2, -ct.get_height() + 1), Color(1, 1, 1, 0.35 if blink else 1.0))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	else:
		_draw_tool_swing(p, true)
		if gun != null and gun_behind:
			_draw_held_gun(p, gun)      # aiming up and away: the gun is on the far side of you
		if p.has("sit") and p.sit.dir == "down":
			# sat in an armchair or on a sofa, facing you: the legs are hidden by the seat
			var stt: Texture2D = Art.get_char(Game.state.character.look, "down", int(pa[1]), "idle")
			var cut := 8
			var at: Vector2 = (p.pos - Vector2(stt.get_width() / 2, stt.get_height() - 1)).round()
			draw_texture_rect_region(stt, Rect2(at, Vector2(stt.get_width(), stt.get_height() - cut)), Rect2(0, 0, stt.get_width(), stt.get_height() - cut))
		else:
			_draw_char(Game.state.character.look, p.pos + lean, p.dir, int(pa[1]), 0.35 if blink else 1.0, str(pa[0]))
			_blend_pose(p, pa, lean, 0.35 if blink else 1.0)
	# the metal detector's signal over your head: five little bars (Detector.tick)
	var ds: float = float(p.get("detect", {}).get("s", 0.0))
	if p.has("detect"):
		var top: Vector2 = (p.pos + Vector2(-7, -38)).round()
		draw_rect(Rect2(top - Vector2(1, 1), Vector2(16, 7)), Color(0, 0, 0, 0.55))
		for i in 5:
			var on: bool = ds > i * 0.2
			var h := 1 + i
			draw_rect(Rect2(top + Vector2(i * 3, 5 - h), Vector2(2, h)), (Color("#7ee07a") if ds < 0.8 else Color("#ffd25a")) if on else Color(1, 1, 1, 0.18))
	if p.get("sprinting", false) and int(anim_t * 10) % 3 == 0 and Game.settings.get("effects", true):
		Game.particles.append({"pos": p.pos + Vector2(randf_range(-3, 3), 0), "vel": Vector2(0, -8), "t": 0.3, "color": Color(0.8, 0.75, 0.6, 0.6), "g": 0.0})
	# a held chainsaw points the way you face (guns and bows are drawn by _draw_held_gun, turned to your aim)
	var hs = Game.selected_stack()
	if p.swing == null and hs != null and Data.weapons.has(hs.id) and Data.weapons[hs.id].mode == "saw":
		var dv: Vector2 = {"up": Vector2(0, -1), "down": Vector2(0, 1), "left": Vector2(-1, 0), "right": Vector2(1, 0)}[p.dir]
		var hand: Vector2 = p.pos + Vector2(0, -11) + dv * 4.0 + Vector2(0, 1 if p.get("saw_t", 0.0) > 0 and int(anim_t * 30) % 2 == 0 else 0)
		var flipx: bool = p.dir == "left"
		var ang2: float = 0.0 if p.dir in ["left", "right"] else (PI / 2 if p.dir == "down" else -PI / 2)
		var held := Art.override("held/%s.png" % hs.id)
		if held != null:
			draw_set_transform(hand.round(), ang2 if not flipx else 0.0, Vector2(-1, 1) if flipx else Vector2.ONE)
			draw_texture(held, Vector2(-3, -roundf(held.get_height() / 2.0)))
		else:
			draw_set_transform(hand.round(), ang2 if not flipx else 0.0, Vector2(-0.7, 0.7) if flipx else Vector2(0.7, 0.7))
			draw_texture(Art.get_icon(hs.id), Vector2(-4, -8))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if gun != null and not gun_behind:
		_draw_held_gun(p, gun)
	if p.get("reload") != null:
		var r: Dictionary = p.reload
		var bw := 14.0
		var top: Vector2 = p.pos - Vector2(bw / 2, 36)
		draw_rect(Rect2(top.round(), Vector2(bw, 2)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(top.round(), Vector2(bw * clampf(r.t / r.dur, 0, 1), 2)), Color("#e8d070"))
	if p.swing != null and p.swing.get("shove", false):
		pass
	elif p.swing != null:
		_draw_tool_swing(p, false)
	var f = Game.fishing
	var rod_tip = null
	if f != null:      # Dec 2: the Modern Farm rod in the farmer's fishing poses; the line runs from its tip
		var fpa := player_anim(p)
		var fa := str(fpa[0])
		var FP := MiChars.farm_poses()
		if fa.begins_with("fish_") and FP.has("fish_off"):
			var n := MiChars.farm_frames(fa)
			var fi := posmod(int(fpa[1]), n)
			var d := int(MiChars.DIRS.get(p.dir, 3))
			var tl: Vector2 = (p.pos + Vector2(-8, -31)).round()
			# Dec 2: the rod recoloured for the rod you're holding (tools/rod_art.py), else the plain one
			var strip: Texture2D = Art.override("characters/farm/tool_%s_%s.png" % [fa, world.rod_id()]) if world != null else null
			if strip == null: strip = Art.override("characters/farm/tool_%s.png" % fa)
			if strip != null:
				draw_texture_rect_region(strip, Rect2(tl + Vector2(FP.fish_off[0], FP.fish_off[1]), Vector2(80, 80)), Rect2((d * n + fi) * 80, 0, 80, 80))
			var fr: Dictionary = FP.anims[fa].frames[p.dir][fi]
			if fr.has("rod_tip"): rod_tip = tl + Vector2(fr.rod_tip[0], fr.rod_tip[1]) + Vector2(0.5, 0.5)
	if f != null and f.phase in ["wait", "bite", "mini"] and Climate.is_ice(Game.map, int(f.bob.x / 16), int(f.bob.y / 16)):
		# Dec 13: fishing through a hole in the ice
		var hb: Vector2 = (f.bob + Vector2(0, 2)).round()
		draw_rect(Rect2(hb + Vector2(-4, -2), Vector2(9, 5)), Color("#eef4fa"))
		draw_rect(Rect2(hb + Vector2(-3, -2), Vector2(7, 4)), Color("#16303f"))
		draw_rect(Rect2(hb + Vector2(-2, -1), Vector2(5, 1)), Color("#24465a"))
		draw_rect(Rect2(hb + Vector2(-5, 0), Vector2(1, 1)), Color("#c4d6e4")); draw_rect(Rect2(hb + Vector2(5, 1), Vector2(1, 1)), Color("#c4d6e4"))
	if f != null and f.phase in ["cast", "wait", "bite", "mini"]:
		var hand: Vector2 = rod_tip if rod_tip != null else p.pos + Vector2(-6 if p.dir == "left" else (6 if p.dir == "right" else 3), -10)
		var b: Vector2 = f.bob
		if f.phase == "cast":
			var t: float = f.t / 0.3
			b = hand.lerp(b, t) - Vector2(0, sin(t * PI) * 20)
		else:
			b += Vector2(0, sin(anim_t * 3.3) + (2 if f.phase == "bite" else 0))
		var mid := Vector2((hand.x + b.x) / 2, max(hand.y, b.y) + 6)
		var pts := PackedVector2Array()
		for i in 9:
			var t := i / 8.0
			pts.append(hand.lerp(mid, t).lerp(mid.lerp(b, t), t))
		draw_polyline(pts, Color(0.94, 0.94, 0.94, 0.7), 1.0)
		draw_rect(Rect2(b.round() + Vector2(-1, -2), Vector2(3, 2)), Color("#e83a3a"))
		draw_rect(Rect2(b.round() + Vector2(-1, 0), Vector2(3, 1)), Color("#f4f4f4"))
		if rod_tip == null: draw_texture(Art.get_icon("fishing_rod"), (hand - Vector2(8, 8)).round())

# ---------------------------------------------------------------- overlay (not darkened by night)
func _text(ci: CanvasItem, txt: String, pos: Vector2, c: Color, size := 8) -> void:
	var f := UIKit.ui_font()      # follows the Text style setting
	var fz := UIKit.fs(size)
	ci.draw_string_outline(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fz, 2, Color(0, 0, 0, 0.85))
	ci.draw_string(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fz, c)

## A small crosshair at the mouse while a gun, bow, crossbow or thrown weapon is in hand (the system
## pointer hides while it shows). Red while the weapon is reloading or between shots.
var _cross_on := false
func crosshair_wanted() -> bool:
	if Game.screen != "game" or Game.map == null or Game.fishing != null or not world.mouse_inside:
		return false
	if Game.ui and Game.ui.overlay_open():
		return false
	var hs = Game.selected_stack()
	return hs != null and Data.weapons.has(hs.id) and str(Data.weapons[hs.id].mode) in ["shoot", "throw", "boomerang", "consumable"]

func _draw_crosshair(ci: CanvasItem) -> void:
	var want := crosshair_wanted()
	if want != _cross_on:
		_cross_on = want
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if want else Input.MOUSE_MODE_VISIBLE
	if not want:
		return
	var m: Vector2 = ci.get_global_mouse_position().round()
	var busy: bool = Game.player.get("reload") != null or float(Game.player.get("cd", 0.0)) > 0.0
	var col := Color("#ff6a5a") if busy else Color("#f4f0e0")
	var tex := Art.override("ui/crosshair.png")
	if tex != null:
		# the pack's corner brackets, with a dot in the middle
		var tl: Vector2 = m - Vector2(floorf(tex.get_width() / 2.0), floorf((tex.get_height() - 2) / 2.0))
		ci.draw_texture(tex, tl, col)
		ci.draw_rect(Rect2(m - Vector2(1, 1), Vector2(3, 3)), Color(0.08, 0.06, 0.06, 0.85))
		ci.draw_rect(Rect2(m, Vector2(1, 1)), col)
		return
	var dk := Color(0.08, 0.06, 0.06, 0.85)
	var arms := [Rect2(m + Vector2(-6, 0), Vector2(4, 1)), Rect2(m + Vector2(3, 0), Vector2(4, 1)),
		Rect2(m + Vector2(0, -6), Vector2(1, 4)), Rect2(m + Vector2(0, 3), Vector2(1, 4)), Rect2(m, Vector2(1, 1))]
	for r in arms:
		ci.draw_rect(r.grow(1), dk)       # a dark rim so it reads on pale ground too
	for r in arms:
		ci.draw_rect(r, col)

func draw_overlay(ci: CanvasItem) -> void:
	if Game.screen != "game" or Game.map == null:
		if _cross_on:
			_cross_on = false
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	var p: Dictionary = Game.player
	for id in Game.npcs:
		var n: Dictionary = Game.npcs[id]
		if n.map == Game.map.id and not Game.state.npcs[id].met and not n.has("emote"):
			_text(ci, "!", n.pos + Vector2(-1, -35 + (int(anim_t / 0.3) % 2)), Color("#f8e070"), 9)
	Gore.draw_eyes(ci, 1.0 - darkness.color.v)      # Dec 8: eyes glowing in the dark
	Winter.draw_sky(ci, cam.position, view_size(), anim_t, Winter.aurora_night(Game.map))      # Dec 13: northern lights
	Winter.draw_over(ci, Game.map, anim_t, 1.0 - darkness.color.v)      # Dec 13: string lights and wreaths
	Tutorial.draw_arrow(ci, anim_t, Rect2(cam.position, view_size()))      # Dec 8: the tutorial's arrow
	for en in Game.enemies:
		if en.state == "telegraph":
			_text(ci, "!", en.pos + Vector2(-1, -35), Color("#ff4040"), 10)
	if Game.map.id == "town": Festivals.draw(ci)
	elif Game.map.id == FestGames.MAZE_MAP: FestGames.draw(ci)      # Dec 12: ghosts and candles in the lantern maze
	for fl in Game.floaters:
		_text(ci, fl.text, fl.pos - Vector2(6, 0), fl.color, 8)
	if Game.charge != null:
		_bar(ci, p.pos + Vector2(0, -42), float(world.charge_level() + (fmod(Game.charge.t, 0.45) / 0.45 if world.charge_level() < Game.tool_tier(Game.charge.tool) else 0.0)) / max(1, Game.tool_tier(Game.charge.tool)), world.charge_level() >= Game.tool_tier(Game.charge.tool))
	_draw_crosshair(ci)
	if Decorate.on and Game.screen == "game":
		var hint := Decorate.hint()
		var tl := cam.position + Vector2(8, 18)
		_text(ci, hint, tl, Color("#fff4d8"), 8)
	var f = Game.fishing
	if f == null:
		return
	if f.phase == "charge":
		_bar(ci, p.pos + Vector2(0, -42), f.power, f.power > 0.95)
	elif f.phase == "bite":
		_text(ci, "!", p.pos + Vector2(-2, -38), Color("#ffe040"), 12)
	elif f.phase == "mini":
		var H := 104.0
		var W := 18.0
		var vs := view_size()
		var x: float = clamp(p.pos.x + 22, cam.position.x + 4, cam.position.x + vs.x - W - 30)
		var y: float = clamp(p.pos.y - 70, cam.position.y + 6, cam.position.y + vs.y - H - 14)
		ci.draw_rect(Rect2(x - 3, y - 3, W + 14, H + 6), Color("#2a1d16"))
		ci.draw_rect(Rect2(x - 2, y - 2, W + 12, H + 4), Color("#8a6040"))
		ci.draw_rect(Rect2(x, y, W, H), Color("#20406a"))
		var by: float = y + H - (f.bar + f.bar_size) * H
		ci.draw_rect(Rect2(x + 1, round(by), W - 2, round(f.bar_size * H)), Color(0.43, 0.9, 0.43, 0.85 if f.inside else 0.55))
		ci.draw_texture(Art.get_icon(f.fish), Vector2(x + 1, round(y + H - f.pos * H) - 8))
		ci.draw_rect(Rect2(x + W + 3, y, 5, H), Color("#1a1414"))
		var pc := Color("#60d060") if f.prog > 0.66 else (Color("#e0c040") if f.prog > 0.33 else Color("#e05040"))
		ci.draw_rect(Rect2(x + W + 4, round(y + H - f.prog * H), 3, round(f.prog * H)), pc)
		_text(ci, "Hold Space", Vector2(x - 8, y + H + 11), Color.WHITE, 7)
	elif f.phase == "result":
		var name: String = Data.items[f.caught].name
		var w := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 26
		var at = (p.pos + Vector2(-w / 2, -52)).round()
		ci.draw_rect(Rect2(at - Vector2.ONE, Vector2(w + 2, 20)), Color("#2a1d16"))
		ci.draw_rect(Rect2(at, Vector2(w, 18)), Color("#f0e2c0"))
		ci.draw_texture(Art.get_icon(f.caught), at + Vector2(2, 1))
		ci.draw_string(font, at + Vector2(21, 12), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#3a2a1a"))

func _bar(ci: CanvasItem, at: Vector2, frac: float, full: bool) -> void:
	var w := 22.0
	ci.draw_rect(Rect2(round(at.x - w / 2) - 1, round(at.y) - 1, w + 2, 5), Color("#1a1414"))
	ci.draw_rect(Rect2(round(at.x - w / 2), round(at.y), w, 3), Color("#3a3030"))
	ci.draw_rect(Rect2(round(at.x - w / 2), round(at.y), round(w * clamp(frac, 0.0, 1.0)), 3), Color("#f0d040") if full else Color("#60c060"))

# ---------------------------------------------------------------- lighting
func darkness_level(m: GameMap, e: Dictionary) -> float:
	if m.mine:
		if m.get_meta("pitch_dark", false): return 0.95      # Dec 7: nothing burning down here
		return 0.72 if m.band.get("palette", "") == "lower" else 0.62
	var t: int = e.time
	var start := 1050 if e.season == "winter" else 1140
	var a := 0.0
	if t >= start:
		a = clamp((t - start) / 150.0, 0.0, 1.0) * 0.74
	if t < 420:
		a = max(a, (420 - t) / 60.0 * 0.45)
	if e.weather == "rain" or e.weather == "storm":
		a = max(a, 0.18) + (0.05 if a > 0 else 0.0)
	if e.weather == "fog":
		a = max(a, 0.08)
	if e.weather == "blizzard":
		a = max(a, 0.14)
	if not m.outdoor:
		a = min(a, 0.45) * 0.8 + (0.1 if t >= 1200 else 0.0)
	return a

func update_grade(m: GameMap, dt: float) -> void:
	var mood: String = m.mood
	if m.mine:
		mood = "cold" if m.floor_n <= 4 else "deep"
	var target: Vector4 = MOODS.get(mood, MOODS.warm)
	grade_now = grade_now.lerp(target, clampf(dt * 2.5, 0.0, 1.0))
	var mat := grade.material as ShaderMaterial
	mat.set_shader_parameter("saturation", grade_now.x)
	mat.set_shader_parameter("tint", Vector3(grade_now.y, grade_now.z, grade_now.w))

func update_lighting(m: GameMap) -> void:
	var e := env()
	var a := darkness_level(m, e)
	var dark_col := Color(0.06, 0.04, 0.1) if m.mine else Color(0.1, 0.13, 0.32)
	# night vision (gear or a meal) lifts most of the dark
	if Game.screen == "game" and not Game.state.is_empty() and (Game.gear_total().fx.get("night_vision", false) or Game.buff("night vision") > 0):
		a *= 0.35
	darkness.color = Color.WHITE.lerp(dark_col, a)
	var shadows: bool = Game.settings.get("light_shadows", true) and a > 0.02
	var key := "%s|%d|%d" % [m.id, m.objects.size(), m.structures.size()] if shadows else ""
	if key != occ_key:
		occ_key = key
		LightShadows.build(occ_root, m if shadows else null)
	var used := 0
	if a > 0.02:
		var srcs := []
		var c := cam.position
		var vs := view_size()
		var x0 := int(c.x / 16) - 6
		var y0 := int(c.y / 16) - 6
		for y in range(max(0, y0), min(m.h, y0 + int(vs.y / 16) + 13)):
			for x in range(max(0, x0), min(m.w, x0 + int(vs.x / 16) + 13)):
				var o = m.objects.get(GameMap.k(x, y))
				if o == null or o.type == "part":
					continue
				var od: Dictionary = Data.obj_defs.get(o.type, {})
				var r: int = od.get("light", 0)
				if od.has("power") and not o.get("powered", false):
					r = 0
				if r > 0:
					var oy := -12 if o.type in ["lamp_post", "yd_lamp"] else (-4 if o.type == "lamp" else 4)
					srcs.append([Vector2(x * 16 + 8, y * 16 + oy), r, true, od.get("shape", "") == "fire" or o.type in ["campfire", "campfire_ring", "hearth", "watch_fire", "furnace", "brick_furnace"]])
		for st in m.structures:
			var B: Dictionary = Data.buildings[st.kind]
			if B.has("special") or B.get("boarded", false) or (Art.building_condition(st) < 3 and st.kind != "farmhouse"):
				continue
			srcs.append([Vector2((st.door_x + 0.5) * 16, (st.y + st.h * 0.7) * 16), 44, true])
		for l in m.lights:
			srcs.append([Vector2(l.x * 16 + 8, l.y * 16 + (-6 if l.get("fire", false) else 8)), l.r, true, l.get("fire", false)])
		for lp in Bridges.lanterns(m):
			srcs.append([lp, 40, true])
		if Game.screen == "game" and m == Game.map:
			var pr: int = (52 if m.get_meta("pitch_dark", false) else 100) if m.mine else (30 if m.outdoor else 20)
			var hs = Game.selected_stack()
			if Game.gear_total().fx.get("light", false):
				pr = int(pr * 2.2) if not m.mine else 160
			elif hs != null and hs.id == "flashlight":
				pr = int(pr * 1.2)      # the flashlight's light is its beam now (Dec 2)
			srcs.append([Game.player.pos + Vector2(0, -16), pr, false])
			if Game.player.get("flash", 0.0) > 0:
				srcs.push_front([Game.player.pos + Vector2(0, -12), 120, true])      # a gunshot lights up the dark
		var mid: Vector2 = c + vs / 2.0
		srcs.sort_custom(func(a1, b1): return a1[0].distance_squared_to(mid) < b1[0].distance_squared_to(mid))
		for s in srcs:
			if used >= light_pool.size():
				break
			var l := light_pool[used]
			used += 1
			l.visible = true
			l.position = s[0]
			var fire: bool = s.size() > 3 and s[3]
			var flick := (1.0 + sin(anim_t * 8.0 + s[0].x) * 0.03 if not fire else 1.0 + sin(anim_t * 13.0 + s[0].x) * 0.07 + sin(anim_t * 31.0 + s[0].y) * 0.04) if s[2] else 1.0
			l.texture_scale = s[1] * 2.0 / 128.0 * flick
			l.color = Color(1.0, 0.78, 0.5) if s[2] else Color(0.85, 0.85, 0.95)
			l.energy = (0.3 + a * 0.75) * (0.8 if s[1] >= 100 else 1.0) if s[2] else 0.55 + a * 1.1
			# the nearest lamps and fires cast shadows; your own glow doesn't (it would shade you)
			l.shadow_enabled = shadows and s[2] and used <= SHADOW_LIGHTS
			l.shadow_color = Color(0, 0, 0, 0.85)
	for i in range(used, light_pool.size()):
		light_pool[i].visible = false
	# the flashlight's beam, where you aim (Dec 2)
	var hs2 = Game.selected_stack() if Game.screen == "game" and not Game.state.is_empty() else null
	var torch: bool = a > 0.02 and Game.screen == "game" and m == Game.map and hs2 != null and hs2.id == "flashlight"
	beam.visible = torch
	if torch:
		var ang: float = float(Game.player.get("aim_a", 0.0))
		beam.position = Game.player.pos + Vector2(0, -10)
		beam.rotation = ang
		beam.texture_scale = 1.0
		beam.energy = 0.9 + a * 1.2
		beam.shadow_enabled = shadows
		beam.shadow_color = Color(0, 0, 0, 0.9)

# ---------------------------------------------------------------- weather (screen space)
## Rain falls in three depths (far drops shorter, fainter and slower) and splashes where it lands, with
## rings on open water; storms add heavier, slanted rain, a darker sky and lightning that flickers twice
## before the thunder rolls in; snow drifts in layers on a slow, gusting wind; windy days carry tumbling
## leaves or petals; fog rolls through in soft banks. Everything moves a little with the camera so it
## feels like it's out in the world, and it all stays light enough to see through.
var splash_fx := []          # [{p, t}] screen space
var ripple_fx := []          # [{w (world pos), t}]
var fog_fx := []
var bolt := {}               # the current lightning: {t, flicks}
var thunder_in := -1.0
var _cam_last := Vector2.INF
var _gust := 0.0
var _fog_tex: ImageTexture = null

## Dec 13 (Daniel: "slightly more windy and cold ... increased snowfall and wind gusts in the winter, slight breeze"):
## how hard it's blowing here and now (Climate.wind: season, how far north, the weather, the gusts). On a clear day
## with a real breeze the air carries a few petals, seed fluff, leaves or spindrift; snow falls thicker up north.
var _wind := 0.0
var _spin := 0.0      # the Ridge turbines' blades (frames), faster in a stronger wind
func fx_weather() -> String:
	var w: String = env().weather
	var m := current_map()
	if not m.outdoor: return "sun"
	if w in ["sun", "cloudy", "clear"] and _wind > 0.3 and Game.screen == "game": return "wind"
	return w

func update_weather(dt: float) -> void:
	var m := current_map()
	_wind = Climate.wind(m, env().season, str(env().weather)) if Game.screen == "game" else 0.2
	_spin += dt * (3.0 + _wind * 14.0)
	var w: String = fx_weather()
	var breeze: bool = w == "wind" and str(env().weather) != "wind"
	var want = {"storm": 150, "rain": 105, "snow": int(150 * Climate.snow_mult(m)), "blizzard": 260, "wind": int(14 + _wind * 18)}.get(w, 0)
	if breeze: want = int(clampf((_wind - 0.3) / 0.5, 0.0, 1.0) * 22.0) + 3
	var vs := view_size()
	var cd := Vector2.ZERO if _cam_last == Vector2.INF else cam.position - _cam_last
	if cd.length() > 64.0: cd = Vector2.ZERO          # a map change, not a walk
	_cam_last = cam.position
	_gust = sin(anim_t * 0.37) * 0.6 + sin(anim_t * 1.13) * 0.4
	while drops_fx.size() < want:
		drops_fx.append(_new_drop(vs, true))
	if drops_fx.size() > want:
		drops_fx.resize(want)
	for d in drops_fx:
		var depth: float = d.s
		d.p -= cd * (0.4 + depth * 0.6)              # nearer things slide past faster
		match w:
			"snow":
				# Dec 12, 19:06 (Daniel: "I want the snow (especially when falling) to be whimsical a bit"): each flake
				# sways on its own slow swing, the big ones now and then loop round, and they tumble as they go
				if not d.has("ph"): _snow_flake(d)
				var sway: float = sin(anim_t * float(d.fq) + float(d.ph)) * float(d.amp)
				var loop: float = sin(anim_t * 0.35 + float(d.ph) * 3.0)
				var fall: float = 8.0 + 16.0 * depth
				if int(d.kind) >= 2 and loop > 0.92: fall *= -0.4      # caught by an updraft for a moment
				d.p += Vector2(sway + _gust * 12.0 * depth + (_wind - 0.3) * 55.0 * depth, fall) * dt
				if int(d.kind) >= 2 and d.p.y >= float(d.land) and randf() < 0.5:
					snow_spark.append({"p": d.p.round(), "t": 0.0})
					var nd2 := _new_drop(vs, false)
					d.p = nd2.p; d.s = nd2.s; d.land = nd2.land
					d.erase("ph")
			"blizzard":
				d.p += Vector2((120.0 + _gust * 70.0) * depth, 30.0 + 35.0 * depth + sin(anim_t * 3.0 + depth * 11.0) * 10.0) * dt
			"wind":
				d.p += Vector2((35.0 + _wind * 120.0) * depth, sin(anim_t * 2.6 + depth * 23.0) * 22.0 + 6.0) * dt
				d.spin = float(d.get("spin", 0.0)) + dt * (4.0 + depth * 4.0)
			"storm":
				d.p += Vector2(-95.0, 300.0) * depth * dt
			_:
				d.p += Vector2(-30.0, 230.0) * depth * dt
		if (w == "rain" or w == "storm") and d.p.y >= float(d.land):
			if randf() < 0.55 and depth > 0.7:
				splash_fx.append({"p": d.p.round(), "t": 0.0})
			var nd := _new_drop(vs, false)
			d.p = nd.p; d.s = nd.s; d.land = nd.land
		if d.p.y > vs.y + 6 or d.p.y < -40: d.p = Vector2(randf() * vs.x, -4.0)
		if d.p.x < -6: d.p.x += vs.x + 12
		if d.p.x > vs.x + 6: d.p.x -= vs.x + 12
	for sp in splash_fx:
		sp.t += dt
		sp.p -= cd
	splash_fx = splash_fx.filter(func(sp): return sp.t < 0.24)
	for sp in snow_spark:
		sp.p -= cd
		sp.t = float(sp.t) + dt
	snow_spark = snow_spark.filter(func(sp): return sp.t < 0.5)
	# rings on open water while it rains
	ripple_fx = ripple_fx.filter(func(r): return r.t < 0.9)
	for r in ripple_fx: r.t += dt
	if (w == "rain" or w == "storm") and ripple_fx.size() < (24 if w == "storm" else 14):
		for tries in 3:
			var wp := cam.position + Vector2(randf() * vs.x, randf() * vs.y)
			var tx := int(wp.x / 16); var ty := int(wp.y / 16)
			if m.in_bounds(tx, ty) and m.tile_at(tx, ty) == "water":
				ripple_fx.append({"w": wp.round(), "t": 0.0})
				break
	# fog banks
	if w == "fog":
		while fog_fx.size() < 7:
			fog_fx.append({"p": Vector2(randf() * vs.x, randf() * vs.y), "r": randf_range(60, 120), "v": randf_range(4, 10)})
		for f in fog_fx:
			f.p += Vector2(f.v, sin(anim_t * 0.2 + f.r) * 1.5) * dt - cd * 0.8
			if f.p.x - f.r > vs.x: f.p.x = -f.r
			if f.p.x + f.r < 0: f.p.x = vs.x + f.r
	else:
		fog_fx.clear()
	# lightning: a flicker, a pause, a brighter flash, then the thunder a moment later
	if w == "storm":
		if bolt.is_empty() and randf() < dt / 11.0:
			bolt = {"t": 0.0}
			thunder_in = randf_range(0.5, 1.8)
		if not bolt.is_empty():
			bolt.t += dt
			if bolt.t > 0.55: bolt = {}
		if thunder_in > 0:
			thunder_in -= dt
			if thunder_in <= 0: Sfx.play("thunder")
		var ft: float = bolt.get("t", 9.0)
		flash = 0.10 if ft < 0.05 else (0.0 if ft < 0.12 else (0.16 * (1.0 - (ft - 0.12) / 0.43) if ft < 0.55 else 0.0))
	else:
		flash = 0.0
		bolt = {}

var snow_spark := []        # [{p, t}] screen space: a glint where a big flake settles

## A flake's own character: how wide and how fast it sways, and its shape. Shapes come from LimeZu's snow (the
## flakes in their Christmas snow globe are single soft white pixels) grown into a few sizes in their palette:
## 0 a speck, 1 a soft dot, 2 a little cross, 3 a six-armed star (rare, nearest).
func _snow_flake(d: Dictionary) -> void:
	var depth: float = d.s
	d.ph = randf() * TAU
	d.fq = randf_range(0.6, 1.4)
	d.amp = randf_range(4.0, 12.0) * (0.6 + depth * 0.5)
	if depth < 0.7: d.kind = 0
	elif depth < 1.0: d.kind = 1 if randf() < 0.8 else 2
	else: d.kind = 3 if randf() < 0.22 else 2
	d.tw = randf() * 10.0

const SNOW_W := Color(0.96, 0.97, 1.0)
const SNOW_B := Color(0.79, 0.84, 0.93)      # LimeZu's pale blue-grey shade
func _draw_flake(ci: CanvasItem, p: Vector2, d: Dictionary, depth: float) -> void:
	if not d.has("ph"): _snow_flake(d)
	var a: float = 0.5 + depth * 0.4
	# now and then a flake catches the light
	var tw: float = fmod(anim_t + float(d.tw), 6.0)
	var glint: bool = tw < 0.18
	var w := Color(1, 1, 1, minf(1.0, a + 0.3)) if glint else Color(SNOW_W, a)
	var b := Color(SNOW_B, a * 0.8)
	var turn := int(anim_t * (2.0 + float(d.fq)) + float(d.ph)) % 2      # tumbling: + then x
	match int(d.kind):
		0:
			ci.draw_rect(Rect2(p, Vector2.ONE), Color(SNOW_W, a * 0.75))
		1:
			ci.draw_rect(Rect2(p, Vector2(2, 2)), b)
			ci.draw_rect(Rect2(p, Vector2.ONE), w)
		2:
			if turn == 0:
				ci.draw_rect(Rect2(p + Vector2(-1, 0), Vector2(3, 1)), b)
				ci.draw_rect(Rect2(p + Vector2(0, -1), Vector2(1, 3)), b)
			else:
				for o in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]: ci.draw_rect(Rect2(p + o, Vector2.ONE), b)
			ci.draw_rect(Rect2(p, Vector2.ONE), w)
		_:
			var arms := [Vector2(0, -2), Vector2(0, 2), Vector2(-2, -1), Vector2(2, -1), Vector2(-2, 1), Vector2(2, 1)] if turn == 0 \
				else [Vector2(-2, 0), Vector2(2, 0), Vector2(-1, -2), Vector2(1, -2), Vector2(-1, 2), Vector2(1, 2)]
			for o in arms: ci.draw_rect(Rect2(p + o, Vector2.ONE), b)
			for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]: ci.draw_rect(Rect2(p + o, Vector2.ONE), Color(SNOW_W, a * 0.9))
			ci.draw_rect(Rect2(p, Vector2.ONE), w)
	if glint:
		ci.draw_rect(Rect2(p + Vector2(-2, 0), Vector2.ONE), Color(1, 1, 1, 0.5))
		ci.draw_rect(Rect2(p + Vector2(2, 0), Vector2.ONE), Color(1, 1, 1, 0.5))

func _new_drop(vs: Vector2, anywhere: bool) -> Dictionary:
	var depth: float = float([0.55, 0.8, 1.05][randi() % 3]) + randf() * 0.15
	var p := Vector2(randf() * (vs.x + 40), randf() * vs.y if anywhere else randf_range(-30, -4))
	return {"p": p, "s": depth, "land": p.y + randf_range(40, vs.y + 20), "spin": randf() * 6.0}

func draw_weather(ci: CanvasItem) -> void:
	var w: String = fx_weather()
	if not current_map().outdoor:
		return
	var vs := view_size()
	var season: String = env().season
	if w == "storm":
		ci.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.10, 0.12, 0.2, 0.10))
	elif w == "rain":
		ci.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.35, 0.42, 0.55, 0.05))
	# rings on water first, they're on the ground
	for r in ripple_fx:
		var k: float = r.t / 0.9
		var c: Vector2 = (r.w - cam.position).round()
		var rad := 1.0 + k * 5.0
		var col := Color(0.88, 0.95, 1.0, 0.45 * (1.0 - k))
		ci.draw_rect(Rect2(c + Vector2(-rad, 0), Vector2(rad * 2, 1)), col)
		ci.draw_rect(Rect2(c + Vector2(-rad + 1, -1), Vector2(1, 1)), col)
		ci.draw_rect(Rect2(c + Vector2(rad - 2, -1), Vector2(1, 1)), col)
	for sp in snow_spark:      # a tiny four-point twinkle where a flake settled
		var k: float = float(sp.t) / 0.5
		var r := 1.0 + k * 2.0
		var col3 := Color(1, 1, 1, 0.7 * (1.0 - k))
		var c3: Vector2 = sp.p
		ci.draw_rect(Rect2(c3, Vector2.ONE), col3)
		for o in [Vector2(-r, 0), Vector2(r, 0), Vector2(0, -r), Vector2(0, r)]: ci.draw_rect(Rect2((c3 + o).round(), Vector2.ONE), Color(SNOW_B, 0.6 * (1.0 - k)))
	for sp in splash_fx:
		var c2: Vector2 = sp.p
		var a: float = 0.5 * (1.0 - float(sp.t) / 0.24)
		var col2 := Color(0.85, 0.92, 1.0, a)
		if sp.t < 0.08:
			ci.draw_rect(Rect2(c2 + Vector2(-1, -1), Vector2(1, 1)), col2)
			ci.draw_rect(Rect2(c2 + Vector2(1, -1), Vector2(1, 1)), col2)
		elif sp.t < 0.16:
			ci.draw_rect(Rect2(c2 + Vector2(-2, -2), Vector2(1, 1)), col2)
			ci.draw_rect(Rect2(c2 + Vector2(2, -2), Vector2(1, 1)), col2)
			ci.draw_rect(Rect2(c2 + Vector2(-1, 0), Vector2(3, 1)), col2)
		else:
			ci.draw_rect(Rect2(c2 + Vector2(-3, 0), Vector2(1, 1)), col2)
			ci.draw_rect(Rect2(c2 + Vector2(3, 0), Vector2(1, 1)), col2)
	for d in drops_fx:
		var depth: float = d.s
		var p: Vector2 = d.p.round()
		match w:
			"rain", "storm":
				var slant := Vector2(-0.38, 1.0) if w == "storm" else Vector2(-0.13, 1.0)
				var ln := 3.0 + depth * 4.0
				var a := 0.16 + depth * 0.26
				ci.draw_line(p, p + slant * ln, Color(0.70, 0.80, 0.95, a), 1.0)
				ci.draw_rect(Rect2(p + slant * ln, Vector2(1, 1)), Color(0.9, 0.95, 1.0, a + 0.1))
			"snow":
				_draw_flake(ci, p, d, depth)
			"blizzard":
				var sa := 0.45 + depth * 0.45
				if depth > 1.0:
					ci.draw_rect(Rect2(p, Vector2(2, 2)), Color(1, 1, 1, sa))
					ci.draw_rect(Rect2(p + Vector2(-1, 0), Vector2(1, 1)), Color(1, 1, 1, sa * 0.4))
					ci.draw_rect(Rect2(p + Vector2(2, 1), Vector2(1, 1)), Color(1, 1, 1, sa * 0.4))
				else:
					ci.draw_rect(Rect2(p, Vector2.ONE), Color(0.95, 0.97, 1.0, sa * (0.7 if depth < 0.7 else 1.0)))
			"wind":
				var lc := Color("#d8843a") if season == "autumn" else (Color("#f4b8d0") if season == "spring" else (Color("#e8eef4") if season == "winter" else Color("#7cc060")))
				var lc2 := lc.darkened(0.25)
				var fr := int(d.get("spin", 0.0)) % 4
				match fr:
					0: ci.draw_rect(Rect2(p, Vector2(2, 1)), lc); ci.draw_rect(Rect2(p + Vector2(2, 0), Vector2(1, 1)), lc2)
					1: ci.draw_rect(Rect2(p, Vector2(1, 1)), lc); ci.draw_rect(Rect2(p + Vector2(1, 1), Vector2(1, 1)), lc2)
					2: ci.draw_rect(Rect2(p, Vector2(1, 2)), lc)
					_: ci.draw_rect(Rect2(p + Vector2(1, 0), Vector2(1, 1)), lc); ci.draw_rect(Rect2(p + Vector2(0, 1), Vector2(1, 1)), lc2)
	if w == "blizzard":       # a white-out haze that swells with the gusts
		ci.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.9, 0.93, 0.97, 0.16 + 0.06 * (_gust + 1.0)))
	if w == "fog":
		ci.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.86, 0.88, 0.9, 0.08))
		if _fog_tex == null:
			var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
			for yy in 64:
				for xx in 64:
					var dd := Vector2(xx - 31.5, yy - 31.5).length() / 32.0
					var al := clampf(1.0 - dd, 0.0, 1.0)
					im.set_pixel(xx, yy, Color(0.92, 0.93, 0.95, al * al * 0.30))
			_fog_tex = ImageTexture.create_from_image(im)
		for f in fog_fx:
			ci.draw_texture_rect(_fog_tex, Rect2(f.p - Vector2(f.r, f.r * 0.6), Vector2(f.r * 2, f.r * 1.2)), false)
	if flash > 0:
		ci.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.92, 0.95, 1.0, flash))


## Curbs where a road meets pavement or grass, and a ragged grass lip where dirt meets grass.
const EDGE_SIDES := [["n", 0, -1], ["s", 0, 1], ["w", -1, 0], ["e", 1, 0]]
## Raised ground: higher levels catch a little more light; lips, faces, steps and shadows go on top (Terrain).
func _terrain(m: GameMap, x: int, y: int, pos: Vector2, season := "") -> void:
	var lv := m.level(x, y)
	if lv > 0 and not m.solid_mask[y * m.w + x] and m.tile_at(x, y) != "water":
		draw_rect(Rect2(pos, Vector2(16, 16)), Color(1.0, 0.97, 0.85, 0.06 * lv))
	var t := Time.get_ticks_msec() / 110      # Dec 12: LimeZu's waterfall sheets run 6 frames, all 3 columns in step
	for path in [] if m.tov.is_empty() else m.tov.get(_keys(m)[y * m.w + x], []):
		var tex: Texture2D = null
		if path.begins_with("terrain/fall_"):
			tex = Art.override(path.replace(".png", "_f%d.png" % (t % 6)))
		elif season == "winter":
			tex = Art.override(path.replace(".png", "_winter.png"))      # snow on the green edges, where there's a picture for it
		if tex == null: tex = Art.override(path)
		if tex != null: draw_texture(tex, pos)

## Dec 2, LimeZu's room look: a back wall is two tiles tall (the upper half of the wall drawn in the dark row above
## it), and the rest of the dark border is a black void with a light frame along the room's edge. A thin divider
## (room on both sides) is a light band, like the white-topped walls in the Modern Interiors sample rooms.
const EDGE_LIGHT := Color("#e4e0ea")
const EDGE_MID := Color("#b4b0c0")
const EDGE_DARK := Color("#3a3646")
## Dec 13 (Daniel: "more dimension"): furniture indoors sits on the floor with a soft shadow below it and to its
## right (the light comes from the top left), so it no longer looks painted on.
const SHADOW_SEATS := ["chair", "chair_l", "chair_u", "bar_stool", "armchair", "piano_bench", "office_chair"]
func _contact_shadows(m: GameMap) -> void:
	for kk in m.objects:
		var o: Dictionary = m.objects[kk]
		if o.type == "part" or int(o.y) <= 1: continue
		var d: Dictionary = Data.obj_defs.get(o.type, {})
		if d.get("floor", false) or o.type in ["window", "rug", "rug_round", "dropped"]: continue
		if not d.get("solid", true) and not SHADOW_SEATS.has(o.type): continue
		var w := int(o.get("w", d.get("w", 1))); var h := int(o.get("h", d.get("h", 1)))
		var bx := int(o.x) * 16; var by := (int(o.y) + h) * 16
		draw_rect(Rect2(bx + 3, by - 1, w * 16 - 4, 2), Color(0, 0, 0, 0.2))
		draw_rect(Rect2(bx + 4, by + 1, w * 16 - 6, 1), Color(0, 0, 0, 0.1))
		draw_rect(Rect2(bx + w * 16 - 1, by - 9, 2, 9), Color(0, 0, 0, 0.12))

## Dec 12, 20:24 (Daniel: "i like the wall division in this image and the animated doors. add this everywhere
## applicable"): every doorway inside a building (a gap in a wall between two rooms) gets one of LimeZu's animated
## doors, worked out from the tiles: in a wall running across, a door that opens back into the wall; in a wall
## running up and down, a door that swings open. They open as anyone comes near and close behind them. Pictures
## only: a doorway is never blocked.
var _doors_map: GameMap = null
var _doors_rev := -1
var _doors := []
var _door_open := {}
func _doorways(m: GameMap) -> Array:
	if m == null or m.outdoor or m.mine: return []
	if _doors_map == m and _doors_rev == m.tile_rev: return _doors
	_doors_map = m; _doors_rev = m.tile_rev; _doors = []
	var isw := func(x: int, y: int) -> bool:
		if not m.in_bounds(x, y): return true
		var t := m.tile_at(x, y)
		return _is_wall_face(t) or t == "walltop"
	for y in range(2, m.h - 1):
		for x in range(1, m.w - 1):
			if isw.call(x, y) or Art.tile_solid(m.tile_at(x, y)): continue
			var L: bool = isw.call(x - 1, y); var R: bool = isw.call(x + 1, y)
			var U: bool = isw.call(x, y - 1); var D: bool = isw.call(x, y + 1)
			if L and R and not D:
				if not (isw.call(x - 1, y + 1) and isw.call(x + 1, y + 1)): _doors.append([x, y, "h"])
			elif U and D and not L and not R:
				_doors.append([x, y, "v"])
	return _doors

func _draw_doorway(m: GameMap, dw: Array) -> void:
	var x: int = dw[0]; var y: int = dw[1]
	var c := Vector2(x * 16 + 8, y * 16 + 8)
	var near: bool = Game.player.pos.distance_to(c) < 22.0
	if not near and Townsfolk.map_id == m.id:
		for f in Townsfolk.folk:
			if Townsfolk.present(f) and f.pos.distance_to(c) < 22.0: near = true; break
	if not near:
		for id in Game.npcs:
			var n: Dictionary = Game.npcs[id]
			if n.map == m.id and n.pos.distance_to(c) < 22.0: near = true; break
	var key := "%s|%d|%d" % [m.id, x, y]
	var was: float = float(_door_open.get(key, 0.0))
	var now := move_toward(was, 1.0 if near else 0.0, get_process_delta_time() * 6.0)
	if was == 0.0 and now > 0.0 and Game.player.pos.distance_to(c) < 22.0: Sfx.play("door_open")
	_door_open[key] = now
	var fr := int(round(now * 4.0))
	var tex: Texture2D = Art.override("objects/door_%s_f%d.png" % [dw[2], fr])
	if tex == null: return
	if dw[2] == "h": draw_texture(tex, Vector2(x * 16, y * 16 + 16 - tex.get_height()))
	else: draw_texture(tex, Vector2(x * 16 + 8 - 21, y * 16 + 16 - tex.get_height()))

func _is_wall_face(t: String) -> bool:
	return t.begins_with("wall") and t != "walltop"

func _room_open(m: GameMap, x: int, y: int) -> bool:
	if not m.in_bounds(x, y): return false
	var t := m.tile_at(x, y)
	if t != "walltop": return true
	return m.in_bounds(x, y + 1) and _is_wall_face(m.tile_at(x, y + 1))      # a wall's upper half counts as room

func _room_edge(m: GameMap, x: int, y: int, pos: Vector2) -> void:
	var below := m.tile_at(x, y + 1) if m.in_bounds(x, y + 1) else ""
	if _is_wall_face(below):
		var top: Texture2D = Art.override("tiles/%s_top.png" % below)
		if top != null:
			draw_texture(top, pos)
			if not _room_open(m, x, y - 1):       # the frame along the top of the wall
				draw_rect(Rect2(pos, Vector2(16, 3)), EDGE_LIGHT)
				draw_rect(Rect2(pos + Vector2(0, 3), Vector2(16, 1)), EDGE_DARK)
			return
	draw_rect(Rect2(pos, Vector2(16, 16)), Color("#141218"))
	var l := _room_open(m, x - 1, y); var r := _room_open(m, x + 1, y)
	var u := _room_open(m, x, y - 1); var d := _room_open(m, x, y + 1)
	if (l and r) or (u and d):      # a thin divider between two parts of a room
		draw_rect(Rect2(pos, Vector2(16, 16)), EDGE_LIGHT)
		draw_rect(Rect2(pos + Vector2(0, 12), Vector2(16, 4)), EDGE_MID) if d else null
	else:
		if l: draw_rect(Rect2(pos, Vector2(4, 16)), EDGE_LIGHT); draw_rect(Rect2(pos + Vector2(4, 0), Vector2(1, 16)), EDGE_DARK)
		if r: draw_rect(Rect2(pos + Vector2(12, 0), Vector2(4, 16)), EDGE_LIGHT); draw_rect(Rect2(pos + Vector2(11, 0), Vector2(1, 16)), EDGE_DARK)
		if u: draw_rect(Rect2(pos, Vector2(16, 4)), EDGE_LIGHT); draw_rect(Rect2(pos + Vector2(0, 4), Vector2(16, 1)), EDGE_DARK)
		if d: draw_rect(Rect2(pos + Vector2(0, 12), Vector2(16, 4)), EDGE_LIGHT); draw_rect(Rect2(pos + Vector2(0, 11), Vector2(16, 1)), EDGE_DARK)
	# outline the frame where it meets the room
	if l and not r and not (u and d): draw_rect(Rect2(pos, Vector2(1, 16)), EDGE_DARK)
	if r and not l and not (u and d): draw_rect(Rect2(pos + Vector2(15, 0), Vector2(1, 16)), EDGE_DARK)
	if d and not u and not (l and r): draw_rect(Rect2(pos + Vector2(0, 15), Vector2(16, 1)), EDGE_DARK)

## A wall standing inside a room (a partition): seen from above it's a light band; the bottom one of a run also
## shows its face, with the light top edge above it, like the inner walls in LimeZu's sample rooms.
func _divider(m: GameMap, t: String, x: int, y: int, pos: Vector2) -> void:
	var below := m.tile_at(x, y + 1) if m.in_bounds(x, y + 1) else "walltop"
	var above := m.tile_at(x, y - 1)
	var above_wall: bool = _is_wall_face(above) or above == "walltop"
	if _is_wall_face(below) or below == "walltop":
		draw_rect(Rect2(pos, Vector2(16, 16)), EDGE_LIGHT)
		for nx in [-1, 1]:
			var nt := m.tile_at(x + nx, y) if m.in_bounds(x + nx, y) else "walltop"
			if not (_is_wall_face(nt) or nt == "walltop"):
				draw_rect(Rect2(pos + Vector2(0 if nx < 0 else 15, 0), Vector2(1, 16)), EDGE_DARK)
		if not above_wall: draw_rect(Rect2(pos, Vector2(16, 1)), EDGE_DARK)
		return
	# the bottom of a run: the upper half of the wall on top of the face, so it reads as a wall two tiles tall
	if not above_wall:
		var top: Texture2D = Art.override("tiles/%s_top.png" % t)
		draw_rect(Rect2(pos, Vector2(16, 4)), EDGE_LIGHT)
		draw_rect(Rect2(pos + Vector2(0, 4), Vector2(16, 1)), EDGE_DARK)
		draw_rect(Rect2(pos, Vector2(16, 1)), EDGE_DARK)

## Moving furniture (Decorate): the piece under the mouse is outlined; a held piece follows the mouse as a see-through
## copy over a green (fits) or red (doesn't) footprint, and its old spot is marked.
func _draw_decorate(m: GameMap, e: Dictionary) -> void:
	# Dec 2 (Daniel): a white grid over the floor while moving furniture is on, so it's clear it's ready
	for y in range(1, m.h - 1):
		for x in range(1, m.w - 1):
			if Art.tile_solid(m.tile_at(x, y)) or m.tile_at(x, y) == "walltop": continue
			draw_rect(Rect2(x * 16 + 0.5, y * 16 + 0.5, 15, 15), Color(1, 1, 1, 0.22), false, 1.0)
	var t := Decorate.cursor
	if Decorate.held.is_empty():
		var o = Decorate.object_at(m, t)
		if o != null and Decorate.movable(o):
			var rr := Rect2(int(o.x) * 16, int(o.y) * 16, int(o.get("w", 1)) * 16, int(o.get("h", 1)) * 16)
			draw_rect(rr, Color(1, 1, 0.7, 0.18))
			draw_rect(rr, Color(1, 1, 0.7, 0.95), false, 1.0)
		return
	var ho: Dictionary = Decorate.held.o
	var fits := Decorate.fits(m, ho, t)
	var r := Decorate.rect_at(ho, t)
	var col := Color(0.3, 0.9, 0.4) if fits else Color(0.95, 0.25, 0.2)
	draw_rect(Rect2(r.position * 16, r.size * 16), Color(col, 0.4))
	draw_rect(Rect2(r.position * 16, r.size * 16), Color(col, 0.95), false, 1.0)
	# where it came from: dashed white
	var orr := Rect2(int(Decorate.held.x) * 16, int(Decorate.held.y) * 16, int(ho.get("w", 1)) * 16, int(ho.get("h", 1)) * 16)
	draw_rect(orr, Color(1, 1, 1, 0.6), false, 1.0)
	var ghost: Dictionary = ho.duplicate()
	ghost.x = t.x; ghost.y = t.y
	var sp = Art.get_obj(ghost, e.season, 0, 0)
	draw_texture(sp.tex, Vector2(t.x * 16 + sp.ox, t.y * 16 + sp.oy), Color(1, 1, 1, 0.7))

## A picture stretched to fill r with its border kept at its real size (corners as they are, edges and middle tiled
## by stretching), so a small rug can cover a whole dining set.
func _nine(tex: Texture2D, r: Rect2, b: int) -> void:
	var w := tex.get_width(); var h := tex.get_height()
	var xs := [0, b, w - b, w]; var ys := [0, b, h - b, h]
	var dx := [r.position.x, r.position.x + b, r.end.x - b, r.end.x]
	var dy := [r.position.y, r.position.y + b, r.end.y - b, r.end.y]
	for j in 3:
		for i in 3:
			var src := Rect2(xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j])
			var dst := Rect2(dx[i], dy[j], dx[i + 1] - dx[i], dy[j + 1] - dy[j])
			if dst.size.x > 0 and dst.size.y > 0: draw_texture_rect_region(tex, dst, src)

func _ground_edges(m: GameMap, t: String, x: int, y: int, pos: Vector2, season: String) -> void:
	for sd in EDGE_SIDES:
		if not m.in_bounds(x + sd[1], y + sd[2]): continue
		var nt := m.tile_at(x + sd[1], y + sd[2])
		var tex: Texture2D = null
		if t == "road" and nt in ["pave", "grass", "sand"]:
			if StreetLook.enabled and m.outdoor: continue      # Dec 12, 19:45: StreetLook draws the curbs now
			tex = Art.override("tiles/road_edge_%s.png" % sd[0])
		elif (t == "dirt" or t == "sand") and nt == "grass":
			tex = null      # Dec 12, 17:22: dirt and sand edges are drawn whole by Art.dirt_tile now
		if tex != null:
			draw_texture(tex, pos)

## Dec 7: a tuft of tall grass, leaning with the breeze and shivering when someone brushes through (TallGrass.sway).
## The picture is sheared about its base, so the roots stay put and the tips move.
func _draw_tall_grass(o: Dictionary, e: Dictionary) -> void:
	var tex: Texture2D = Art.override("objects/tall_grass_%s_%d.png" % [str(e.season), int(o.get("v", 0)) % 4])
	if tex == null: return
	var bx := int(o.x) * 16
	var by := int(o.y) * 16 + 16
	var sk: float = TallGrass.sway(int(o.x), int(o.y), anim_t) if Game.settings.get("effects", true) else 0.0
	draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-sk, 1), Vector2(bx + 8, by + 1)))
	draw_texture(tex, Vector2(-tex.get_width() / 2, -tex.get_height()))
	draw_set_transform_matrix(Transform2D.IDENTITY)

## Dec 7 (Daniel: "white water at the bottom where the falling water meets the body of water"): where a waterfall
## lands (its foam tiles, Terrain and DeepMine), churning white water, droplets thrown up and a soft mist.
var _foam_at := {}      # map id -> foam tile positions (found once per map)
func _fall_spray(m: GameMap, x0: int, y0: int, x1: int, y1: int) -> void:
	var mk := m.get_instance_id()
	if not _foam_at.has(mk):
		if _foam_at.size() > 40: _foam_at.clear()
		var fl := []
		for k in m.tov:
			for pth in m.tov[k]:
				if str(pth).begins_with("terrain/fall_foam_"):
					var parts: PackedStringArray = str(k).split(",")
					fl.append(Vector2i(int(parts[0]), int(parts[1])))
		_foam_at[mk] = fl
	var t := anim_t
	for f in _foam_at[mk]:
		if f.x < x0 - 1 or f.x > x1 + 1 or f.y < y0 - 2 or f.y > y1 + 2: continue
		var base := Vector2(f.x * 16, f.y * 16)
		# mist: a soft pale band over where the fall lands, breathing a little
		var mist := 0.16 + sin(t * 1.7 + f.x) * 0.04
		draw_rect(Rect2(base + Vector2(-2, -10), Vector2(20, 14)), Color(1, 1, 1, mist * 0.6))
		draw_rect(Rect2(base + Vector2(0, -4), Vector2(16, 10)), Color(1, 1, 1, mist))
		if not Game.settings.get("effects", true): continue
		# churning white water along the foot of the fall
		for i in 7:
			var h := Art.hash2(f.x * 7 + i, f.y, 41)
			var ph := fmod(t * (1.6 + h) + h * 6.0, 1.0)
			var px := base.x + 1 + int(h * 14)
			var py := base.y + 2 + int(ph * 6)
			var a := 0.9 * (1.0 - ph)
			draw_rect(Rect2(Vector2(px, py), Vector2(2 if h > 0.5 else 1, 1)), Color(1, 1, 1, a))
		# droplets thrown up and falling back
		for i in 3:
			var h2 := Art.hash2(f.x * 13 + i, f.y, 43)
			var ph2 := fmod(t * (0.9 + h2 * 0.6) + h2 * 4.0, 1.0)
			var lift := sin(ph2 * PI) * (6.0 + h2 * 5.0)
			draw_rect(Rect2(Vector2(base.x + 2 + int(h2 * 12) + int(ph2 * 3), base.y + 1 - lift), Vector2(1, 1)), Color(0.92, 0.97, 1.0, 0.85 * (1.0 - ph2 * 0.5)))

## Dec 7: the kids' ball, in an arc between the two throwing it, with its shadow on the ground.
func _draw_play_ball(g: Dictionary) -> void:
	var bl: Dictionary = g.ball
	if bl.is_empty(): return
	var a: Vector2 = g.kids[int(bl.from)].pos
	var b: Vector2 = g.kids[int(bl.to)].pos
	var u: float = clampf(float(bl.u), 0.0, 1.0)
	var ground: Vector2 = a.lerp(b, u)
	var p: Vector2 = ground + Vector2(0, -10.0 - sin(u * PI) * 16.0)
	draw_circle(ground + Vector2(0, -1), 2.0, Color(0, 0, 0, 0.25))
	if Game.season() == "winter":      # Dec 13: in winter the ball game is a snowball fight
		draw_circle(p.round(), 2.0, Color("#eef3fa"))
		draw_rect(Rect2(p.round() + Vector2(0, 0), Vector2(1, 1)), Color("#c4d2e2"))
		if u > 0.95: draw_rect(Rect2(b + Vector2(-2, -14), Vector2(4, 2)), Color("#f2f6fc"))
		return
	draw_circle(p.round(), 2.0, Color("#3a72c8"))
	draw_rect(Rect2(p.round() + Vector2(-1, -1), Vector2(1, 1)), Color("#cfe2ff"))

## ---------------------------------------------------------------- seeing yourself behind things (Dec 7)
## Daniel: "if its because you'll lose visual of the player character ... temporarily making the obstacle see
## through". A building you walk behind gets a round hole in its roof around you that opens out over a moment
## (and closes again after), like LimeZu's zoo huts; a tall tree or post you're behind fades.
const CUT_R := 30.0
const CUT_SOFT := 12.0  # px of soft edge just inside the rim (Dec 12)
const CUT_BANDS := 6
var _cuts := {}         # building -> the hole's radius now

## Is the player standing behind something drawn in this rectangle, whose base is at base_y?
func _behind(r: Rect2, base_y: float, m: GameMap) -> bool:
	if Game.screen != "game" or Game.map != m or Game.state.is_empty(): return false
	var pp: Vector2 = Game.player.pos
	return pp.y < base_y - 2 and r.grow(-2).intersects(Rect2(pp + Vector2(-5, -24), Vector2(10, 22)))

func _see_through(r: Rect2, base_y: float, m: GameMap) -> Color:
	if r.size.y < 34 or r.size.x < 20: return Color.WHITE
	return Color(1, 1, 1, 0.45) if _behind(r, base_y, m) else Color.WHITE

func _draw_building(st: Dictionary, bt: Texture2D, at: Vector2, m: GameMap) -> void:
	var key := "%s|%d|%d" % [m.id, int(st.x), int(st.y)]
	var size := bt.get_size()
	var base_y: float = (st.y + st.h) * 16
	var want := CUT_R if _behind(Rect2(at, size), base_y - (int(st.h) - GameMap.back_rows(st)) * 16 + 16, m) else 0.0
	var r: float = move_toward(float(_cuts.get(key, 0.0)), want, get_process_delta_time() * CUT_R * 5.0)
	if r <= 0.5:
		_cuts.erase(key)
		draw_texture(bt, at)
		return
	_cuts[key] = r
	var c: Vector2 = (Game.player.pos + Vector2(0, -12) - at).round()
	var y0 := clampi(int(c.y - r), 0, int(size.y)); var y1 := clampi(int(c.y + r) + 1, 0, int(size.y))
	if y0 > 0: draw_texture_rect_region(bt, Rect2(at, Vector2(size.x, y0)), Rect2(0, 0, size.x, y0))
	if y1 < int(size.y): draw_texture_rect_region(bt, Rect2(at + Vector2(0, y1), Vector2(size.x, size.y - y1)), Rect2(0, y1, size.x, size.y - y1))
	# the rows the hole crosses, two pixels at a time: what's left and right of it
	var yy := y0
	while yy < y1:
		var hgt := mini(2, y1 - yy)
		var dy: float = float(yy) + hgt * 0.5 - c.y
		var half: float = sqrt(maxf(0.0, r * r - dy * dy))
		var lx := clampf(round(c.x - half), 0, size.x); var rx := clampf(round(c.x + half), 0, size.x)
		if lx > 0: draw_texture_rect_region(bt, Rect2(at + Vector2(0, yy), Vector2(lx, hgt)), Rect2(0, yy, lx, hgt))
		if rx < size.x: draw_texture_rect_region(bt, Rect2(at + Vector2(rx, yy), Vector2(size.x - rx, hgt)), Rect2(rx, yy, size.x - rx, hgt))
		# Dec 12 (Daniel: "yes to softening the circle"): rings just inside the rim, fading from nearly solid at
		# the rim to clear, so the hole reads like the soft fade on trees and cars instead of a hard cut.
		var soft: float = minf(CUT_SOFT, r * 0.6)
		var outer_half := half
		for k in CUT_BANDS:
			var rin: float = r - soft * float(k + 1) / CUT_BANDS
			var ih: float = sqrt(maxf(0.0, rin * rin - dy * dy)) if absf(dy) < rin else 0.0
			var col := Color(1, 1, 1, 0.85 * (1.0 - (float(k) + 0.5) / CUT_BANDS))
			var l0 := clampf(round(c.x - outer_half), 0, size.x); var l1 := clampf(round(c.x - ih), 0, size.x)
			if l1 > l0: draw_texture_rect_region(bt, Rect2(at + Vector2(l0, yy), Vector2(l1 - l0, hgt)), Rect2(l0, yy, l1 - l0, hgt), col)
			var r0 := clampf(round(c.x + ih), 0, size.x); var r1 := clampf(round(c.x + outer_half), 0, size.x)
			if r1 > r0 and r0 >= l1: draw_texture_rect_region(bt, Rect2(at + Vector2(r0, yy), Vector2(r1 - r0, hgt)), Rect2(r0, yy, r1 - r0, hgt), col)
			outer_half = ih
			if ih <= 0.0: break
		yy += hgt
