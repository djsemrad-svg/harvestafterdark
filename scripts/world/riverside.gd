class_name Riverside
extends RefCounted
## Riverside Row (Nov 30): where the refugees settle in spring of Year 2 (Refugees.MOVE_DAY), whatever the town
## decided in autumn. A hollow below the town's south bank, reached by a dirt path off the old camp. Two grass
## terraces stand above the Row on the north (gardens up there), four homes face a cross lane, and below the lane
## are Mara's trading post, Nell's kitchen, the Row's board and the weekly share crate.
##
## How well the Row does depends on how you treated the camp (Refugees.goodwill, tier()):
##   0 struggling (under 50): homes patched from salvage, one family still under a tarp, a peace officer still
##     walks past at night, Mara's prices are high, Nell has nothing to sell, no share, sour talk in town.
##   1 getting by (50 to 89): plain, solid homes, lamps on the lane, Nell's kitchen opens, a share crate every week,
##     first gardens on the terrace, fair prices.
##   2 thriving (90 and up): kept-up homes, flower beds, full gardens, bunting, more stock at Mara's for less,
##     Nell's kitchen cheaper with a daily special, a bigger weekly share, and Row volunteers on the walls make every
##     raid on your farm a little smaller. The town thinks well of you.
## The Row's own board (Refugees.NEEDS where "row") lets you lift a struggling Row later.
## Objects here are marked "rv" and rebuilt every morning (setup); the map itself is built with the others.

const ID := "riverside"
const NAME := "Riverside Row"
const W := 44
const H := 32
const LANE_X := 21          # the path down from the bank (2 wide)
const CROSS_Y := 17         # the lane in front of the homes (2 tall)
const HOMES := [
	{"id": "rv_okafor", "kind": "home_s3", "door_x": 5, "y1": 15, "family": "the Okafors"},
	{"id": "rv_lindqvist", "kind": "home_s4", "door_x": 14, "y1": 15, "family": "the Lindqvists"},
	{"id": "rv_voss", "kind": "home_m2", "door_x": 29, "y1": 15, "family": "the Vosses", "room": "home"},
	{"id": "rv_delgado", "kind": "home_m4", "door_x": 37, "y1": 15, "family": "the Delgados"},
]
const TOWN_X := 86          # real town tiles: the path off the south bank, at the bottom edge of the map
const TIER_NAMES := ["struggling", "getting by", "thriving"]
const TIER_AT := [50, 90]
const CONDITION := [1, 2, 3]       # how the homes look at each tier (Art._wear)
const OPEN := 540                  # the Voss home is open to visitors 9 am to 7 pm
const CLOSE := 1140
const SWAP_STOCK := [["wood", 8], ["cloth", 30], ["rope", 45], ["nails", 4], ["duct_tape", 40], ["canned_beans", 35], ["bandage", 60]]
const SWAP_MORE := [["premium_bait", 30], ["quality_fertilizer", 55], ["potato_seed", 18], ["snapbean_seed", 18], ["iron_bar", 140]]
const PRICE := [1.25, 1.0, 0.85]
const KITCHEN := [["veggie_stew", 200], ["trout_chowder", 240], ["fried_fish", 90], ["hot_cocoa", 60], ["pumpkin_pie", 260]]
const KITCHEN_PRICE := [1.0, 1.0, 0.8]
const SHARE := [["cloth", 3], ["rope", 1], ["canned_beans", 2], ["wood", 20], ["fiber", 15], ["potato_seed", 5], ["hot_cocoa", 1], ["egg", 3]]
const SHARE_MORE := [["quality_fertilizer", 3], ["premium_bait", 5], ["iron_bar", 2], ["trout_chowder", 1]]
const SHARE_PICKS := [0, 2, 4]

