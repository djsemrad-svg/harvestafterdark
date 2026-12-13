class_name Tavern
## The Lantern Post Tavern, rebuilt (Dec 12-13; Daniel: "much bigger and WAY more detailed", then "slightly smaller,
## cozy, more detailed, more dimension", "think small town bar / watering hole where everyone goes to wind down
## after a long day (but in a postapocalyptic zombie world with small town charm and some remaining polish)",
## "USE LIMEZU FIRST ALWAYS", the LimeZu wall division and animated doors, and "throw some of the pool tables /
## ping pong or other bar type games"). Every piece is LimeZu's (tools/tavern_art.py). 28 x 18 tiles, three rooms:
## - The bar room: a long wooden bar with barrel stools, Ruth at the register; behind it the back counter (sinks,
##   kegs, a drinks fridge) under shelves of bottles, the tab chalkboard and a corkboard of photos of the people
##   the town has lost. A fire corner with armchairs on a worn rug, the old upright piano and a guitar on its stand;
##   booths down the west wall; round tables with candles; lanterns by the door.
## - The kitchen, through a door behind the bar: stove, fryer, sinks, fridge, prep tables, the cook.
## - The games room, through a door off the bar room: two pool tables, ping pong, two arcade machines and a pinball
##   machine, a cue rack and a high table.
## In the evening (while Ruth is open) townsfolk fill it.

const W := 28
const H := 18
const DOOR := [11, 12]
const ENTRY := Vector2i(11, 16)
const RUTH := Vector2i(12, 3)
const LAYOUT := "tavern_v3"
const OPEN := 1020
const CLOSE := 1380

const DEFS := {
	"tavern_bar": {"solid": true, "fixture": true, "unbreakable": true, "name": "Bar"},
	"back_bar": {"solid": true, "fixture": true, "unbreakable": true, "w": 2, "name": "Back Bar"},
	"bar_stool": {"solid": false, "fixture": true, "unbreakable": true, "name": "Bar Stool"},
	"keg": {"solid": true, "fixture": true, "unbreakable": true, "name": "Keg"},
	"keg_stack": {"solid": true, "fixture": true, "unbreakable": true, "w": 2, "name": "Kegs"},
	"pool_table": {"solid": true, "fixture": true, "unbreakable": true, "w": 3, "h": 2, "name": "Pool Table"},
	"pool_table_blue": {"solid": true, "fixture": true, "unbreakable": true, "w": 3, "h": 2, "name": "Pool Table"},
	"ping_pong": {"solid": true, "fixture": true, "unbreakable": true, "w": 2, "h": 3, "name": "Ping Pong Table"},
	"pinball": {"solid": true, "fixture": true, "unbreakable": true, "name": "Pinball Machine"},
	"tavern_table": {"solid": true, "fixture": true, "unbreakable": true, "name": "Table"},
	"tab_board": {"solid": true, "fixture": true, "unbreakable": true, "w": 2, "name": "The Tab"},
	"memorial_board": {"solid": true, "fixture": true, "unbreakable": true, "w": 2, "name": "The Wall of Faces"},
	"county_map": {"solid": true, "fixture": true, "unbreakable": true, "w": 2, "name": "County Map"},
	"cue_rack": {"solid": true, "fixture": true, "unbreakable": true, "name": "Cue Rack"},
	"arcade": {"solid": true, "fixture": true, "unbreakable": true, "name": "Arcade Machine"},
	"tavern_poster": {"solid": true, "fixture": true, "unbreakable": true, "name": "Poster"},
	"high_table": {"solid": true, "fixture": true, "unbreakable": true, "w": 3, "name": "High Table"},
	"piano": {"solid": true, "fixture": true, "unbreakable": true, "w": 2, "h": 2, "name": "Piano"},
	"piano_bench": {"solid": false, "fixture": true, "unbreakable": true, "name": "Piano Bench"},
	"drum_kit": {"solid": true, "fixture": true, "unbreakable": true, "w": 3, "h": 2, "name": "Drum Kit"},
	"mic_stand": {"solid": true, "fixture": true, "unbreakable": true, "name": "Microphone"},
	"amp": {"solid": true, "fixture": true, "unbreakable": true, "name": "Amplifier"},
	"guitar_stand": {"solid": true, "fixture": true, "unbreakable": true, "name": "Guitar"},
	"stage_rug": {"solid": false, "fixture": true, "unbreakable": true, "floor": true, "w": 2, "name": "Stage Rug"},
}

