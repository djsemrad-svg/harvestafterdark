class_name Wildlife
extends RefCounted
## Small animals that come and go around you outdoors, just for life: birds flying over, pigeons and crows
## pecking that fly off when you come close, squirrels by the trees, rabbits that bolt, rats in the
## districts, butterflies by day and fireflies on summer nights. They do nothing else and aren't saved.
## Pictures: art/critters/<kind>_<frame>.png (flyer, pigeon, crow, squirrel, rabbit, rat, butterfly).
## Dec 6 (Modern Zoo): foxes (trotting at dusk and by night, curled up asleep by day), raccoons and skunks after
## dark, the odd badger, and beavers and otters by the water. They amble about and bolt when you come close.

const CAP := 7                 # at most this many at once
const VIEW := Vector2(260, 160) # half the area around the player they live in (a bit past the screen)
const SCARE := 44.0            # how close you can get before they run or fly

static var critters: Array = []
static var map_id := ""
static var spawn_t := 1.0
## Dec 8 (Daniel: the zoo animals "appear out of nowhere and it happens WAY too often"): the bigger animals have their
## own, much slower dice: a try every 35 to 70 seconds, 40% each (about one every two minutes or so), only one about
## at a time. They start off the screen (or asleep under a tree off the screen) and walk in; when they've had their
## time they walk off the screen again; nothing appears or vanishes where you can see it.
const BIG_EVERY := [35.0, 70.0]
const BIG_CHANCE := 0.4
const BIG_STAY := [20.0, 40.0]
static var big_t := 30.0
static var screen := Rect2()      # the part of the map on screen, set by WorldView every frame
static var big_spawns: Array = []      # for tests: where each big animal started

## Which animals turn up here and now, with weights.
static func table(m: GameMap) -> Dictionary:
	var season: String = Game.season()
	var tm := int(Game.state.time)
	var night := tm < 360 or tm >= 1200
	var rain: bool = str(Game.state.get("weather", "sun")) in ["rain", "storm"]
	var t := {}
	var dusk := tm >= 1080 and tm < 1260
	if night:
		if season == "summer" and not rain: t.firefly = 6
		if m.mood == "cold": t.rat = 2
		t.raccoon = 3 if (m.mood == "cold" or m.id == "town") else 1
		t.fox = 2
		if m.mood != "cold" and season != "winter": t.skunk = 2
		return t
	if m.mood == "cold":          # districts and other dangerous ground: scavengers
		t = {"crow": 4, "rat": 3, "flyer": 3}
	else:
		t = {"flyer": 4, "pigeon": 2, "squirrel": 3, "rabbit": 2}
		if season in ["spring", "summer"] and not rain: t.butterfly = 3
		if season == "winter": t.erase("squirrel"); t.crow = 2
	if dusk: t.fox = 2; t.skunk = 1
	elif m.mood != "cold": t.fox = 1      # by day a fox is asleep somewhere sheltered
	if m.id in ["riverlands", "mountain", "homestead", "hollow"] and season != "winter": t.badger = 1
	if _has_water(m) and season != "winter": t.beaver = 2; t.otter = 2
	Climate.critters(m, season, night, t)      # Dec 13: hares and ravens up north, frogs and gulls down south
	if rain:
		t.erase("flyer")
	return t

static var _water_maps := {}
static func _has_water(m: GameMap) -> bool:
	if not _water_maps.has(m.id):
		var found := false
		for y in range(0, m.h, 3):
			for x in range(0, m.w, 3):
				if str(m.tile_at(x, y)) == "water": found = true; break
			if found: break
		_water_maps[m.id] = found
	return _water_maps[m.id]

## Ground next to water (within 2 tiles), in view.
static func _shore_spot(m: GameMap, pp: Vector2) -> Vector2:
	for i in 40:
		var p := pp + Vector2(randf_range(-VIEW.x, VIEW.x) * 0.8, randf_range(-VIEW.y, VIEW.y) * 0.8)
		if p.distance_to(pp) < 90 or not _walkable(m, p) or m.objects.has(GameMap.k(int(p.x / 16), int(p.y / 16))): continue
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2)]:
			if str(m.tile_at(int(p.x / 16) + d.x, int(p.y / 16) + d.y)) == "water": return p
	return Vector2.ZERO

