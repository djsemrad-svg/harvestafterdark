class_name Terrain
extends RefCounted
## Raised ground (Nov 22). Each map can have rises: rectangles of higher ground with a lip round the top and a
## face along the front (south) side. You only get up or down by steps cut into the face. Three looks:
##   earth: LimeZu's earth cliff, 2 tiles tall (farm edges, Riverlands, the Ridge path)
##   stone: the same cliff in grey rock, 2 tiles tall (districts, the quarry and mountain, Dry Creek)
##   turf:  a gentle grass bank, 1 tile tall (inside town and the farm)
##   boulder: Serene Village's boulder plateau, a rim of boulders and a 1-tile face of big ones (the farm,
##          Riverlands, the mountain; Nov 22. Older Riverlands and mountain plans are made again once to get them)
## A rise can sit on another (level 2). Plans are made once per world (seeded) and kept in state.terrain, so
## the land doesn't change between loads. A rise is only kept if it cuts nothing off: every tile you could
## reach before is still reachable (through the steps), and it covers no building, door, path, crop or
## anything you placed. Art: tools/terrain_art.py (art/terrain/).
## Standing rule from Daniel (Nov 22): every new map or world-building idea includes height.
## Second pass (Nov 22): the way up is steps or a steep dirt trail ("way"); some cliffs have a waterfall ("fall":
## a pond on top, the fall down the face, a pool at the foot); cliffs cast a shadow to the east; the green edge
## turns snowy in winter (`_winter` pictures, picked in WorldView._terrain); town gets hand-placed banks (FIXED).

const VERSION := 2      # 2: trails, waterfalls, town banks (older plans are made again)
## Maps that try for one big hill with a second level first: [style, tries].
const HILL := {"riverlands": ["earth", 40], }
const FACE := {"earth": 2, "stone": 2, "turf": 1, "boulder": 1}
const NATURAL := ["tree", "pine", "bush", "weeds", "rock", "twig", "stump", "forage", "wild_bush", "flower", "grass_tuft", "fern", "rg_mush", "rg_pebbles", "rg_sunflower"]
const GROUND := ["grass", "dirt", "sand"]

## What each outdoor map gets: [style, how many tries, near an edge?]
const PLANS := {
	# Dec 13 (Daniel: "a random platform in the middle of the property that just makes zero sense"): no random rises
	# on the farm; the land rises at the back instead, toward the mountains in the north (FIXED)
	"homestead": [],
	"town": [["turf", 70, false]],
	"residential": [["stone", 110, true], ["turf", 60, false]],
	"industrial": [["stone", 90, true]],
	"riverlands": [["earth", 50, true], ["boulder", 30, false], ["turf", 20, false]],
	# Dec 13 (Daniel: "mountainous as the player goes north ... naturally slopes down to the southern ocean"): the ridge
	# in the far north gets more and rockier rises; the coast in the far south only low boulder banks and grass
	"mountain": [["stone", 70, true], ["boulder", 45, false], ["stone", 45, false], ["earth", 25, false]],
	"dry_creek": [["stone", 45, true]],
	"halvorsen": [["stone", 30, true], ["turf", 25, false]],
	"coast": [["boulder", 25, false], ["turf", 20, false]],
	"highlands": [],      # Dec 13: Frostback Highlands is all hand-placed tiers (FIXED)
	"hollow": [["earth", 45, true], ["boulder", 25, false], ["turf", 15, false]],      # Dec 7: Cedar Hollow
	"riverside": [],
}
## Rise sizes [min w, max w, min h, max h] where the default is too big (town has little open ground)
const SIZES := {"town": [4, 9, 3, 5], "mountain": [5, 11, 4, 8], "highlands": [6, 13, 4, 8], "residential": [5, 10, 4, 6], "industrial": [6, 12, 4, 7]}
static var enabled := true      # the test runner turns terrain off except in the terrain tests
## Hand-placed rises tried before the random ones: [x, y, w, h, style] (town is too built up for random ones)
## Their trees and brush are cleared ("clear"), so the bank isn't walled in by the woods on the south bank.
## Dec 5: the town's riverbank ones are grey stone with stone steps (a sixth field fixes the way up): they're the
## guard posts (RiverPosts), and Daniel wanted them to look like guard walls.
const FIXED := {"highlands": [      # Dec 13 (Daniel: "wide, in some cases whole-screen natural platforms that feed into more platforms ... up and up and up"):
		# [x, y, w, h, style, way, clear, level, steps near column, keep what stands on top]. Tiers climb north; each sits inside the one below.
		[1, 5, 94, 76, "earth", "", "face", 1, 20, true], [1, 5, 63, 52, "earth", "", "face", 2, 52, true, true], [1, 5, 49, 30, "stone", "", "face", 3, 14, true, true],
		[14, 5, 28, 13, "stone", "", "face", 4, 30, true], [69, 5, 26, 26, "earth", "", "face", 2, 78, true]],
		"town": [[6, 74, 12, 3, "stone", "steps"], [24, 74, 12, 3, "stone", "steps"], [39, 74, 10, 3, "stone", "steps"]],      # east of the bridge is the refugee camp
	"riverside": [[2, 1, 16, 5, "turf"], [25, 1, 17, 5, "turf"]],      # the Row's garden terraces, either side of the path down
	"homestead": [[38, 0, 34, 7, "earth", "steps", "face", 1, 55], [55, 24, 13, 6, "earth", "steps", "face", 1, 59]]}      # (woods kept on top, only the face and its foot cleared)      # Dec 13: the back of the farm rises to the north-east      # the Row's garden terraces, either side of the path down