const LINES := {
	"row_0": ["We built it out of what nobody else wanted. It keeps the rain off. Mostly.",
		"Town folk don't come down here much. Can't say I blame them. Can't say I forgive them either.",
		"The officer still walks past every night. Like we'd run off with the bridge.",
		"If you've got wood to spare, the board's got a list. The roofs leak."],
	"row_1": ["Feels strange, having a door that shuts. Strange and good.", "Nell feeds anyone who sits at her tables. Town folk too, now and then.",
		"Tomas says the gardens will feed us by summer. Tomas says a lot of things.", "We're getting there. Slowly, but we're getting there."],
	"row_2": ["Half of Brightwater came down with hammers. I still can't believe it.", "You stood by us when it counted. Nobody down here forgets that.",
		"Come by the kitchen any time. Your bowl's always full.", "The kids call this home now. They've stopped asking about the coast."],
	"town_0": ["The Row's a mess down there. Not that anyone's helping.", "I don't go past the south bank after dark.",
		"Hal says they still owe him. Hal says that about everyone.", "They keep to themselves. Suits me."],
	"town_1": ["The Row's coming along. Nell's bread is worth the walk.", "One of the Row's lads helped mend our fence. Good worker.",
		"Ruth says the Row gets a seat at the next meeting.", "Strange to think they were strangers a year ago."],
	"town_2": ["Have you been down to the Row? Gardens, lamps, the lot. We did that. You did that.", "The Row's folk stand a watch on the walls now. I sleep easier.",
		"My daughter's best friend is a Voss. Who'd have thought.", "Brightwater's bigger now, and better for it."],
	"tomas": ["Ilse drew you a picture. It's on the wall, there. That's you, with the big head.", "Mara's at the trading post most days. I keep the house and the garden.",
		"Eleven days we walked. Now I can't walk past the kitchen without stopping.", "Sit, if you like. The kettle's always on."],
}

# ================================================================ the standing
## 0 struggling, 1 getting by, 2 thriving: from the camp's goodwill.
static func tier() -> int:
	var g := Refugees.goodwill()
	return 2 if g >= TIER_AT[1] else (1 if g >= TIER_AT[0] else 0)

static func tier_name() -> String:
	return TIER_NAMES[tier()]

static func line(kind: String, k: int) -> String:
	var l: Array = LINES.get("%s_%d" % [kind, tier()], LINES.row_1)
	return l[k % l.size()]

static func register(d) -> void:
	d.obj_defs["supper_table"] = {"solid": true, "fixture": true, "w": 3, "name": "Supper Table"}
	d.obj_defs["share_crate"] = {"solid": true, "fixture": true, "name": "Share Crate"}
	d.location_names[ID] = NAME
	d.location_names["rv_voss"] = "The Voss home"
	d.shops["rv_kitchen"] = {"name": "Nell's kitchen", "owner": "ruth", "keeper": "Nell", "resident": true, "look": {},
		"map": ID, "open": 660, "close": 1200, "closed_days": [], "daily_sale": false, "buys": [], "stock": []}

# ================================================================ the map
static func all_maps(world_seed: int) -> Dictionary:
	var m := outdoor(world_seed)
	var out := {ID: m}
	for st in m.structures:
		if not st.has("room"): continue
		var b := {"id": st.id, "room": st.room, "x": st.x, "y": st.y, "w": st.w, "h": st.h, "tags": ["home"], "q": 0.0, "foes": [], "spot_chance": 0.0}
		var room := Districts.interior(ID, b)
		room.mood = ""
		room.district = ""
		room.foes = {}
		for w in room.warps:
			if w.get("to", "") == ID:
				w.tx = int(st.door_x); w.ty = int(st.door_y) + 1
		for kk in room.objects:
			var o: Dictionary = room.objects[kk]
			if o.has("loot"):
				o.erase("loot")
				o.owned = "the Vosses"
		out[st.id] = room
	return out

static func outdoor(world_seed: int) -> GameMap:
	var m := GameMap.new(ID, W, H, "grass")
	m.outdoor = true
	m.mood = ""
	var r := RandomNumberGenerator.new()
	r.seed = world_seed ^ 0x51de
	# the path down from the bank, and the lane in front of the homes
	m.fill(LANE_X, 0, 2, CROSS_Y + 2, "dirt")
	m.fill(2, CROSS_Y, W - 4, 2, "dirt")
	# back up to the south bank in town (design tiles: the town is built at twice the size)
	m.warps.append({"x": LANE_X, "y": 0, "w": 2, "h": 1, "to": "town", "tx": TOWN_X / 2, "ty": 38, "dir": "up"})
	for h in HOMES:
		var s := {"id": h.id, "kind": h.kind, "x": int(h.door_x) - 2, "y": int(h.y1) - 5, "w": 5, "h": 6, "door_x": int(h.door_x), "door_y": int(h.y1),
			"family": h.family, "nosign": true}
		MapScale.fit_to_art(s, 1)
		if h.has("room"):
			s.room = h.room
			s.warp = {"to": h.id, "tx": 6, "ty": 9, "dir": "up", "hours": [OPEN, CLOSE],
				"closed_text": "The Vosses' door. A child's drawing is pinned to it: a farmhouse, and a person with a very big head."}
		else:
			s.text = "%s's home." % str(h.family).capitalize()
		m.add_structure(s)
		m.fill(int(h.door_x), int(h.y1) + 1, 1, CROSS_Y - int(h.y1) - 1, "dirt")
	# keep the ground below the lane open for the trading post, the kitchen and the board
	m.clear.append(Rect2i(2, CROSS_Y + 2, W - 4, 6))
	m.clear.append(Rect2i(LANE_X - 2, 0, 6, 3))
	MapBuilder._border(m, r, [Rect2i(LANE_X, 0, 2, 1)])
	for y in range(1, m.h - 1):
		for x in range(1, m.w - 1):
			if not MapBuilder._open(m, x, y): continue
			var v := r.randf()
			if y > CROSS_Y + 8 and v < 0.06: m.add_obj(x, y, "tree" if r.randf() < 0.5 else "pine")
			elif v < 0.05: m.add_obj(x, y, "weeds")
			elif v < 0.07: m.add_obj(x, y, "bush")
	return m