const LINES := {
	"tavern_bar": "The bar. Ruth keeps it oiled; you can see your face in it if you squint.",
	"back_bar": ["Bottles, mostly not empty. Someone has written 'NOT FOR SALE' on the good whiskey.", "A mirror behind the bottles, and a lot of tired faces in it."],
	"bar_stool": "A barrel stool, polished smooth by a lot of backsides.",
	"keg": "A keg of the town's own beer. It's better than it has any right to be.",
	"keg_stack": "Kegs, stacked and waiting.",
	"pool_table_blue": ["Blue felt, older than the outbreak. Winner stays on; loser racks.", "You break. Nothing goes in. A regular nods like he expected that."],
	"ping_pong": ["The ball's been patched with tape. It bounces a little sideways, which is half the fun.", "You play a quick rally. You lose it to a ten-year-old's serve."],
	"pinball": ["DIRT ROAD DERBY. The flippers stick a little. You still get a replay.", "TILT. Everyone in the room says it with you."],
	"tavern_table": ["A candle in a jar and a ring of old wet glasses. Someone's carved 'D + M' into the top.", "The candle's homemade. It smells a little like bacon."],
	"tab_board": ["Ruth's tab board. HAL: 3 jars honey. COLE: owes for the window. NELL: paid in pie. Your name's on it in small letters.", "IN TRADE: eggs, ammo, honest work. NOT ACCEPTED: IOUs from Jo (Jo knows why)."],
	"memorial_board": ["Photos of people who didn't make it, pinned with notes. 'Went to find his sister.' 'Best laugh in Brightwater.' Fresh flowers under it.", "Someone has added a new photo this week. The pin is still shiny."],
	"county_map": "The county with pins in it: green where it's safe, red where it isn't. There's a lot of red.",
	"pool_table": ["You line up a shot, sink two, and scratch on the eight. Again?", "The felt's patched with duct tape in one corner. It still plays true.", "Somebody's carved their initials in the rail. Ruth pretends not to see."],
	"cue_rack": "Pool cues. Two are straight.",
	"arcade": ["It still runs, off the tavern's generator. The high score is 'RUTH'.", "Insert coin. Nobody has coins. It's on free play."],
	"tavern_poster": "A faded poster from the county softball league. The Lantern Post team came second. Twice.",
	"high_table": "A high table for drinking standing up and talking with your hands.",
	"piano": ["You plink out the first bar of something. It's a little out of tune and nobody minds.", "The piano's missing one key. Songs go around it."],
	"piano_bench": "The piano bench. Sheet music inside, mostly hymns and one very rude song.",
	"drum_kit": "A drum kit. The snare has a crack held together with tape.",
	"mic_stand": "The mic. Friday nights anybody can sing. Almost everybody does.",
	"amp": "An amp. It hums when the generator's running.",
	"guitar_stand": "A guitar on its stand. Three strings and a lot of heart.",
	"stage_rug": "The stage, such as it is: a rug and a lot of courage.",
}

const CHATTER := ["First night off the wall in a week. Don't ask me about the wall.", "Ruth's stew is the only reason I'm still alive. Don't tell my mother.",
	"You hear Cole's got a new contract on the board? I'm not that brave.", "Pool's rigged. The table leans. I've measured it.",
	"Somebody tell the singer the war's over. ...Wait. Is it?", "I came for one drink. That was three drinks ago.", "To the wall, and everyone on it.",
	"Tomorrow I'm fixing the north fence. Tonight I'm not.", "Best seat in town is by the fire. Worst is by the dartboard.",
	"Don't play the arcade. You'll lose an hour. I lost a week."]

