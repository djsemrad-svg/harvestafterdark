class_name Decorate
extends RefCounted
## Dec 2 (Daniel): move and turn furniture in places you own (the farmhouse, the cellar, your coop, barn and hutch).
## Press G (rebindable, "Move furniture") to start. Point at a piece and click to pick it up; it follows the mouse on
## the floor grid, green where it fits and red where it doesn't. R turns it (pieces drawn facing several ways), a
## click sets it down, Esc or a right click puts it back where it was, and G again finishes. A piece can't go where
## it would block the way through the room. Chests and fridges keep what's inside.

static var on := false
static var held := {}            # {"o": the object, "x", "y": where it came from, "type": its type before turning}
static var cursor := Vector2i(-1, -1)

const OWNED_PREFIX := ["house", "cellar", "coop", "barn", "hutch"]
## Can't be moved: ways in and out, things fixed to the walls, the parts of bigger pieces.
const FIXED := ["part", "window", "wall_map", "wall_art", "whiteboard", "certificate", "wall_tv", "picture_frame", "cellar_ladder",
	"ladder_up", "hay_hopper", "water_trough", "feed_trough", "nest_box", "mirror"]
## Pieces drawn facing several ways: R steps through these.
const TURNS := [["chair", "chair_u", "chair_l"]]

static func owned(m: GameMap) -> bool:
	if m == null or m.outdoor: return false
	for p in OWNED_PREFIX:
		if m.id.begins_with(p): return true
	return false

static func toggle() -> void:
	if on:
		finish()
		return
	if not owned(Game.map):
		Game.toast("You can only move furniture in your own place.", "", "warn")
		return
	on = true
	held = {}
	Game.toast("Moving furniture is on. Click a piece to pick it up.", "ui:sym_gear")

static func finish() -> void:
	if not held.is_empty(): cancel()
	on = false

static func movable(o) -> bool:
	if o == null: return false
	if o.type in FIXED or Data.obj_defs.get(o.type, {}).get("invisible", false): return false
	return true

static func object_at(m: GameMap, t: Vector2i):
	var o = m.objects.get(GameMap.k(t.x, t.y))
	if o != null and o.type == "part": o = m.objects.get(o.of)
	return o

## Where the piece would cover if its top-left went at t.
static func rect_at(o: Dictionary, t: Vector2i) -> Rect2i:
	return Rect2i(t.x, t.y, int(o.get("w", 1)), int(o.get("h", 1)))

## Whether the held piece fits with its top-left at t: on open floor, clear of everything (but itself), off the
## doorway and you, and the room still connected from the door.
static func fits(m: GameMap, o: Dictionary, t: Vector2i) -> bool:
	var r := rect_at(o, t)
	var me := Vector2i(int(Game.player.pos.x) / 16, int(Game.player.pos.y - 4) / 16)
	var own := {}
	for dy in int(o.get("h", 1)):
		for dx in int(o.get("w", 1)):
			own[GameMap.k(int(o.x) + dx, int(o.y) + dy)] = true
	var solid: bool = Data.obj_defs.get(o.type, {}).get("solid", false)
	var cover := {}
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if not m.in_bounds(x, y) or Art.tile_solid(m.tile_at(x, y)) or m.tile_at(x, y) in ["water", "walltop"]: return false
			var k := GameMap.k(x, y)
			if m.objects.has(k) and not own.has(k): return false
			if m.solid_mask[y * m.w + x] and not _dress_solid(m, x, y): return false
			if m.warps.any(func(w): return Rect2i(int(w.x), int(w.y), int(w.get("w", 1)), int(w.get("h", 1))).grow(1).has_point(Vector2i(x, y))): return false
			if solid and Vector2i(x, y) == me: return false
			cover[Vector2i(x, y)] = true
	if solid:
		# everything you could reach before (except under the piece) is still reachable
		var before := Dresser._reach(m)
		var saved := {}
		for kk in own:
			saved[kk] = m.objects[kk]
		for kk in own: m.objects.erase(kk)
		var after := Dresser._reach(m, cover)
		for kk in saved: m.objects[kk] = saved[kk]
		for p in before:
			if not cover.has(p) and not after.has(p) and not own.has(GameMap.k(p.x, p.y)): return false
		if _blocks_use(m, o, t): return false
	return true

## The line shown at the top of the screen while moving furniture: what to do next, or why the spot is red.
static func hint() -> String:
	if held.is_empty():
		return "Moving furniture: click a piece to pick it up  (G: done)"
	var why := why_not(Game.map, held.o, cursor)
	return ("Can't go here: " + why if why != "" else "Click to set it down") + "  (R: turn, Esc: put back)"