## How often the way up is a steep trail instead of steps, and how often a cliff gets a waterfall (one per map)
const TRAIL := {"earth": 0.5, "turf": 0.5, "stone": 0.2, "boulder": 0.0}
const FALL_CHANCE := 0.9      # Dec 7: was 0.65 (Daniel wants waterfalls); new maps only, old worlds keep their land
const FALLS_MAX := {}      # (Dec 12, 14:21: none; was {"riverlands": 2, "mountain": 2, "hollow": 2, "coast": 1})
## Dec 12, 14:21 (Daniel: "I'm not really sure I see the point of the plateau ... It honestly feels like we added a
## waterfall just to add a waterfall. ... If any of the in-game waterfalls don't follow natural logic or cant be adapted
## to appear so, I'd say we remove them"): no surface waterfalls for now (FALLS_MAX and WATER_FALLS empty). They come back
## where water already runs: a river or creek dropping over the edge of higher ground, or a drain pipe into the river.
## Mine waterfalls (a spring out of the rock) stay. Older worlds: every fall is taken off its cliff, and Cedar Hollow's
## land (whose only cliff was the waterfall's) is planned again (terrain._falls5).
## Dec 12, 10:05 (Daniel: "the source of the water should be much larger and so should the body of water it falls
## into. It may not make sense to have the waterfall on the homestead"): waterfalls only in the wild (FALLS_MAX),
## never on the farm or in town and the districts; only on big cliffs (FALL_MIN w x h), and each of those maps first
## looks for one big cliff made for a waterfall (FALL_RISE sizes, a fall a must). Older worlds lose the falls on maps
## that no longer get them, and the rest are sized again once (terrain._falls3).
const FALL_MIN := [12, 7]
const FALL_RISE := [12, 16, 7, 9]
## Dec 8 (Daniel: the hollow's waterfall "just falls into a small set of water tiles ... It seems so randomly
## placed. Have it fall into a larger body of water."): these maps first look along their river or lake for a cliff
## whose waterfall drops straight into it (how many), and their other cliffs get no waterfall. Everywhere else a
## waterfall that can't reach water ends in a proper pond (POND) instead of a 3 x 2 puddle.
const WATER_FALLS := {}      # (Dec 12, 14:21: none; was {"hollow": 2, "riverlands": 1})
const POND := [7, 3]
## Dec 12 (Daniel: waterfalls need "common sense": "a substantial body of water" feeding each one, and it falls "into a
## substantial body of water"): the plunge pond is the biggest of these that fits, and the pond on top feeding the
## fall is up to FEED wide and deep.
const POND_SIZES := [[17, 8], [15, 7], [13, 6], [11, 5]]
const FEED := [13, 6]
## A cliff picked by hand where a map's river bends (x, y, w, h, the fall's left column), tried before the search:
## in Cedar Hollow, east of the bend below the camp, falling into the river where it turns south.
const WATER_FALL_SPOT := {"hollow": [63, 33, 11, 4, 64]}      # (the camp above leaves no room for a taller cliff here)      # the plunge pond: tiles wide (the fall's 3 in the middle) and deep
const MAX_RISES := {"riverside": 2, "coast": 3, "homestead": 3, "town": 4, "residential": 4, "industrial": 3, "riverlands": 5, "mountain": 8, "highlands": 10, "dry_creek": 3, "halvorsen": 3, "hollow": 4}

# ================================================================ applying
## Make the planned rises for every outdoor map (planning them the first time), after saved objects are back.
static func setup(maps: Dictionary) -> void:
	if not enabled:
		return
	if not (Game.state.get("terrain") is Dictionary) or int(Game.state.terrain.get("_v", 0)) != VERSION:
		Game.state.terrain = {"_v": VERSION, "_boulder": true}
	if not Game.state.terrain.get("_boulder", false):     # boulder rises came later: wild maps get them once (not your farm)
		Game.state.terrain.erase("riverlands"); Game.state.terrain.erase("mountain")
		Game.state.terrain["_boulder"] = true
	if not Game.state.terrain.get("_north3", false):      # Dec 13: the ridge rockier, the coast flatter (planned again once)
		Game.state.terrain.erase("mountain"); Game.state.terrain.erase("coast")
		Game.state.terrain["_north3"] = true
	if not Game.state.terrain.get("_hl2", false):      # Dec 13: the Highlands' tiers (older plans were small ledges)
		Game.state.terrain.erase("highlands")
		Game.state.terrain["_hl2"] = true
	if not Game.state.terrain.get("_home3", false):      # Dec 13: the farm's random rises go; the back rises instead
		Game.state.terrain.erase("homestead")
		Game.state.terrain["_home3"] = true
	if not Game.state.terrain.get("_falls5", false):      # Dec 12, 14:21: no surface waterfalls
		for id in Game.state.terrain.keys():
			if not (Game.state.terrain[id] is Array): continue
			for q in Game.state.terrain[id]:
				if not (q is Dictionary) or int(q.get("fall", -1)) < 0: continue
				q.fall = -1
				for kk in ["pond", "pw", "ph", "po", "into"]: q.erase(kk)
		Game.state.terrain.erase("hollow")
		for kk in ["_falls2", "_falls3", "_falls4"]: Game.state.terrain[kk] = true
		Game.state.terrain["_falls5"] = true
	if not Game.state.terrain.get("_falls3", false):      # Dec 12: no falls on the farm or in town; bigger lakes
		for id in Game.state.terrain:
			if not (Game.state.terrain[id] is Array): continue
			for q in Game.state.terrain[id]:
				if not (q is Dictionary) or int(q.get("fall", -1)) < 0: continue
				if not FALLS_MAX.has(id):
					q.fall = -1
					for kk in ["pond", "pw", "ph", "po", "into"]: q.erase(kk)
				else:
					for kk in ["pw", "ph", "po"]: q.erase(kk)
		Game.state.terrain["_falls3"] = true
	if not Game.state.terrain.get("_falls4", false):      # Dec 12: the hollow and Riverlands falls made again, bigger
		Game.state.terrain.erase("hollow"); Game.state.terrain.erase("riverlands")
		Game.state.terrain["_falls4"] = true
	if not Game.state.terrain.get("_falls2", false):      # Dec 8: the hollow's falls now drop into the river
		Game.state.terrain.erase("hollow")
		Game.state.terrain["_falls2"] = true
	for id in PLANS:
		if not maps.has(id): continue
		var m: GameMap = maps[id]
		if not Game.state.terrain.has(id):
			Game.state.terrain[id] = plan(m, id)
		if id == "riverlands":      # the coast road east (Nov 29) runs where older plans may have put a rise
			Game.state.terrain[id] = Game.state.terrain[id].filter(func(r): return not Rect2i(int(r.x), int(r.y), int(r.w), int(r.h) + 3).intersects(Rect2i(90, 34, 30, 14)))
		if id == "town" and _stale_banks(Game.state.terrain[id]):
			Game.state.terrain[id] = plan(m, id)      # Dec 5: the riverbank banks turned to stone guard posts; plan town again
		if id == "town":      # the refugee camp's bank stays flat (older plans had banks there)
			Game.state.terrain[id] = Game.state.terrain[id].filter(func(r): return not Rect2i(int(r.x), int(r.y), int(r.w), int(r.h) + 2).intersects(Refugees.CAMP))
		for r in Game.state.terrain[id]:
			apply(m, r)