static func register(d) -> void:
	for t in DEFS:
		d.obj_defs[t] = DEFS[t]

## The tavern, as built when its restoration is done (and on every load after).
static func build() -> GameMap:
	var m := GameMap.new("tavern", W, H, "floor_oak")
	m.indoor = true
	m.layout = LAYOUT
	m.mood = "warm"
	m.district = ""
	m.foes = {}
	var wall := "wall_panel"
	m.fill(0, 0, W, 1, "walltop"); m.fill(0, 1, W, 1, wall)
	m.fill(0, 0, 1, H, "walltop"); m.fill(W - 1, 0, 1, H, "walltop"); m.fill(0, H - 1, W, 1, "walltop")
	for dx in DOOR:
		m.set_tile(dx, H - 1, "floor_oak")
		m.warps.append({"x": dx, "y": H - 1, "w": 1, "h": 1, "to": "town", "tx": 0, "ty": 0, "dir": "down", "door": true})
	# the rooms: a wall down x 18 with a door behind the bar (into the kitchen) and one into the games room; the
	# kitchen's wall along its bottom is two tiles tall, like LimeZu's (the games room sees its face)
	m.fill(19, 2, W - 20, 4, "floor_tile")      # kitchen tiles
	m.fill(1, 2, 6, 5, "floor")                  # the fire corner's old planks
	for y in range(2, H - 1):
		if y != 3 and y != 11: m.set_tile(18, y, wall)
	for x in range(19, W - 1):
		m.set_tile(x, 6, wall); m.set_tile(x, 7, wall)
	_place(m)
	MapBuilder.orient_chairs(m)
	# rugs and wall pictures by hand (Dresser leaves the tavern alone)
	m.dressed = true
	m.dress_flat = [
		{"n": "tavern_rug_pink", "p": Vector2(1 * 16 - 2, 3 * 16 + 4), "rug": true},          # the worn rug by the fire
		{"n": "tavern_rug_gold", "p": Vector2(7 * 16 - 7, 9 * 16 - 7), "rug": true},
		{"n": "tavern_rug_gold", "p": Vector2(15 * 16 - 7, 13 * 16 - 7), "rug": true},
		{"n": "tavern_rug_blue", "p": Vector2(7 * 16 - 7, 13 * 16 - 7), "rug": true},
		{"n": "tavern_rug_blue", "p": Vector2(15 * 16 - 7, 9 * 16 - 7), "rug": true},
		{"n": "paint_forest", "p": Vector2(19 * 16 + 4, 7 * 16 + 1)},      # on the games room's wall
		{"n": "frame_small_a", "p": Vector2(22 * 16 + 4, 7 * 16 + 2)},
	]
	m.lights = [{"x": 2, "y": 3, "r": 80}, {"x": 12, "y": 4, "r": 110}, {"x": 7, "y": 9, "r": 70}, {"x": 15, "y": 9, "r": 70},
		{"x": 7, "y": 13, "r": 70}, {"x": 15, "y": 13, "r": 70}, {"x": 3, "y": 10, "r": 80}, {"x": 3, "y": 14, "r": 80},
		{"x": 11, "y": 16, "r": 60}, {"x": 21, "y": 10, "r": 80}, {"x": 21, "y": 15, "r": 80}, {"x": 25, "y": 12, "r": 70}, {"x": 22, "y": 3, "r": 70}]
	return m

static func _a(m: GameMap, x: int, y: int, t: String, extra := {}) -> void:
	m.add_obj(x, y, t, extra)

