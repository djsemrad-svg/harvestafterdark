class_name FestGames
## Two festival games (Dec 12, Daniel: "a shooting range at the Militia Trials, and a lantern maze at Hollow Night ...
## If it can be made in a clever way, definitely. I want it to have good gameplay.")
##
## Ada's range (Militia Trials): a bench and a row of five target stands on open ground near the square. E at the
## bench with a gun, bow, crossbow or slingshot in hand starts a 40 second round; range ammo is free while it runs.
## Cut-outs flip up for a moment: zombies (+1, +2 if you hit within half a second of it rising) and townsfolk with
## their hands up (-3). The cut-outs get quicker as the round goes on, and now and then two come up at once, one of
## each, so you have to look before you shoot. 20 points is first prize, 10 second.
##
## The lantern maze (Hollow Night): a hedge maze with glowing pumpkins at its doors, built fresh each year
## in the meadow at Cedar Hollow, over the footbridge (the town has no open ground that big). The militia sweeps the
## hollow for the night, so no infected come out there on Hollow Night evening. E at the sign by the way in starts a two minute run with your lantern: find the
## three candles at its far dead ends, light them (E), and come out the other side. Three sheet ghosts drift through
## the corridors (LimeZu's ghosts; the walls are LimeZu hedges); if one catches you it's "Boo!" and back to the start (the candles you lit stay lit). Out with 45
## seconds or more to spare is first prize; out at all is second.

# ---------------------------------------------------------------- the range
const RANGE_SECS := 40.0
const RANGE_FIRST := 20
const RANGE_SECOND := 10
const TARGETS := 5
const QUICK := 0.5
static var rng := {}      # the round while it runs: {t, score, up: {i: secs left}, kind: {i: "z"|"c"}, age: {i: secs up}, next}

# ---------------------------------------------------------------- the maze
const MAZE_SECS := 120.0
const MAZE_FIRST_LEFT := 45.0
const GHOSTS := 3
const GHOST_SPEED := 30.0
static var maze := {}     # the run while it lasts: {t, lit: {}, ghosts: [{pos, to}], start}
static var layout := {}   # today's maze: {map, o, cw, ch, links: {cell: [cells]}, entry, exit, candles}
const MAZE_MAP := "hollow"

static func register(d) -> void:
	d.obj_defs["fest_target"] = {"solid": false, "fixture": true, "name": "Target Stand",
		"text": "A plywood target on a hinge. At Ada's range they flip up when a round starts."}
	d.obj_defs["fest_bench"] = {"solid": true, "fixture": true, "name": "Range Bench",
		"text": "Ada's range bench. With a gun, bow, crossbow or slingshot in hand, press E to start a round."}
	d.obj_defs["maze_hedge"] = {"solid": true, "fixture": true, "name": "Hedge",
		"text": "A clipped hedge, one wall of the lantern maze."}
	d.obj_defs["maze_candle"] = {"solid": false, "fixture": true, "name": "Candle"}      # not solid: it may stand in a corridor
	d.obj_defs["maze_sign"] = {"solid": false, "fixture": true, "name": "Lantern Maze",
		"text": "The lantern maze. On Hollow Night evening, press E here to start."}

static func reset() -> void:
	rng = {}
	maze = {}
	layout = {}

## Things a festival game may stand on for the day: they're lifted off and put back the next morning (Hollow Night's
## maze is big, and the town is full of trees and flower beds).
const SOFT := ["tree", "pine", "weeds", "forage", "flower_patch", "flower_bed", "shrub", "dig_spot", "rubble", "road_crack", "tall_grass"]