static func update(dt: float) -> void:
	var m: GameMap = Game.map
	if m == null or not m.outdoor or m.id.begins_with("mine"):
		critters = []
		map_id = ""
		return
	if m.id != map_id:
		critters = []
		map_id = m.id
		spawn_t = 1.0
		big_t = randf_range(20.0, 45.0)
	var pp: Vector2 = Game.player.pos
	spawn_t -= dt
	if spawn_t <= 0:
		spawn_t = randf_range(1.5, 4.0)
		if critters.size() < CAP:
			_spawn(m, pp)
	big_t -= dt
	if big_t <= 0:
		big_t = randf_range(BIG_EVERY[0], BIG_EVERY[1])
		if critters.filter(func(c): return AMBLE.has(c.kind)).is_empty() and randf() < BIG_CHANCE:
			_spawn_big(m, pp)
	for c in critters:
		c.t = float(c.t) + dt
		_move(m, c, pp, dt)
	critters = critters.filter(func(c): return not c.get("gone", false) and abs(c.pos.x - pp.x) < VIEW.x + 60 and abs(c.pos.y - pp.y) < VIEW.y + 60)

static func _pick(t: Dictionary) -> String:
	var total := 0.0
	for k in t: total += float(t[k])
	var r := randf() * total
	for k in t:
		r -= float(t[k])
		if r <= 0: return k
	return ""

static func _spawn(m: GameMap, pp: Vector2) -> void:
	var t := table(m)
	for k in AMBLE: t.erase(k)      # the bigger animals have their own, slower dice (_spawn_big)
	if t.is_empty(): return
	var kind := _pick(t)
	var c := {"kind": kind, "t": 0.0, "frame": 0, "vel": Vector2.ZERO, "state": "idle", "face": 1}
	match kind:
		"flyer":
			# across the screen from one side to the other, high up
			var left := randf() < 0.5
			c.pos = pp + Vector2(-VIEW.x if left else VIEW.x, randf_range(-VIEW.y, VIEW.y * 0.6))
			c.vel = Vector2((1 if left else -1) * randf_range(55, 85), randf_range(-12, 12))
			c.alt = randf_range(40, 70)
			c.state = "fly"
		"butterfly", "firefly":
			var at := _ground_spot(m, pp, 30.0)
			if at == Vector2.ZERO: return
			c.pos = at; c.home = at; c.alt = 10.0
			c.tint = [Color("#f0d060"), Color("#e8e8f0"), Color("#f09060"), Color("#a0c0f0")][randi() % 4]
		"squirrel":
			var tree := _tree_near(m, pp)
			if tree == Vector2.ZERO: return
			c.pos = tree + Vector2(randf_range(-6, 6), 4); c.tree = tree
		"beaver", "otter", "frog":
			var sh := _shore_spot(m, pp)
			if sh == Vector2.ZERO: return
			c.pos = sh
		"fox", "raccoon", "skunk", "badger":
			var at3 := _ground_spot(m, pp, 100.0)
			if at3 == Vector2.ZERO: return
			c.pos = at3
			var tm2 := int(Game.state.time)
			if kind == "fox" and tm2 >= 360 and tm2 < 1080:
				# daytime: curled up asleep at the foot of a tree if there's one, until you come close
				var tr := _tree_near(m, pp)
				if tr != Vector2.ZERO: c.pos = tr + Vector2(randf_range(-10, 10), 6)
				c.state = "sleep"
		_:
			var at2 := _ground_spot(m, pp, 80.0)
			if at2 == Vector2.ZERO: return
			c.pos = at2
	c.face = 1 if randf() < 0.5 else -1
	critters.append(c)

## What's on screen now (the camera's view, or the screen-sized box round you before anything is drawn).
static func view_rect(pp: Vector2) -> Rect2:
	if screen.size.x > 0: return screen
	return Rect2(pp - Vector2(240, 135), Vector2(480, 270))