static func _place(m: GameMap) -> void:
	# ---- the bar: shelves of bottles, the tab board and the wall of faces above the back counter
	_a(m, 7, 2, "keg_stack", {"w": 2})
	_a(m, 10, 1, "back_bar", {"w": 2, "v": 0})
	_a(m, 12, 1, "tab_board", {"w": 2})
	_a(m, 14, 1, "back_bar", {"w": 2, "v": 1})
	_a(m, 16, 1, "memorial_board", {"w": 2})
	var back := [[9, "drink_fridge", {}], [10, "kitchen_counter", {"v": 1}], [11, "sink", {"v": 0}], [12, "sink", {"v": 1}],
		[13, "kitchen_counter", {"v": 2}], [14, "keg", {}], [15, "keg", {}], [16, "kitchen_counter", {"v": 1}], [17, "keg", {}]]
	for b in back:
		_a(m, int(b[0]), 2, str(b[1]), b[2])
	var looks := {8: 0, 9: 1, 10: 4, 11: 2, 12: 6, 13: 1, 14: 5, 15: 2, 16: 3}
	for x in looks:
		var e := {"wv": looks[x]}
		if x == RUTH.x: e.shop = "tavern"
		_a(m, x, 4, "tavern_bar", e)
	for x in [8, 9, 10, 11, 13, 14, 15, 16]:
		_a(m, x, 5, "bar_stool", {"v": x % 2})
	# ---- the fire corner: the hearth, armchairs on a worn rug, the piano and a guitar, the county map
	_a(m, 1, 2, "hearth", {"w": 2, "h": 1})
	_a(m, 3, 1, "county_map", {"w": 2})
	_a(m, 3, 2, "guitar_stand")
	_a(m, 5, 2, "piano", {"w": 2, "h": 2})
	_a(m, 5, 4, "piano_bench")
	_a(m, 1, 4, "armchair"); _a(m, 3, 5, "armchair")
	# ---- booths down the west wall
	for ty in [8, 12]:
		_a(m, 2, ty, "dining_table" if ty == 8 else "dining_table_white", {"w": 2, "h": 2})
		for cy in [ty, ty + 1]:
			_a(m, 1, cy, "chair"); _a(m, 4, cy, "chair_l")
	# ---- round tables with candles either side of the walk from the door
	var tv := 0
	for t in [[7, 9], [15, 9], [7, 13], [15, 13]]:
		_a(m, t[0], t[1], "tavern_table", {"v": tv}); tv += 1
		_a(m, t[0] - 1, t[1], "chair"); _a(m, t[0] + 1, t[1], "chair_l")
	_a(m, 9, 16, "potted_plant", {"v": 1}); _a(m, 14, 16, "potted_plant", {"v": 3})
	_a(m, 10, 16, "mine_lamp"); _a(m, 13, 16, "mine_lamp")
	_a(m, 1, 16, "potted_plant", {"v": 2}); _a(m, 17, 16, "potted_plant", {"v": 0})
	# ---- the kitchen
	var kit := [[19, "stove", {}], [20, "fryer", {}], [21, "sink", {"v": 0}], [22, "sink", {"v": 1}], [23, "kitchen_counter", {"v": 1}],
		[24, "kitchen_counter", {"v": 2}], [25, "fridge", {"items": []}], [26, "shelf", {}]]
	for k in kit:
		_a(m, int(k[0]), 2, str(k[1]), k[2])
	_a(m, 21, 4, "table"); _a(m, 22, 4, "table")
	_a(m, 26, 5, "crate")
	# ---- the games room
	_a(m, 24, 8, "arcade", {"v": 0}); _a(m, 25, 8, "arcade", {"v": 1}); _a(m, 26, 8, "pinball")
	_a(m, 20, 9, "pool_table", {"w": 3, "h": 2})
	_a(m, 20, 14, "pool_table_blue", {"w": 3, "h": 2})
	_a(m, 24, 11, "ping_pong", {"w": 2, "h": 3})
	_a(m, 26, 12, "cue_rack")
	_a(m, 24, 15, "high_table", {"w": 3})
	_a(m, 24, 16, "bar_stool", {"v": 0}); _a(m, 26, 16, "bar_stool", {"v": 1})

