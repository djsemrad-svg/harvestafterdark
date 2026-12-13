class_name Winter
extends RefCounted
## Winter (Dec 13, Daniel: "I love winter, from minnesota ... these types of games treat winter as the 'off season'";
## he picked all six of my winter ideas). Frozen ponds and the deep-cold infected live in Climate; snow on things and
## icicles in Art. Here:
##   holidays: from the first of winter to the last, LimeZu's Christmas tree with twinkling lights on the town square,
##     a tree with a present under it in the farmhouse, wreaths on every door in town and on the farmhouse. Objects
##     are marked "holiday" and put up or taken down each load and morning (`setup`). (Dec 13, 10:20: the presents
##     outside and the strings of bulbs between the street lamps came down at Daniel's word.)
##   northern lights: on clear winter nights (and the end of autumn), most nights up north, some in the middle of the
##     county, rarely by the sea: slow green and violet curtains over the sky (`draw_sky`).
##   snowballs: with an empty hand, use on open snow to pack three; throw them where you aim. They splat, make the
##     infected flinch, and the town's kids throw them at each other.
##   sledding: Hal sells a sled. Use it on the snow to push off the way you face (or aim); steer as you glide, the
##     steps and trails down a rise send you faster, and anything solid stops you.

const SNOWBALLS := 3
const SLED_PUSH := 150.0
const SLED_STEER := 150.0

static func on() -> bool:
	return not Game.state.is_empty() and Game.season() == "winter" and not Game.sandbox_on()

static func register(d) -> void:
	d.def_item("snowball", {"name": "Snowball", "cat": "junk", "price": 0, "stack": 30, "snowball": true,
		"desc": "Packed snow. Throw it where you aim. With an empty hand, use on open snow to pack more.", "icon": {"s": "dish", "c": "#eef3fa"}})
	d.def_item("sled", {"name": "Wooden Sled", "cat": "farm_supply", "price": 350, "stack": 1, "sled": true,
		"desc": "Hal's own, from when he was a kid. Use it on the snow to push off; steer as you go. Steps and trails down a slope send you flying."})
	d.shops.general.stock.append({"id": "sled", "price": 350})
	d.obj_defs["holiday_tree"] = {"solid": true, "fixture": true, "unbreakable": true, "light": 46, "name": "Christmas tree",
		"text": "Strung with every bulb the town could find that still lights."}
	d.obj_defs["ridge_turbine"] = {"solid": true, "fixture": true, "unbreakable": true, "name": "Wind turbine",
		"text": "One of the Ridge turbines. Jo keeps them turning; their line runs down the path to Brightwater. It's why the town still has lights."}
	d.obj_defs["power_pole"] = {"solid": true, "fixture": true, "unbreakable": true, "name": "Power pole",
		"text": "The line from the turbines, strung on poles the town dragged up here from Mill Road."}
	d.obj_defs["holiday_gift"] = {"solid": true, "fixture": true, "unbreakable": true, "name": "Present",
		"text": "Wrapped in an old map. Your name's on the tag, in Hal's handwriting."}

# ---------------------------------------------------------------- decorations
const HOUSE_TREE := [Vector2i(4, 5), Vector2i(9, 6), Vector2i(9, 8), Vector2i(9, 8)]

static func setup(maps: Dictionary) -> void:
	for id in ["town", "house", "homestead"]:
		var m: GameMap = maps.get(id)
		if m == null: continue
		for kk in m.objects.keys():
			var o = m.objects.get(kk)
			if o != null and o.get("holiday", false): m.remove_obj(int(o.x), int(o.y))
	if not on(): return
	var t: GameMap = maps.get("town")
	if t != null:
		var c := Vector2i(t.w / 2 + 8, t.h / 2 - 8)
		for kk in t.objects:
			if t.objects[kk].type == "fountain": c = Vector2i(int(t.objects[kk].x) + 1, int(t.objects[kk].y) + 1)
		for off in [Vector2i(0, -6), Vector2i(-13, -1), Vector2i(12, -1), Vector2i(0, 9), Vector2i(-6, -7), Vector2i(6, -7)]:
			var at: Vector2i = c + off
			if _free(t, at.x, at.y, 2):
				t.add_obj(at.x, at.y, "holiday_tree", {"w": 2, "holiday": true})
				break
	var h: GameMap = maps.get("house")
	if h != null:
		var spot: Vector2i = HOUSE_TREE[clampi(Game.house_level(), 0, 3)]
		if _free(h, spot.x, spot.y, 2):
			h.add_obj(spot.x, spot.y, "holiday_tree", {"w": 2, "holiday": true})
			if _free(h, spot.x - 1, spot.y, 1): h.add_obj(spot.x - 1, spot.y, "holiday_gift", {"holiday": true})      # a present under it