## A grid of open ground as a summed-area table, so any rectangle can be checked at once: plain ground with nothing
## solid, no doors or steps, and (unless soft is true) nothing on it. With soft, a second table counts the things
## that would have to be lifted off.
static func _free_sums(t: GameMap, soft := false) -> Array:
	var w := t.w + 1
	var s := PackedInt32Array()
	s.resize(w * (t.h + 1))
	var n := PackedInt32Array()
	n.resize(w * (t.h + 1))
	var warp_tiles := {}
	for wp in t.warps:
		for yy in range(int(wp.y) - 1, int(wp.y) + int(wp.get("h", 1)) + 1):
			for xx in range(int(wp.x) - 1, int(wp.x) + int(wp.get("w", 1)) + 1): warp_tiles[Vector2i(xx, yy)] = true
	for y in t.h:
		var row := 0
		var row_n := 0
		for x in t.w:
			var o = t.objects.get(GameMap.k(x, y))
			var lift: bool = soft and o != null and SOFT.has(str(o.type)) and int(o.get("w", 1)) == 1 and int(o.get("h", 1)) == 1
			var ok := str(t.tile_at(x, y)) in ["grass", "pave", "dirt", "sand"] and (o == null or lift) \
				and (lift or not t.is_solid(x, y)) and not t.ramp.has(GameMap.k(x, y)) and not warp_tiles.has(Vector2i(x, y)) \
				and (t.height.is_empty() or t.height[y * t.w + x] == 0) and t.structure_at(x, y) == null
			row += 1 if ok else 0
			row_n += 1 if lift else 0
			s[(y + 1) * w + x + 1] = s[y * w + x + 1] + row
			n[(y + 1) * w + x + 1] = n[y * w + x + 1] + row_n
	return [s, n]

static func _sum(s: PackedInt32Array, t: GameMap, x: int, y: int, w: int, h: int) -> int:
	var W := t.w + 1
	return s[(y + h) * W + x + w] - s[y * W + x + w] - s[(y + h) * W + x] + s[y * W + x]

static func _area_free(s: PackedInt32Array, t: GameMap, x: int, y: int, w: int, h: int) -> bool:
	if x < 0 or y < 0 or x + w > t.w or y + h > t.h: return false
	return _sum(s, t, x, y, w, h) == w * h

## The open rectangle of this size nearest to the point (searched outward in rings), or (-1, -1). With a soft count
## table, the one within max_r needing the fewest things lifted (nearer wins a tie).
static func _find(t: GameMap, sums: Array, near: Vector2i, w: int, h: int, max_r := 60) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_n := 1 << 30
	for r in max_r:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r: continue
				var x := near.x + dx - w / 2
				var y := near.y + dy - h / 2
				if not _area_free(sums[0], t, x, y, w, h): continue
				var lifts := _sum(sums[1], t, x, y, w, h)
				if lifts == 0: return Vector2i(x, y)
				if lifts + r < best_n:
					best_n = lifts + r
					best = Vector2i(x, y)
	return best

## Lift the soft things off a rectangle for the day (kept in state.fest_lifted; Festivals.setup puts them back).
static func _lift(t: GameMap, at: Vector2i, w: int, h: int) -> void:
	if not (Game.state.get("fest_lifted") is Array): Game.state.fest_lifted = []
	for y in range(at.y, at.y + h):
		for x in range(at.x, at.x + w):
			var o = t.objects.get(GameMap.k(x, y))
			if o != null and SOFT.has(str(o.type)):
				var keep: Dictionary = o.duplicate(true)
				keep["_map"] = t.id
				Game.state.fest_lifted.append(keep)
				t.remove_obj(x, y)

## Put back what was lifted (any morning): each on its own tile if that's still free.
static func put_back(maps: Dictionary) -> void:
	if not (Game.state.get("fest_lifted") is Array): return
	for o in Game.state.fest_lifted:
		var t: GameMap = maps.get(str(o.get("_map", "town")))
		if t == null: continue
		var x := int(o.x); var y := int(o.y)
		if t.objects.has(GameMap.k(x, y)) or t.is_solid(x, y): continue
		var extra: Dictionary = o.duplicate(true)
		for kk in ["type", "x", "y", "_map"]: extra.erase(kk)
		t.add_obj(x, y, str(o.type), extra)
	Game.state.fest_lifted = []

static func _put(t: GameMap, x: int, y: int, type: String, extra := {}) -> Dictionary:
	if t.objects.has(GameMap.k(x, y)): return {}
	var e := extra.duplicate()
	e.fest = true
	return t.add_obj(x, y, type, e)