static func off_screen(p: Vector2, pp: Vector2, margin := 8.0) -> bool:
	return not view_rect(pp).grow(margin).has_point(p)

## A walkable spot just off the edge of the screen (16 to 48 px out), on a random side; ZERO if none found.
static func _edge_spot(m: GameMap, pp: Vector2, shore := false) -> Vector2:
	var r := view_rect(pp)
	for i in 40:
		var out := randf_range(16.0, 48.0)
		var p: Vector2
		match randi() % 4:
			0: p = Vector2(r.position.x - out, randf_range(r.position.y, r.end.y))
			1: p = Vector2(r.end.x + out, randf_range(r.position.y, r.end.y))
			2: p = Vector2(randf_range(r.position.x, r.end.x), r.position.y - out)
			_: p = Vector2(randf_range(r.position.x, r.end.x), r.end.y + out)
		if not _walkable(m, p) or m.objects.has(GameMap.k(int(p.x / 16), int(p.y / 16))): continue
		if abs(p.x - pp.x) > VIEW.x + 50 or abs(p.y - pp.y) > VIEW.y + 50: continue
		if shore:
			var wet := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(2, 0), Vector2i(-2, 0)]:
				if str(m.tile_at(int(p.x / 16) + d.x, int(p.y / 16) + d.y)) == "water": wet = true
			if not wet: continue
		return p
	return Vector2.ZERO

## One of the bigger animals, starting off the screen: it walks in to a spot you can see (or sleeps under a tree
## off the screen until you find it).
static func _spawn_big(m: GameMap, pp: Vector2) -> void:
	var t := table(m)
	for k in t.keys():
		if not AMBLE.has(k): t.erase(k)
	if t.is_empty(): return
	var kind := _pick(t)
	var c := {"kind": kind, "t": 0.0, "frame": 0, "vel": Vector2.ZERO, "state": "arrive", "face": 1,
		"stay": randf_range(BIG_STAY[0], BIG_STAY[1])}
	var tm := int(Game.state.time)
	if kind == "fox" and tm >= 360 and tm < 1080:
		# daytime: curled up asleep at the foot of a tree off the screen, until you come across it
		for i in 30:
			var tr := _tree_near(m, pp)
			if tr != Vector2.ZERO and off_screen(tr, pp, 12.0):
				c.pos = tr + Vector2(randf_range(-10, 10), 6)
				c.state = "sleep"
				break
		if c.state != "sleep": return
	else:
		var start := _edge_spot(m, pp, kind in ["beaver", "otter"])
		if start == Vector2.ZERO: return
		c.pos = start
		# where it's heading: open ground in view (on the shore for beavers and otters)
		var goal := Vector2.ZERO
		var r := view_rect(pp)
		for i in 30:
			var g := Vector2(randf_range(r.position.x + r.size.x * 0.15, r.end.x - r.size.x * 0.15), randf_range(r.position.y + r.size.y * 0.15, r.end.y - r.size.y * 0.15))
			if _walkable(m, g) and g.distance_to(pp) > 70.0 and g.distance_to(start) < 200.0:
				goal = g
				break
		if goal == Vector2.ZERO: return
		c.goal = goal
		c.vel = (goal - start).normalized() * (14.0 if kind in ["beaver", "badger"] else 18.0)
	c.face = 1 if c.vel.x >= 0 else -1
	big_spawns.append(c.pos)
	if big_spawns.size() > 50: big_spawns.pop_front()
	critters.append(c)

static func _walkable(m: GameMap, p: Vector2) -> bool:
	var x := int(p.x / 16); var y := int(p.y / 16)
	return m.in_bounds(x, y) and not m.is_solid(x, y) and str(m.tile_at(x, y)) in ["grass", "dirt", "road", "pave", "sand"]

