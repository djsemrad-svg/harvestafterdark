class_name Yard
extends RefCounted
## The workshop yard (Dec 13, Daniel: "a ground level patio area that is decoratively fenced ... useful for the
## different crafting tables/stations ... short dividing walls or other organization structure ... space for storage",
## with upgrades that come with the house upgrades). He let me choose between building it outright and an early
## mission for Jo; it's the mission: from spring 8 (the first week has you making a Workbench on day 2, a chest on day
## 7 and mining copper for the bigger benches, so the second week is when benches pile up) Jo offers to lay it if you
## bring her 60 wood, 40 stone and 15 fiber at Mercer Workshop. She builds it overnight.
##
## Where: east of the path from the front door, x 14..27, y 9..16, a low LimeZu fence round it with the way in on the
## west side, off the path. Inside, a walkway across the middle (rows 12 and 13) and two rows of bays either side of
## it, split by knee-high stone walls: one bay four tiles wide for the Workbench (4 x 2) and two three wide for the
## 3 x 2 benches in each row. The storage shed takes the top-right bay. Nothing says what it's for; the shape does.
##
## Tiers follow Hal's work inside the farmhouse (Game.house_level):
##   1 (when Jo builds it): packed gravel, a cobbled walkway, a brown picket fence, the brown shed (48 slots), a lantern
##   2 (house level 2): light herringbone pavers, a mossy cobbled walkway, a white picket fence, a lamp post that lights
##     the yard at night, the shed takes 72
##   3 (house level 3): a herringbone walkway, the bigger blue and white shed (96 slots)
## Pictures: tools/yard_art.py. What you place in the yard stays when it changes tier; the shed keeps what's in it.
##
## Dec 14 (Daniel: "the patio should be smaller and increase in scale by either a. house upgrades"): it starts 8 wide
## and grows westward, 11 at house level 2 and 14 at level 3. The side by the house, the shed and the walkway stay put,
## so nothing you placed ends up in the way. There is a gate on the house side too, with the lantern just outside it.

const RECT := Rect2i(14, 9, 14, 8)      # the full size: the ground it may grow into
const RECTS := [Rect2i(14, 9, 14, 8), Rect2i(20, 9, 8, 8), Rect2i(17, 9, 11, 8), Rect2i(14, 9, 14, 8)]      # by tier
const GATE := [12, 13]          # rows of the two ways in
const AISLE := [12, 13]         # the walkway across the middle
const DIVIDERS := [[], [], [23], [19, 23]]      # by tier: knee walls between the bays, top and bottom rows
const SHED := Vector2i(24, 10)  # the shed's top-left tile (3 wide, 2 deep)
const MATS := [["wood", 60], ["stone", 40], ["fiber", 15]]
const OFFER_DAY := 8
const SHED_SLOTS := [0, 48, 72, 96]
const FENCE_TEXT := "A low picket fence round the work yard."

static func built() -> bool:
	return not Game.state.is_empty() and Game.state.get("flags", {}).get("yard", false)

static func tier() -> int:
	if not built(): return 0
	var hl := Game.house_level()
	return 3 if hl >= 3 else (2 if hl >= 2 else 1)

static func rect() -> Rect2i:
	return RECTS[tier()]

## Crops on ground the yard is about to cover are lifted and their seeds come back. Returns how many were lifted,
## with the seeds that wouldn't fit in your pack put in `spill`.
static func _lift_crops(m: GameMap, r: Rect2i, spill: Dictionary) -> int:
	var back := {}
	var n := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var kk := GameMap.k(x, y)
			var s = m.soil.get(kk)
			if s == null: continue
			if s.get("crop") != null and not s.crop.get("dead", false):
				var seed := seed_for(str(s.crop.id))
				if seed != "": back[seed] = int(back.get(seed, 0)) + 1; n += 1
			m.soil.erase(kk)
			m.tov.erase(kk)
	for id in back:
		var left := Game.add_item(id, int(back[id]), {"silent": true})
		if left > 0: spill[id] = left
	return n