# ================================================================ each morning
## Put the Row's things out for its tier, the path down from the bank in town, and refill the share crate.
static func setup(maps: Dictionary) -> void:
	var m: GameMap = maps.get(ID)
	var t: GameMap = maps.get("town")
	if m == null: return
	for kk in m.objects.keys():
		var o = m.objects.get(kk)
		if o != null and o.get("rv", false): m.remove_obj(int(o.x), int(o.y))
	if t != null:
		t.warps = t.warps.filter(func(w): return w.get("to", "") != ID)
		for kk in t.objects.keys():
			var o = t.objects.get(kk)
			if o != null and o.get("rv", false): t.remove_obj(int(o.x), int(o.y))
	if not Game.state.has("day") or not Refugees.moved_in(): return
	var tr := tier()
	_shops(tr)
	# in town: a dirt path off the south bank where the camp was, and a sign
	if t != null:
		for y in range(Refugees.CAMP.position.y, t.h):
			for x in range(TOWN_X, TOWN_X + 2):
				var o = t.get_obj(x, y)
				if o != null and not Data.obj_defs.get(o.type, {}).get("fixture", false): t.remove_obj(int(o.x), int(o.y))
				t.set_tile(x, y, "dirt")
		t.warps.append({"x": TOWN_X, "y": t.h - 1, "w": 2, "h": 1, "to": ID, "tx": LANE_X, "ty": 1, "dir": "down"})
		_put(t, TOWN_X - 1, Refugees.CAMP.position.y + 1, "sign", {"text": ["RIVERSIDE ROW, painted on a scrap of tin.", "RIVERSIDE ROW. Down the path. Nell's kitchen open midday till eight.",
			"RIVERSIDE ROW, carved and painted, with a row of little handprints round the edge. Everyone welcome."][tr]})
	# homes: how kept up they look, and what the closed doors say
	for s in m.structures:
		if not s.has("family"): continue
		s.condition = CONDITION[tr]
		if not s.has("room"):
			s.text = ["%s's home. The roof is a patchwork of tin and tarp, weighted down with stones.", "%s's home. Plain boards, a solid door, smoke from the chimney.",
				"%s's home. Fresh paint, a wreath of dried herbs on the door, boots lined up outside."][tr] % str(s.family).capitalize()
	# every tier: the board, Mara's stall, Nell's pot, a fire and washing on the line
	_put(m, 24, CROSS_Y + 3, "camp_board", {"where": "row"})
	_put(m, 6, CROSS_Y + 4, "fest_stall_0", {"w": 3, "trading": true})
	_put(m, 30, CROSS_Y + 4, "camp_cookpot", {"w": 2})
	_put(m, 17, CROSS_Y + 7, "campfire", {})
	_put(m, 11, CROSS_Y + 5, "laundry_line", {"w": 4})
	if tr == 0:
		_put(m, 38, CROSS_Y + 5, "camp_tarp", {"w": 3, "v": 1})
		_put(m, 3, CROSS_Y + 8, "barrel", {"v": 2})
		for c in [[9, 3], [14, 4], [31, 2], [36, 4], [26, 9], [34, 23]]:
			_put(m, c[0], c[1], "weeds", {})
	if tr >= 1:
		for x in [8, 18, 26, 36]:
			_put(m, x, CROSS_Y + 2, "lamp_post", {})
		_put(m, 33, CROSS_Y + 4, "supper_table", {"w": 3, "v": 1})
		_put(m, 26, CROSS_Y + 4, "share_crate", {"share": true})
		for x in [4, 8, 12]:
			_put(m, x, 3, "garden_bed", {"w": 2})
		for h in HOMES:
			_put(m, int(h.door_x) + 2, int(h.y1) + 1, "mailbox", {"v": (int(h.door_x) / 7) % 3})
	if tr >= 2:
		_put(m, 37, CROSS_Y + 4, "supper_table", {"w": 3, "v": 0})
		for x in [28, 32, 36]:
			_put(m, x, 3, "garden_bed", {"w": 2})
		for h in HOMES:
			_put(m, int(h.door_x) - 2, int(h.y1) + 1, "flower_bed", {"v": (int(h.door_x) / 5) % 4})
		for i in 4:
			_put(m, 2 + i * 9, CROSS_Y - 1 if i % 2 == 0 else CROSS_Y + 2, "flower_patch", {"v": i % 4})
		for x in [10, 30]:
			_put(m, x, CROSS_Y + 1, "fest_bunting", {"w": 2, "v": x % 4})
		_put(m, 14, CROSS_Y + 7, "bench", {"w": 2})
	_share()

