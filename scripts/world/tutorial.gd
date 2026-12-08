class_name Tutorial
extends RefCounted
## Dec 8 (Daniel's daughter "didn't really know what to do"): the first time you step out of the farmhouse in a new
## game, a short guided tutorial. One step at a time in a box above the toolbar, with a bouncing arrow over the thing
## it's about (WorldView.draw_overlay). Steps that ask you to do something move on by themselves when you've done it
## (in any order: a step you've already done is skipped); the last few just have Next. "Skip tutorial" ends it.
## Kept in state.flags: tut (step), tut_done. Saves from past day 2 never start it.

const STEPS := [
	{"id": "move", "text": "Welcome to your farm! Walk with {up} {left} {down} {right} (or the arrow keys). Hold {sprint} to run."},
	{"id": "hal", "text": "That's Hal from the general store, waiting at your gate. Walk up to him and press {interact} to say hello."},
	{"id": "hoe", "text": "Your tools are along the bottom of the screen. Press a number key (1 to 9) or turn the mouse wheel to choose one. Choose the Hoe."},
	{"id": "till", "text": "Click a patch of ground near your house to dig it up with the hoe ({use} works too)."},
	{"id": "plant", "text": "Now choose the Radish Seeds and click the dug soil to plant them."},
	{"id": "water", "text": "Choose the Watering Can and click your seeds to water them. Water them every day. When the can runs dry, fill it at the pump with {interact}."},
	{"id": "crate", "text": "This is your trade crate. Put in anything you want to sell: Hal collects it overnight and leaves the gold for you in the morning. Press {interact} next to it to have a look.", "next": true},
	{"id": "goals", "text": "Your goals for today are at the top right. Press {goals} to see them all, and {journal} for your Journal (tasks, map, and how to play).", "next": true},
	{"id": "night", "text": "Get home before dark. From day 4 the infected can come out of the trees at 10 pm, so build fences and keep a weapon handy. Sleep in your bed to save and start the next day. Good luck!", "next": true},
]
static var start_pos := Vector2.INF
static var saw_crate := false
static var ship_open_until := 0      # the trade crate's lid is lifting (World, WorldView)

static func _flags() -> Dictionary:
	return Game.state.get("flags", {})

static func active() -> bool:
	if Game.state.is_empty() or Game.sandbox_on(): return false
	var f := _flags()
	return f.has("tut") and not f.get("tut_done", false)

static func step() -> Dictionary:
	if not active(): return {}
	return STEPS[clampi(int(_flags().tut), 0, STEPS.size() - 1)]

## Called every frame from World: starts it the first time you're out on the farm, and moves on when a step is done.
static func update(_dt: float) -> void:
	if Game.state.is_empty() or Game.sandbox_on() or Game.map == null: return
	var f := _flags()
	if f.get("tut_done", false): return
	if not f.has("tut"):
		if int(Game.state.get("day", 1)) > 2:
			f.tut_done = true      # an older save: no tutorial
			return
		if Game.map.id != "homestead": return
		f.tut = 0
		start_pos = Game.player.pos
	if start_pos == Vector2.INF: start_pos = Game.player.pos
	# skip forward past anything already done (in any order)
	var guard := 0
	while active() and _done(str(step().id)) and guard < STEPS.size():
		advance()
		guard += 1

static func _done(id: String) -> bool:
	match id:
		"move":
			return Game.map.id == "homestead" and Game.player.pos.distance_to(start_pos) > 48.0
		"hal":
			return FirstWeek.done("met:hal") or _hal() == null
		"hoe":
			var s = Game.state.inventory[int(Game.state.selected)] if int(Game.state.selected) < Game.state.inventory.size() else null
			return (s != null and str(s.id) == "hoe") or _tilled() > 0
		"till":
			return _tilled() > 0
		"plant":
			return FirstWeek._crops().size() > 0
		"water":
			return FirstWeek._crops().any(func(s): return int(s.get("w", 0)) == 1)
		"crate":
			return saw_crate
	return false

static func advance() -> void:
	var f := _flags()
	f.tut = int(f.get("tut", 0)) + 1
	if int(f.tut) >= STEPS.size():
		f.tut_done = true