static func register(d) -> void:
	for p in ["tl", "t", "tr", "l", "r", "bl", "b", "br"]:
		d.obj_defs["yd_fence_" + p] = {"solid": true, "fixture": true, "unbreakable": true, "name": "Yard fence", "text": FENCE_TEXT}
	for p in ["top", "mid", "bot"]:
		d.obj_defs["yd_wall_" + p] = {"solid": true, "fixture": true, "unbreakable": true, "name": "Stone divider",
			"text": "A knee-high stone wall between two bays. Room enough on either side for a bench."}
	d.obj_defs["yd_shed"] = {"solid": true, "fixture": true, "unbreakable": true, "storage": SHED_SLOTS[1], "name": "Yard Shed"}
	d.obj_defs["yd_lantern"] = {"solid": true, "fixture": true, "unbreakable": true, "name": "Lantern", "light": 44, "text": "Jo's old camp lantern, hung where the walkway ends."}
	d.obj_defs["yd_lamp"] = {"solid": true, "fixture": true, "unbreakable": true, "name": "Lamp post", "light": 96, "text": "A lamp post Hal salvaged off Mill Road. It lights the whole yard after dark."}
	d.obj_defs["yd_pot"] = {"solid": true, "fixture": true, "unbreakable": true, "name": "Planter"}
	d.obj_defs["yd_cart"] = {"solid": true, "fixture": true, "unbreakable": true, "name": "Tool cart", "text": "Spades, a rake and a hand fork, all oiled. Jo's idea of a housewarming present."}
	d.quests.append({"id": "q_yard", "title": "A Place to Work", "giver": "jo", "type": "yard", "count": 1, "requires_flag": "yard_offer",
		"desc": "Jo can lay out a work yard beside your house: a fenced patio with bays for your benches and a shed for your things. Bring her 60 Wood, 40 Stone and 15 Fiber at Mercer Workshop.",
		"reward": {"money": 100}})
	d.shops.workshop.stock.insert(0, {"service": "yard", "name": "Lay out a work yard", "price": 0, "mats": MATS,
		"desc": "Jo lays out a small fenced work yard by your farmhouse overnight: a gravel patio for your benches and a storage shed. It grows as Hal upgrades the house. Needs 60 Wood, 40 Stone and 15 Fiber."})
	d.npcs.jo.dialogue.generic.append("Benches out in the weather all spread over the grass? Bring me wood, stone and some fiber and I'll give you a proper yard.")

## Each load (after the terrain): the yard as it stands now
static func setup(maps: Dictionary) -> void:
	if maps.has("homestead") and built(): apply(maps.homestead)

## Morning of the offer day: Jo's note (the task opens through its flag)
static func morning(rep: Dictionary) -> void:
	if built() or Game.state.flags.get("yard_offer", false) or int(Game.state.day) < OFFER_DAY or Game.sandbox_on(): return
	Game.state.flags.yard_offer = true
	rep.lines.append("A note from Jo was pinned to your door: \"Saw your benches out on the grass. Bring me 60 wood, 40 stone and 15 fiber and I'll lay you a proper work yard. Jo.\"")

## Overnight once you've paid: Jo builds it. Crops in the way are lifted (their seeds come back to you) and anything
## loose on the ground is cleared; what you placed stays where it is.
static func build(rep: Dictionary) -> void:
	var m: GameMap = Game.maps.homestead
	Game.state.flags.yard = true
	Game.state.flags.erase("yard_pending")
	var lifted := apply(m)
	rep.lines.append("Jo laid out your work yard by the house overnight: room for your benches, a walkway and a shed for your things. It will grow when Hal upgrades the house." + (" She lifted the seedlings that were in the way; the seeds are back in your pack." if lifted > 0 else ""))
	Game.quest_event("yard", {"n": 1})