# ================================================================ Ada's range
## Set up the range: a lane 11 wide and 9 deep, the targets along its top row, the bench at the bottom.
static func setup_range(t: GameMap, c: Vector2i) -> void:
	var sums := _free_sums(t)
	var at := _find(t, sums, c + Vector2i(0, 6), 11, 9)
	if at.x < 0: at = _find(t, sums, c + Vector2i(0, 6), 11, 7)
	if at.x < 0: return
	for i in TARGETS:
		_put(t, at.x + 1 + i * 2, at.y, "fest_target", {"i": i})
	_put(t, at.x + 5, at.y + 8, "fest_bench", {"text": "Ada's range. E with a gun, bow, crossbow or slingshot in hand: zombie cut-outs are +1 (+2 if you're quick), townsfolk -3. Ammo is on Ada."})

static func range_live() -> bool:
	return not rng.is_empty()

static func _targets() -> Array:
	var out := []
	var t: GameMap = Game.maps.get("town")
	if t == null: return out
	for kk in t.objects:
		if t.objects[kk].type == "fest_target": out.append(t.objects[kk])
	out.sort_custom(func(a, b): return int(a.i) < int(b.i))
	return out

## E at the bench.
static func use_bench() -> void:
	if not Festivals.on_now() or Festivals.today().get("challenge", "") != "gauntlet":
		Game.ui.say("", str(Data.obj_defs.fest_bench.text))
		return
	if not rng.is_empty(): return
	var hs = Game.selected_stack()
	var ok: bool = hs != null and Data.weapons.has(hs.id) and str(Data.weapons[hs.id].mode) == "shoot"
	if not ok:
		Game.ui.say("", "Ada: Bring something that shoots. A gun, a bow, a crossbow, even a slingshot. Range ammo's on me.")
		return
	if Festivals._won("range"):
		Game.toast("You've already won this year's range prize. Ada lets you shoot for the fun of it.", "", "")
	rng = {"t": RANGE_SECS, "score": 0, "up": {}, "kind": {}, "age": {}, "next": 1.0, "hits": 0, "civ": 0}
	Game.toast("Ada's range! Shoot the zombie cut-outs, not the townsfolk. %d seconds." % int(RANGE_SECS), "", "gold")

static func _range_tick(dt: float) -> void:
	rng.t = float(rng.t) - dt
	for i in rng.up.keys():
		rng.up[i] = float(rng.up[i]) - dt
		rng.age[i] = float(rng.age.get(i, 0.0)) + dt
		if float(rng.up[i]) <= 0.0:
			rng.up.erase(i); rng.age.erase(i)
	var into: float = clampf(1.0 - float(rng.t) / RANGE_SECS, 0.0, 1.0)      # 0 at the start, 1 at the end
	rng.next = float(rng.next) - dt
	if float(rng.next) <= 0.0:
		rng.next = lerpf(1.1, 0.55, into) + randf() * 0.35
		var free := []
		for k in TARGETS:
			if not rng.up.has(k): free.append(k)
		free.shuffle()
		var stay := lerpf(1.8, 1.0, into)
		var pair := free.size() >= 2 and randf() < 0.25 + into * 0.25      # a zombie and a townsperson together
		if not free.is_empty() and rng.up.size() < 3:
			var a: int = free[0]
			rng.up[a] = stay; rng.age[a] = 0.0
			rng.kind[a] = "z" if pair or randf() > 0.28 else "c"
			if pair:
				var b: int = free[1]
				rng.up[b] = stay; rng.age[b] = 0.0; rng.kind[b] = "c"
			Sfx.play("swing")
	if float(rng.t) <= 0.0: _range_end()