## Why the held piece can't go at t, or "" when it fits.
static func why_not(m: GameMap, o: Dictionary, t: Vector2i) -> String:
	var r := rect_at(o, t)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if not m.in_bounds(x, y) or Art.tile_solid(m.tile_at(x, y)) or m.tile_at(x, y) == "walltop": return "that's wall"
			if m.warps.any(func(w): return Rect2i(int(w.x), int(w.y), int(w.get("w", 1)), int(w.get("h", 1))).grow(1).has_point(Vector2i(x, y))): return "it blocks the door"
	if not fits(m, o, t):
		var hit = null
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var oo = object_at(m, Vector2i(x, y))
				if oo != null and not is_same(oo, o): hit = oo
		if hit != null: return "something's already there"
		if _blocks_use(m, o, t): return "it blocks something you use"
		return "it would block the way"
	return ""

## True when setting a solid piece down at t would leave a bed, stove, chest or other thing you press E at
## with no open tile beside it (Dec 2, Daniel: positions that block things that need interacting are red).
static func _blocks_use(m: GameMap, o: Dictionary, t: Vector2i) -> bool:
	if not Data.obj_defs.get(o.type, {}).get("solid", false): return false
	var r := rect_at(o, t)
	var saved := {}
	for dy in int(o.get("h", 1)):
		for dx in int(o.get("w", 1)):
			var kk := GameMap.k(int(o.x) + dx, int(o.y) + dy)
			if m.objects.has(kk): saved[kk] = m.objects[kk]
	for kk in saved: m.objects.erase(kk)
	var reach := Dresser._reach(m, _cells(r))
	for kk in saved: m.objects[kk] = saved[kk]
	for kk in m.objects:
		var u: Dictionary = m.objects[kk]
		if u.type == "part" or is_same(u, o): continue
		if not USED.has(str(u.type)) and not Data.obj_defs.get(u.type, {}).has("storage"): continue
		var ok := false
		for dy in range(-1, int(u.get("h", 1)) + 1):
			for dx in range(-1, int(u.get("w", 1)) + 1):
				if reach.has(Vector2i(int(u.x) + dx, int(u.y) + dy)): ok = true
		if not ok: return true
	return false

const USED := ["bed", "big_bed", "stove", "fridge", "chest", "large_chest", "lockbox", "wardrobe", "mirror", "ham_radio", "sink",
	"counter", "shipping_box", "hay_hopper", "water_trough", "feed_trough", "nest_box", "cellar_ladder", "wood_crate"]

static func _cells(r: Rect2i) -> Dictionary:
	var d := {}
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			d[Vector2i(x, y)] = true
	return d

static func _dress_solid(m: GameMap, x: int, y: int) -> bool:
	return m.dress_floor.any(func(df): return df.get("solid", false) and int(df.x) == x and int(df.y) == y)

## The mouse moved to a tile.
static func hover(t: Vector2i) -> void:
	cursor = t

## A left click on tile t: pick up what's there, or set down what you're holding.
static func click(t: Vector2i) -> void:
	var m: GameMap = Game.map
	if held.is_empty():
		var o = object_at(m, t)
		if not movable(o):
			if o != null: Game.toast("That stays where it is.", "", "warn")
			return
		held = {"o": o, "x": int(o.x), "y": int(o.y), "type": str(o.type)}
		Sfx.play("pick")
		return
	var o2: Dictionary = held.o
	if not fits(m, o2, t):
		Game.toast("It won't fit there.", "", "warn")
		return
	_move(m, o2, t)
	held = {}
	Sfx.play("pick")

## R: turn the held piece (or the one under the mouse) to its next facing.
static func turn() -> void:
	var m: GameMap = Game.map
	var o = held.get("o") if not held.is_empty() else object_at(m, cursor)
	if o == null or not movable(o): return
	for fam in TURNS:
		var i: int = fam.find(o.type)
		if i >= 0:
			o.type = fam[(i + 1) % fam.size()]
			return
	Game.toast("That one only faces one way.", "", "warn")

## Esc or right click: the held piece goes back where it was, facing the way it did.
static func cancel() -> void:
	if held.is_empty(): return
	held.o.type = held.type
	held = {}

static func _move(m: GameMap, o: Dictionary, t: Vector2i) -> void:
	var extra: Dictionary = o.duplicate(true)
	extra.erase("x"); extra.erase("y"); extra.erase("type")
	var tp: String = o.type
	m.remove_obj(int(o.x), int(o.y))
	m.add_obj(t.x, t.y, tp, extra)
	_redress(m)

## The room's pictures, rugs and props are worked out again around the new layout.
static func _redress(m: GameMap) -> void:
	for df in m.dress_floor:
		if df.get("solid", false): m.solid_mask[int(df.y) * m.w + int(df.x)] = 0
	var flat: Array = m.dress_flat      # rugs and wall pictures stay where they are
	m.dress_floor = []; m.dress_flat = []; m.dress_top = {}
	m.dressed = false
	Dresser.dress(m)
	m.dress_flat = flat