## A saved town plan with a hand-placed bank in an older style (the riverbanks were turf before Dec 5).
static func _stale_banks(plans: Array) -> bool:
	for fz in FIXED.get("town", []):
		for r in plans:
			if int(r.x) == int(fz[0]) and int(r.y) == int(fz[1]) and str(r.get("style", "")) != str(fz[4]): return true
	return false

static func reset(m: GameMap) -> void:
	m.height = PackedByteArray()
	m.ramp = {}
	m.tov = {}
	m.rises = []

## Put one rise on the map: heights, solid faces, steps, the pictures, and clear natural clutter off the face.
static func apply(m: GameMap, r: Dictionary) -> void:
	if m.height.is_empty():
		m.height.resize(m.w * m.h)
	var x0 := int(r.x); var y0 := int(r.y); var x1 := x0 + int(r.w) - 1; var y1 := y0 + int(r.h) - 1
	var lv := int(r.lvl)
	var st: String = r.style
	var f: int = FACE[st]
	var sx := int(r.stairs)
	m.rises.append(r)
	if m.id == "homestead" and r.get("cleared", false):
		pass      # Dec 14: the farm's brush is cleared once; trees you plant there afterwards stay
	elif str(r.get("clear", "")) == "face":      # hand-placed in the woods: only the face, its foot and the row above
		for y in range(y1 - 1, y1 + f + 5):
			for x in range(x0 - 1, x1 + 2):
				_clear_natural(m, x, y)
	elif r.get("clear", false):      # hand-placed: clear the brush on and round the rise
		for y in range(y0, y1 + f + 3):
			for x in range(x0 - 1, x1 + 2):
				_clear_natural(m, x, y)
	if m.id == "homestead": r["cleared"] = true
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			m.height[y * m.w + x] = lv
	for k in f:
		for x in range(x0, x1 + 1):
			var y := y1 + 1 + k
			if not m.in_bounds(x, y): continue
			m.height[y * m.w + x] = lv - 1
			if x == sx or x == sx + 1:
				continue
			m.solid_mask[y * m.w + x] = 1
			_clear_natural(m, x, y)
	# steps: the bottom row of the rise and the face below it, two tiles wide
	for k in f + 1:
		for dx in 2:
			var tx := sx + dx; var ty := y1 + k
			m.ramp[GameMap.k(tx, ty)] = true
			_clear_natural(m, tx, ty)
			_ov(m, tx, ty, "terrain/%s_%s_%d_%s.png" % [str(r.get("way", "steps")), st, k, "l" if dx == 0 else "r"])
	_clear_natural(m, sx, y1 + f + 1); _clear_natural(m, sx + 1, y1 + f + 1)
	# pictures: the lip round the top, the face, a shadow at the foot
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var col := "w" if x == x0 else ("e" if x == x1 else "")
			var row := "n" if y == y0 else ("s" if y == y1 else "m")
			if row == "m" and col == "": continue
			if row == "n" and y0 == 0: row = "m"          # rising into the map's top edge: no lip there
			if row == "m" and col == "": continue
			if (x == sx or x == sx + 1) and y == y1: continue
			_ov(m, x, y, "terrain/%s_%s%s.png" % [st, row, ("_" + col) if col != "" else ""])
	for k in f:
		for x in range(x0, x1 + 1):
			if x == sx or x == sx + 1: continue
			var col := "w" if x == x0 else ("e" if x == x1 else "")
			var vb := "_b" if st == "boulder" and col == "" and x % 2 == 1 else ""      # big boulders take turns
			_ov(m, x, y1 + 1 + k, "terrain/%s_f%d%s%s.png" % [st, k + 1, ("_" + col) if col != "" else "", vb])
	for x in range(x0, x1 + 1):
		if m.in_bounds(x, y1 + f + 1): _ov(m, x, y1 + f + 1, "terrain/shadow.png")
	# the afternoon shadow on the ground east of the rise (light from the west)
	for y in range(y0, y1 + f + 1):
		if m.in_bounds(x1 + 1, y) and m.level(x1 + 1, y) < lv: _ov(m, x1 + 1, y, "terrain/shadow_e%s.png" % ("_turf" if st == "turf" else ""))
	var fx := int(r.get("fall", -1))
	if fx >= 0:
		# Dec 12: a pond on the rise feeds the fall (as deep as nothing is in the way), the fall covers the face with
		# LimeZu's animated waterfall (some with rocks in the spray), and a real pond at the foot
		for t in feed_tiles(m, r):
			m.set_tile(t.x, t.y, "water")
			m.tov.erase(GameMap.k(t.x, t.y))
			for dy in range(-1, 2):      # and no trees standing in it or leaning over it
				for dx in range(-1, 2): _clear_natural(m, t.x + dx, t.y + dy)
		var rocks := (fx * 7 + y1 * 3) % 3 == 0
		for dx in 3:
			var x := fx + dx
			m.set_tile(x, y1, "water"); _clear_natural(m, x, y1)
			m.tov.erase(GameMap.k(x, y1))
			_ov(m, x, y1, "terrain/fall_%s_top_%d.png" % [st, dx])
			for k in f:
				var kk := GameMap.k(x, y1 + 1 + k)
				m.tov.erase(kk)
				var row := str(k) if k < f - 1 or not rocks else "%dr" % k
				_ov(m, x, y1 + 1 + k, "terrain/fall_%s_%s_%d.png" % [st, row, dx])
			if not r.get("into", false) and not r.get("pond", false):      # (plans from before Dec 8)
				for y in [y1 + f + 1, y1 + f + 2]:
					m.set_tile(x, y, "water"); _clear_natural(m, x, y)
					m.tov.erase(GameMap.k(x, y))
			_ov(m, x, y1 + f + 1, "terrain/fall_foam_%d.png" % dx)
		if r.get("pond", false):
			var size := pond_size(m, r)
			if not r.has("pw"): r["pw"] = int(size[0]); r["ph"] = int(size[1])      # a plan from before keeps what it grew to
			var pts := pond_tiles(fx, y1 + f + 1, size, pond_off(r))
			for t in pts:
				m.set_tile(t.x, t.y, "water"); _clear_natural(m, t.x, t.y)
				var kk := GameMap.k(t.x, t.y)
				if not m.tov.has(kk) or not str(m.tov[kk][-1]).begins_with("terrain/fall_foam"): m.tov.erase(kk)
			# keep trees from standing in, crowding or hiding the pond (their tops reach three rows up)
			var half: int = (int(size[0]) - 3) / 2
			for y in range(y1 + f + 1, y1 + f + 2 + int(size[1]) + 3):
				for x in range(fx + pond_off(r) - half - 1, fx + pond_off(r) + 3 + half + 1):
					_clear_natural(m, x, y)
		else:
			for y in range(y1 + f + 1, y1 + f + 4):      # keep trees from standing in or hiding the pool
				for x in range(fx - 3, fx + 6):
					_clear_natural(m, x, y)