static func _put(m: GameMap, x: int, y: int, type: String, extra: Dictionary) -> void:
	var w := int(extra.get("w", Data.obj_defs.get(type, {}).get("w", 1)))
	for dx in w:
		if not m.in_bounds(x + dx, y) or m.structure_at(x + dx, y) != null: return
		var o = m.get_obj(x + dx, y)
		if o != null:
			if Terrain.NATURAL.has(str(o.type)) or o.get("rv", false): m.remove_obj(int(o.x), int(o.y))
			else: return
	var e := {"rv": true}
	e.merge(extra, true)
	m.add_obj(x, y, type, e)

## Mara's trading post and Nell's kitchen: stock and prices by tier.
static func _shops(tr: int) -> void:
	var sw: Dictionary = Data.shops.get("camp_swap", {})
	if not sw.is_empty():
		sw.name = "Riverside Trading Post"
		sw.map = ID
		var stock := []
		for e in SWAP_STOCK + (SWAP_MORE if tr >= 2 else []):
			if Data.items.has(e[0]): stock.append({"id": e[0], "price": maxi(1, int(round(float(e[1]) * PRICE[tr])))})
		sw.stock = stock
		sw.buys = ["forage", "fruit"] + (["fish"] if tr >= 1 else [])
	var k: Dictionary = Data.shops.rv_kitchen
	var ks := []
	if tr >= 1:
		for e in KITCHEN:
			if Data.items.has(e[0]): ks.append({"id": e[0], "price": maxi(1, int(round(float(e[1]) * KITCHEN_PRICE[tr])))})
	k.stock = ks
	k.daily_sale = tr >= 2

## The share crate: every week the Row puts something by for you (not when it's struggling).
static func _share() -> void:
	var s := Refugees.st()
	var week := (int(Game.state.day) - 1) / 7
	if int(s.get("share_week", -1)) == week: return
	s.share_week = week
	var n: int = SHARE_PICKS[tier()]
	var r := RandomNumberGenerator.new()
	r.seed = hash("share|%d|%d" % [int(Game.state.seed), week])
	var pool: Array = SHARE.filter(func(e): return Data.items.has(e[0]))
	if tier() >= 2: pool += SHARE_MORE.filter(func(e): return Data.items.has(e[0]))
	var got := []
	for i in n:
		if pool.is_empty(): break
		got.append(pool.pop_at(r.randi() % pool.size()))
	s.share = got

## E on the share crate: take what's in it.
static func open_share() -> void:
	var s := Refugees.st()
	var items: Array = s.get("share", [])
	if tier() == 0:
		Game.ui.say("", "An empty crate with SHARES chalked on the side. Nothing to spare down here yet.")
		return
	if items.is_empty():
		Game.ui.say("", "The share crate is empty. The Row fills it again at the start of next week.")
		return
	var names := []
	var left := []
	for e in items:
		var over: int = Game.add_item(str(e[0]), int(e[1]))
		if over < int(e[1]): names.append("%d %s" % [int(e[1]) - over, Data.items[e[0]].name])
		if over > 0: left.append([e[0], over])
	s.share = left
	if names.is_empty():
		Game.ui.say("", "Your pack is full.")
	else:
		Sfx.play("pickup")
		Game.ui.say("", "A note on top in Nell's hand: \"For the farm. From all of us.\" You take %s." % ", ".join(names))

## Morning raid rolls: a thriving Row sends volunteers to the walls, so raids on your farm are a little smaller.
static func after_raid_rolls(rep: Dictionary) -> void:
	if not Refugees.moved_in() or tier() < 2: return
	var G = Game
	if G.raid_tonight():
		G.state.raid.size = maxi(1, int(G.state.raid.size) - 1)
		rep.lines.append("Volunteers from Riverside Row are standing a watch on the walls tonight. Any raid on your farm will be smaller.")
	elif Raiders.farm_raid_tonight():
		G.state.raider_raid.size = maxi(1, int(G.state.raider_raid.size) - 1)
		rep.lines.append("Volunteers from Riverside Row are standing a watch on the walls tonight.")