static func _free(m: GameMap, x: int, y: int, w: int) -> bool:
	for dx in w:
		if not m.tile_free(x + dx, y) or m.is_ramp(x + dx, y): return false
		if m.tile_free(x + dx, y + 1) == false and m.in_bounds(x + dx, y + 1) and m.get_obj(x + dx, y + 1) == null and m.is_solid(x + dx, y + 1): return false
	for w2 in m.warps:
		if absi(x - int(w2.x)) <= 2 and absi(y - int(w2.y)) <= 2: return false
	return true

## Drawn above the night: the wreaths on the doors in town and on the farm. (Dec 13: the strings of bulbs between
## the street lamps were taken down; Daniel didn't like wires on the lamps.)
static func draw_over(ci: CanvasItem, m: GameMap, t: float, dark: float) -> void:
	if not on() or m == null or not m.outdoor: return
	var wr: Texture2D = Art.override("decor/holiday_wreath.png")
	if wr == null: return
	for st in m.structures:
		if not st.has("door_x") or not st.has("warp"): continue
		if m.id != "town" and m.id != "homestead": continue
		ci.draw_texture(wr, Vector2(int(st.door_x) * 16 + 8 - wr.get_width() / 2, int(st.door_y) * 16 - 18), Color(1, 1, 1, 1.0 - dark * 0.35))

# ---------------------------------------------------------------- the northern lights
static func aurora_night(m: GameMap) -> float:
	if Game.state.is_empty() or m == null or not m.outdoor: return 0.0
	var season := Game.season()
	if not (season == "winter" or (season == "autumn" and Game.day_of_season() >= 20)): return 0.0
	if not str(Game.state.get("weather", "sun")) in ["sun", "clear", "cloudy", "wind"]: return 0.0
	var t := int(Game.state.get("time", 720))
	if t < 1230 and t >= 300: return 0.0
	var chance := 0.75 if Climate.north(m) else (0.12 if Climate.south(m) else 0.4)
	var night_id := int(Game.state.day) - (1 if t < 300 else 0)
	if Art.hash2(night_id, 7, 909) >= chance: return 0.0
	var fade := clampf((t - 1230) / 60.0, 0.0, 1.0) if t >= 1230 else clampf((300 - t) / 60.0, 0.0, 1.0)
	return fade * (1.0 if Climate.north(m) else 0.7)

