class_name Story
## The main story, Year 1 (Dec 7; plan: the Claude Doc "Harvest Afterdark: Year 1 story events"; Daniel: "You
## decide on the story"). Built season by season. Spring:
##   - the opening: Ruth's radio call, shown as cards before the first day (UI "story_card")
##   - Spring 5: Lou mentions lights at Halvorsen (Radio); Elias asks you to stay off that road
##   - the morning after your first raid: Jo is at your door with a Toolbox
##   - Spring 18 on: Elias explains scratches and bites
##   - Spring 24 on (evening): Wren tells you about her brother Duncan and his three-note whistle
##   - Spring 28 on: Ruth shows you the Ledger
##   - (Marguerite at the Seed and Sprout Fair mentions boats on the river: dialogue/seed_fair_marguerite.dtl)
## Summer (Dec 7):
##   - Summer 3 on: Jo heard a man's voice from Gull Point on her shortwave
##   - Summer 5: the Voss family at the bridge (Refugees, Choice 1)
##   - Summer 9 on (the fishing festival): Wren heard Duncan's whistle from across the river
##   - Summer 12 on: Elias asks you to fetch his notes from Halvorsen (the Clean Room contract on Cole's board)
##   - Summer 23 on (the Militia Trials): a Dry Creek scout was caught. Choice 2: hand him to Cole (flag scout_held,
##     Cole +30) or let him go with a message (flag scout_freed, Cole -30). Letting him go turns Dry Creek's first
##     raid on your farm into a note on your door (Story.raid_note, from Raiders.resolve_farm_raid).
## A beat plays once, the first time you talk to that neighbour once it's due (before heart events); state.story.seen
## lists the ones played. Conversations are Dialogic timelines in res://dialogue/story_*.dtl.

const BEATS := [
	{"id": "elias_lights", "npc": "elias", "from": 5},
	{"id": "jo_raid", "npc": "jo", "flag_day": "first_raid_day"},
	{"id": "elias_bites", "npc": "elias", "from": 18, "after": "elias_lights"},
	{"id": "wren_lantern", "npc": "wren", "from": 24, "time_from": 960},
	{"id": "ruth_ledger", "npc": "ruth", "from": 28},
	{"id": "jo_coast", "npc": "jo", "from": 33},
	{"id": "wren_whistle", "npc": "wren", "from": 39, "after": "wren_lantern"},
	{"id": "elias_notes", "npc": "elias", "from": 42, "after": "elias_bites"},
	{"id": "cole_scout", "npc": "cole", "from": 53},
]

## The opening cards, shown over black before the first day.
const OPENING := [
	"Static. Then a woman's voice, tired but steady.",
	"\"This is Ruth Adeyemi, in Brightwater. If anyone can hear this: we have a farm west of town with nobody on it, and not enough food to get through another winter.\"",
	"\"If you know how to grow things, come. We'll make room.\"",
	"You heard it on a radio you'd carried for two years. Three weeks of walking later, you reached the farm after dark and slept on the floor.",
]

static func st() -> Dictionary:
	if not (Game.state.get("story") is Dictionary): Game.state.story = {"seen": []}
	if not Game.state.story.has("seen"): Game.state.story.seen = []
	return Game.state.story

static func seen(id: String) -> bool:
	return st().seen.has(id)

## The beat due for this neighbour now, or {}.
static func due(npc: String) -> Dictionary:
	var day := int(Game.state.get("day", 1))
	var tm := int(Game.state.get("time", 360))
	for b in BEATS:
		if b.npc != npc or seen(b.id): continue
		if b.has("after") and not seen(b.after): continue
		if b.has("from") and day < int(b.from): continue
		if b.has("time_from") and tm < int(b.time_from): continue
		if b.has("flag_day"):
			var fd := int(Game.state.flags.get(b.flag_day, 0))
			if fd <= 0 or day < fd: continue
		return b
	return {}

## Called by Game.talk_to after the first meeting: plays a due beat and returns true, or returns false.
static var dry_run := false      # tests: mark beats played without starting Dialogic (it starts a frame later)

static func talk(npc: String) -> bool:
	var b := due(npc)
	if b.is_empty(): return false
	if dry_run:
		if not Talk.has("story_" + b.id): return false
	elif not Talk.play("story_" + b.id): return false
	st().seen.append(b.id)
	return true

## Where a neighbour is today when the story moves them (or [] for their usual day). The morning after your first
## raid, Jo waits by your farmhouse until ten, then goes about her day.
static func visit(npc: String) -> Array:
	if npc == "jo" and not seen("jo_raid") and int(Game.state.flags.get("first_raid_day", 0)) == int(Game.state.get("day", 0)):
		return [[360, "homestead", 41, 20, "left"], [600, "town", 50, 16, "down"], [720, "workshop", 7, 3, "down"], [1020, "town", 47, 16, "down"], [1200, ""]]
	return []

## The overnight report calls this after a raid on the farm; the first one sets up Jo's visit.
static func after_raid(had_raid: bool) -> void:
	if had_raid and int(Game.state.flags.get("first_raid_day", 0)) == 0:
		Game.state.flags.first_raid_day = int(Game.state.day) + 1

## Dry Creek's first raid on your farm, if you let their scout go: they come to your gate, leave a note, and go.
## Returns the morning report's lines, or [] to raid as usual.
static func raid_note() -> Array:
	if not Game.state.flags.get("scout_freed", false) or Game.state.flags.get("dc_note", false): return []
	Game.state.flags.dc_note = true
	return ["Engines came up your road last night, idled at the gate, and went away again. Nothing was taken.",
		"A note was nailed to your door: \"You let my man walk home. I don't forget a thing like that. Stay off Mill Road and we'll stay off your fields. For now. D.C.\" Under the initials, three little notes are drawn in pencil: up, up, down."]