## The plunge pond under a fall whose left column is fx, starting at row y: size = [wide, deep], centred on the fall,
## its lower rows drawn in and its sides wobbling a little so it reads as a pond, not a box; off shifts it sideways
## (up to the far side of the fall), to keep clear of the steps. ([7, 3] is the pond
## from before Dec 12, its bottom corners rounded off.)
static func pond_tiles(fx: int, y: int, size: Array = POND, off := 0) -> Array:
	var out := []
	var w := int(size[0]); var d := int(size[1])
	var half: int = (w - 3) / 2
	fx += off      # shifted sideways (off the steps), still under the whole fall
	if w <= 7:      # the small pond from before Dec 12: bottom corners rounded off
		for k in d:
			for x in range(fx - half, fx + 3 + half):
				if k == d - 1 and (x == fx - half or x == fx + 2 + half): continue
				out.append(Vector2i(x, y + k))
		return out
	# Dec 12: a rounded lake, widest along the cliff and curving in toward the far bank, its sides wobbling a little
	for k in d:
		var t := (float(k) + 0.5) / float(d)
		var shrink := float(half) * (1.0 - sqrt(maxf(0.0, 1.0 - t * t * 0.85)))
		var wl := int(round(shrink)) + (1 if k > 0 and (fx * 7 + k * 3) % 5 == 0 else 0)
		var wr := int(round(shrink)) + (1 if k > 0 and (fx * 5 + k * 11) % 5 == 1 else 0)
		for x in range(fx - half + wl, fx + 3 + half - wr):
			out.append(Vector2i(x, y + k))
	return out

## The plunge pond's size: the plan's, or for a plan from before Dec 12 the biggest that now fits (else the old one).
static func pond_size(m: GameMap, r: Dictionary) -> Array:
	if r.has("pw"): return [int(r.pw), int(r.ph)]
	var y1 := int(r.y) + int(r.h) - 1
	var f: int = FACE[str(r.style)]
	for size in POND_SIZES:
		for off in pond_offs(size):
			if pond_fits(m, r, int(r.fall), y1 + f + 1, size, off):
				r["po"] = off
				return size
	r["po"] = 0
	return POND

## The plan's sideways shift for its pond (see pond_tiles).
static func pond_off(r: Dictionary) -> int:
	return int(r.get("po", 0))

## The shifts to try for a pond of this size, nearest the middle first.
static func pond_offs(size: Array) -> Array:
	var half: int = (int(size[0]) - 3) / 2
	var out := [0]
	for k in range(1, half + 1): out += [-k, k]
	return out

## A pond fits when every tile of it is bare ground at the foot, clear of the steps, and there's open ground all the
## way round it (so it never cuts anything off: you can always walk round).
static func pond_fits(m: GameMap, r: Dictionary, fx: int, y: int, size: Array, off := 0) -> bool:
	var x0 := int(r.x); var x1 := x0 + int(r.w) - 1
	var sx := int(r.stairs)
	var pts := pond_tiles(fx, y, size, off)
	var inside := {}
	for t in pts: inside[t] = true
	for t in pts:
		if not _wettable(m, t) or m.level(t.x, t.y) != int(r.get("lvl", 1)) - 1: return false
		if absi(t.x - sx) <= 1 or absi(t.x - sx - 1) <= 1: return false      # not across the foot of the steps
	for t in pts:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var q := Vector2i(t.x + dx, t.y + dy)
				if inside.has(q): continue
				if q.y < y and q.x >= x0 and q.x <= x1: continue      # the cliff face above
				if not m.in_bounds(q.x, q.y) or m.level(q.x, q.y) != int(r.get("lvl", 1)) - 1 or m.is_ramp(q.x, q.y): return false
				if not (str(m.tile_at(q.x, q.y)) in GROUND + ["road", "pave", "water"]): return false
				if m.structure_at(q.x, q.y) != null: return false
				var o = m.get_obj(q.x, q.y)
				if o != null and not NATURAL.has(str(o.type)): return false
	return true

## Ground that can become pond: grass, dirt or sand (or water already), nothing built or tilled, only wild things on it.
static func _wettable(m: GameMap, t: Vector2i) -> bool:
	if not m.in_bounds(t.x, t.y): return false
	if str(m.tile_at(t.x, t.y)) == "water": return true
	if not str(m.tile_at(t.x, t.y)) in GROUND: return false
	if m.structure_at(t.x, t.y) != null or m.is_clear(t.x, t.y) or m.soil.has(GameMap.k(t.x, t.y)) or m.is_ramp(t.x, t.y): return false
	var o = m.get_obj(t.x, t.y)
	return o == null or NATURAL.has(str(o.type))

## The pond on top that feeds a fall: up to FEED wide and deep behind the lip, row by row from the lip back while the
## ground is free, keeping clear of the steps and the rise's sides, and never the back row (so both halves of the
## rise still join up behind it).
static func feed_tiles(m: GameMap, r: Dictionary) -> Array:
	var fx := int(r.fall)
	var x0 := int(r.x); var x1 := x0 + int(r.w) - 1; var y0 := int(r.y); var y1 := y0 + int(r.h) - 1
	var sx := int(r.stairs)
	var depth := mini(int(FEED[1]), y1 - y0 - 1)
	var half: int = (int(FEED[0]) - 3) / 2
	# lean away from the steps (or the rise's sides), still behind the whole fall
	var lo := fx - half; var hi := fx + 2 + half
	var sh := 0
	if sx > fx and hi >= sx - 1: sh = -mini(half, hi - (sx - 2))
	elif sx < fx and lo <= sx + 2: sh = mini(half, (sx + 3) - lo)
	if lo + sh <= x0: sh = maxi(sh, x0 + 1 - lo)
	if hi + sh >= x1: sh = mini(sh, x1 - 1 - hi)
	var out := []
	var prev := {}      # the columns of the row in front: each row joins on to it, so the lake is one piece
	for x in range(fx, fx + 3): prev[x] = true
	for k in range(1, depth + 1):
		var y := y1 - k
		var inset := 1 if k == depth and depth >= 2 else (1 if k == depth - 1 and depth >= 4 else 0)
		var rlo := fx - half + inset + sh
		var rhi := fx + 2 + half - inset + sh
		var can := func(x: int) -> bool:
			if x < rlo or x > rhi or x <= x0 or x >= x1: return false
			if x >= sx - 1 and x <= sx + 2: return false
			return (k == 1 and x >= fx and x <= fx + 2) or _wettable(m, Vector2i(x, y))
		var row := {}
		for x in prev:
			if can.call(x): row[x] = true
		if row.is_empty(): break
		for x in row.keys():      # spread sideways from there
			var xl: int = x - 1
			while can.call(xl) and not row.has(xl):
				row[xl] = true; xl -= 1
			var xr: int = x + 1
			while can.call(xr) and not row.has(xr):
				row[xr] = true; xr += 1
		for x in row: out.append(Vector2i(x, y))
		prev = row
	return out