## A spot in view, on open ground, at least `away` from the player.
static func _ground_spot(m: GameMap, pp: Vector2, away: float) -> Vector2:
	for i in 20:
		var p := pp + Vector2(randf_range(-VIEW.x, VIEW.x) * 0.8, randf_range(-VIEW.y, VIEW.y) * 0.8)
		if p.distance_to(pp) > away and _walkable(m, p) and not m.objects.has(GameMap.k(int(p.x / 16), int(p.y / 16))):
			return p
	return Vector2.ZERO

static func _tree_near(m: GameMap, pp: Vector2) -> Vector2:
	for i in 30:
		var x := int(pp.x / 16) + randi_range(-14, 14); var y := int(pp.y / 16) + randi_range(-8, 8)
		var o = m.objects.get(GameMap.k(x, y))
		if o != null and str(o.type) in ["tree", "pine"] and Vector2(x * 16 + 8, y * 16 + 16).distance_to(pp) > 60:
			return Vector2(x * 16 + 8, y * 16 + 16)
	return Vector2.ZERO

static func _move(m: GameMap, c: Dictionary, pp: Vector2, dt: float) -> void:
	var near: bool = c.pos.distance_to(pp) < SCARE
	match String(c.kind):
		"flyer":
			c.pos += c.vel * dt
			c.frame = int(c.t / 0.14) % 2
		"pigeon", "crow", "gull":
			if c.state == "idle":
				c.frame = [0, 1, 0, 2, 0, 3][int(c.t / 0.3) % 6]      # standing, pecking
				if near:      # takes off, away from you
					c.state = "fly"
					var away: Vector2 = (c.pos - pp).normalized()
					c.vel = Vector2(away.x * 70, -40)
					c.face = 1 if c.vel.x > 0 else -1
					c.alt = 0.0
			else:
				c.pos += c.vel * dt
				c.alt = minf(60.0, float(c.alt) + 50.0 * dt)
				c.frame = int(c.t / 0.12) % 2
		"rabbit", "rat", "hare", "frog":
			if near and c.state == "idle":
				c.state = "run"
				var away2: Vector2 = (c.pos - pp).normalized()
				c.vel = away2 * {"rabbit": 110.0, "hare": 130.0, "frog": 60.0}.get(String(c.kind), 80.0)
			elif c.state == "idle" and int(c.t * 10) % 25 == 0 and randf() < 0.3:
				c.vel = Vector2(randf_range(-1, 1), randf_range(-0.5, 0.5)).normalized() * 30.0
				c.state = "hop"; c.hop_t = 0.3
			if c.state != "idle":
				var np: Vector2 = c.pos + c.vel * dt
				if _walkable(m, np) or c.state == "run":
					c.pos = np
				if c.state == "hop":
					c.hop_t = float(c.hop_t) - dt
					if float(c.hop_t) <= 0: c.state = "idle"
			if c.vel.x != 0: c.face = 1 if c.vel.x > 0 else -1
			c.frame = int(c.t / 0.1) % 2 if c.state != "idle" else 0
		"squirrel":
			if c.state == "idle":
				c.frame = 0
				if near or randf() < 0.004:      # dashes off round its tree, then up it and out of sight
					c.state = "run"
					c.vel = Vector2((1 if randf() < 0.5 else -1) * 60.0, 0)
			else:
				c.pos += c.vel * dt
				c.frame = int(c.t / 0.08) % 2
				c.face = 1 if c.vel.x > 0 else -1
				if c.pos.distance_to(c.tree) > 26 or float(c.t) > 6.0:
					c.gone = true
		"fox", "raccoon", "skunk", "badger", "beaver", "otter":
			_amble(m, c, pp, near, dt)
		"butterfly":
			c.pos = c.home + Vector2(sin(c.t * 0.9) * 22, cos(c.t * 1.3) * 12)
			c.alt = 10.0 + sin(c.t * 4.0) * 3.0
			c.frame = int(c.t / 0.12) % 2
			if float(c.t) > 25.0: c.gone = true
		"firefly":
			c.pos = c.home + Vector2(sin(c.t * 0.5 + float(hash(c.home.x)) ) * 20, cos(c.t * 0.7) * 14)
			c.alt = 12.0 + sin(c.t * 1.7) * 4.0
			if float(c.t) > 30.0: c.gone = true