## Townsfolk out for the evening (Townsfolk.refresh calls this on the tavern map when it's open).
## [x, y, facing, kind]: kind "stool" (at the bar, back to you), "sit" (a chair, side on), "stand", "pool", "play"
const SPOTS := [
	[8, 5, "up", "stool"], [9, 5, "up", "stool"], [10, 5, "up", "stool"], [13, 5, "up", "stool"], [14, 5, "up", "stool"], [16, 5, "up", "stool"],
	[1, 8, "right", "sit"], [4, 9, "left", "sit"], [1, 13, "right", "sit"], [4, 12, "left", "sit"],
	[6, 9, "right", "sit"], [8, 13, "left", "sit"], [14, 9, "right", "sit"], [16, 13, "left", "sit"], [6, 13, "right", "sit"],
	[1, 4, "right", "sit"], [3, 5, "right", "sit"],
	[5, 4, "up", "stool"],
	[19, 10, "right", "pool"], [23, 9, "left", "pool"], [19, 15, "right", "pool"], [23, 14, "left", "pool"],
	[24, 9, "up", "play"], [26, 9, "up", "play"],
	[24, 10, "down", "pong"], [24, 14, "up", "pong"],
	[25, 16, "up", "stand"],
	# standing about by the bar, talking
	[11, 7, "right", "stand"], [13, 7, "left", "stand"], [17, 6, "down", "stand"],
]

static func patrons(m: GameMap, r: RandomNumberGenerator, used: Dictionary) -> Array:
	var out := []
	# the cook is always in, at the stove, and a server walks the floor
	var cook := Townsfolk._make(r, "patron", Vector2i(20, 3), "up")
	cook.kind = "work"; cook.hours = [OPEN, CLOSE]; cook.name = "Bram"
	cook.lines = ["Order's up when it's up.", "Ruth says I'm the best cook in town. I'm the only cook in town.", "Don't touch the fryer. It bites."]
	out.append(cook)
	used[Vector2i(20, 3)] = true
	var spots := SPOTS.duplicate()
	# shuffle by the day, keep the band (piano, mic) more often than not
	for i in range(spots.size() - 1, 0, -1):
		var j := r.randi() % (i + 1)
		var tmp = spots[i]; spots[i] = spots[j]; spots[j] = tmp
	var n := 13 + r.randi() % 5
	for sp in spots:
		if out.size() >= n: break
		var tile := Vector2i(int(sp[0]), int(sp[1]))
		if used.has(tile): continue
		used[tile] = true
		var f := Townsfolk._make(r, "patron", tile, str(sp[2]))
		f.kind = str(sp[3])
		f.face = str(sp[2])
		f.hours = [OPEN, CLOSE]
		f.lines = CHATTER
		if f.kind == "sit":
			f.pos = Vector2(tile.x * 16 + 8, tile.y * 16 + 13)
			f.sort_y = (tile.y + 1) * 16 + 0.5
		elif f.kind == "stool":
			f.pos = Vector2(tile.x * 16 + 8, tile.y * 16 + 14)
		out.append(f)
	return out

## The pose for a patron: side-on sitters use the generator's sitting row; pool players line up and take shots.
static func anim(f: Dictionary, t: float) -> Array:
	match str(f.get("kind", "")):
		"sit":
			return ["sit", int(t / 0.2) + int(f.seed)]
		"pool":
			var cyc := fmod(t + float(f.seed) * 0.53, 6.0)
			return ["stab", int((cyc - 4.0) / 0.1)] if cyc > 4.0 and cyc < 4.6 else ["idle", int(t / 0.18) + int(f.seed)]
		"work":
			var cw := fmod(t + float(f.seed) * 0.37, 1.6)
			return ["hit", int(cw / 0.1)] if cw < 0.6 else ["idle", int(t / 0.18)]
		"pong":
			var cp := fmod(t * 1.6 + float(f.seed) * 0.3, 2.0)
			return ["punch", int(cp * 3.0) % 6] if cp < 1.0 else ["idle", int(t / 0.18)]
		"play":
			var c2 := fmod(t * 3.0 + float(f.seed), 2.0)
			return ["punch", int(c2 * 3.0) % 6] if c2 < 1.0 else ["idle", int(t / 0.18)]
	return ["idle", int(t / 0.18) + int(f.seed)]