static func skip() -> void:
	_flags().tut_done = true

## The step's words, with the player's own keys filled in.
static func text() -> String:
	var st := step()
	if st.is_empty(): return ""
	var t: String = st.text
	for a in ["up", "down", "left", "right", "sprint", "interact", "use", "goals", "journal"]:
		t = t.replace("{%s}" % a, Keys.label(a))
	return t

static func _hal():
	var n = Game.npcs.get("hal")
	if n == null or str(n.get("map", "")) != "homestead": return null
	return n

static func _tilled() -> int:
	if not Game.maps.has("homestead"): return 0
	return Game.maps.homestead.soil.size()

## Where the arrow points (a spot on the map), or INF for none.
static func target() -> Vector2:
	if not active() or Game.map == null or Game.map.id != "homestead": return Vector2.INF
	var m: GameMap = Game.map
	match str(step().id):
		"hal":
			var n = _hal()
			if n != null: return n.pos + Vector2(0, -30)
		"till":
			var door := _door()
			for r in range(2, 7):
				for dx in range(-r, r + 1):
					var x := door.x + dx
					var y := door.y + r
					if m.in_bounds(x, y) and str(m.tile_at(x, y)) in ["grass", "dirt"] and not m.objects.has(GameMap.k(x, y)) and not m.is_solid(x, y):
						return Vector2(x * 16 + 8, y * 16 - 2)
		"plant", "water":
			for kk in m.soil:
				var s: Dictionary = m.soil[kk]
				var want: bool = s.get("crop") == null if str(step().id) == "plant" else (s.get("crop") != null and int(s.get("w", 0)) == 0)
				if want:
					var p: PackedStringArray = str(kk).split(",")
					return Vector2(int(p[0]) * 16 + 8, int(p[1]) * 16 - 2)
		"crate":
			for kk in m.objects:
				var o: Dictionary = m.objects[kk]
				if str(o.type) == "shipping_box": return Vector2(int(o.x) * 16 + 16, int(o.y) * 16 - 3)
	return Vector2.INF

static func _door() -> Vector2i:
	for st in Game.map.structures:
		if str(st.get("kind", "")) == "farmhouse": return Vector2i(int(st.get("door_x", st.x)), int(st.get("door_y", st.y + st.h)))
	return Vector2i(int(Game.player.pos.x / 16), int(Game.player.pos.y / 16))

## The bouncing arrow over the target, or at the edge of the screen pointing toward it (overlay layer, map space).
static func draw_arrow(ci: CanvasItem, t: float, view: Rect2) -> void:
	var tg := target()
	if tg == Vector2.INF: return
	var fill := Color("#ffd84a")
	var line := Color("#3a2410")
	var inner := view.grow(-14)
	if inner.has_point(tg):
		var y := tg.y - 6 - absf(sin(t * 4.0)) * 4.0
		var pts := PackedVector2Array([Vector2(tg.x - 5, y - 6), Vector2(tg.x + 5, y - 6), Vector2(tg.x, y)])
		ci.draw_colored_polygon(pts, fill)
		ci.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), line, 1.0)
		ci.draw_rect(Rect2(tg.x - 2, y - 11, 4, 5), fill)
		ci.draw_rect(Rect2(tg.x - 2, y - 11, 4, 5), line, false, 1.0)
	else:
		# off the screen: a big arrow at the edge, kept clear of the clock (top) and the toolbar and this box (bottom)
		var c := view.get_center() + Vector2(0, -30)
		var d := (tg - c).normalized()
		var lim := Rect2(view.position + Vector2(18, 40), view.size - Vector2(36, 150))
		var p := c
		for i in 400:
			if not lim.has_point(p + d): break
			p += d
		p += d * sin(t * 5.0) * 2.5
		var side := d.orthogonal()
		var pts2 := PackedVector2Array([p + d * 10.0, p - d * 4.0 + side * 7.0, p - d * 4.0 - side * 7.0])
		ci.draw_colored_polygon(pts2, fill)
		ci.draw_polyline(PackedVector2Array([pts2[0], pts2[1], pts2[2], pts2[0]]), line, 1.0)