## A shot (arrow, bullet, pellet, stone) at this point: did it hit a cut-out that's up? Stops the shot if so.
static func range_shot(pos: Vector2) -> bool:
	if rng.is_empty() or Game.map == null or Game.map.id != "town": return false
	var ts := _targets()
	for i in rng.up.keys():
		if int(i) >= ts.size(): continue
		var o: Dictionary = ts[int(i)]
		var foot := Vector2(int(o.x) * 16 + 8, int(o.y) * 16 + 14)      # the cut-out stands 18 px up from here
		var head := foot + Vector2(0, -14)
		if Rect2(foot + Vector2(-7, -19), Vector2(14, 20)).has_point(pos):
			var fl := ""
			var col := Color("#c8f0a0")
			if rng.kind.get(i, "z") == "c":
				rng.score = int(rng.score) - 3
				rng.civ = int(rng.civ) + 1
				fl = "-3 Civilian!"
				col = Color("#ff8070")
			else:
				var quick: bool = float(rng.age.get(i, 9.0)) <= QUICK
				rng.score = int(rng.score) + (2 if quick else 1)
				rng.hits = int(rng.hits) + 1
				fl = "+2 Quick!" if quick else "+1"
			rng.up.erase(i); rng.age.erase(i)
			Sfx.play("hit_flesh" if fl.begins_with("+") else "hit")
			Game.floaters.append({"text": fl, "pos": head + Vector2(0, -14), "t": 0.7, "color": col})
			return true
	return false

static func _range_end() -> void:
	var sc := int(rng.score)
	var civ := int(rng.civ)
	rng = {}
	var extra := "" if civ == 0 else " (%d townsfolk shot)" % civ
	if Festivals._won("range"):
		Game.toast("Whistle! %d points%s. Your prize is already won, but Ada's impressed." % [sc, extra], "", "")
	elif sc >= RANGE_FIRST:
		Game.toast("Whistle! %d points%s. First prize: %s." % [sc, extra, Festivals._pay("range", [["gold", 700], ["ammo_9mm", 30], ["arrow", 20]])], "", "gold")
	elif sc >= RANGE_SECOND:
		Game.toast("Whistle! %d points%s. Second prize: %s. %d wins first prize." % [sc, extra, Festivals._pay("range", [["gold", 250], ["ammo_9mm", 12]]), RANGE_FIRST], "", "gold")
	else:
		Game.toast("Whistle! %d points%s. %d wins a prize. Have another go." % [sc, extra, RANGE_SECOND], "", "")

# ================================================================ the lantern maze
## Build today's maze: as many cells as fit (up to 9 by 7), corridors one tile wide, a recursive backtracker seeded
## by the year so it's the same all evening but new each year.
static func setup_maze(maps: Dictionary) -> void:
	var t: GameMap = maps.get(MAZE_MAP)
	if t == null: return
	var c := Vector2i(Hollow.MEADOW.position + Hollow.MEADOW.size / 2)
	var sums := _free_sums(t, true)
	for size in [[9, 7], [8, 6], [7, 6], [7, 5], [6, 5], [6, 4], [5, 4]]:
		var cw: int = size[0]; var ch: int = size[1]
		var W := cw * 2 + 1; var H := ch * 2 + 1
		var at := _find(t, sums, c, W, H, 30)
		if at.x < 0: continue
		# the tiles just outside the way in (below the bottom left) and the way out (above the top right) must be open
		if not _area_free(sums[0], t, at.x + 1, at.y + H, 1, 1) or not _area_free(sums[0], t, at.x + W - 2, at.y - 1, 1, 1): continue
		_lift(t, at, W, H)
		_build_maze(t, at, cw, ch)
		return

## Hollow Night evening: the militia has swept Cedar Hollow, so nothing spawns there.
static func swept(m: GameMap) -> bool:
	return m != null and m.id == MAZE_MAP and Festivals.today().get("challenge", "") == "whack" and int(Game.state.time) >= 1020