static var _ramp: ImageTexture = null
static func draw_sky(ci: CanvasItem, cam: Vector2, vs: Vector2, t: float, k: float) -> void:
	if k <= 0.01: return
	if _ramp == null:
		var im := Image.create(1, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			var u := y / 63.0      # top of a curtain (violet, faint) to its foot (bright green)
			var c := Color("#8a5ae0").lerp(Color("#56f0a8"), clampf(u * 1.4 - 0.2, 0.0, 1.0))
			im.set_pixel(0, y, Color(c, clampf(u * 1.2, 0.0, 1.0) * (1.0 - maxf(0.0, u - 0.85) * 5.0)))
		_ramp = ImageTexture.create_from_image(im)
	ci.draw_rect(Rect2(cam, vs), Color(0.25, 0.9, 0.6, 0.035 * k))      # a faint green cast over the snow
	for band in 3:
		var base := vs.y * (0.12 + band * 0.16)
		var x := 0.0
		while x < vs.x:
			var w := 3.0
			var sway := sin(x * 0.012 + t * (0.11 + band * 0.04) + band * 2.1) * 22.0 + sin(x * 0.031 - t * 0.23 + band) * 9.0
			var h := 58.0 + sin(x * 0.02 + t * 0.17 + band * 1.3) * 22.0
			var ray := 0.55 + 0.75 * Art.hash2(int(x / 3.0) + int(t * 1.5) * 0 , band, 911) * (0.7 + 0.3 * sin(t * 2.0 + x * 0.3))      # vertical rays that shimmer
			var a := (0.2 + 0.1 * sin(x * 0.05 + t * 0.6 + band * 3.0)) * k * (1.0 - band * 0.22) * ray
			ci.draw_texture_rect(_ramp, Rect2(cam + Vector2(x, base + sway - h), Vector2(w, h)), false, Color(1, 1, 1, maxf(0.0, a)))
			x += w

# ---------------------------------------------------------------- snowballs
## Empty hand, outdoors in winter, facing open snow-covered ground: pack three snowballs.
static func pack(w, tile: Vector2i) -> bool:
	var m: GameMap = Game.map
	if not on() or m == null or not m.outdoor: return false
	if not str(m.tile_at(tile.x, tile.y)) in ["grass", "dirt", "sand", "road", "pave"] or m.get_obj(tile.x, tile.y) != null or m.soil.has(GameMap.k(tile.x, tile.y)): return false
	if not Game.can_fit("snowball", SNOWBALLS):
		Game.toast("No room in your pack for snowballs.", "", "warn")
		return true
	Game.add_item("snowball", SNOWBALLS)
	Sfx.step("snow", false)
	w.burst(Vector2(tile.x * 16 + 8, tile.y * 16 + 10), Color("#eef3fa"), 5)
	return true

static func throw(w, from_mouse: bool) -> void:
	var p: Dictionary = Game.player
	if not Game.remove_item("snowball", 1): return
	var d: Vector2 = w.cb.aim(from_mouse)
	if d == Vector2.ZERO: d = Vector2.DOWN
	Game.projectiles.append({"pos": p.pos + Vector2(0, -12), "vel": d.normalized() * 210.0, "life": 0.7, "owner": "player",
		"snowball": true, "dmg": 0.0, "pierce": 0, "kind": "snowball"})
	Sfx.play("throw")

## One frame of a flying snowball. True when it's done (hit something or ran out of throw).
static func snowball_step(pr: Dictionary) -> bool:
	var m: GameMap = Game.map
	var hit := false
	for f in Townsfolk.folk:
		if f.pos.distance_to(pr.pos + Vector2(0, 10)) < 9.0:
			Game.emote(f, "music" if f.get("look", {}).get("child", false) else "angry", 1.6)
			hit = true
			break
	if not hit:
		for e in Game.enemies:
			if (e.pos - Vector2(0, 10)).distance_to(pr.pos) < 9.0:
				_flinch(e)
				hit = true
				break
	var tx := int(floor(pr.pos.x / 16)); var ty := int(floor(pr.pos.y / 16))
	if not hit and (pr.life <= 0 or not m.in_bounds(tx, ty) or (m.is_solid(tx, ty) and not Climate.is_ice(m, tx, ty))): hit = true
	if hit:
		for i in 7:
			Game.particles.append({"pos": pr.pos + Vector2(randf_range(-2, 2), randf_range(-2, 2)), "vel": Vector2(randf_range(-40, 40), randf_range(-50, 10)),
				"t": randf_range(0.25, 0.5), "color": Color("#f2f6fc") if i % 2 == 0 else Color("#cfdcea"), "g": 160.0})
	return hit

static func _flinch(e: Dictionary) -> void:
	e.state = "stun"
	e.t = maxf(float(e.get("t", 0.0)), 0.45)
	e.vel = Vector2.ZERO

# ---------------------------------------------------------------- sledding
static func start_sled(w, from_mouse: bool) -> void:
	var p: Dictionary = Game.player
	var m: GameMap = Game.map
	if not on() or m == null or not m.outdoor:
		Game.toast("A sled wants snow under it.", "sled", "warn")
		return
	var d: Vector2 = w.cb.aim(from_mouse)
	if d == Vector2.ZERO: d = Vector2.DOWN
	p.sled = {"vel": d.normalized() * SLED_PUSH, "map": m.id}
	Game.state.energy = maxf(0.0, float(Game.state.energy) - 1.0)

## While sledding, this moves you instead of walking. False once you've stopped.
static func sled_step(w, p: Dictionary, dt: float) -> bool:
	var s: Dictionary = p.sled
	var m: GameMap = Game.map
	if not on() or m == null or not m.outdoor or m.id != str(s.map) or p.get("hurt_t", 9.0) < 0.1:
		p.erase("sled")
		return false
	var inp: Vector2 = Keys.move_dir() + w.test_input
	var v: Vector2 = s.vel
	if inp != Vector2.ZERO: v += inp.normalized() * SLED_STEER * dt
	var pt := Vector2i(int(p.pos.x / 16), int(p.pos.y / 16))
	var downhill: bool = m.is_ramp(pt.x, pt.y) and v.y > 0
	if downhill: v += Vector2(0, 260.0) * dt      # off the steps or a trail: whee
	var rough: bool = str(m.tile_at(pt.x, pt.y)) in ["road", "pave"] or TallGrass.is_grass(m, pt.x, pt.y)
	v *= 1.0 - (1.6 if rough else 0.42) * dt
	if v.length() > 230.0: v = v.normalized() * 230.0
	var before: Vector2 = p.pos
	w.move_entity(p, v * dt, 5, 6)
	var moved: float = p.pos.distance_to(before)
	if moved < v.length() * dt * 0.4 and v.length() > 40.0:      # ran into something
		Game.toast("Oof.", "sled")
		p.erase("sled")
		return false
	s.vel = v
	if absf(v.x) > absf(v.y): p.dir = "right" if v.x > 0 else "left"
	else: p.dir = "down" if v.y > 0 else "up"
	if v.length() < 12.0:
		p.erase("sled")
		return false
	return true

static var _sled_tex: ImageTexture = null
## A plain wooden sled: slatted deck, red curled runners (drawn; LimeZu has none)
static func sled_texture() -> Texture2D:
	if _sled_tex == null:
		var im := Image.create(18, 8, false, Image.FORMAT_RGBA8)
		for x in range(1, 16):
			for y in range(1, 5):
				im.set_pixel(x, y, Color("#b07a44") if y != 2 else Color("#8a5a30"))
		for x in range(1, 16): im.set_pixel(x, 0, Color("#3a2a1e")); im.set_pixel(x, 5, Color("#3a2a1e"))
		for y in range(1, 5): im.set_pixel(0, y, Color("#3a2a1e")); im.set_pixel(16, y, Color("#3a2a1e"))
		for x in range(1, 17): im.set_pixel(x, 6, Color("#c83a32")); im.set_pixel(x, 7, Color("#7a2420"))
		im.set_pixel(17, 5, Color("#c83a32")); im.set_pixel(17, 4, Color("#c83a32")); im.set_pixel(0, 6, Color("#7a2420"))
		_sled_tex = ImageTexture.create_from_image(im)
	return _sled_tex

# ---------------------------------------------------------------- power from the Ridge (Dec 13, 10:20)
## Daniel: "add some of those wind turbines to explain how the town has power". LimeZu's animated wind turbines stand
## on the open ground up on the Ridge (windy, north of town), turning as fast as the wind blows (WorldView), with a
## line of LimeZu power poles carrying the line toward the path down to Brightwater. Put back on every load (objects
## marked "ridge_power"), only where the ground is open and level.
const TURBINES := [Vector2i(3, 23), Vector2i(11, 23), Vector2i(27, 12), Vector2i(31, 16), Vector2i(7, 28)]
const POLES := [Vector2i(1, 25), Vector2i(6, 25), Vector2i(11, 25), Vector2i(16, 25)]

static func power(maps: Dictionary) -> void:
	var m: GameMap = maps.get("mountain")
	if m == null: return
	for kk in m.objects.keys():
		var o = m.objects.get(kk)
		if o != null and o.get("ridge_power", false): m.remove_obj(int(o.x), int(o.y))
	var made := 0
	for t in TURBINES:
		if made >= 3: break
		if not _open_ground(m, t.x - 1, t.y - 1, 4, 3): continue
		for y in range(t.y - 1, t.y + 3):
			for x in range(t.x - 2, t.x + 4):
				var o = m.get_obj(x, y)
				if o != null and (Terrain.NATURAL.has(str(o.type)) or str(o.type) == "tall_grass"): m.remove_obj(int(o.x), int(o.y))
		m.add_obj(t.x, t.y, "ridge_turbine", {"w": 2, "ridge_power": true})
		made += 1
	for p in POLES:
		if not _open_ground(m, p.x, p.y, 1, 1): continue
		var o = m.get_obj(p.x, p.y)
		if o != null: m.remove_obj(int(o.x), int(o.y))
		m.add_obj(p.x, p.y, "power_pole", {"ridge_power": true})

static func _open_ground(m: GameMap, x0: int, y0: int, w: int, h: int) -> bool:
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			if not m.in_bounds(x, y) or str(m.tile_at(x, y)) != "grass" or m.is_ramp(x, y) or m.level(x, y) != 0: return false
			var o = m.get_obj(x, y)
			if o != null and not (Terrain.NATURAL.has(str(o.type)) or str(o.type) == "tall_grass"): return false
			if m.solid_mask[y * m.w + x] == 1: return false
	for wp in m.warps:
		if absi(int(wp.x) - x0) <= 3 and absi(int(wp.y) - y0) <= 3: return false
	return true
