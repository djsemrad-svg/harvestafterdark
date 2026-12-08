class_name Gore
extends RefCounted
## Dec 8 (Daniel: "do them", after the decay pilot): what fighting does to the infected and what they leave behind.
## - Hits: blood sprays in the stage's colour (red when fresh, brown when rotten); gun and blade hits leave bullet and
##   stab wounds that stay; a heavy blow can tear an arm off; arrows, bolts and harpoons stay stuck in the body.
## - Rot: flies circle rotting and far-gone infected; far-gone ones give off faint green stink; badly hurt ones leave
##   drops of blood on the ground as they walk.
## - Bodies: a downed infected leaves its body and a pool of blood for about a minute, then they fade.
## - Night: their eyes glow through the dark (drawn on the overlay above the darkness).
## Nothing here is saved; bodies and drops belong to the map you're on and go when you leave it. Gore setting:
## Full shows everything, Mild leaves out blood, wounds, torn-off arms and blood pools, Off is the old look.

const BODY_SECS := 60.0
const BODY_FADE := 6.0
const BODY_CAP := 30
const DROP_SECS := 25.0
const DROP_CAP := 300
const FLY := Color("#1c1a1e")
const STINK := Color(0.62, 0.72, 0.35, 0.35)
static var bodies: Array = []
static var drops: Array = []
static var map_id := ""
static var _eyes := {}
static var last_tear := false      # for tests

static func level() -> String:
	return ZombieDecay.gore()

static func _stage(e: Dictionary) -> int:
	return clampi(int(e.get("look", {}).get("rot", 1)), 0, 3)

## Blood colour for this infected (people bleed red; Gore off or Mild: the old grey-green burst).
static func blood(e: Dictionary, dark := false) -> Color:
	if level() != "full": return Color("#7a8a70")
	var d: Dictionary = Data.enemies.get(e.get("type", ""), {})
	if d.get("human", false): return Color("#8a2420") if not dark else Color("#5a1816")
	return Color(str(ZombieDecay.BLOOD[_stage(e)][1 if dark else 0]))

static func _reset_if_new_map() -> void:
	var id: String = Game.map.id if Game.map != null else ""
	if id != map_id:
		map_id = id
		bodies.clear()
		drops.clear()

## A hit landed on an infected (Combat.damage). amt: damage done; opts as Combat.damage got them.
static func on_hit(e: Dictionary, amt: float, opts: Dictionary) -> void:
	if amt <= 0 or level() == "off": return
	var d: Dictionary = Data.enemies.get(e.type, {})
	if d.get("nest", false): return
	var info: Dictionary = opts.get("info", {})
	var dirv: Vector2 = info.get("dir", Vector2.ZERO)
	var at: Vector2 = e.pos + Vector2(0, -14)
	if level() == "full" and Game.settings.get("effects", true):
		for i in 3 + mini(4, int(amt / 15.0)):
			var v := Vector2(randf_range(-40, 40), randf_range(-60, -10)) + dirv * randf_range(30, 70)
			Game.particles.append({"pos": at + Vector2(randf_range(-2, 2), randf_range(-3, 3)), "vel": v, "t": randf_range(0.25, 0.5),
				"color": blood(e, i % 3 == 0), "g": 260.0})
	var lk: Dictionary = e.get("look", {})
	if not lk.has("rot") or level() != "full": return
	var wd: Dictionary = info.get("wd", {})
	var melee: bool = info.get("melee", false)
	var w: Array = lk.get("wounds", [])
	var added := false
	if not wd.is_empty():
		var wt := str(wd.get("type", ""))
		if ((melee and wt in ["Blade", "Axe", "Polearm"]) or wt == "Thrown") and not w.has("stab") and randf() < 0.5:
			w.append("stab"); added = true
		elif not melee and wt in ["Pistol", "Revolver", "Rifle", "SMG", "Shotgun", "Sniper"]:
			if not w.has("gunshot"): w.append("gunshot"); added = true
			elif not w.has("gunshot2") and randf() < 0.6: w.append("gunshot2"); added = true
		if not w.has("shirt_blood") and randf() < 0.35:
			w.append("shirt_blood"); added = true
	# a heavy blow can tear an arm off
	last_tear = false
	var heavy: bool = (melee and str(wd.get("type", "")) in ["Heavy", "Blunt"]) or (melee and opts.get("crit", false)) or amt >= 0.4 * float(e.get("max_hp", 50.0))
	if heavy and randf() < float(ZombieDecay.TEAR[_stage(e)]):
		var free: Array = ["no_arm_r", "no_arm_l"].filter(func(k): return not w.has(k))
		if free.size() == 2:      # never both: an armless one would just look odd
			var k: String = free[randi() % free.size()]
			w.append(k); added = true
			last_tear = true
			if Game.settings.get("effects", true):
				var skin := Color(str(lk.get("skin", "#8fa58a")))
				for i in 3:
					Game.particles.append({"pos": at + Vector2(0, 2), "vel": Vector2(randf_range(-55, 55), randf_range(-90, -50)) + dirv * 40.0,
						"t": 0.6, "color": skin if i < 2 else blood(e, true), "g": 300.0, "size": 1.4})
	if added: lk.wounds = w.duplicate()      # a new array, so the picture is redrawn