static func _build_maze(t: GameMap, o: Vector2i, cw: int, ch: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(Game.state.get("seed", 0)) + Game.year() * 7919
	var links := {}      # cell -> [cells it opens to]
	var seen := {}
	var stack: Array = [Vector2i(0, ch - 1)]
	seen[stack[0]] = true
	while not stack.is_empty():
		var cur: Vector2i = stack.back()
		var nb := []
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = cur + d
			if n.x >= 0 and n.y >= 0 and n.x < cw and n.y < ch and not seen.has(n): nb.append(n)
		if nb.is_empty():
			stack.pop_back()
			continue
		var nx: Vector2i = nb[r.randi() % nb.size()]
		seen[nx] = true
		if not links.has(cur): links[cur] = []
		if not links.has(nx): links[nx] = []
		links[cur].append(nx); links[nx].append(cur)
		stack.append(nx)
	# a couple of extra openings so there's more than one way round a ghost
	for i in maxi(1, cw * ch / 14):
		var a := Vector2i(r.randi() % (cw - 1), r.randi() % ch)
		var b := a + Vector2i(1, 0)
		if not links[a].has(b): links[a].append(b); links[b].append(a)
	var W := cw * 2 + 1; var H := ch * 2 + 1
	var open := {}
	for cell in links:
		open[o + cell * 2 + Vector2i(1, 1)] = true
		for n in links[cell]: open[o + cell + n + Vector2i(1, 1)] = true
	var entry := o + Vector2i(1, H - 1)                 # bottom left, opening down
	var exit := o + Vector2i(W - 2, 0)                  # top right, opening up
	open[entry] = true; open[exit] = true
	var k := 0
	for y in H:
		for x in W:
			var p := o + Vector2i(x, y)
			if open.has(p): continue
			var edge := x == 0 or y == 0 or x == W - 1 or y == H - 1
			_put(t, p.x, p.y, "maze_hedge")
			if edge: k += 1
	# the candles: the three dead ends farthest (by walking) from the way in
	var dist := {Vector2i(0, ch - 1): 0}
	var q: Array = [Vector2i(0, ch - 1)]
	while not q.is_empty():
		var cur: Vector2i = q.pop_front()
		for n in links[cur]:
			if not dist.has(n):
				dist[n] = int(dist[cur]) + 1
				q.append(n)
	var ends := links.keys().filter(func(cl): return links[cl].size() == 1 and cl != Vector2i(0, ch - 1) and cl != Vector2i(cw - 1, 0))
	ends.sort_custom(func(a, b): return int(dist[a]) > int(dist[b]))
	var candles := []
	for cl in ends:
		if candles.size() >= 3: break
		if candles.any(func(o2): return (o2 - cl).length() < 2.5): continue
		candles.append(cl)
	if candles.size() < 3:      # few dead ends (the extra openings make loops): the farthest corners of the maze instead
		var far: Array = links.keys().filter(func(cl): return cl != Vector2i(0, ch - 1) and cl != Vector2i(cw - 1, 0))
		far.sort_custom(func(a, b): return int(dist[a]) > int(dist[b]))
		for cl in far:
			if candles.size() >= 3: break
			if candles.any(func(o2): return (o2 - cl).length() < 2.5): continue
			candles.append(cl)
	for i in candles.size():
		var p: Vector2i = o + candles[i] * 2 + Vector2i(1, 1)
		_put(t, p.x, p.y, "maze_candle", {"i": i})
	# glowing pumpkins (LimeZu's Halloween ones) either side of the way in and the way out, where there's room
	for spot in [entry + Vector2i(-1, 1), entry + Vector2i(1, 1), exit + Vector2i(-1, -1), exit + Vector2i(1, -1)]:
		if t.in_bounds(spot.x, spot.y) and not t.is_solid(spot.x, spot.y) and not t.objects.has(GameMap.k(spot.x, spot.y)) \
			and str(t.tile_at(spot.x, spot.y)) in ["grass", "pave", "dirt", "sand"]:
			_put(t, spot.x, spot.y, "fest_pumpkin_%d" % (absi(spot.x + spot.y) % 4))
	# the sign: beside the path up to the way in if there's room, else right in front of it (you can walk past it)
	var sign_text := "The lantern maze. E to start: light the three candles inside and come out the far side within two minutes. Mind the ghosts."
	for off in [Vector2i(-1, 2), Vector2i(1, 2), Vector2i(-2, 1), Vector2i(2, 1), Vector2i(0, 1)]:
		var sp: Vector2i = entry + off
		if t.in_bounds(sp.x, sp.y) and not t.is_solid(sp.x, sp.y) and not t.objects.has(GameMap.k(sp.x, sp.y)) \
			and str(t.tile_at(sp.x, sp.y)) in ["grass", "pave", "dirt", "sand"]:
			_put(t, sp.x, sp.y, "maze_sign", {"text": sign_text})
			break
	layout = {"map": t.id, "o": o, "cw": cw, "ch": ch, "links": links, "entry": entry, "exit": exit, "candles": candles.size()}

static func _cell_px(cell: Vector2i) -> Vector2:
	var o: Vector2i = layout.o
	var p: Vector2i = o + cell * 2 + Vector2i(1, 1)
	return Vector2(p.x * 16 + 8, p.y * 16 + 12)

static func maze_live() -> bool:
	return not maze.is_empty()

## E at the sign by the way in.
static func use_sign() -> void:
	if not maze.is_empty(): return
	if not Festivals.on_now() or layout.is_empty():
		Game.ui.say("", str(Data.obj_defs.maze_sign.text))
		return
	if int(Game.state.time) < 1140:
		Game.ui.say("", "The lantern maze opens when it's properly dark, at 7 pm.")
		return
	var ghosts := []
	var cells: Array = layout.links.keys()
	cells.sort_custom(func(a, b): return (a.x + a.y * 100) < (b.x + b.y * 100))
	for i in GHOSTS:
		var cl: Vector2i = cells[(cells.size() * (i + 1)) / (GHOSTS + 1)]
		if cl == Vector2i(0, int(layout.ch) - 1): cl = cells[-1]
		ghosts.append({"cell": cl, "to": cl, "pos": _cell_px(cl), "prev": cl, "bob": randf() * TAU})
	var start := Vector2(layout.entry.x * 16 + 8, (layout.entry.y + 1) * 16 + 12)
	maze = {"t": MAZE_SECS, "lit": {}, "ghosts": ghosts, "start": start, "warned": false}
	_reset_candles()
	Game.player.pos = Vector2(layout.entry.x * 16 + 8, layout.entry.y * 16 + 8)
	Game.toast("Into the lantern maze! Light all three candles and find the way out. Mind the ghosts.", "", "gold")

static func _reset_candles() -> void:
	var t: GameMap = Game.maps.get("town")
	if t == null: return
	for kk in t.objects:
		if t.objects[kk].type == "maze_candle": t.objects[kk].lit = false

## E at a candle.
static func use_candle(o: Dictionary) -> void:
	if maze.is_empty():
		Game.ui.say("", "A candle on a little stone stand. Start the maze at the sign by the way in.")
		return
	if o.get("lit", false): return
	o.lit = true
	maze.lit[int(o.get("i", 0))] = true
	Sfx.play("coin")
	var left: int = int(layout.candles) - maze.lit.size()
	Game.floaters.append({"text": "Lit! %d to go" % left if left > 0 else "All lit! Find the way out", "pos": Vector2(int(o.x) * 16 + 8, int(o.y) * 16 - 14), "t": 0.9, "color": Color("#ffd080")})

static func _maze_tick(dt: float) -> void:
	maze.t = float(maze.t) - dt
	var pp: Vector2 = Game.player.pos
	for g in maze.ghosts:
		var target := _cell_px(g.to)
		var step := GHOST_SPEED * dt
		if g.pos.distance_to(target) <= step:
			g.pos = target
			g.prev = g.cell
			g.cell = g.to
			var nb: Array = layout.links[g.cell].duplicate()
			if nb.size() > 1: nb.erase(g.prev)        # don't turn straight back unless it's a dead end
			# drift toward you a little when you're close, so they feel like they're looking for you
			if pp.distance_to(g.pos) < 90.0 and randf() < 0.5:
				nb.sort_custom(func(a, b): return _cell_px(a).distance_to(pp) < _cell_px(b).distance_to(pp))
				g.to = nb[0]
			else:
				g.to = nb[randi() % nb.size()]
		else:
			g.pos += (target - g.pos).normalized() * step
		if (pp + Vector2(0, -6)).distance_to(g.pos + Vector2(0, -6)) < 10.0:
			Game.player.pos = Vector2(layout.entry.x * 16 + 8, layout.entry.y * 16 + 8)
			Game.floaters.append({"text": "Boo!", "pos": g.pos + Vector2(0, -20), "t": 0.9, "color": Color("#e8f0ff")})
			Sfx.play("hit")
			Game.toast("A ghost caught you! Back to the start. Your candles stay lit.", "", "warn")
			# the ghost wanders off so it isn't waiting at the door
			g.to = layout.links[g.cell][0]
	# out of the far side
	var pt := Vector2i(floor(pp.x / 16.0), floor(pp.y / 16.0))
	if pt.y < int(layout.exit.y) or (pt == layout.exit and pp.y < layout.exit.y * 16 + 6):
		if maze.lit.size() >= int(layout.candles):
			_maze_end(true)
			return
		elif not maze.warned:
			maze.warned = true
			Game.toast("The way out, but the candles aren't all lit yet. %d to go." % (int(layout.candles) - maze.lit.size()), "", "warn")
	if pt.y > int(layout.entry.y) + 1 and pt.x <= int(layout.entry.x) + 1 and float(maze.t) < MAZE_SECS - 3.0:
		Game.toast("You left the maze by the way in. Start again at the sign.", "", "")
		maze = {}
		return
	if float(maze.t) <= 0.0: _maze_end(false)

static func _maze_end(out: bool) -> void:
	var left := float(maze.t)
	maze = {}
	if not out:
		Game.toast("The lanterns gutter out. Time's up. Have another go at the sign.", "", "")
		_reset_candles()
		return
	if Festivals._won("maze"):
		Game.toast("Out with %d seconds to spare! Your prize is already won, but what a run." % int(left), "", "")
	elif left >= MAZE_FIRST_LEFT:
		Game.toast("Out with %d seconds to spare! First prize: %s." % [int(left), Festivals._pay("maze", [["gold", 600], ["candy_apple", 5], ["wish_lantern", 3]])], "", "gold")
	else:
		Game.toast("Out with %d seconds to spare! Second prize: %s. %d seconds to spare wins first prize." % [int(left), Festivals._pay("maze", [["gold", 250], ["candy_apple", 3]]), int(MAZE_FIRST_LEFT)], "", "gold")

# ================================================================ every frame, and drawing
static func update(dt: float) -> void:
	if not rng.is_empty():
		if Game.map == null or Game.map.id != "town": rng = {}
		else: _range_tick(dt)
	if not maze.is_empty():
		if Game.map == null or Game.map.id != str(layout.get("map", "")): maze = {}
		else: _maze_tick(dt)
	if (not rng.is_empty() or not maze.is_empty()):
		var tl: float = float(rng.t) if not rng.is_empty() else float(maze.t)
		if int(tl) != int(tl + dt) and int(tl) <= 10 and int(tl) >= 0:
			Game.floaters.append({"text": str(int(tl) + 1), "pos": Game.player.pos + Vector2(0, -40), "t": 0.6, "color": Color("#ffe080")})

## Over the world (so the ghosts and candle flames show in the dark).
static func draw(ci: CanvasItem) -> void:
	if Game.map == null: return
	if not rng.is_empty() and Game.map.id == "town":
		var ts := _targets()
		for i in rng.up:
			if int(i) >= ts.size(): continue
			var o: Dictionary = ts[int(i)]
			var stay := float(rng.up[i])
			var age := float(rng.age.get(i, 0.0))
			var k := clampf(minf(age / 0.12, stay / 0.12), 0.0, 1.0)      # flips up, flips down
			_cutout(ci, Vector2(int(o.x) * 16 + 8, int(o.y) * 16 + 14), str(rng.kind.get(i, "z")), k)
	var t: GameMap = Game.map
	# candle flames and their glow
	for kk in t.objects:
		var o: Dictionary = t.objects[kk]
		if o.type != "maze_candle" or not o.get("lit", false): continue
		var p := Vector2(int(o.x) * 16 + 8, int(o.y) * 16 + 4)
		var fl := 0.8 + 0.2 * sin(Time.get_ticks_msec() / 90.0 + int(o.x))
		ci.draw_circle(p, 12.0 * fl, Color(1, 0.75, 0.35, 0.16))
		ci.draw_circle(p, 6.0 * fl, Color(1, 0.85, 0.45, 0.25))
		ci.draw_rect(Rect2(p + Vector2(-1, -2), Vector2(1, 2)), Color("#fff0a0"))
	if not maze.is_empty():
		for gi in maze.ghosts.size():
			var g: Dictionary = maze.ghosts[gi]
			var bob := sin(Time.get_ticks_msec() / 300.0 + float(g.bob)) * 1.5
			_ghost(ci, g.pos + Vector2(0, bob), g, gi)

## A plywood cut-out on its hinge: k 0 lying flat, 1 standing up.
static func _cutout(ci: CanvasItem, foot: Vector2, kind: String, k: float) -> void:
	var h := int(round(18.0 * k))
	if h <= 1: return
	var top := foot + Vector2(0, -h)
	var ink := Color("#3a3a50")
	ci.draw_rect(Rect2(top + Vector2(-6, 0), Vector2(12, h)), ink)
	ci.draw_rect(Rect2(top + Vector2(-5, 1), Vector2(10, h - 1)), Color("#c8a070"))      # the plywood
	if h < 12: return
	var face := Color("#7f9a62") if kind == "z" else Color("#e8b48f")
	var shirt := Color("#5a4a3a") if kind == "z" else Color("#4a7ac8")
	ci.draw_rect(Rect2(top + Vector2(-3, 2), Vector2(6, 6)), face)                       # head
	ci.draw_rect(Rect2(top + Vector2(-4, 8), Vector2(8, h - 10)), shirt)                 # body
	if kind == "z":
		ci.draw_rect(Rect2(top + Vector2(-2, 4), Vector2(1, 1)), Color("#e04030"))
		ci.draw_rect(Rect2(top + Vector2(1, 4), Vector2(1, 1)), Color("#e04030"))
		ci.draw_rect(Rect2(top + Vector2(-2, 6), Vector2(4, 1)), Color("#2a2018"))
		ci.draw_rect(Rect2(top + Vector2(-5, 9), Vector2(2, 2)), face)                  # arms out
		ci.draw_rect(Rect2(top + Vector2(3, 9), Vector2(2, 2)), face)
	else:
		ci.draw_rect(Rect2(top + Vector2(-2, 4), Vector2(1, 1)), Color("#2a2018"))
		ci.draw_rect(Rect2(top + Vector2(1, 4), Vector2(1, 1)), Color("#2a2018"))
		ci.draw_rect(Rect2(top + Vector2(-1, 6), Vector2(2, 1)), Color("#a04030"))
		ci.draw_rect(Rect2(top + Vector2(-6, 0), Vector2(2, 4)), face)                  # hands up
		ci.draw_rect(Rect2(top + Vector2(4, 0), Vector2(2, 4)), face)

## LimeZu's ghost (Modern Interiors), see-through, walking the way it drifts. Two kinds, by which ghost it is.
static func _ghost(ci: CanvasItem, p: Vector2, g: Dictionary, k: int) -> void:
	var dv: Vector2 = _cell_px(g.to) - g.pos
	var dname := "down"
	if dv.length() > 0.5:
		dname = ("right" if dv.x > 0 else "left") if absf(dv.x) > absf(dv.y) else ("down" if dv.y > 0 else "up")
	var f := int(Time.get_ticks_msec() / 110 + k * 3) % 8
	var tex := Art.override("critters/ghost%d_%s_%d.png" % [1 + k % 2, dname, f])
	ci.draw_circle(p + Vector2(0, -8), 12.0, Color(0.8, 0.85, 1.0, 0.10))
	if tex != null: ci.draw_texture(tex, (p - Vector2(8, 28)).round(), Color(1, 1, 1, 0.85))
