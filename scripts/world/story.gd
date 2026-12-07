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
## Autumn (Dec 7):
##   - Autumn 7 on: you catch Elias with a needle. Bitten the first winter, he's held off the turn with Halvorsen's
##     serum ever since. Keep his secret, or say Ruth should know.
##   - after the Clean Room vault: Elias reads his notes. The serum only slows the turn; what you carried out is
##     enough for one person, one more year (the winter's last dose).
##   - Autumn 18 on: Wren has heard Dry Creek's boss whistles up, up, down, and his name is Calloway. Go and whistle
##     it at their gate (flag duncan_quest).
##   - Dry Creek's gate (Story.on_enter): Dutch comes out. Choice 4. If you held his scout: he won't talk, so it's a
##     fight. If you let the scout go but Wren isn't at 6 hearts yet: he waits for proof. Otherwise: bring Duncan
##     home (Dry Creek's raids stop for good, Cole's job comes off the board, the camp empties) or fight him.
##   - the morning after Duncan comes home: Wren's thanks.
##   - Hollow Night (Autumn 25) evening on: Elias tells Ruth, with you there.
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
	{"id": "elias_secret", "npc": "elias", "from": 67, "after": "elias_notes"},
	{"id": "elias_vault", "npc": "elias", "contract": "clean_room_2", "after": "elias_secret"},
	{"id": "wren_duncan", "npc": "wren", "from": 78, "after": "wren_whistle"},
	{"id": "wren_reunion", "npc": "wren", "flag": "duncan_home"},
	{"id": "ruth_elias", "npc": "ruth", "from": 85, "time_from": 1080, "after": "elias_secret"},
]
const WREN_HEARTS := 6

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
		if b.has("contract") and not Game.contract_state().done.has(b.contract): continue
		if b.has("flag") and not Game.state.flags.get(b.flag, false): continue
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

## On arriving on a map (World.spawn_map_enemies): Dutch at Dry Creek's gate once Wren has asked you to go; with
## Duncan gone home, nobody left at Dry Creek wants a fight.
static func on_enter(m: GameMap) -> void:
	var F: Dictionary = Game.state.flags
	if m.id != "dry_creek": return
	if F.get("duncan_home", false):
		Game.enemies = Game.enemies.filter(func(e): return not Data.enemies.get(str(e.type), {}).get("human", false))
		return
	if not F.get("duncan_quest", false) or F.get("duncan_decided", false): return
	var tl := duncan_scene()
	if dry_run: return
	Talk.play(tl)

## Which meeting with Dutch you get (Choice 4).
static func duncan_scene() -> String:
	var F: Dictionary = Game.state.flags
	if F.get("scout_held", false): return "story_duncan_refuse"
	var hearts := int(Game.state.npcs.get("wren", {}).get("points", 0)) / int(Balance.friendship.points_per_heart)
	if not F.get("scout_freed", false) or hearts < WREN_HEARTS: return "story_duncan_wary"
	return "story_duncan_meet"

## Signals from story conversations ("story:<what>", Talk._on_signal).
static func on_signal(what: String) -> void:
	var F: Dictionary = Game.state.flags
	match what:
		"duncan_home":
			F.duncan_decided = true
			F.duncan_home = true
			# Cole's job comes off the board; Dutch and his crew leave Dry Creek
			var cs := Game.contract_state()
			cs.active.erase("showdown_dry_creek")
			if not cs.done.has("showdown_dry_creek"): cs.done.append("showdown_dry_creek")
			Game.enemies = Game.enemies.filter(func(e): return not Data.enemies.get(str(e.type), {}).get("human", false))
			Game.state.raider_raid = {}
			Game.toast("Duncan Calloway is going home. Dry Creek won't trouble your farm again.", "", "gold")
		"duncan_fight":
			F.duncan_decided = true
			F.duncan_fight = true
			Game.toast("Dutch Calloway won't come quietly. Cole's \"Showdown at Dry Creek\" is how this ends.", "", "warn")
