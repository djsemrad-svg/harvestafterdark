class_name Talk
extends RefCounted
## Conversations written in Dialogic (Nov 21). Timelines live in res://dialogue/<name>.dtl and characters in
## res://dialogue/characters/<name>.dch; Daniel can open and edit both in Dialogic's editor (the Dialogic tab
## at the top of the Godot editor). The game stands still while one plays.
##
## A timeline talks to the game with signal events ([signal arg="..."]):
##   shop:<shop id>            open a shop (e.g. shop:festival)
##   give:<item id>:<count>    give the player items
##   gold:<amount>             give the player gold
##   friend:<npc id>:<points>  friendship points with a neighbour
##   flag:<name>               set a story flag (Game.state.flags)
##   story:<what>              a main story outcome (Story.on_signal)
##   quest:<quest id>          start a quest
##   toast:<text>              a message at the top of the screen

const DIR := "res://dialogue/"
const FACE_AT := Vector2(340, 135)      # sits on the right end of the textbox, facing into it
const STYLE := "res://dialogue/harvest_style.tres"     # a textbox in the game's own colours and pixel font
static var _ready := false
static var _after := []       # things to do when the timeline ends (open a shop, ...)

static func has(name: String) -> bool:
	return ResourceLoader.exists(DIR + name + ".dtl") or FileAccess.file_exists(DIR + name + ".dtl")

static var _started_at := -10.0

## True while a conversation is showing (including the moment its textbox is still loading).
static func running() -> bool:
	var d = _dialogic()
	if d == null: return false
	return d.current_timeline != null or Time.get_ticks_msec() / 1000.0 - _started_at < 0.5

## Play a timeline. Returns false if there's no such timeline (so callers can fall back to plain lines).
static func play(name: String) -> bool:
	var d = _dialogic()
	if d == null or not has(name):
		return false
	_setup(d)
	_after = []
	if not d.Styles.has_active_layout_node():
		d.Styles.load_style(STYLE)
	_started_at = Time.get_ticks_msec() / 1000.0
	d.start(DIR + name + ".dtl")
	return true

static func _dialogic():
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Dialogic") if tree != null else null

static func _setup(d) -> void:
	if _ready:
		return
	_ready = true
	ProjectSettings.set_setting("dialogic/layout/default_style", STYLE)
	# Dialogic finds characters and timelines by name through an index the editor normally keeps
	DialogicResourceUtil.update_directory("dch")
	DialogicResourceUtil.update_directory("dtl")
	ensure_input()
	d.signal_event.connect(_on_signal)
	d.timeline_ended.connect(_on_end)
	d.Text.about_to_show_text.connect(_on_line)      # Dec 14: the speaker's face, with the line's mood

## The "next line" input: Enter, Space, E, a left click or a controller's A. Made when the game starts (Dec 3), not at
## the first conversation: Dialogic checks this action on every input event, and until it existed each mouse move and
## click logged an error. In the editor those errors pile up in the Debugger and the game freezes after about a minute
## in the menus (Daniel's report).
static func ensure_input() -> void:
	if InputMap.has_action("dialogic_default_action"):
		return
	InputMap.add_action("dialogic_default_action", 0.5)
	for k in [KEY_ENTER, KEY_SPACE, KEY_E, KEY_KP_ENTER]:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event("dialogic_default_action", ev)
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("dialogic_default_action", mb)
	var jb := InputEventJoypadButton.new()
	jb.button_index = JOY_BUTTON_A
	InputMap.action_add_event("dialogic_default_action", jb)

static func _on_signal(arg) -> void:
	var p := str(arg).split(":")
	match p[0]:
		"shop":
			_after.append(func(): Game.ui.open("shop", {"shop": p[1]}))
		"open":
			_after.append(func(): Game.ui.open(p[1]))
		"costume":
			_after.append(func(): Festivals.costume())
		"camp", "supper":
			Refugees.on_signal(str(arg))
		"campshop":
			if Refugees.need_state("work").get("done", false): _after.append(func(): Game.ui.open("shop", {"shop": "camp_swap"}))
			else: Game.toast("Mara has nothing to trade yet. The camp needs tools to work first.", "", "warn")
		"give":
			if Data.items.has(p[1]): Game.add_item(p[1], int(p[2]) if p.size() > 2 else 1)
		"gold":
			Game.state.money = int(Game.state.money) + int(p[1])
		"friend":
			if Game.state.npcs.has(p[1]): Game.state.npcs[p[1]].points = int(Game.state.npcs[p[1]].points) + int(p[2])
		"flag":
			Game.state.flags[p[1]] = true
		"story":
			Story.on_signal(p[1])
		"quest":
			if Game.has_method("start_quest"): Game.start_quest(p[1])
		"toast":
			Game.toast(str(arg).substr(6), "", "gold")

static var _face: CanvasLayer = null

static func _on_line(info: Dictionary) -> void:
	var who = info.get("character")
	var name_: String = str(who.display_name) if who != null else ""
	var look := Faces.look_for(name_) if name_ != "" else {}
	if look.is_empty():
		_drop_face()
		return
	if not is_instance_valid(_face):
		_face = CanvasLayer.new()
		_face.layer = 40      # over the textbox
		var frame := PanelContainer.new()
		frame.name = "Frame"
		var K = load("res://scripts/ui/ui_kit.gd")
		frame.add_theme_stylebox_override("panel", K.tsb("portrait", 5, 2) if K.textured else K.sb(Color("#8fbf70"), K.WOOD_DARK, 2, 2, K.OUTLINE, 1, 1))
		var pic := TextureRect.new()
		pic.name = "Pic"
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.custom_minimum_size = Vector2(48, 48)
		frame.add_child(pic)
		_face.add_child(frame)
		(Engine.get_main_loop() as SceneTree).root.add_child(_face)
	(_face.get_node("Frame/Pic") as TextureRect).texture = Faces.texture(str(look.face_id), Faces.mood_for(str(info.get("text", ""))))
	(_face.get_node("Frame") as Control).position = FACE_AT

static func _drop_face() -> void:
	if is_instance_valid(_face): _face.queue_free()
	_face = null

static func _on_end() -> void:
	_drop_face()
	_started_at = -10.0
	Game.click_guard_ms = Time.get_ticks_msec() + 300     # the click that ended it doesn't swing your tool
	var todo := _after
	_after = []
	for f in todo:
		f.call()
