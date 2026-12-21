class_name LineOfFire
extends RefCounted
## Roadmap 06 (Dec 21): fair fights. One rule for you and for them: a hit only lands when nothing solid stands
## between the attacker and the target. Melee swings, bites and punches, bullets, arrows, thrown weapons, spit and
## turret shots all use it.
## Blocks: walls and solid ground tiles (as before for shots), buildings, and solid objects (rocks, ore, boulders,
## trees, crates, furniture...) until they are removed. Doesn't block: open gates, broken things, anything not solid,
## and the barriers you build (fences, sandbags, walls, gates), which for now stay low cover that shots and swings pass
## over (a later balance pass may change that). Movement collision is separate and unchanged.

## Does this tile stop a hit?
static func blocks(m: GameMap, x: int, y: int) -> bool:
	if not m.in_bounds(x, y): return true
	if Art.tile_solid(m.tile_at(x, y)): return true
	if m.solid_mask[y * m.w + x] == 1: return true
	var o = m.get_obj(x, y)
	if o == null: return false
	if o.get("broken", false) or o.get("open", false): return false
	var d: Dictionary = Data.obj_defs.get(str(o.type), {})
	return d.get("solid", false) and not d.get("barrier", false)

## Is the straight line from a to b clear? Every tile it crosses is checked, start and end too, except `skip` (the
## tile a turret's shot starts in). Passing exactly through a corner, it is stopped only when both tiles beside the
## corner block (no shooting through a crack between two rocks).
static func clear(m: GameMap, a: Vector2, b: Vector2, skip := Vector2i(-999, -999)) -> bool:
	return first_block(m, a, b, skip) < 0.0

## How far along a..b (0..1) the line first meets something that blocks, or -1 if it is clear.
static func first_block(m: GameMap, a: Vector2, b: Vector2, skip := Vector2i(-999, -999)) -> float:
	if m == null: return -1.0
	var cell := Vector2i(int(floor(a.x / 16.0)), int(floor(a.y / 16.0)))
	var end := Vector2i(int(floor(b.x / 16.0)), int(floor(b.y / 16.0)))
	var d := b - a
	if cell != skip and blocks(m, cell.x, cell.y): return 0.0
	var step := Vector2i(1 if d.x > 0 else -1, 1 if d.y > 0 else -1)
	var t_max := Vector2(INF, INF)
	var t_delta := Vector2(INF, INF)
	if d.x != 0.0:
		var nx := (cell.x + (1 if d.x > 0 else 0)) * 16.0
		t_max.x = (nx - a.x) / d.x
		t_delta.x = 16.0 / absf(d.x)
	if d.y != 0.0:
		var ny := (cell.y + (1 if d.y > 0 else 0)) * 16.0
		t_max.y = (ny - a.y) / d.y
		t_delta.y = 16.0 / absf(d.y)
	var guard := 0
	while cell != end and guard < 256:
		guard += 1
		var t: float
		if absf(t_max.x - t_max.y) < 1e-6:      # through a corner
			t = t_max.x
			if t > 1.0: break
			var side_x := blocks(m, cell.x + step.x, cell.y) and Vector2i(cell.x + step.x, cell.y) != skip
			var side_y := blocks(m, cell.x, cell.y + step.y) and Vector2i(cell.x, cell.y + step.y) != skip
			if side_x and side_y: return t
			cell += step
			t_max += t_delta
		elif t_max.x < t_max.y:
			t = t_max.x
			if t > 1.0: break
			cell.x += step.x
			t_max.x += t_delta.x
		else:
			t = t_max.y
			if t > 1.0: break
			cell.y += step.y
			t_max.y += t_delta.y
		if cell != skip and blocks(m, cell.x, cell.y): return t
	return -1.0