## An arrow, bolt or harpoon hit and stayed in (Combat._projectile_hit). At most three show.
static func stick(e: Dictionary, kind: String) -> void:
	if level() == "off" or not Game.enemies.has(e): return
	var lk: Dictionary = e.get("look", {})
	if not lk.has("rot"): return
	var s: Array = lk.get("stuck", []).duplicate()
	if s.size() >= 3: return
	s.append("bolt" if kind == "bolt" else "arrow")
	lk.stuck = s

## An infected went down for good (World.kill_enemy): leave its body and a pool of blood.
static func on_kill(e: Dictionary) -> void:
	if level() == "off": return
	var d: Dictionary = Data.enemies.get(e.type, {})
	if d.get("nest", false) or d.get("human", false) or not e.has("look"): return
	_reset_if_new_map()
	var l2: Dictionary = e.look.duplicate(true)
	if not l2.get("crawl", false): l2.lying = true
	bodies.append({"pos": e.pos, "look": l2, "dir": "left" if str(e.get("dir", "down")) == "left" else "right", "t": BODY_SECS, "age": 0.0,
		"pool": blood(e, true), "big": float(l2.get("scale", 1.0))})
	while bodies.size() > BODY_CAP: bodies.pop_front()

## Ages bodies and drops and drips new drops from badly hurt infected as they walk.
static func tick(dt: float) -> void:
	if Game.map == null: return
	_reset_if_new_map()
	if level() == "off":
		bodies.clear(); drops.clear()
		return
	if level() == "full" and dt > 0:
		for en in Game.enemies:
			if not en.has("look") or Data.enemies.get(en.type, {}).get("nest", false) or en.state in ["down", "asleep"]: continue
			# badly hurt ones drip; some always leave a trail (Dec 8, Daniel) - only while they're moving
			var hurt: bool = float(en.hp) <= float(en.get("max_hp", 1.0)) * 0.6
			var trail: bool = en.look.get("trail", false)
			if not (hurt or trail) or not en.get("moving_now", false): continue
			en.drip_t = float(en.get("drip_t", randf() * 0.5)) - dt
			if float(en.drip_t) <= 0.0:
				en.drip_t = randf_range(0.35, 0.8) if hurt else randf_range(0.5, 1.1)
				drops.append({"pos": en.pos + Vector2(randf_range(-3, 3), randf_range(-2, 1)), "t": DROP_SECS, "c": blood(en, randf() < 0.5), "s": 1 + (1 if randf() < 0.55 else 0)})
		while drops.size() > DROP_CAP: drops.pop_front()
	for i in range(drops.size() - 1, -1, -1):
		drops[i].t = float(drops[i].t) - dt
		if float(drops[i].t) <= 0: drops.remove_at(i)
	for i in range(bodies.size() - 1, -1, -1):
		bodies[i].t = float(bodies[i].t) - dt
		bodies[i].age = float(bodies[i].age) + dt
		if float(bodies[i].t) <= 0: bodies.remove_at(i)

## Ground layer (WorldView._draw, under everyone): pools, bodies and drops.
static func draw_ground(v: Node2D, dt: float) -> void:
	if Game.screen != "game" or Game.map == null: return
	tick(dt)
	if level() == "off": return
	var full := level() == "full"
	for dr in drops:
		var a := clampf(float(dr.t) / 5.0, 0.0, 1.0) * 0.85
		v.draw_rect(Rect2((dr.pos as Vector2).round(), Vector2(int(dr.s), 1)), Color(dr.c, a))
	for b in bodies:
		var a := clampf(float(b.t) / BODY_FADE, 0.0, 1.0)
		var p: Vector2 = b.pos
		if full:
			var k := clampf(float(b.age) / 1.6, 0.0, 1.0)
			var sz := Vector2(5.0 + 14.0 * k, 2.5 + 5.0 * k) * float(b.big)
			v._ellipse(p + Vector2(2, -1), sz, Color(b.pool, 0.8 * a))
			v._ellipse(p + Vector2(0, -1), sz * 0.6, Color(Color(b.pool).darkened(0.3), 0.7 * a))
		var ct: Texture2D = Art.get_char(b.look, b.dir, 0)
		v.draw_texture(ct, (p - Vector2(ct.get_width() / 2, ct.get_height() - 1)).round(), Color(0.85, 0.85, 0.85, a))

