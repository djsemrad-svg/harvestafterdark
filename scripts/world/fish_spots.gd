class_name FishSpots
## Fishing spots (Dec 12, Daniel: "I still want players to fish in 'normal' waters, but ... an animation, whether it
## be bubbles or shadows of fish, should increase bite rates somewhat significantly and/or increase the chance of
## rarer fish").
##
## On any water you can fish, 1 to 3 spots show (by how much open water there is): LimeZu's rising bubbles or a fish
## shadow circling (art/fx/fishspot_*, tools/fish_spot_art.py). Spots stay put for two game hours, then move.
## Where they are comes from the world seed, the day and the hour, so nothing is saved.
## A line that lands within about a tile and a half of a spot: the fish bite in under half the time (BITE), the
## rarer fish of that water are up to 2.4 times as likely (rare_mult) and junk half as likely.

const BLOCK := 120          # game minutes a spot stays in one place
const NEAR := 24.0          # px from the spot's tile centre that still counts
const BITE := 0.45          # wait for a bite multiplied by this
const JUNK := 0.5           # junk chance multiplied by this
const FRAMES := {"bubbles": 8, "fish1": 12, "fish2": 14, "fish3": 14}
const KINDS := ["bubbles", "fish1", "fish2", "fish3"]
static var _deep := {}      # map instance -> water tiles with water all round them

## Water tiles a spot can sit on: open water (all 8 neighbours water too), or, on small pools, water with water on
## all four sides.
static func tiles(m: GameMap) -> Array:
	var key := m.get_instance_id()
	if _deep.has(key): return _deep[key]
	if _deep.size() > 40: _deep.clear()      # mine floors are made fresh each visit
	var open := []
	var four := []
	for y in range(1, m.h - 1):
		for x in range(1, m.w - 1):
			if not _water(m, x, y): continue
			if _water(m, x - 1, y) and _water(m, x + 1, y) and _water(m, x, y - 1) and _water(m, x, y + 1):
				four.append(Vector2i(x, y))
				if _water(m, x - 1, y - 1) and _water(m, x + 1, y - 1) and _water(m, x - 1, y + 1) and _water(m, x + 1, y + 1):
					open.append(Vector2i(x, y))
	_deep[key] = open if open.size() >= 4 else four
	return _deep[key]

static func _water(m: GameMap, x: int, y: int) -> bool:
	return Art.TILE_PROPS.get(m.tile_at(x, y), {}).get("water", false) and not m.ramp.has(GameMap.k(x, y)) \
		and not m.tov.has(GameMap.k(x, y))

## How many spots a water this size gets.
static func how_many(n: int) -> int:
	if n < 4: return 0
	if n < 120: return 1
	if n < 500: return 2
	return 3

## The spots on this map right now: [{tile, kind, ph}].
static func spots(m: GameMap) -> Array:
	if m == null or m.fish_zone == "" or Game.state.is_empty(): return []
	var ts := tiles(m)
	var out := []
	var blk := int(Game.state.time) / BLOCK
	var day := int(Game.state.get("day", 1))
	var sd := int(Game.state.get("seed", 0)) % 100000 + (int(m.floor_n) * 37 if m.mine else 0)
	for k in how_many(ts.size()):
		var tl: Vector2i = ts[int(Art.hash2(day * 31 + blk, k * 7 + 3, sd + 911) * ts.size()) % ts.size()]
		if out.any(func(o): return (o.tile - tl).length() < 4): continue      # two spots never sit on top of each other
		var kind: String = KINDS[int(Art.hash2(day, blk * 5 + k, sd + 17) * KINDS.size()) % KINDS.size()]
		out.append({"tile": tl, "kind": kind, "ph": Art.hash2(tl.x, tl.y, 5) * TAU})
	return out

## Is this point (a bobber) on a spot?
static func near(m: GameMap, p: Vector2) -> bool:
	for sp in spots(m):
		if p.distance_to(Vector2(sp.tile.x * 16 + 8, sp.tile.y * 16 + 8)) <= NEAR: return true
	return false

## How much more likely a fish is when the line is on a spot: the rarer it is in its water, the bigger the boost.
static func rare_mult(w: float) -> float:
	return 1.0 + 1.4 * clampf((12.0 - w) / 11.0, 0.0, 1.0)

## Where a spot is drawn now: bubbles wobble, fish shadows swim slow loops round their tile.
static func pos_of(sp: Dictionary) -> Vector2:
	var t := Time.get_ticks_msec() / 1000.0
	var base := Vector2(sp.tile.x * 16 + 8, sp.tile.y * 16 + 8)
	if sp.kind == "bubbles": return base + Vector2(sin(t * 0.5 + sp.ph) * 3.0, cos(t * 0.4 + sp.ph) * 2.0)
	return base + Vector2(sin(t * 0.35 + sp.ph) * 8.0, cos(t * 0.27 + sp.ph) * 5.0)

static func draw(view: CanvasItem, m: GameMap, x0: int, y0: int, x1: int, y1: int) -> void:
	if not m.ice.is_empty(): return      # Dec 13: no bubbles under the ice
	var ms := Time.get_ticks_msec()
	for sp in spots(m):
		if sp.tile.x < x0 - 1 or sp.tile.x > x1 + 1 or sp.tile.y < y0 - 1 or sp.tile.y > y1 + 1: continue
		var n: int = FRAMES[sp.kind]
		var fr := int(ms / (140 if sp.kind == "bubbles" else 120) + int(sp.ph * 10.0)) % n
		var tex := Art.override("fx/fishspot_%s_f%d.png" % [sp.kind, fr])
		if tex == null: continue
		var at := pos_of(sp)
		# a slow ring spreading out on the surface, so the spot catches the eye from across the water
		var cyc := fmod(ms / 1000.0 + sp.ph, 1.8) / 1.8
		view.draw_arc(at.round(), 3.0 + cyc * 9.0, 0.0, TAU, 20, Color(1, 1, 1, 0.42 * (1.0 - cyc)), 1.0)
		view.draw_texture(tex, (at - Vector2(8, 8)).round())