static func seed_for(crop_id: String) -> String:
	for id in Data.items:
		if str(Data.items[id].get("crop", "")) == crop_id: return id
	return ""

## Put the yard down for the tier it's at: the floor, the fence, the dividers, the shed and the touches.
static func apply(m: GameMap) -> int:
	var t := tier()
	if t == 0: return 0
	var items: Array = []
	for kk in m.objects.keys():
		if not m.objects.has(kk): continue
		var o: Dictionary = m.objects[kk]
		if str(o.type).begins_with("yd_"):
			if o.type == "yd_shed" and o.get("items") is Array: items = o.items
			m.remove_obj(int(o.x), int(o.y))
	var spill := {}
	var lifted := _lift_crops(m, rect(), spill)
	var x0 := rect().position.x; var y0 := rect().position.y; var x1 := rect().end.x - 1; var y1 := rect().end.y - 1
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if m.structure_at(x, y) != null: continue      # a building of yours got here first: it stays as it is
			var path := AISLE.has(y)
			m.set_tile(x, y, "%s%d" % ["ypath" if path else "yard", t])
			m.soil.erase(GameMap.k(x, y))
			m.tov.erase(GameMap.k(x, y))
			var o = m.get_obj(x, y)
			if o != null and (Terrain.NATURAL.has(str(o.type)) or str(o.type) in ["boulder", "big_stump", "car_wreck", "dig_spot", "detector_mark", "tall_grass"]):
				m.remove_obj(int(o.x), int(o.y))
	var v := 0 if t == 1 else 1
	var put := func(x: int, y: int, type: String, extra := {}) -> void:
		var w := int(extra.get("w", 1)); var h := int(extra.get("h", 1))
		for dy in h:
			for dx in w:
				if m.get_obj(x + dx, y + dy) != null or m.structure_at(x + dx, y + dy) != null: return      # yours: it stays
		m.add_obj(x, y, type, extra)
	for x in range(x0, x1 + 1):
		put.call(x, y0, "yd_fence_" + ("tl" if x == x0 else ("tr" if x == x1 else "t")), {"v": v})
		put.call(x, y1, "yd_fence_" + ("bl" if x == x0 else ("br" if x == x1 else "b")), {"v": v})
	for y in range(y0 + 1, y1):
		if not GATE.has(y): put.call(x0, y, "yd_fence_l", {"v": v})
		if not GATE.has(y): put.call(x1, y, "yd_fence_r", {"v": v})      # Dec 14: a second gate, on the house side
	for dx in DIVIDERS[t]:
		for top in [y0 + 1, AISLE[1] + 1]:
			put.call(dx, top, "yd_wall_top")
			put.call(dx, top + 1, "yd_wall_bot")
	put.call(SHED.x, SHED.y, "yd_shed", {"w": 3, "h": 2, "v": 1 if t >= 3 else 0, "items": items})
	var shed = m.get_obj(SHED.x, SHED.y)
	if shed != null and shed.type == "yd_shed":
		shed["slots"] = SHED_SLOTS[t]
		if not (shed.get("items") is Array): shed.items = []
	put.call(x1 + 1, AISLE[0] - 1, "yd_lantern" if t == 1 else "yd_lamp")      # just outside the house gate, so no bay loses room
	for y in GATE:      # a short dirt walk from the house gate to the front path
		for x in range(x1 + 1, MapBuilder.HOME_HOUSE_DOOR.x):
			if str(m.tile_at(x, y)) == "grass" and not m.soil.has(GameMap.k(x, y)):
				m.set_tile(x, y, "dirt")
				var o = m.get_obj(x, y)
				if o != null and Terrain.NATURAL.has(str(o.type)): m.remove_obj(x, y)
	if shed != null and shed.get("items") is Array:      # seeds with no room in your pack wait in the shed
		for id in spill: shed.items.append({"id": id, "qty": int(spill[id])})
	return lifted