## Over one infected as it's drawn (WorldView._draw_enemy): flies and stink.
static func draw_enemy_fx(v: Node2D, en: Dictionary, h: float) -> void:
	if level() == "off": return
	var lk: Dictionary = en.get("look", {})
	var st: int = int(lk.get("rot", -1))
	if st < 2: return
	var seed: int = int(lk.get("dseed", 0))
	var t: float = v.anim_t
	var head: Vector2 = en.pos + Vector2(0, -h + 6)
	if st == 3 or seed % 2 == 0:
		for i in (3 if st == 3 else 2):
			var sp := 5.0 + i * 1.7 + float(seed % 5) * 0.3
			var ang := t * sp + i * 2.1 + seed
			var p := head + Vector2(cos(ang) * (5 + i * 1.5), sin(ang * 1.3) * 3.5 - 2 + sin(t * 23.0 + i) * 0.6)
			v.draw_rect(Rect2(p.round(), Vector2.ONE), FLY)
	if st == 3:
		var ph := fmod(t * 0.7 + float(seed % 7) * 0.13, 1.0)
		if ph < 0.6:
			for k in 3:
				var y := -ph * 14.0 - k * 3.0
				var x := sin((ph * 6.0 + k) * 2.0) * 1.5 + (seed % 5) - 2
				var a := (1.0 - ph / 0.6) * (0.9 - k * 0.25)
				v.draw_rect(Rect2((head + Vector2(x, y - 2)).round(), Vector2.ONE), Color(STINK, STINK.a * a))

## Eyes glowing through the dark (WorldView.draw_overlay, above the darkness). dark: how dark it is, 0 to 1.
static func draw_eyes(ci: CanvasItem, dark: float) -> void:
	if dark < 0.25 or Game.screen != "game" or Game.map == null: return
	var a := clampf((dark - 0.2) / 0.3, 0.0, 1.0)
	for en in Game.enemies:
		var d: Dictionary = Data.enemies.get(en.type, {})
		if d.get("nest", false) or d.get("human", false) or en.state in ["down", "asleep"] or not en.has("look"): continue
		if d.get("ai", "") == "stalker" and en.state == "wander" and en.pos.distance_to(Game.player.pos) > 40.0: continue
		var lk: Dictionary = en.look
		var info: Array = eye_pixels(lk, en.dir, int(en.frame))
		if info.is_empty(): continue
		var sz: Vector2i = info[0]
		var org: Vector2 = (en.pos - Vector2(sz.x / 2, sz.y - 1)).round()
		var col := Color(str(lk.get("eyes", "#d8e070")))
		for o in info[1]:
			ci.draw_rect(Rect2(org + Vector2(o) - Vector2(2, 2), Vector2(5, 5)), Color(col, 0.08 * a))
			ci.draw_rect(Rect2(org + Vector2(o) - Vector2(1, 1), Vector2(3, 3)), Color(col, 0.28 * a))
			ci.draw_rect(Rect2(org + Vector2(o), Vector2.ONE), Color(col.lightened(0.35), a))

## Where the glowing eye pixels are in this picture: [size, [offsets]], worked out once per look, facing and frame.
static func eye_pixels(lk: Dictionary, dir: String, frame: int) -> Array:
	var key := "%s|%s|%d" % [Art.look_key(lk), dir, Art.char_frame(lk, frame, "walk")]
	if _eyes.has(key): return _eyes[key]
	if _eyes.size() > 3000: _eyes.clear()
	var im: Image = Art.char_image(lk, dir, Art.char_frame(lk, frame, "walk"))
	var col := Color(str(lk.get("eyes", "#d8e070")))
	var offs: Array = []
	if im != null:
		for y in im.get_height():
			for x in im.get_width():
				var c := im.get_pixel(x, y)
				if c.a > 0.5 and absf(c.r - col.r) + absf(c.g - col.g) + absf(c.b - col.b) < 0.35 and c.get_luminance() > 0.35:
					offs.append(Vector2i(x, y))
	var out: Array = [] if offs.is_empty() or offs.size() > 6 else [Vector2i(im.get_width(), im.get_height()), offs]
	_eyes[key] = out
	return out