## A fall at fx drops straight into water already there: the face columns are dry land and the row under them is water.
static func _into_water(m: GameMap, fx: int, y1: int, f: int) -> bool:
	for dx in 3:
		if str(m.tile_at(fx + dx, y1 + f + 1)) != "water": return false
	return true

static func _ov(m: GameMap, x: int, y: int, path: String) -> void:
	if not m.in_bounds(x, y): return
	var kk := GameMap.k(x, y)
	if not m.tov.has(kk): m.tov[kk] = []
	m.tov[kk].append(path)

static func _clear_natural(m: GameMap, x: int, y: int) -> void:
	var o = m.get_obj(x, y)
	if o != null and NATURAL.has(str(o.type)) and not o.get("keep", false):
		m.remove_obj(int(o.x), int(o.y))

# ================================================================ planning
## Choose rises for a map: random rectangles (seeded by the world), each kept only if it fits.
static func plan(m: GameMap, id: String) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash("terrain|%s|%d" % [id, int(Game.state.get("seed", 0))])
	var kept := []
	var reach0 := _reach(m)
	for fz in FIXED.get(id, []):
		if kept.size() >= int(MAX_RISES.get(id, 3)): break
		var fc := {"x": fz[0], "y": fz[1], "w": fz[2], "h": fz[3], "lvl": 1, "style": fz[4], "stairs": -1, "clear": true}
		if fz.size() > 5 and str(fz[5]) != "": fc.way = fz[5]
		if fz.size() > 6: fc.clear = fz[6]
		if fz.size() > 7: fc.lvl = int(fz[7])      # Dec 13: a hand-placed rise can sit on another (the Highlands' tiers)
		if fz.size() > 8: fc.at = int(fz[8])      # ... with its steps as near this column as they fit
		if fz.size() > 9: fc.keep = fz[9]      # ... and keeping what was built on top of it (buildings, camps)
		if fz.size() > 10: fc.tier_fall = fz[10]      # ... and a lake on top that spills down its face into a pool on the tier below (Dec 13)
		var got0 := _try(m, fc, r, reach0)
		if not got0.is_empty():
			kept.append(got0)
			reach0 = _reach(m)
	# Dec 8: cliffs on the bank whose waterfall drops straight into the river or lake
	if WATER_FALLS.has(id):
		var cands := []      # [fall's left column, the rise's bottom row]
		for fx in range(2, m.w - 4):
			for y1 in range(4, m.h - 4):
				if _into_water(m, fx, y1, FACE.earth): cands.append(Vector2i(fx, y1))
		for i in range(cands.size() - 1, 0, -1):
			var j := r.randi_range(0, i)
			var tmp: Vector2i = cands[i]; cands[i] = cands[j]; cands[j] = tmp
		cands = [Vector2i(-1, -1)] + cands      # first the spot chosen by hand, if the map has one
		var made := 0
		var tries := 0
		for cd in cands:
			if made >= int(WATER_FALLS[id]) or tries >= 60: break
			if kept.any(func(q): return absi(int(q.get("fall", -99)) - cd.x) < 16): continue      # two falls well apart
			var rw := r.randi_range(11, 15)      # Dec 12: big enough for a real lake on top
			var rh := r.randi_range(5, 8)
			var spot: Array = WATER_FALL_SPOT.get(id, [])
			if cd.x < 0:
				if spot.is_empty(): continue
				cd = Vector2i(int(spot[4]), int(spot[1]) + int(spot[3]) - 1); rw = int(spot[2]); rh = int(spot[3])
			var y0: int = cd.y - rh + 1
			if y0 < 1: continue
			# the fall anywhere along the cliff, as long as its top is on dry land
			var x0 := -1
			var oxs := range(cd.x - rw + 4, cd.x)
			oxs.shuffle()
			if not spot.is_empty() and cd == Vector2i(int(spot[4]), int(spot[1]) + int(spot[3]) - 1): oxs = [int(spot[0])]
			for ox in oxs:
				if ox < 1 or ox + rw >= m.w - 1: continue
				var dry := true      # the top on dry land, not over a trail or the dock (paths stay on the level); the face may stand in the water
				for yy in range(y0, cd.y + FACE.earth + 1):
					for xx in range(ox, ox + rw):
						var tt := str(m.tile_at(xx, yy))
						if tt in ["dirt", "bridge", "road", "pave"] or (tt == "water" and yy <= cd.y): dry = false
				if dry: x0 = ox; break
			if x0 < 0: continue
			tries += 1
			# boulders and big stumps on the bank make way too (put back if the cliff doesn't fit)
			var snap: Dictionary = m.objects.duplicate()
			var snap_solid: PackedByteArray = m.solid_mask.duplicate()
			for yy in range(y0 - 1, cd.y + FACE.earth + 3):
				for xx in range(x0 - 1, x0 + rw + 1):
					var o = m.get_obj(xx, yy) if m.in_bounds(xx, yy) else null
					if o != null and (NATURAL.has(str(o.type)) or str(o.type) in ["boulder", "big_stump"]): m.remove_obj(int(o.x), int(o.y))
			var got := _try(m, {"x": x0, "y": y0, "w": rw, "h": rh, "lvl": 1, "style": "earth", "stairs": -1, "clear": true, "want_fall": true, "fall_at": cd.x}, r, reach0)
			if got.is_empty():
				m.objects.clear()
				m.objects.merge(snap)
				m.solid_mask = snap_solid
				continue
			got.erase("want_fall"); got.erase("fall_at")
			kept.append(got)
			reach0 = _reach(m)
			made += 1
	# Dec 12: one big cliff made for a waterfall, a lake on top and a lake at its foot (wild maps)
	if FALLS_MAX.has(id) and not WATER_FALLS.has(id):
		var fst := "stone" if id in ["mountain", "coast"] else "earth"
		var fspots := []
		for yy in range(0, m.h - 22, 2):
			for xx in range(2, m.w - 20, 2):
				fspots.append(Vector2i(xx, yy))
		for i in range(fspots.size() - 1, 0, -1):
			var j := r.randi_range(0, i)
			var tmp: Vector2i = fspots[i]; fspots[i] = fspots[j]; fspots[j] = tmp
		var ftries := 0
		for sp in fspots:
			if ftries >= 40 or kept.size() >= int(MAX_RISES.get(id, 3)): break
			var fw := r.randi_range(int(FALL_RISE[0]), int(FALL_RISE[1]))
			var fh := r.randi_range(int(FALL_RISE[2]), int(FALL_RISE[3]))
			if not _quick_ok(m, sp.x, sp.y, fw, fh + FACE[fst] + 5): continue      # room for the lake below
			ftries += 1
			why["fallrise_" + id] = int(why.get("fallrise_" + id, 0)) + 1
			var snap_o: Dictionary = m.objects.duplicate()
			var snap_s: PackedByteArray = m.solid_mask.duplicate()
			for yy in range(sp.y - 2, sp.y + fh + FACE[fst] + 11):
				for xx in range(sp.x - 4, sp.x + fw + 4):
					var o = m.get_obj(xx, yy) if m.in_bounds(xx, yy) else null
					if o != null and NATURAL.has(str(o.type)): m.remove_obj(int(o.x), int(o.y))
			var gf := _try(m, {"x": sp.x, "y": sp.y, "w": fw, "h": fh, "lvl": 1, "style": fst, "stairs": -1, "force_fall": true}, r, _reach(m))
			if gf.is_empty():
				m.objects.clear()
				m.objects.merge(snap_o)
				m.solid_mask = snap_s
				continue
			gf.erase("force_fall")
			kept.append(gf)
			reach0 = _reach(m)
			break
	# one proper hill with a second level, where a map has room for it (Nov 23: the farm hardly ever got one)
	if HILL.has(id):
		var hz: Array = HILL[id]
		# every spot on a coarse grid, in a seeded order, so a crowded map still finds its one hill
		var spots := []
		for yy in range(4, m.h - 14, 2):
			for xx in range(4, m.w - 15, 2):
				spots.append(Vector2i(xx, yy))
		# or leaning on the top, left or right edge of the map (the land rising to the hills); -1 = right edge
		for xx in range(2, m.w - 15, 2): spots.append(Vector2i(xx, 0))
		for yy in range(2, m.h - 14, 2):
			spots.append(Vector2i(0, yy))
			spots.append(Vector2i(-1, yy))
		for i in range(spots.size() - 1, 0, -1):
			var j := r.randi_range(0, i)
			var tmp: Vector2i = spots[i]; spots[i] = spots[j]; spots[j] = tmp
		var tries := 0
		for sp in spots:
			if tries >= int(hz[1]) or kept.size() + 2 > int(MAX_RISES.get(id, 3)) + 1: break
			var hw := r.randi_range(9, 13)
			var hh := r.randi_range(7, 9)
			if sp.x == -1: sp.x = m.w - hw
			if not _quick_ok(m, sp.x, sp.y, hw, hh + FACE[hz[0]] + 1): continue
			tries += 1
			# thin the trees and brush right round it first, so it doesn't box in little pockets of ground
			var snap_obj: Dictionary = m.objects.duplicate()
			var snap_solid: PackedByteArray = m.solid_mask.duplicate()
			var snap_tiles = m.tiles.duplicate()
			for yy in range(sp.y - 2, sp.y + hh + FACE[hz[0]] + 3):
				for xx in range(sp.x - 2, sp.x + hw + 2):
					var o = m.get_obj(xx, yy) if m.in_bounds(xx, yy) else null
					if o != null and NATURAL.has(str(o.type)): m.remove_obj(int(o.x), int(o.y))
			var r0 := _reach(m)
			var gh := _try(m, {"x": sp.x, "y": sp.y, "w": hw, "h": hh, "lvl": 1, "style": hz[0], "stairs": -1}, r, r0)
			if gh.is_empty():
				m.objects.clear()
				m.objects.merge(snap_obj)
				m.solid_mask = snap_solid
				continue
			reach0 = _reach(m)
			var top := {}
			for k in 6:
				var tw := hw - r.randi_range(4, 6)
				var tx: int = sp.x + r.randi_range(1, hw - tw - 1)
				if sp.x == 0: tx = 0
				elif sp.x + hw == m.w: tx = m.w - tw
				var ty: int = 0 if sp.y == 0 else sp.y + 1
				top = _try(m, {"x": tx, "y": ty, "w": tw, "h": hh - (3 if sp.y == 0 else 4), "lvl": 2, "style": hz[0], "stairs": -1}, r, reach0)
				if not top.is_empty(): break
			if top.is_empty():
				# no room for the top: take the hill away again and look elsewhere
				reset(m)
				m.objects.clear()
				m.objects.merge(snap_obj)
				m.solid_mask = snap_solid
				m.tiles = snap_tiles
				for q in kept: apply(m, q)
				reach0 = _reach(m)
				continue
			kept.append(gh)
			kept.append(top)
			reach0 = _reach(m)
			break
	for p in PLANS[id]:
		for i in int(p[1]):
			if kept.size() >= int(MAX_RISES.get(id, 3)): break
			var st: String = p[0]
			var sz: Array = SIZES.get(id, [7, 16, 5, 10] if st not in ["turf", "boulder"] else [5, 11, 4, 7])
			var rw := r.randi_range(int(sz[0]), int(sz[1]))
			var rh := r.randi_range(int(sz[2]), int(sz[3]))
			var x := r.randi_range(1, maxi(1, m.w - rw - 1))
			var y := r.randi_range(1, maxi(1, m.h - rh - FACE[st] - 3))
			if p[2] and r.randf() < 0.3:      # now and then a cliff leans on an edge of the map (the land rising to the hills)
				match r.randi() % 3:
					0: y = 0
					1: x = 0
					2: x = m.w - rw
			elif p[2]:      # most stand out in the open, where you'll see them, away from the border trees
				x = r.randi_range(6, maxi(6, m.w - rw - 6))
				y = r.randi_range(5, maxi(5, m.h - rh - FACE[st] - 7))
			if id == "mountain" and st in ["earth", "stone"]:      # Dec 13 (Daniel): brown rock low down, grey rock as you climb north
				st = "earth" if y + rh / 2 >= 17 else "stone"
			var cand := {"x": x, "y": y, "w": rw, "h": rh, "lvl": 1, "style": st, "stairs": -1}
			var got := _try(m, cand, r, reach0)
			if got.is_empty(): continue
			kept.append(got)
			reach0 = _reach(m)
			# a second level on the bigger ones
			if rw >= 10 and rh >= 7 and r.randf() < 0.6:
				var c2 := {"x": x + r.randi_range(1, 3), "y": y if y == 0 else y + 1, "w": rw - r.randi_range(4, 6), "h": rh - 4, "lvl": 2, "style": st, "stairs": -1}
				var got2 := _try(m, c2, r, reach0)
				if not got2.is_empty():
					kept.append(got2)
					reach0 = _reach(m)
	# leave the map as it was: setup() applies the kept rises again in order
	reset(m)
	return kept