## Dec 6: the bigger wild animals. They stand about, now and then walk a few steps; come close and they bolt
## away from you and are gone. A sleeping fox wakes first.
const AMBLE := ["fox", "raccoon", "skunk", "badger", "beaver", "otter"]
const BOLT_SPEED := {"fox": 95.0, "raccoon": 70.0, "skunk": 55.0, "badger": 60.0, "beaver": 50.0, "otter": 80.0}

static func _amble(m: GameMap, c: Dictionary, pp: Vector2, near: bool, dt: float) -> void:
	var close: bool = c.pos.distance_to(pp) < SCARE * 1.6
	match str(c.state):
		"sleep":
			c.frame = int(c.t / 0.3) % 8
			if close:
				c.state = "run"
				c.vel = (c.pos - pp).normalized() * float(BOLT_SPEED[c.kind])
		"idle":
			c.frame = 0
			if close:
				c.state = "run"
				c.vel = (c.pos - pp).normalized() * float(BOLT_SPEED[c.kind])
			elif randf() < dt * 0.35:
				c.state = "walk"
				c.vel = Vector2(randf_range(-1, 1), randf_range(-0.35, 0.35)).normalized() * 16.0
				c.walk_t = randf_range(1.0, 2.5)
		"walk":
			if close:
				c.state = "run"
				c.vel = (c.pos - pp).normalized() * float(BOLT_SPEED[c.kind])
			else:
				var np: Vector2 = c.pos + c.vel * dt
				if _walkable(m, np): c.pos = np
				else: c.walk_t = 0.0
				c.walk_t = float(c.walk_t) - dt
				if float(c.walk_t) <= 0: c.state = "idle"
		"arrive":
			# walking in from off the screen toward its spot
			if close:
				c.state = "run"
				c.vel = (c.pos - pp).normalized() * float(BOLT_SPEED[c.kind])
			else:
				var np2: Vector2 = c.pos + c.vel * dt
				var stuck: bool = not _walkable(m, np2) and not off_screen(c.pos, pp)
				if not stuck: c.pos = np2
				if stuck or c.pos.distance_to(c.get("goal", c.pos)) < 3.0: c.state = "idle"; c.vel = Vector2.ZERO
		"run", "leave":
			# bolting, or wandering off when it's had its time: gone only once it's off the screen
			c.pos += c.vel * dt
			if off_screen(c.pos, pp, 12.0): c.gone = true
	if c.state in ["idle", "walk"] and float(c.t) > float(c.get("stay", 40.0)):
		# time to go: it walks off the nearest side of the screen
		var r := view_rect(pp)
		var dx: float = -1.0 if c.pos.x - r.position.x < r.end.x - c.pos.x else 1.0
		c.state = "leave"
		c.vel = Vector2(dx, randf_range(-0.3, 0.3)).normalized() * 20.0
	if c.vel.x != 0: c.face = 1 if c.vel.x > 0 else -1
	if c.state in ["walk", "run", "arrive", "leave"]:
		c.frame = (int(c.t / (0.07 if c.state == "run" else 0.11)) % 8) if c.kind == "fox" else int(c.t / (0.12 if c.state == "run" else 0.22)) % 2

## Ground animals are drawn in among everything else; anything in the air on top, with a shadow below.
static func is_airborne(c: Dictionary) -> bool:
	return c.kind in ["flyer", "butterfly", "firefly"] or (c.kind in ["pigeon", "crow", "gull"] and c.state == "fly")

static func texture(c: Dictionary) -> Texture2D:
	var k: String = c.kind
	if k in ["pigeon", "crow", "gull"] and c.state == "fly": k = "flyer"
	if k == "gull": return Art.override("critters/gull_%d.png" % (int(c.frame) % 4))
	if k in ["frog", "hare"]: return Art.override("critters/%s_%d.png" % [k, int(c.frame) % 2])
	if k == "fox" and c.state == "sleep": return Art.override("critters/fox_s%d.png" % int(c.frame))
	return Art.override("critters/%s_%d.png" % [k, int(c.frame)])