## A cheap first look for the hill search: nothing built, no soil, no water or road in the rectangle.
static func _quick_ok(m: GameMap, x: int, y: int, w: int, h: int) -> bool:
	if x < 0 or y < 0 or x + w > m.w or y + h >= m.h: return false
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			if m.is_clear(xx, yy) or m.structure_at(xx, yy) != null or m.soil.has(GameMap.k(xx, yy)): return false
			if not str(m.tile_at(xx, yy)) in GROUND: return false
	return true

## Check a candidate rise and pick its steps; on success it stays applied and is returned (with its steps).
static var why := {}      # why candidates were turned down (for tuning)

static func _no(reason: String) -> Dictionary:
	why[reason] = int(why.get(reason, 0)) + 1
	return {}

static func _try(m: GameMap, c: Dictionary, r: RandomNumberGenerator, reach0: Dictionary) -> Dictionary:
	if not c.get("clear", false):
		return _try2(m, c, r, reach0)
	var objs0: Dictionary = m.objects.duplicate()      # brush cleared for a hand-placed rise comes back if it doesn't fit
	var got := _try2(m, c, r, reach0)
	if got.is_empty():
		m.objects.clear()
		m.objects.merge(objs0)
	return got

static func _try2(m: GameMap, c: Dictionary, r: RandomNumberGenerator, reach0: Dictionary) -> Dictionary:
	var x0 := int(c.x); var y0 := int(c.y); var x1 := x0 + int(c.w) - 1; var y1 := y0 + int(c.h) - 1
	var f: int = FACE[c.style]
	var lv := int(c.lvl)
	# hand-placed rises only need one row under the face (Dec 5: the town's stone riverbanks sit a row from the map's foot)
	var foot := 1 if c.get("clear", false) else 2
	if x0 < 0 or y0 < 0 or x1 >= m.w or y1 + f + foot >= m.h or c.w < 4 or c.h < 3: return _no("bounds")
	if m.id == "town" and Rect2i(x0 - 1, y0, int(c.w) + 2, int(c.h) + f + 2).intersects(Refugees.CAMP): return _no("refugee camp")
	for y in range(y0 - 1, y1 + f + 2):
		for x in range(x0 - 1, x1 + 2):
			if not m.in_bounds(x, y): continue
			var inside := x >= x0 and x <= x1 and y >= y0 and y <= y1 + f
			if m.is_ramp(x, y): return _no("ramp")
			if inside and c.get("keep", false) and x > x0 and x < x1 and y <= y1 - 3:
				# Dec 13: a plateau with buildings and camps already standing on it (Highlands): only the ground has to be right
				if not str(m.tile_at(x, y)) in GROUND + ["road", "pave"]: return _no("tile:" + str(m.tile_at(x, y)))
				if m.level(x, y) != lv - 1: return _no("level")
				continue
			if inside:
				var bluff: bool = c.get("want_fall", false) and y > y1 and str(m.tile_at(x, y)) == "water"      # a cliff face standing in the river
				if not bluff and not str(m.tile_at(x, y)) in GROUND: return _no("tile:" + str(m.tile_at(x, y)))
				if m.level(x, y) != lv - 1: return _no("level")
				if m.soil.has(GameMap.k(x, y)) or m.structure_at(x, y) != null or m.is_clear(x, y): return _no("clear/structure/soil")
				var o = m.get_obj(x, y)
				# big rocks and stumps may sit up on top, well in from the edges (you climb up to clear them)
				var on_top: bool = x >= x0 + 1 and x <= x1 - 2 and y >= y0 + 1 and y <= y1 - 2
				if o != null and not NATURAL.has(str(o.type)) and not (on_top and str(o.type) in ["boulder", "big_stump", "fruit_tree"]) and str(o.type) != "rock_cave": return _no("obj:" + str(o.type))
			elif m.structure_at(x, y) != null:
				return _no("near structure")
	for stc in ([] if c.get("keep", false) else m.structures):      # Dec 12: never over the ground in front of a door (the Riverlands cabin's deck steps)
		if not stc.has("door_x"): continue
		var front := Rect2i(int(stc.door_x) - 1, int(stc.y) + int(stc.h), 3, 3)
		if front.intersects(Rect2i(x0 - 1, y0 - 1, int(c.w) + 2, int(c.h) + f + 2)): return _no("door front")
	if c.get("clear", false):
		for y in range(y1 - 1 if str(c.clear) == "face" else y0, y1 + f + (5 if str(c.clear) == "face" else 3)):
			for x in range(x0 - 1, x1 + 2):
				if m.in_bounds(x, y): _clear_natural(m, x, y)
	for w in ([] if c.get("keep", false) else m.warps):      # (Dec 13: a plateau that keeps its buildings keeps their doors too)
		if w.get("to", "") == FarmCave.ID: continue      # Dec 21: the farm cave opens at the foot of the back cliff on purpose
		if Rect2i(int(w.x) - 2, int(w.y) - 2, int(w.get("w", 1)) + 4, int(w.get("h", 1)) + 4).intersects(Rect2i(x0, y0, int(c.w), int(c.h) + f)): return _no("warp")
	# steps: somewhere along the front whose foot is open ground on the level below
	var opts := []
	for sx in range(x0 + 1, x1 - 1):
		var ok := true
		for dx in 2:
			var fy := y1 + f + 1
			if m.is_solid(sx + dx, fy) and not NATURAL.has(str(_type_at(m, sx + dx, fy))): ok = false
			if not str(m.tile_at(sx + dx, fy)) in GROUND + ["road", "pave"]: ok = false
			if m.level(sx + dx, fy) != lv - 1: ok = false
		if ok: opts.append(sx)
	if c.has("fall_at"):      # a river cliff: the steps keep clear of the waterfall
		var fa := int(c.fall_at)
		opts = opts.filter(func(sx): return not (fa + 2 >= sx - 1 and fa <= sx + 2))
	if opts.is_empty(): return _no("no steps")
	var near_x: int = int(c.at) if c.has("at") else (x0 + x1) / 2
	opts.sort_custom(func(a, b): return absi(a - near_x) < absi(b - near_x))
	var c2 := c.duplicate()
	c2.stairs = opts[0] if c.has("at") else opts[mini(opts.size() - 1, r.randi() % 3)]
	c2["way"] = str(c.way) if c.has("way") else ("trail" if r.randf() < float(TRAIL.get(c.style, 0.0)) else "steps")
	c2["fall"] = -1
	var n_falls: int = m.rises.filter(func(q): return int(q.get("fall", -1)) >= 0).size()
	if c.get("want_fall", false):
		# Dec 8: a cliff on the bank of the river: its waterfall drops straight into the water
		var wet := []
		for fx in range(x0 + 1, x1 - 2):
			if fx + 2 >= int(c2.stairs) - 1 and fx <= int(c2.stairs) + 2: continue
			if _into_water(m, fx, y1, f): wet.append(fx)
		if wet.is_empty(): return _no("no water below")
		c2.fall = int(c.fall_at) if wet.has(int(c.get("fall_at", -1))) else wet[wet.size() / 2]
		c2["into"] = true
	elif WATER_FALLS.has(m.id):
		pass      # these maps only have waterfalls that drop into their river or lake
	elif (c.get("tier_fall", false) and c.style in ["earth", "stone"]) or (FALLS_MAX.has(m.id) and c.style in ["earth", "stone"] and lv == 1 \
			and int(c.w) >= int(FALL_MIN[0]) and int(c.h) >= int(FALL_MIN[1]) \
			and (c.get("force_fall", false) or r.randf() < FALL_CHANCE) and n_falls < int(FALLS_MAX.get(m.id, 1))):
		var falls := []
		for size in POND_SIZES:      # the biggest pond that fits anywhere along the face
			for fx in range(x0 + 1, x1 - 2):
				if fx + 2 >= int(c2.stairs) - 1 and fx <= int(c2.stairs) + 2: continue      # keep the fall away from the way up
				for off in pond_offs(size):
					if pond_fits(m, c2, fx, y1 + f + 1, size, off): falls.append([fx, size, off]); break
			if not falls.is_empty(): break
		if falls.is_empty() and c.get("force_fall", false): return _no("no fall spot")
		if not falls.is_empty():
			var pick: Array = falls[r.randi() % falls.size()]
			c2.fall = int(pick[0])
			c2["pond"] = true
			c2["pw"] = int(pick[1][0]); c2["ph"] = int(pick[1][1]); c2["po"] = int(pick[2])
		else: _no("no fall spot")
	# apply on a copy of the map's state, then check nothing got cut off
	var keep := {"height": m.height.duplicate(), "ramp": m.ramp.duplicate(), "tov": m.tov.duplicate(true), "rises": m.rises.duplicate(),
		"solid": m.solid_mask.duplicate(), "objects": m.objects.duplicate(), "tiles": m.tiles.duplicate()}
	for attempt in 2:
		if attempt == 1:
			if int(c2.fall) < 0 or c.get("want_fall", false): break
			c2.fall = -1      # the pool got in the way: try the same rise without a waterfall
			c2.erase("pond"); c2.erase("pw"); c2.erase("ph"); c2.erase("po")
			_no("fall dropped")
		apply(m, c2)
		var after := _reach(m)
		var lost := 0
		var nook := 0
		for kk in reach0:
			if not after.has(kk):
				var t := GameMap.unk(kk)
				var covered: bool = t.x >= x0 and t.x <= x1 and t.y >= y0 and t.y <= y1 + f
				if int(c2.fall) >= 0 and t.x >= int(c2.fall) and t.x <= int(c2.fall) + 2 and t.y <= y1 + f + 2 and _bare(m, t): covered = true      # the pool (unless it blocks the way to a sign or chest)
				if c2.get("pond", false) and pond_tiles(int(c2.fall), y1 + f + 1, pond_size(m, c2), pond_off(c2)).has(t) and _bare(m, t): covered = true
				if not covered:
					# a tile or two boxed in beside a waterfall pool is fine if nothing is there
					if int(c2.fall) >= 0 and absi(t.y - (y1 + f + 1)) <= 2 and _bare(m, t): nook += 1
					else: lost += 1
		if nook > 3: lost += nook
		# and you can actually get to the steps (not walled in by trees)
		var top_ok: bool = after.has(GameMap.k(int(c2.stairs), y1)) or after.has(GameMap.k(int(c2.stairs) + 1, y1))
		if lost == 0 and after.size() > 0 and top_ok:
			if int(c2.fall) >= 0: _no("fall kept")
			return c2
		m.height = keep.height.duplicate(); m.ramp = keep.ramp.duplicate(); m.tov = keep.tov.duplicate(true); m.rises = keep.rises.duplicate()
		m.solid_mask = keep.solid.duplicate(); m.tiles = keep.tiles.duplicate()
		m.objects.clear()      # in place: the saved map state shares this dictionary
		m.objects.merge(keep.objects)
		_no("cuts off %d" % mini(lost, 50) if lost < 50 else "cuts off 50+")
	return {}

## Nothing there or next to it (a sign or chest beside a boxed-in tile would be cut off too).
static func _bare(m: GameMap, t: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var o = m.get_obj(t.x + dx, t.y + dy)
			if o != null and not NATURAL.has(str(o.type)): return false
	return true

static func _type_at(m: GameMap, x: int, y: int) -> String:
	var o = m.get_obj(x, y)
	return str(o.type) if o != null else ""

## Every tile you can walk to from the map's first way in (respecting levels and steps).
static func _reach(m: GameMap) -> Dictionary:
	var start := Vector2i(-1, -1)
	for w in m.warps:
		for dy in range(-1, int(w.get("h", 1)) + 1):
			for dx in range(-1, int(w.get("w", 1)) + 1):
				var t := Vector2i(int(w.x) + dx, int(w.y) + dy)
				if m.in_bounds(t.x, t.y) and not m.is_solid(t.x, t.y): start = t; break
			if start.x >= 0: break
		if start.x >= 0: break
	if start.x < 0: return {}
	var seen := {GameMap.k(start.x, start.y): true}
	var q := [start]
	var head := 0
	while head < q.size():
		var c: Vector2i = q[head]
		head += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not m.in_bounds(n.x, n.y): continue
			var kk := GameMap.k(n.x, n.y)
			if seen.has(kk) or m.is_solid(n.x, n.y) or not m.can_step(c.x, c.y, n.x, n.y): continue
			seen[kk] = true
			q.append(n)
	return seen
