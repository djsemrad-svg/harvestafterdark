extends CanvasLayer
## The whole interface: title screens, character creation, HUD and every
## in-game window (journal, shops, forge, crate, chests, dialogue, reports).
## Windows are rebuilt from scratch each time they change: simple and reliable.

const K := preload("res://scripts/ui/ui_kit.gd")

var root: Control
var screen_root: Control
var hud: Control
var overlay_root: Control
var overlay := {}          # the open window, empty when none
var flow := {}             # title screen state
var toasts := []
var toast_box: VBoxContainer
var clock_lbl: RichTextLabel
var guide_panel: Control
var tut_panel: PanelContainer      # Dec 8: the first-steps tutorial
var tut_title: Label
var tut_lbl: Label
var tut_next: Button
var guide_lbl: RichTextLabel
var bars_box: VBoxContainer
var status_box: HBoxContainer
var hint_lbl: Label
var banner_lbl: Label
var boss_box: VBoxContainer
var boss_lbl: Label
var boss_bar: ProgressBar
var toolbar: HBoxContainer
var tb_name: Label
var _last := {}
var banner_t := 0.0
# compact HUD (Nov 23, Settings "Screen layout": compact, full or minimal)
var meters: UIKit.Meters = null
var journal_pip: Control = null   # the "!" on the Journal button (Dec 1)
var top_box: Control = null       # the clock strip and goal line, top right
var corner_box: Control = null    # the meters and the two small buttons, bottom right
var guide_open := false
var guide_pop_t := 0.0
var _goals_done := -1

## "compact" (the default), "full" (the old big panels) or "minimal" (meters and time only).
func hud_style() -> String:
	return str(Game.settings.get("hud", "compact"))

func _dark_sb(alpha := 0.72) -> StyleBox:
	var s := K.sb(Color(0.11, 0.085, 0.07, alpha), Color(0.42, 0.32, 0.22, minf(1.0, alpha + 0.1)), 1, 3, Color(0, 0, 0, 0), 0, 2)
	s.content_margin_left = 7; s.content_margin_right = 7; s.content_margin_top = 2; s.content_margin_bottom = 2
	return s

## Opens or closes the full list of today's goals (H, or a click on the goal line).
func toggle_goals() -> void:
	guide_open = not guide_open
	guide_pop_t = 0.0
	_last.erase("guide")

const TABS := {"inventory": "Inventory", "skills": "Skills", "map": "Map", "quests": "Journal", "social": "Social", "crafting": "Crafting", "collections": "Collections", "calendar": "Calendar", "settings": "Settings"}

## Mouse pointers from the Modern UI pack (art/ui/cursor_*.png): an arrow, a pointing hand over anything
## clickable, a grabbing hand while dragging. Scaled up with the window so they stay as chunky as the art.
func _setup_pointers() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_apply_pointers()
	get_window().size_changed.connect(_apply_pointers)
	get_tree().node_added.connect(_pointer_for)

func _exit_tree() -> void:
	# hand the system pointers back so nothing is left holding the textures at quit
	if DisplayServer.get_name() != "headless":
		for sh in [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND, Input.CURSOR_DRAG, Input.CURSOR_CAN_DROP]:
			Input.set_custom_mouse_cursor(null, sh)

func _pointer_for(n: Node) -> void:
	if n is BaseButton or n is Slider or n is OptionButton:
		(n as Control).mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _apply_pointers() -> void:
	var ws: Vector2 = Vector2(get_window().size)
	var k: int = maxi(1, int(minf(ws.x / 480.0, ws.y / 270.0)))
	for e in [["cursor_arrow", Input.CURSOR_ARROW, Vector2(0, 0)], ["cursor_hand", Input.CURSOR_POINTING_HAND, Vector2(2, 0)],
			["cursor_grab", Input.CURSOR_DRAG, Vector2(5, 5)], ["cursor_grab", Input.CURSOR_CAN_DROP, Vector2(5, 5)]]:
		var t: Texture2D = Art.override("ui/%s.png" % e[0])
		if t == null: continue
		var im: Image = t.get_image().duplicate()
		if im.is_compressed(): im.decompress()
		im.resize(im.get_width() * k, im.get_height() * k, Image.INTERPOLATE_NEAREST)
		Input.set_custom_mouse_cursor(ImageTexture.create_from_image(im), e[1], (e[2] as Vector2) * k)

func _ready() -> void:
	_setup_pointers()
	layer = 10
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	apply_settings()
	screen_root = _full()
	hud = _full()
	overlay_root = _full()
	overlay_root.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay_root.visible = false
	hud.visible = false
	fade_rect = ColorRect.new()      # Dec 25: a short fade from black through doors and when a game starts
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.color = Color(0.02, 0.015, 0.01)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.modulate.a = 0.0
	root.add_child(fade_rect)

var fade_rect: ColorRect
var _fade_tw: Tween

## Start from black and fade the picture in (doors, warps, starting or loading a game).
func fade_in(dur := 0.35) -> void:
	if fade_rect == null or not Game.settings.get("effects", true): return
	if _fade_tw != null and _fade_tw.is_valid(): _fade_tw.kill()
	fade_rect.modulate.a = 1.0
	_fade_tw = create_tween()
	_fade_tw.tween_interval(0.04)
	_fade_tw.tween_property(fade_rect, "modulate:a", 0.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

## The hidden weapons sandbox: Ctrl + Shift + W on the title screen.
func _unhandled_key_input(e: InputEvent) -> void:
	if Game.screen == "game" or flow.get("view", "") != "main":
		return
	var ke := e as InputEventKey
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_W and ke.ctrl_pressed and ke.shift_pressed:
		get_viewport().set_input_as_handled()
		Game.start_sandbox()

func _full() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(c)
	return c

func apply_settings() -> void:
	if root:
		root.theme = K.make_theme(Game.settings.large_text, Game.settings.high_contrast)

func _clear(c: Node) -> void:
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()

func _center(p: Control, parent: Control) -> void:
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(p)
	parent.add_child(cc)

# ================================================================ title flow
func show_title() -> void:
	flow = {"view": "main"}
	hud.visible = false
	overlay = {}
	overlay_root.visible = false
	_clear(overlay_root)
	screen_root.visible = true
	render_title()

func render_title() -> void:
	_clear(screen_root)
	match flow.view:
		"main": _title_main()
		"mode": _title_mode()
		"slot", "load": _title_slots()
		"create": _title_create()
		"property": _title_property()
		"settings": _title_simple("Settings", _settings_box(false))
		"help": _title_simple("How to play", _help_box())
		"import": _title_import()

func _go(view: String, extra := {}) -> void:
	flow.view = view
	flow.merge(extra, true)
	flow.erase("err")
	render_title()

func _title_main() -> void:
	var v := K.vbox(10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	# wooden sign logo
	var sign := PanelContainer.new()
	# a dark wooden sign so the light lettering stands out (the light Modern UI panel made it unreadable)
	var ss: StyleBox = K.sb(Color("#7a3e16"), Color("#3a1a08"), 3, 4, K.OUTLINE, 3, 8)
	sign.add_theme_stylebox_override("panel", ss)
	var lv := K.vbox(2)
	var t1 := K.label("HARVEST", 28, Color("#ffe6b0"))       # 28 = four times the pixel font's 7 px grid, so every pixel stays square
	var t2 := K.label("AFTERDARK", 28, Color("#ffe6b0"))
	for t in [t1, t2]:
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.add_theme_constant_override("outline_size", 0)
		t.add_theme_constant_override("shadow_offset_x", 0)
		t.add_theme_constant_override("shadow_offset_y", 3)
		t.add_theme_color_override("font_shadow_color", Color("#2a1004"))
		lv.add_child(t)
	var sub := K.label("a homestead at the end of the world", 8, Color("#ffd9a0"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(sub)
	sign.add_child(lv)
	v.add_child(sign)
	var row := K.hbox(6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(K.button("New Game", func(): _go("mode"), "big", 70))
	row.add_child(K.button("Load", func(): _go("load"), "big", 60))
	v.add_child(row)
	var row2 := K.hbox(4)
	row2.alignment = BoxContainer.ALIGNMENT_CENTER
	row2.add_child(K.button("Restore Backup", func(): _go("import")))
	row2.add_child(K.with_glyph(K.button("Settings", func(): _go("settings")), "gear"))
	row2.add_child(K.button("How to Play", func(): _go("help")))
	row2.add_child(K.button("Quit", func(): get_tree().quit()))
	v.add_child(row2)
	var foot := K.label("Playtest build  ·  saves are kept on this computer", 6, Color("#ffe6c0"))
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(foot)
	if flow.has("msg"):
		v.add_child(K.label(flow.msg, 7, Color("#ffe6c0")))
	_center(v, screen_root)
	# Dec 25: the sign settles in, then the buttons, one row after the other
	if not flow.get("shown", false):
		flow.shown = true
		var tw := create_tween()
		for i in v.get_child_count():
			var c := v.get_child(i) as CanvasItem
			c.modulate.a = 0.0
			tw.tween_property(c, "modulate:a", 1.0, 0.6 if i == 0 else 0.3).set_delay(0.5 if i == 0 else 0.05)

func _title_simple(title: String, body: Control) -> void:
	var p := K.panel(320)
	var v := K.vbox()
	v.add_child(K.title(title))
	v.add_child(K.scroll(body, 190))
	v.add_child(K.with_glyph(K.button("Back", func(): _go("main")), "arrow_left"))
	p.add_child(v)
	_center(p, screen_root)

func _title_mode() -> void:
	var p := K.panel(420)
	var v := K.vbox(6)
	v.add_child(K.title("Choose your game mode"))
	var row := K.hbox(8)
	for m in Balance.MODES:
		var c: Dictionary = Balance.modes[m]
		var card := K.row_box(Color("#f2cfa8") if m == "survivor" else Color("#dfe6bf"))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cv := K.vbox(3)
		cv.add_child(K.label(c.label, 11, K.WOOD_DARK))
		cv.add_child(K.label("Difficulty: " + c.difficulty, 7, K.INK_SOFT))
		var lines: Array = ["Health, hunger and thirst to manage", "An infected bite is fatal: you wake at your last night's sleep and everything since is lost", "Costlier work, scarcer forage", "Bigger rewards for tough tasks"] if m == "survivor" else ["Health only. Food and water are optional boosts", "The infected deal ordinary damage", "Collapsing costs a little money and time, nothing else", "Easier work, more forage"]
		for l in lines:
			var ll := K.label("• " + l, 7, null, true)
			ll.custom_minimum_size.x = 180
			cv.add_child(ll)
		var mode: String = m
		cv.add_child(K.button("Play " + c.label, func(): _go("slot", {"mode": mode}), "big"))
		card.add_child(cv)
		row.add_child(card)
	v.add_child(row)
	v.add_child(K.label("Both modes share the same world, story, people and progression. Each mode has its own save slots.", 7, K.INK_SOFT, true))
	v.add_child(K.with_glyph(K.button("Back", func(): _go("main")), "arrow_left"))
	p.add_child(v)
	_center(p, screen_root)

func _title_slots() -> void:
	var p := K.panel(400)
	var v := K.vbox(4)
	var is_new: bool = flow.view == "slot"
	v.add_child(K.title("Choose a save slot" if is_new else "Load Game"))
	var list := K.vbox(3)
	for m in ([flow.mode] if is_new else Balance.MODES):
		list.add_child(K.label(Balance.modes[m].label, 8, K.WOOD_DARK))
		for s in range(1, Balance.SLOTS_PER_MODE + 1):
			var d = Game.read_slot(m, s)
			var row := K.row_box()
			var h := K.hbox(4)
			var mode: String = m
			var slot_n: int = s
			if d == null:
				h.add_child(K.label("Empty slot %d" % s, 7, K.INK_SOFT))
				h.get_child(0).size_flags_horizontal = Control.SIZE_EXPAND_FILL
				if is_new:
					h.add_child(K.button("Start here", func(): _start_create(slot_n), "small"))
			elif d.get("corrupt", false):
				var l := K.label("Slot %d: damaged save (%s)" % [s, d.error], 7, K.DANGER, true)
				l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				h.add_child(l)
				h.add_child(K.button("Delete", func(): _delete_slot(mode, slot_n), "small"))
				if is_new: h.add_child(K.button("Overwrite", func(): _start_create(slot_n), "small"))
			else:
				h.add_child(K.icon(Art.get_portrait(d.character.look), 18))
				var info := K.label("%s of %s\n%s · %d gold" % [d.character.name, d.property_name, Game.date_label(d.day), d.money], 7, null)
				info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				h.add_child(info)
				if is_new:
					h.add_child(K.button("Overwrite", func(): _start_create(slot_n), "small"))
				else:
					h.add_child(K.button("Load", func(): _load(mode, slot_n), "small"))
					h.add_child(K.button("Back up", func(): _backup(mode, slot_n), "small"))
					h.add_child(K.button("Delete", func(): _delete_slot(mode, slot_n), "small"))
			row.add_child(h)
			list.add_child(row)
	v.add_child(K.scroll(list, 170))
	if flow.has("err"):
		v.add_child(K.label(flow.err, 7, K.DANGER, true))
	v.add_child(K.with_glyph(K.button("Back", func(): _go("mode" if is_new else "main")), "arrow_left"))
	p.add_child(v)
	_center(p, screen_root)

func _start_create(slot_n: int) -> void:
	flow.slot = slot_n
	if not flow.has("look"):
		flow.look = Data.default_look.duplicate(true)
	if not flow.has("name"):
		flow.name = ""
	_go("create")

func _load(mode: String, slot_n: int) -> void:
	var err := Game.load_game(mode, slot_n)
	if err != "":
		flow.err = err
		render_title()
	else:
		toast("Welcome back. " + Game.date_label() + ".")
		if Game.state.flags.has("farm_moved"):      # Dec 14: an older farm was moved onto the bigger one
			say("", str(Game.state.flags.farm_moved))
			Game.state.flags.erase("farm_moved")

func _backup(mode: String, slot_n: int) -> void:
	var path := Game.export_slot(mode, slot_n)
	flow.err = ("Backed up to " + ProjectSettings.globalize_path(path)) if path != "" else "Nothing to back up."
	render_title()

func _delete_slot(mode: String, slot_n: int) -> void:
	var tag := "%s%d" % [mode, slot_n]
	if flow.get("confirm_del", "") != tag:
		flow.confirm_del = tag
		flow.err = "Click Delete again to permanently remove that save."
		render_title()
		return
	Game.delete_slot(mode, slot_n)
	flow.confirm_del = ""
	flow.erase("err")
	render_title()

func _title_create() -> void:
	var p := K.panel(440)
	var v := K.vbox(4)
	v.add_child(K.title("Create your survivor"))
	v.add_child(_creator(flow.look, true))
	var row := K.hbox()
	row.add_child(K.with_glyph(K.button("Back", func(): _go("slot")), "arrow_left"))
	row.add_child(K.button("Next", func():
		if str(flow.name).strip_edges() == "":
			flow.err = "Please enter a name."
			render_title()
		else:
			_go("property"), "big"))
	v.add_child(row)
	if flow.has("err"):
		v.add_child(K.label(flow.err, 7, K.DANGER))
	p.add_child(v)
	_center(p, screen_root)

func _creator(look: Dictionary, with_name: bool) -> Control:
	var h := K.hbox(8)
	var pv := K.row_box(Color("#a8c890"))
	var pvv := K.vbox(2)
	var big := K.icon(Art.get_char(look, "down", 0), 64)
	big.custom_minimum_size = Vector2(48, 96)
	pvv.add_child(big)
	var dirs := K.hbox(1)
	for d in ["down", "left", "up", "right"]:
		var ic := K.icon(Art.get_char(look, d, 0), 16)
		ic.custom_minimum_size = Vector2(16, 32)
		dirs.add_child(ic)
	pvv.add_child(dirs)
	var look_opts: Dictionary = Data.look_options
	var look_lbls: Dictionary = Data.look_labels
	if MiChars.available():
		MiChars.complete(look)
		look_opts = MiChars.creator_options(look)
		# a colour past what the chosen style comes in snaps back to the first
		for ck in ["mi_outfit_color", "mi_acc_color"]:
			if not look_opts[ck].has(str(look.get(ck, "1"))): look[ck] = "1"
		look_lbls = MiChars.LABELS
	pvv.add_child(K.button("Randomize", func():
		for kk in look_opts:
			look[kk] = look_opts[kk][randi() % look_opts[kk].size()]
		_refresh_creator(), "small"))
	pv.add_child(pvv)
	h.add_child(pv)
	var opts := GridContainer.new()
	opts.columns = 2
	if with_name:
		opts.add_child(K.label("Name", 7))
		var le := LineEdit.new()
		le.text = flow.get("name", "")
		le.max_length = 16
		le.placeholder_text = "Your name"
		le.custom_minimum_size.x = 150
		le.text_changed.connect(func(t): flow.name = t)
		opts.add_child(le)
	for kk in look_opts:
		var key: String = kk
		var options: Array = look_opts[kk]
		opts.add_child(K.label(look_lbls[kk], 7))
		if str(options[0]).begins_with("#"):
			var sw := K.hbox(1)
			for c in options:
				var col: String = c
				var b := Button.new()
				b.focus_mode = Control.FOCUS_NONE
				b.custom_minimum_size = Vector2(10, 10)
				var s := K.sb(Color(col), K.GOLD if look[key] == col else K.OUTLINE, 1, 1, Color(0, 0, 0, 0), 0, 0)
				b.add_theme_stylebox_override("normal", s)
				b.add_theme_stylebox_override("hover", K.sb(Color(col), Color.WHITE, 1, 1, Color(0, 0, 0, 0), 0, 0))
				b.add_theme_stylebox_override("pressed", s)
				b.pressed.connect(func():
					look[key] = col
					_refresh_creator())
				sw.add_child(b)
			opts.add_child(sw)
		else:
			var st := K.hbox(2)
			st.add_child(K.button("◀", func():
				look[key] = options[(options.find(look[key]) - 1 + options.size()) % options.size()]
				_refresh_creator(), "small"))
			var val := K.label(MiChars.display(key, look[key]) if MiChars.available() else str(look[key]), 7)
			val.custom_minimum_size.x = 60
			val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			st.add_child(val)
			st.add_child(K.button("▶", func():
				look[key] = options[(options.find(look[key]) + 1) % options.size()]
				_refresh_creator(), "small"))
			opts.add_child(st)
	h.add_child(opts)
	return h

func _refresh_creator() -> void:
	if Game.screen == "title":
		render_title()
	else:
		render_overlay()

func _title_property() -> void:
	var p := K.panel(320)
	var v := K.vbox(4)
	v.add_child(K.title("Name your homestead"))
	v.add_child(K.label("An old farm sits at the edge of Brightwater: a run-down house, an overgrown field, a pond. It's yours now. What will you call it?", 7, null, true))
	var le := LineEdit.new()
	le.text = flow.get("prop", "")
	le.max_length = 24
	le.placeholder_text = "e.g. Second Spring Farm"
	le.text_changed.connect(func(t): flow.prop = t)
	v.add_child(le)
	var ideas := HFlowContainer.new()
	for n in ["Second Spring", "Hollow Oak Farm", "Last Light Acres", "Kettle Creek", "Thistledown"]:
		var nm: String = n
		ideas.add_child(K.button(n, func():
			flow.prop = nm
			render_title(), "small"))
	v.add_child(ideas)
	v.add_child(K.label("Mode: %s · Slot %d" % [Balance.modes[flow.mode].label, flow.slot], 7, K.INK_SOFT))
	var row := K.hbox()
	row.add_child(K.with_glyph(K.button("Back", func(): _go("create")), "arrow_left"))
	row.add_child(K.button("Begin", func():
		var pn: String = str(flow.get("prop", "")).strip_edges()
		if pn == "":
			flow.err = "Please name your homestead."
			render_title()
			return
		Game.new_game({"mode": flow.mode, "slot": flow.slot, "name": str(flow.name).strip_edges(), "look": flow.look, "property_name": pn}), "big"))
	v.add_child(row)
	if flow.has("err"):
		v.add_child(K.label(flow.err, 7, K.DANGER))
	p.add_child(v)
	_center(p, screen_root)
	(func(): if is_instance_valid(le) and le.is_inside_tree(): le.grab_focus()).call_deferred()

func _title_import() -> void:
	var p := K.panel(380)
	var v := K.vbox(4)
	v.add_child(K.title("Restore a backup"))
	v.add_child(K.label("Backups are made from Load Game > Back up. Pick one to restore into an empty or chosen slot.", 7, null, true))
	var list := K.vbox(2)
	var files := Game.list_backups()
	if files.is_empty():
		list.add_child(K.label("No backups found in " + ProjectSettings.globalize_path(Game.BACKUP_DIR), 7, K.INK_SOFT, true))
	for f in files:
		var path: String = f
		var row := K.row_box()
		var h := K.hbox()
		var l := K.label(path.get_file(), 6)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		for s in range(1, Balance.SLOTS_PER_MODE + 1):
			var sn: int = s
			h.add_child(K.button("To slot %d" % s, func():
				var err := Game.import_save_file(path, sn)
				flow.err = err if err != "" else "Restored into slot %d. Find it under Load." % sn
				render_title(), "small"))
		row.add_child(h)
		list.add_child(row)
	v.add_child(K.scroll(list, 150))
	if flow.has("err"):
		v.add_child(K.label(flow.err, 7, K.INK, true))
	var row2 := K.hbox()
	row2.add_child(K.button("Open backups folder", func():
		DirAccess.make_dir_recursive_absolute(Game.BACKUP_DIR)
		OS.shell_open(ProjectSettings.globalize_path(Game.BACKUP_DIR))))
	row2.add_child(K.with_glyph(K.button("Back", func(): _go("main")), "arrow_left"))
	v.add_child(row2)
	p.add_child(v)
	_center(p, screen_root)

# ================================================================ HUD
func enter_game() -> void:
	screen_root.visible = false
	_clear(screen_root)
	hud.visible = true
	overlay = {}
	overlay_root.visible = false
	_clear(overlay_root)
	build_hud()

func build_hud() -> void:
	# Dec 2 (Daniel: random freezes): rebuilding the HUD frees the old messages, so forget them too. Before, the
	# list kept the freed ones and the next frame's tidy-up hit them: in the editor that stops the game (a load,
	# a bite reload in Survivor Mode, or a settings change while a message was showing)
	toasts.clear()
	_clear(hud)
	_last = {}
	meters = null; top_box = null; corner_box = null
	if hud_style() != "full":
		_build_compact_top()
	else:
		_build_full_top()
	_build_common()

## The compact HUD: a thin clock strip and a one-line goal tracker in the top right corner.
func _build_compact_top() -> void:
	var box := K.vbox(1)
	box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.position = Vector2(-4, 3)
	box.alignment = BoxContainer.ALIGNMENT_BEGIN
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cp := PanelContainer.new()
	cp.add_theme_stylebox_override("panel", _dark_sb())
	cp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cp.size_flags_horizontal = Control.SIZE_SHRINK_END
	clock_lbl = K.rich("", 7)
	clock_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	clock_lbl.add_theme_color_override("default_color", Color("#f4e8cc"))
	cp.add_child(clock_lbl)
	box.add_child(cp)
	var gp := PanelContainer.new()
	gp.add_theme_stylebox_override("panel", _dark_sb(0.6))
	gp.size_flags_horizontal = Control.SIZE_SHRINK_END
	gp.mouse_filter = Control.MOUSE_FILTER_STOP
	gp.tooltip_text = "Today's goals. Click or press H to show them all."
	gp.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT: toggle_goals())
	guide_lbl = K.rich("", 6)
	guide_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	guide_lbl.add_theme_color_override("default_color", Color("#f4e8cc"))
	gp.add_child(guide_lbl)
	box.add_child(gp)
	guide_panel = gp
	gp.visible = false
	hud.add_child(box)
	top_box = box
	# effect badges (top left, only while something is on you)
	status_box = K.hbox(2)
	status_box.position = Vector2(3, 3)
	hud.add_child(status_box)
	bars_box = K.vbox(1)      # unused in compact; kept so older code paths have somewhere to put things
	bars_box.visible = false
	hud.add_child(bars_box)

func _build_full_top() -> void:
	# clock (top right)
	var cp := K.panel(84)
	cp.tape = false
	clock_lbl = K.rich("", 7)
	clock_lbl.custom_minimum_size.x = 76
	cp.add_child(clock_lbl)
	# the first week's goals (FirstWeek), under the clock
	var gbox := K.vbox(2)
	gbox.custom_minimum_size = Vector2(cp.get_combined_minimum_size().x, 0)
	gbox.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	gbox.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	gbox.size = gbox.custom_minimum_size
	gbox.position = Vector2(-gbox.custom_minimum_size.x - 4, 3)
	gbox.add_child(cp)
	var gp := K.panel(84)
	gp.tape = false
	guide_lbl = K.rich("", 6)
	guide_lbl.custom_minimum_size.x = 76
	gp.add_child(guide_lbl)
	gbox.add_child(gp)
	guide_panel = gp
	gp.visible = false
	hud.add_child(gbox)
	# bars (top left)
	var bp := K.panel(90)
	bp.tape = false
	bp.position = Vector2(3, 3)
	bars_box = K.vbox(1)
	bp.add_child(bars_box)
	hud.add_child(bp)
	status_box = K.hbox(2)
	status_box.position = Vector2(98, 5)
	hud.add_child(status_box)

func _build_common() -> void:
	# toasts (bottom left)
	toast_box = K.vbox(2)
	toast_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	toast_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toast_box.position = Vector2(4, -36)
	hud.add_child(toast_box)
	# hint + toolbar (bottom center)
	var bottom := K.vbox(1)
	bottom.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.position.y = -4
	# Dec 8: the first-steps tutorial, one step at a time above the toolbar
	tut_panel = PanelContainer.new()
	tut_panel.add_theme_stylebox_override("panel", K.tsb("panel_plain", 6, 9) if K.textured else K.sb(Color("#f2e6d0"), K.WOOD_DARK, 2, 4, K.OUTLINE, 1, 6))
	var tv := K.vbox(2)
	tut_title = K.label("", 7, K.INK_SOFT)
	tv.add_child(tut_title)
	tut_lbl = K.label("", 7, K.INK)
	tut_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tut_lbl.custom_minimum_size = Vector2(250, 0)
	tv.add_child(tut_lbl)
	var tb := K.hbox(3)
	tb.alignment = BoxContainer.ALIGNMENT_END
	tut_next = K.button("Next", func():
		Tutorial.advance()
		_last.erase("tut"), "small")
	tb.add_child(tut_next)
	tb.add_child(K.button("Skip tutorial", func():
		Tutorial.skip()
		_last.erase("tut"), "small"))
	tv.add_child(tb)
	tut_panel.add_child(tv)
	tut_panel.visible = false
	var tcc := CenterContainer.new()
	tcc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tcc.add_child(tut_panel)
	bottom.add_child(tcc)
	hint_lbl = K.label("", 7, Color("#fff4dc"))
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.add_theme_constant_override("outline_size", 3)
	hint_lbl.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02, 0.9))
	bottom.add_child(hint_lbl)
	tb_name = K.label("", 7, Color("#fff4dc"))
	tb_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tb_name.add_theme_constant_override("outline_size", 3)
	tb_name.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02, 0.9))
	bottom.add_child(tb_name)
	var tbp := PanelContainer.new()
	tbp.add_theme_stylebox_override("panel", K.tsb("hud_panel", 5, 3) if K.textured else K.sb(Color("#b8682a"), K.WOOD_DARK, 2, 3, K.OUTLINE, 1, 2))
	toolbar = K.hbox(1)
	tbp.add_child(toolbar)
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(tbp)
	bottom.add_child(cc)
	hud.add_child(bottom)
	# buttons (bottom right); in the compact HUD the meters sit beside two small icon buttons
	if hud_style() == "full":
		var br := K.vbox(2)
		br.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		br.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		br.grow_vertical = Control.GROW_DIRECTION_BEGIN
		br.position = Vector2(-4, -4)
		br.add_child(K.with_glyph(K.button("Journal", func(): if not overlay_open(): open("journal", {"tab": "inventory"}), "small"), "list"))
		br.add_child(K.with_glyph(K.button("Pause", func(): if not overlay_open(): open_pause(), "small"), "pause"))
		hud.add_child(br)
	else:
		var cr := K.hbox(3)
		cr.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		cr.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		cr.grow_vertical = Control.GROW_DIRECTION_BEGIN
		cr.position = Vector2(-4, -4)
		cr.alignment = BoxContainer.ALIGNMENT_END
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		meters = K.Meters.new()
		meters.size_flags_vertical = Control.SIZE_SHRINK_END
		cr.add_child(meters)
		var bv := K.vbox(2)
		bv.size_flags_vertical = Control.SIZE_SHRINK_END
		for bt in [["list", "Journal (Tab)", func(): if not overlay_open(): open("journal", {"tab": "quests" if journal_news() else "inventory"})], ["pause", "Pause (Esc)", func(): if not overlay_open(): open_pause()]]:
			var b := K.button("", bt[2], "small")
			b = K.with_glyph(b, bt[0])
			b.tooltip_text = bt[1]
			b.custom_minimum_size = Vector2(14, 14)
			if bt[0] == "list" and K.ui_tex("pip") != null:
				# the pack's red "!" when there's a task you haven't read yet
				journal_pip = K.pic("pip", 9)
				journal_pip.position = Vector2(10, -4)
				journal_pip.visible = false
				b.add_child(journal_pip)
			bv.add_child(b)
		cr.add_child(bv)
		hud.add_child(cr)
		corner_box = cr
	# boss health (top centre, only while a boss is on the map)
	boss_box = K.vbox(0)
	boss_box.anchor_left = 0.5; boss_box.anchor_right = 0.5
	boss_box.offset_left = -80; boss_box.offset_right = 80; boss_box.offset_top = 4
	boss_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	boss_lbl = K.label("", 7, Color("#fff4dc"))
	boss_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_lbl.add_theme_constant_override("outline_size", 3)
	boss_lbl.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02, 0.9))
	boss_box.add_child(boss_lbl)
	boss_bar = ProgressBar.new()
	boss_bar.show_percentage = false
	boss_bar.custom_minimum_size = Vector2(160, 6)
	if K.textured:
		boss_bar.custom_minimum_size.y = 12
		var btr := K.tsb("bar_track", 4, 0)
		btr.texture_margin_left = 3; btr.texture_margin_right = 3
		boss_bar.add_theme_stylebox_override("background", btr)
		var bfl := StyleBoxTexture.new()
		bfl.texture = K.ui_tex("bar_health")
		bfl.expand_margin_top = -4; bfl.expand_margin_bottom = -4; bfl.expand_margin_left = -2; bfl.expand_margin_right = -2
		boss_bar.add_theme_stylebox_override("fill", bfl)
	else:
		boss_bar.add_theme_stylebox_override("background", K.sb(Color("#2a1c14"), K.OUTLINE, 1, 1, Color(0, 0, 0, 0), 0, 0))
		boss_bar.add_theme_stylebox_override("fill", K.sb(Color("#b8302a"), Color("#6a1a14"), 1, 1, Color(0, 0, 0, 0), 0, 0))
	boss_box.add_child(boss_bar)
	boss_box.visible = false
	hud.add_child(boss_box)
	# banner
	banner_lbl = K.label("", 14, Color("#fff4d0"))
	banner_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner_lbl.position.y = 76
	banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_lbl.add_theme_constant_override("outline_size", 5)
	banner_lbl.add_theme_color_override("font_outline_color", Color("#2a1a0a"))
	banner_lbl.modulate.a = 0
	hud.add_child(banner_lbl)

func banner(text: String) -> void:
	if banner_lbl:
		banner_lbl.text = text
		banner_t = 2.6

func update_hud(dt: float) -> void:
	if Game.screen != "game" or Game.state.is_empty() or clock_lbl == null:
		return
	var st: Dictionary = Game.state
	var late: bool = st.time >= Balance.time.midnight
	if hud_style() != "full":
		_update_compact(dt)
	else:
		_update_full_top(late)
	_update_common(dt)

func _update_compact(dt: float) -> void:
	var st: Dictionary = Game.state
	var late: bool = st.time >= Balance.time.midnight
	var minimal := hud_style() == "minimal"
	var tcol := "#ff8a70" if late else "#fff4dc"
	var clock := ""
	if minimal:
		clock = "%s %d · %s [color=%s]%s[/color]" % [Game.weekday(), Game.day_of_season(), K.img("sym_clock_small", 6), tcol, Game.fmt_time(int(st.time))]
	else:
		clock = "%s %d %s · %s [color=%s]%s[/color] · %s · %s [color=#ffd76a]%s[/color]" % [Game.weekday(), Game.day_of_season(), Game.season().capitalize(),
			K.img("sym_clock_small", 6), tcol, Game.fmt_time(int(st.time)), Data.weather_info[st.weather].name, K.img("coin", 6), _num(int(st.money))]
	if Game.paused: clock += "  [color=#ff8a70]PAUSED[/color]"
	if _last.get("clock") != clock:
		clock_lbl.text = K.fs_bbcode(clock)
		_last.clock = clock
	# the place name shows for a moment when you arrive, instead of staying on screen
	var loc := Game.location_name()
	if _last.get("loc") != loc:
		if _last.has("loc"): banner(loc)
		_last.loc = loc
	# today's goals: one line, the full list on H or a click, and briefly whenever one gets done
	var goals := FirstWeek.today()
	var done := goals.filter(func(g): return g[1]).size()
	if _goals_done >= 0 and done > _goals_done: guide_pop_t = 5.0
	_goals_done = done
	var was_pop := guide_pop_t > 0.0
	guide_pop_t = maxf(0.0, guide_pop_t - dt)
	var show_all: bool = guide_open or guide_pop_t > 0.0
	var gkey := str(goals) + str(show_all)
	if _last.get("guide") != gkey or (was_pop and guide_pop_t <= 0.0):
		_last.guide = gkey
		guide_panel.visible = not goals.is_empty() and (not minimal or show_all)
		var head := "[color=#ffd98a]Today %d/%d[/color]" % [done, goals.size()]
		if show_all:
			var lines := [head + " [color=#b8a888](day %d of 7)[/color]" % int(st.day)]
			for g in goals:
				lines.append(("%s [color=#8ac86a]%s[/color]" % [K.img("check_small", 6), g[0]]) if g[1] else ("• %s" % g[0]))
			guide_lbl.text = "\n".join(lines)
		else:
			var next := ""
			for g in goals:
				if not g[1]:
					next = str(g[0])
					break
			if next.length() > 34: next = next.substr(0, 32) + "..."
			guide_lbl.text = head + ("  › " + next if next != "" else "  [color=#8ac86a]all done[/color]")
	# meters (bottom right, beside the two small buttons)
	if meters != null:
		var rows := [["health", st.health, Game.max_health()], ["energy", st.energy, Game.max_energy()]]
		if Game.is_survivor():
			rows.append(["hunger", st.hunger, Balance.survival.hunger_max])
			rows.append(["thirst", st.thirst, Balance.survival.thirst_max])
		var mkey := str(rows.map(func(b): return int(ceil(float(b[1])))))
		if _last.get("bars") != mkey:
			_last.bars = mkey
			meters.set_rows(rows)
		meters.tick(dt)
	_fade_behind(dt)

## Whatever part of the HUD you (or the fight in front of you) walk behind fades, so it never hides you.
func _fade_behind(dt: float) -> void:
	if Game.world == null or Game.world.view == null: return
	var sp: Vector2 = Game.player.pos - Game.world.view.cam.position
	var me := Rect2(sp.x - 12, sp.y - 36, 24, 40)
	for c in [top_box, corner_box, toast_box, status_box]:
		if c == null or not is_instance_valid(c): continue
		var want := 1.0
		if c.get_global_rect().intersects(me): want = 0.3
		elif c == corner_box and meters != null and not meters.needs_attention(): want = 0.75
		c.modulate.a = move_toward(c.modulate.a, want, dt * 4.0)

func _update_full_top(late: bool) -> void:
	var st: Dictionary = Game.state
	var clock := "[right][b]%s. %s %d[/b] [color=#5c3a1c]Y%d[/color]\n[font_size=11][color=%s]%s[/color][/font_size]\n[color=#5c3a1c]%s · %s[/color]\n[b][color=#6a4a10]%s gold[/color][/b]%s[/right]" % [
		Game.weekday(), Game.season().capitalize(), Game.day_of_season(), Game.year(), "#b3392e" if late else "#5a2c0e", Game.fmt_time(int(st.time)),
		Data.weather_info[st.weather].name, Game.location_name(), _num(int(st.money)), "\n[color=#b3392e][b]PAUSED[/b][/color]" if Game.paused else ""]
	if _last.get("clock") != clock:
		clock_lbl.text = K.fs_bbcode(clock)
		_last.clock = clock
	var goals := FirstWeek.today()
	var gkey := str(goals)
	if _last.get("guide") != gkey:
		_last.guide = gkey
		guide_panel.visible = not goals.is_empty()
		var lines := ["[b]Today[/b] [color=#5c3a1c](day %d of 7)[/color]" % int(st.day)]
		for g in goals:
			lines.append(("[color=#5a8a3a][s]%s[/s][/color]" if g[1] else "• %s") % g[0])
		guide_lbl.text = "\n".join(lines)
	var bars := [["Health", st.health, Game.max_health(), Color("#d8453a")], ["Energy", st.energy, Game.max_energy(), Color("#e8c03a")]]
	if Game.is_survivor():
		bars.append(["Hunger", st.hunger, Balance.survival.hunger_max, Color("#d8823a")])
		bars.append(["Thirst", st.thirst, Balance.survival.thirst_max, Color("#3a90d8")])
	var bkey := str(bars.map(func(b): return int(ceil(b[1]))))
	if _last.get("bars") != bkey:
		_last.bars = bkey
		_clear(bars_box)
		for b in bars:
			if K.textured:
				var hb := K.hbox(3)
				hb.add_child(K.HudBar.new(String(b[0]).to_lower(), float(b[1]) / float(b[2])))
				var nl := K.label(str(int(ceil(b[1]))), 6, K.EMBER if b[1] / b[2] <= 0.25 else K.INK)
				hb.add_child(nl)
				bars_box.add_child(hb)
				continue
			var h := K.hbox(2)
			var lab := K.label(b[0], 6, K.EMBER if b[1] / b[2] <= 0.25 else K.INK)
			lab.custom_minimum_size.x = 26
			h.add_child(lab)
			var track := ProgressBar.new()
			track.show_percentage = false
			track.custom_minimum_size = Vector2(46, 5)
			track.max_value = b[2]
			track.value = b[1]
			track.add_theme_stylebox_override("background", K.sb(Color("#3a2a1c"), K.OUTLINE, 1, 1, Color(0, 0, 0, 0), 0, 0))
			track.add_theme_stylebox_override("fill", K.sb(b[3], b[3].darkened(0.3), 1, 1, Color(0, 0, 0, 0), 0, 0))
			track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(track)
			h.add_child(K.label(str(int(ceil(b[1]))), 6))
			bars_box.add_child(h)
		var tag := K.label("WEAPONS SANDBOX" if Game.sandbox_on() else Balance.modes[st.mode].label.to_upper(), 5, Color.WHITE)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var tagp := PanelContainer.new()
		tagp.add_theme_stylebox_override("panel", K.tsb("badge_bad" if st.mode == "survivor" else "badge_good", 3, 2) if K.textured else K.sb(Color("#8a3a2a") if st.mode == "survivor" else Color("#3f7a2c"), Color(0, 0, 0, 0), 0, 1, Color(0, 0, 0, 0), 0, 1))
		tagp.add_child(tag)
		bars_box.add_child(tagp)

func _update_common(dt: float) -> void:
	var st: Dictionary = Game.state
	if tut_panel != null and is_instance_valid(tut_panel):
		var tt := Tutorial.text()
		var tkey := "%s|%s" % [tt, str(st.get("flags", {}).get("tut", -1))]
		if _last.get("tut") != tkey:
			_last.tut = tkey
			tut_panel.visible = tt != ""
			if tt != "":
				tut_title.text = "First steps (%d of %d)" % [int(st.flags.tut) + 1, Tutorial.STEPS.size()]
				tut_lbl.text = tt
				tut_next.visible = Tutorial.step().get("next", false)
	if journal_pip != null and is_instance_valid(journal_pip):
		journal_pip.visible = journal_news()
	if meters == null: _fade_behind(dt)
	var effs := Game.status_effects()
	var ekey := str(effs.map(func(e): return e.id))
	if _last.get("eff") != ekey:
		_last.eff = ekey
		_clear(status_box)
		for e in effs:
			var pc := PanelContainer.new()
			pc.add_theme_stylebox_override("panel", (K.tsb("badge_bad" if e.get("bad", false) else "badge", 3, 2) if K.textured else K.sb(K.DANGER if e.get("bad", false) else K.EMBER, K.OUTLINE, 1, 2, Color(0, 0, 0, 0), 0, 2)))
			pc.add_child(K.label(e.label, 6, Color.WHITE))
			pc.tooltip_text = e.desc
			pc.mouse_filter = Control.MOUSE_FILTER_PASS
			status_box.add_child(pc)
	# toolbar
	var tkey := str(st.selected) + str(st.inventory.slice(0, Balance.inventory.toolbar_size)) + str(st.tools) + str(st.can_water)
	if _last.get("tb") != tkey:
		_last.tb = tkey
		_clear(toolbar)
		var keys := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "="]
		for i in Balance.inventory.toolbar_size:
			var s = st.inventory[i]
			var idx: int = i
			var tier := Game.tool_tier(Data.items[s.id].tool) if (s != null and Data.items[s.id].has("tool")) else 0
			var sl := K.slot(s, func(_b): if not overlay_open(): Game.state.selected = idx, tier, i == int(st.selected), false, 20)
			var kl := K.label(keys[i], 5, Color("#c8bcae") if K.textured else K.INK_SOFT)
			kl.position = Vector2(1, -1)
			sl.add_child(kl)
			if s != null and s.id == "watering_can":
				var wb := ColorRect.new()
				wb.color = Color("#3a90d8")
				var frac: float = float(st.can_water) / Game.can_capacity()
				wb.size = Vector2(2, 16 * frac)
				wb.position = Vector2(1, 18 - 16 * frac)
				wb.mouse_filter = Control.MOUSE_FILTER_IGNORE
				sl.add_child(wb)
			toolbar.add_child(sl)
		var sel = st.inventory[int(st.selected)]
		tb_name.text = (Game.item_display_name(sel.id) + (" (%d/%d)" % [st.can_water, Game.can_capacity()] if sel.id == "watering_can" else "")) if sel != null else ""
	# toasts
	for i in range(toasts.size() - 1, -1, -1):
		toasts[i].t -= dt
		if toasts[i].t <= 0 or not is_instance_valid(toasts[i].node):
			if is_instance_valid(toasts[i].node): toasts[i].node.queue_free()
			toasts.remove_at(i)
	# boss health
	var boss = null
	for en in Game.enemies:
		if (Data.enemies[en.type].get("boss", false) and en.state != "asleep") or en.get("awake", false):
			boss = en
			break
	boss_box.visible = boss != null
	if boss != null:
		boss_lbl.text = Data.enemies[boss.type].name
		boss_bar.max_value = float(boss.max_hp)
		boss_bar.value = maxf(0.0, float(boss.hp))
	elif not Game.event.is_empty():
		boss_box.visible = true
		boss_lbl.text = "Hold the overpass: wave %d of %d" % [int(Game.event.wave), int(Contracts.get_def(Game.event.id).waves)]
		boss_bar.max_value = float(Contracts.get_def(Game.event.id).waves)
		boss_bar.value = float(Game.event.wave) - 1.0
	# hint and banner
	var h := hint_text()
	if hint_lbl.text != h:
		hint_lbl.text = h
	if banner_t > 0:
		banner_t -= dt
		banner_lbl.modulate.a = clamp(min(banner_t, 2.6 - banner_t) * 3.0, 0.0, 1.0)
	else:
		banner_lbl.modulate.a = 0

static func _num(n: int) -> String:
	var s := str(abs(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

func toast(text: String, icon := "", style := "") -> void:
	if toast_box == null or Game.screen != "game":
		return
	var compact := hud_style() != "full"
	# the same pickup again while its message is up: count it on that line ("+3 Wood") instead of a new one
	var rx := RegEx.create_from_string("^\\+(\\d+) (.+)$")
	var mt := rx.search(text)
	if mt != null and icon != "":
		for tt in toasts:
			if tt.get("icon", "") == icon and tt.get("rest", "") == mt.get_string(2) and is_instance_valid(tt.node):
				tt.count = int(tt.count) + int(mt.get_string(1))
				tt.text = "+%d %s" % [int(tt.count), tt.rest]
				tt.label.text = tt.text
				tt.t = 4.2
				return
	var colors := {"": [Color(0.97, 0.89, 0.72, 0.95), K.WOOD], "gold": [Color("#fff0b8"), Color("#a87a10")], "warn": [Color("#f8dcb8"), K.EMBER], "bad": [Color("#f4c4bc"), K.DANGER]}
	var c: Array = colors.get(style, colors[""])
	var p := PanelContainer.new()
	if compact:
		p.add_theme_stylebox_override("panel", _dark_sb(0.7))
	else:
		p.add_theme_stylebox_override("panel", (K.tsb("tooltip", 3, 6) if style == "" else K.tinted("row", 3, 6, c[0])) if K.textured else K.sb(c[0], c[1], 1, 2, Color(0, 0, 0, 0.3), 1, 5))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := K.hbox(3)
	if icon != "" and Data.items.has(icon):
		h.add_child(K.icon(Art.get_icon(icon), 10))
	elif icon.begins_with("ui:") and K.ui_tex(icon.substr(3)) != null:
		h.add_child(K.pic(icon.substr(3), 10))      # a symbol from the interface pack (Dec 1)
	var tcol = null
	if compact: tcol = {"": Color("#f4e8cc"), "gold": Color("#ffd76a"), "warn": Color("#ffb070"), "bad": Color("#ff8a70")}.get(style, Color("#f4e8cc"))
	var l := K.label(text, 6, tcol, true)
	l.custom_minimum_size.x = min(200 if not compact else 150, 5 * text.length())
	h.add_child(l)
	p.add_child(h)
	toast_box.add_child(p)
	var entry := {"node": p, "t": 4.2, "text": text, "icon": icon, "label": l}
	if mt != null:
		entry.count = int(mt.get_string(1))
		entry.rest = mt.get_string(2)
	toasts.append(entry)
	# compact shows the newest three (minimal two); older ones stay listed a moment, just not shown
	var most := 6 if not compact else (3 if hud_style() == "compact" else 2)
	for i in toasts.size():
		if is_instance_valid(toasts[i].node): toasts[i].node.visible = i >= toasts.size() - most
	while toasts.size() > 6:
		if is_instance_valid(toasts[0].node): toasts[0].node.queue_free()
		toasts.remove_at(0)

func hint_text() -> String:
	if overlay_open() or Game.paused or Game.map == null or Game.world == null:
		return ""
	if Talk.running():
		return ""
	var f = Game.fishing
	if f != null:
		match f.phase:
			"charge": return "Release to cast"
			"bite": return "A bite! Press Space now!"
			"mini": return "Hold Space to raise the green bar. Keep the fish inside it."
			"wait": return "Waiting for a bite... (move to reel in)"
		return ""
	var w = Game.world
	var tf = Townsfolk.in_front(Game.player.pos, w.DIRS[Game.player.dir])
	if tf != null and w.npc_in_front() == null:
		return "E: Talk to " + str(tf.name)
	var npc = w.npc_in_front()
	if npc != null:
		var s = Game.selected_stack()
		var rel: Dictionary = Game.state.npcs[npc]
		var gift: bool = s != null and Game.item_flags(s.id).giftable and rel.met and Game.can_gift(npc)
		return "E: " + ("Talk / give %s to " % Data.items[s.id].name if gift else "Talk to ") + Data.npcs[npc].name.split(" ")[0]
	var an = w.animal_in_front()
	if an != null:
		var tool_needed: String = Data.animals[an.type].get("tool", "")
		var held = Game.selected_stack()
		if tool_needed != "" and an.get("ready", false) and held != null and held.id == tool_needed:
			return "Space: Use the %s on %s" % [Data.items[tool_needed].name, an.name]
		if int(an.petted_day) != int(Game.state.day): return "E: Pet %s" % an.name
		if tool_needed != "" and an.get("ready", false): return "%s is ready for the %s" % [an.name, Data.items[tool_needed].name]
		return "%s looks %s" % [an.name, Game.animal_mood(an)]
	var t: Vector2i = w.target_preview()
	var m: GameMap = Game.map
	for coop in Game.state.get("buildings", []):
		if m.id == "homestead" and w.facing_tile() == Game.animal_door_tile(coop):
			return "E: " + ("Close" if coop.door_open else "Open") + " " + Livestock.BUILDINGS[coop.kind].name.to_lower() + " animal door"
	var sel_b = Game.selected_stack()
	if sel_b != null and Data.items[sel_b.id].has("building"):
		var bsz: Array = Livestock.BUILDINGS[Data.items[sel_b.id].building].size
		return "Face an open %d by %d space and press Space to build (green means it fits)" % [bsz[0], bsz[1]] if m.id == "homestead" else "Take the kit to your farm to build"
	var sl = m.soil.get(GameMap.k(t.x, t.y))
	if sl != null and w.crop_ready(sl.get("crop")):
		return "E: Harvest " + Data.crops[sl.crop.id].name
	var o = m.get_obj(t.x, t.y)
	if o != null:
		var od: Dictionary = Data.obj_defs.get(o.type, {})
		if od.get("barrier", false):
			if Game.barrier_damaged(o): return "E: Repair %s (%s)" % [od.name, ", ".join(od.repair.map(func(c): return "%d %s" % [c[1], Data.items[c[0]].name]))]
			if od.get("gate", false): return "E: " + ("Close gate" if o.get("open", false) else "Open gate")
		if od.get("turret", false): return "E: Check %s" % od.name + (" (%d rounds)" % int(o.get("ammo_n", 0)) if od.has("ammo") else (" (powered)" if o.get("powered", false) else " (no power)"))
		if od.get("machine", false):
			if Game.machine_ready(o): return "E: Collect %s" % Data.items[o.job.out].name
			if o.get("job") != null: return "%s: working (%s left)" % [od.name, Game.machine_time_left(o)]
			if o.type == "rain_collector": return "E: Collect water (%d)" % int(o.get("water", 0))
			return "E: Load %s (%s)" % [od.name, Data.machines[o.type].hint]
		if o.type == "generator": return "E: Generator (%d coal)" % int(o.get("fuel", 0))
		if o.type == "hay_hopper":
			var hb = Game.get_building_rec(m.id)
			return "E: Feeder (%d hay, %d mixed feed)" % [int(hb.hay), int(hb.get("feed", 0))] if hb != null else ""
		if o.type == "animal_product": return "E: Pick up " + Data.items[o.item].name
		if o.type == "ammo_bench": return "E: Use Ammo Bench"
		if o.type == "armory_bench": return "E: Use Armory Bench"
		if o.type in ["car_wreck", "suitcase", "supply_crate"] or od.get("container", false):
			var nm: String = od.get("name", "")
			return ("E: Search" + (" " + nm if nm != "" else "") if int(Game.state.day) - int(o.get("searched", -99)) >= Balance.loot.respawn_days else "Already searched")
		if o.type == "overpass_flare": return "E: Light the flare" if Game.event.is_empty() else "Hold the road!"
		if o.type == "district_gate" and not o.get("open", false):
			return "E: Look at the " + Districts.UNLOCKS[o.region].gate.to_lower()
		var names := {"bed": "Sleep (save and end the day)", "big_bed": "Sleep (save and end the day)", "wardrobe": "Open wardrobe", "shipping_box": "Open trade crate", "chest": "Open chest", "fridge": "Open refrigerator", "stove": "Cook", "mirror": "Change appearance", "pump": "Drink and refill watering can", "notice_board": "Read notices", "sign": "Read sign", "ladder_up": "Climb up", "mine_lift": "Use lift", "counter": "Shop"}
		if o.type == "forage": return "E: Pick up " + Data.items[o.item].name
		if o.type == "stolen_goods": return "E: Search the stolen goods"
		if o.type == "town_ledger": return "E: Read the restoration ledger"
		if o.type == "museum_desk": return "E: Donate to the cabinets"
		if o.type == "curio_wall": return "E: The metal and gem wall"
		if o.type == "fest_dummy": return "E: Strike the dummy"
		if o.type == "whack_hole": return "E: Whack!"
		if o.type == "race_pot": return "E: Plant"
		if o.type == "fest_table":
			if o.get("derby", false): return "E: Weigh in"
			if o.get("showcase", false): return "E: Enter the Harvest Showcase"
			if o.get("exchange", false): return "E: Wrap a gift"
			if o.get("lantern_dock", false): return "E: Let a lantern go"
		if o.type in ["curio_cabinet", "curio_wide"]: return "E: Look"
		if names.has(o.type): return "E: " + names[o.type]
		if o.type == "boulder" or o.type == "big_stump": return Data.obj_defs[o.type].hint
	var stc = m.structure_at(t.x, t.y)
	if stc != null and stc.has("text"):
		return "E: Look"
	return ""

# ================================================================ overlay plumbing
func overlay_open() -> bool:
	return not overlay.is_empty()

func overlay_type() -> String:
	return overlay.get("type", "")

func open(type: String, data := {}) -> void:
	if type == "journal" and overlay_type() != "journal": Sfx.play("pages")
	overlay = {"type": type}
	overlay.merge(data, true)
	Game.charge = null
	render_overlay()

func close() -> void:
	var was := overlay_type()
	if was != "": Game.click_guard_ms = Time.get_ticks_msec() + 300
	overlay = {}
	if was == "pause":
		Game.paused = false
	overlay_root.visible = false
	_clear(overlay_root)

func close_all() -> void:
	close()
	Game.paused = false

func open_pause() -> void:
	Game.paused = true
	open("pause")

func say(npc: String, text: String, after = null) -> void:
	dialogue(npc, [text], after)

## A line from someone who isn't a neighbour (townsfolk): their name and face, no hearts.
func say_as(name: String, look: Dictionary, text: String) -> void:
	open("dialogue", {"npc": "", "speaker": {"name": name, "look": look}, "lines": [text], "idx": 0, "after": null})

func dialogue(npc: String, lines: Array, after = null) -> void:
	open("dialogue", {"npc": npc, "lines": lines, "idx": 0, "after": after})

func confirm(text: String, yes: Callable, no = null) -> void:
	open("confirm", {"text": text, "yes": yes, "no": no})

func choice(title: String, text: String, choices: Array) -> void:
	open("choice", {"title": title, "text": text, "choices": choices})

func on_key(e: InputEventKey) -> void:
	if not e.pressed or e.echo:
		return
	var k := e.keycode
	var t := overlay_type()
	var accept: bool = k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E]
	match t:
		"dialogue":
			if accept or k == KEY_ESCAPE: dialogue_next()
		"story_card":
			if accept or k == KEY_ESCAPE: story_card_next()
		"confirm":
			if k in [KEY_ENTER, KEY_KP_ENTER, KEY_Y]: _confirm(true)
			elif k in [KEY_ESCAPE, KEY_N]: _confirm(false)
		"report", "intro", "death", "message":
			if accept or k == KEY_ESCAPE: _finish_simple()
		"collapse":
			if accept or k == KEY_ESCAPE:
				close()
				Game.recover_from_collapse()
		"pause":
			if k in [KEY_ESCAPE, KEY_P]: close()
		"sandbox":
			if k in [KEY_ESCAPE, KEY_K]: close()
		"journal":
			if k in [KEY_ESCAPE, KEY_TAB, KEY_I]:
				close()
				return
			var keys := TABS.keys()
			var i := keys.find(overlay.tab)
			if k == KEY_RIGHT or k == KEY_BRACKETRIGHT:
				overlay.tab = keys[(i + 1) % keys.size()]; render_overlay()
			elif k == KEY_LEFT or k == KEY_BRACKETLEFT:
				overlay.tab = keys[(i - 1 + keys.size()) % keys.size()]; render_overlay()
		"appearance":
			if k == KEY_ESCAPE: close()
		_:
			if k == KEY_ESCAPE or k == KEY_E: close()

func dialogue_next() -> void:
	if overlay.idx < overlay.lines.size() - 1:
		overlay.idx += 1
		render_overlay()
		return
	var after = overlay.get("after")
	close()
	if after != null:
		after.call()

func _confirm(yes: bool) -> void:
	var fn = overlay.yes if yes else overlay.get("no")
	close()
	if fn != null:
		fn.call()

## Dec 25: a new morning fades up with the day's name across the top.
func morning_card() -> void:
	if Game.state.is_empty(): return
	fade_in(0.9)
	banner("%s, %s %d" % [Game.weekday(), Game.season().capitalize(), Game.day_of_season()])

func _finish_simple() -> void:
	var then = overlay.get("then")
	close()
	if then != null:
		then.call()

func render_overlay() -> void:
	_clear(overlay_root)
	if overlay.is_empty():
		overlay_root.visible = false
		return
	overlay_root.visible = true
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.03, 0.02, 0.12 if overlay.type == "dialogue" else 0.45)
	if overlay.type == "story_card": dim.color = Color(0.02, 0.02, 0.03, 1.0 if overlay.has("pages") else 0.25)      # Dec 25: the opening shows the farm at dusk behind it
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	if overlay.type == "dialogue":
		dim.gui_input.connect(func(ev): if ev is InputEventMouseButton and ev.pressed: dialogue_next())
	if overlay.type == "story_card":
		dim.gui_input.connect(func(ev): if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT: story_card_next())
	overlay_root.add_child(dim)
	var body: Control = call("_ov_" + overlay.type)
	if overlay.type == "story_card" and not overlay.has("pages"):      # Dec 25: low on the screen, the farm above it
		body.anchor_left = 0.5; body.anchor_right = 0.5; body.anchor_top = 1.0; body.anchor_bottom = 1.0
		body.offset_top = -28; body.offset_bottom = -28
		body.grow_horizontal = Control.GROW_DIRECTION_BOTH
		body.grow_vertical = Control.GROW_DIRECTION_BEGIN
		overlay_root.add_child(body)
		return
	if overlay.type == "dialogue":
		# pinned to the bottom of the screen, growing upward
		body.anchor_left = 0.5; body.anchor_right = 0.5; body.anchor_top = 1.0; body.anchor_bottom = 1.0
		body.offset_left = 0; body.offset_right = 0; body.offset_top = -8; body.offset_bottom = -8
		body.grow_horizontal = Control.GROW_DIRECTION_BOTH
		body.grow_vertical = Control.GROW_DIRECTION_BEGIN
		overlay_root.add_child(body)
	else:
		_center(body, overlay_root)

## Weapons and gear that need work, with what each repair costs.
func _repair_box() -> VBoxContainer:
	var v := K.vbox(2)
	v.add_child(K.label("Repairs restore full durability. The closer something is to breaking, the more it costs." + (" In Survivor Mode a broken item is lost, so don't wait too long." if Game.is_survivor() else " Broken items can still be fixed."), 6, K.INK_SOFT, true))
	var items := Game.repairable_items()
	if items.is_empty():
		v.add_child(K.label("Nothing you're carrying or wearing needs repair.", 7))
	for s in items:
		var c := Game.repair_cost(s)
		var row := K.row_box()
		var rh := K.hbox(4)
		rh.add_child(K.icon(Art.get_icon(s.id), 16))
		var md := Game.max_dur(s.id)
		var nm := K.rich("[b]%s[/b]%s\n%s · %d gold + %s" % [Data.items[s.id].name, " [color=#c83a2a](broken)[/color]" if Game.is_broken(s) else "",
			"Durability %d/%d" % [Game.stack_dur(s), md], int(c.gold), ", ".join(c.mats.map(func(m): return "%d %s" % [int(m[1]), Data.items[m[0]].name]))], 6)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.custom_minimum_size.x = 220
		rh.add_child(nm)
		var ss: Dictionary = s
		rh.add_child(K.button("Repair", func():
			var err := Game.repair_item(ss)
			overlay.err = err
			if err == "": toast("Repaired your %s." % Data.items[ss.id].name, ss.id)
			render_overlay(), "small"))
		row.add_child(rh)
		v.add_child(row)
	return v

func _ov_repair() -> Control:
	var pw := _window("", 360)
	var v: VBoxContainer = pw[1]
	var owner: String = overlay.get("owner", "jo")
	v.add_child(_shop_head(owner, Data.npcs[owner].name, "Repairs"))
	v.add_child(K.scroll(_repair_box(), 170))
	if overlay.get("err", "") != "": v.add_child(K.label(overlay.err, 7, K.DANGER))
	v.add_child(_close_btn("Done"))
	return pw[0]

func _window(title: String, w := 300.0) -> Array:
	var p := K.panel(w)
	var v := K.vbox(4)
	if title != "":
		v.add_child(K.title(title))
	p.add_child(v)
	return [p, v]

func _close_btn(text := "Close") -> Button:
	return K.button(text, close)

# ================================================================ overlays
func _ov_intro() -> Control:
	var pw := _window(Game.state.property_name, 360)
	var v: VBoxContainer = pw[1]
	v.add_child(K.label("Years ago, the outbreak the old broadcasts called the Quiet Fall emptied the cities and cut the settlements off from one another. The infected still wander the dark places. But out here, life goes on.", 7, null, true))
	v.add_child(K.label("You arrived last night at an abandoned homestead just west of Brightwater, a small town of survivors. The house leaks, the field is overgrown and the pond is full of weeds. It's a start.", 7, null, true))
	v.add_child(K.label(("Survivor Mode: watch your hunger and thirst, drink at the hand pump outside, and keep clear of the infected. A single bite sends you back to your last night of sleep.") if Game.is_survivor() else ("Adventure Mode: enjoy the world at your own pace. Food and water are optional boosts, and the infected only cause ordinary damage."), 7, K.INK_SOFT, true))
	v.add_child(_controls_box())
	v.add_child(K.button("Begin the first day", func(): close(); morning_card(), "big"))
	for c in v.get_children():
		if c is Label: c.custom_minimum_size.x = 340
	return pw[0]

## Dec 7: story cards: lines of text on black, one at a time (Story.OPENING before the first day). A click, Enter,
## Space or E goes on; after the last card the intro window opens.
func _ov_story_card() -> Control:
	var pages: Array = overlay.get("pages", Story.OPENING)
	var i := clampi(int(overlay.get("page", 0)), 0, pages.size() - 1)
	var v := K.vbox(10)
	v.custom_minimum_size.x = 300
	var l := K.label(str(pages[i]), 14, Color("#e8dcc4"), true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = 300
	v.add_child(l)
	var hint := K.label("Click to continue  (%d of %d)" % [i + 1, pages.size()], 7, Color("#8a8070"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)
	if overlay.has("pages"): return v
	hud.visible = false      # just the farm and the words
	# Dec 25: over the dusk farm, the words sit on a dark band low on the screen and fade in page by page
	var band := PanelContainer.new()
	band.add_theme_stylebox_override("panel", K.sb(Color(0.03, 0.025, 0.02, 0.82), Color(0, 0, 0, 0), 0, 0, Color(0, 0, 0, 0), 0, 12))
	band.add_child(v)
	l.modulate.a = 0.0
	create_tween().tween_property(l, "modulate:a", 1.0, 0.6)
	return band

func story_card_next() -> void:
	var pages: Array = overlay.get("pages", Story.OPENING)
	var i := int(overlay.get("page", 0)) + 1
	if i < pages.size():
		overlay.page = i
		Sfx.play("click")
		render_overlay()
	else:
		var then: String = overlay.get("then", "intro")
		if not overlay.has("pages") and not Game.state.is_empty(): hud.visible = true
		close()
		if then != "": open(then)

func _ov_pause() -> Control:
	var pw := _window("Paused", 160)
	var v: VBoxContainer = pw[1]
	v.add_child(K.label("The clock is stopped.", 7, K.INK_SOFT))
	if hud_style() != "full" and not Game.state.is_empty():
		v.add_child(K.label("WEAPONS SANDBOX" if Game.sandbox_on() else Balance.modes[Game.state.mode].label, 7, K.EMBER if Game.state.mode == "survivor" else K.MOSS))
	v.add_child(K.button("Resume", close, "big"))
	v.add_child(K.with_glyph(K.button("Journal", func(): Game.paused = false; open("journal", {"tab": "inventory"})), "list"))
	v.add_child(K.with_glyph(K.button("Settings", func(): Game.paused = false; open("journal", {"tab": "settings"})), "gear"))
	v.add_child(K.button("Controls", func(): Game.paused = false; open("help")))
	if Game.sandbox_on():
		v.add_child(K.button("Spawn menu", func(): Game.paused = false; open("sandbox")))
	v.add_child(K.button("Leave Sandbox" if Game.sandbox_on() else "Quit to Title", _quit_confirm, "danger"))
	return pw[0]

func _quit_confirm() -> void:
	if Game.sandbox_on():
		confirm("Leave the weapons sandbox? Nothing from it is kept.", func(): Game.quit_to_title())
		return
	confirm("Quit to the title screen? Anything since you last slept will be lost.", func(): Game.quit_to_title())

## The weapons sandbox spawn menu: pick how many, then click an infected type.
func _ov_sandbox() -> Control:
	var pw := _window("Weapons Sandbox", 360)
	var v: VBoxContainer = pw[1]
	v.add_child(K.label("Nothing here is saved. The infected can't hurt you, ammo never runs out and nothing wears down. Weapons are in the chests.", 6, K.INK_SOFT, true))
	var n: int = int(overlay.get("n", 3))
	var cr := K.hbox(4)
	cr.add_child(K.label("How many:", 7))
	for c in Sandbox.COUNTS:
		var cc: int = c
		cr.add_child(K.button(("[%d]" if cc == n else "%d") % cc, func(): overlay.n = cc; render_overlay(), "big" if cc == n else ""))
	v.add_child(cr)
	var types: Array = Data.enemies.keys()
	types.sort_custom(func(a, b): return [int(Data.enemies[a].get("boss", false)), str(Data.enemies[a].name)] < [int(Data.enemies[b].get("boss", false)), str(Data.enemies[b].name)])
	var grid := GridContainer.new()
	grid.columns = 3
	for t in types:
		var tt: String = t
		var b := K.button(str(Data.enemies[tt].name), func():
			var made := Sandbox.spawn(tt, n)
			toast("Spawned %d %s." % [made, Data.enemies[tt].name], "", "")
			render_overlay())
		b.custom_minimum_size.x = 110
		grid.add_child(b)
	v.add_child(K.scroll(grid, 150))
	v.add_child(K.label("Infected in the arena: %d" % Game.enemies.size(), 7))
	var br := K.hbox(4)
	br.add_child(K.button("Clear all", func(): Sandbox.clear(); render_overlay()))
	br.add_child(K.button("Back to fighting", close, "big"))
	br.add_child(K.button("Leave Sandbox", _quit_confirm, "danger"))
	v.add_child(br)
	return pw[0]

func _ov_help() -> Control:
	var pw := _window("How to play", 360)
	pw[1].add_child(K.scroll(_help_box(), 190))
	pw[1].add_child(_close_btn())
	return pw[0]

func _ov_message() -> Control:
	var pw := _window(overlay.get("title", ""), 240)
	var l := K.label(overlay.text, 7, null, true)
	l.custom_minimum_size.x = 220
	pw[1].add_child(l)
	pw[1].add_child(K.button("OK", _finish_simple, "big"))
	return pw[0]

func _ov_dialogue() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", K.tsb("panel_plain", 5, 11) if K.textured else K.sb(K.PARCH, K.WOOD, 3, 3, K.OUTLINE, 2, 10))
	p.custom_minimum_size = Vector2(380, 64)
	var h := K.hbox(8)
	var npc: String = overlay.get("npc", "")
	var tv := K.vbox(2)
	var line := K.label(overlay.lines[overlay.idx], 8, null, true)
	line.custom_minimum_size = Vector2(290 if npc != "" else 360, 40)
	tv.add_child(line)
	if Keys.pad and K.ui_tex("pad_a") != null:
		tv.add_child(K.rich("[color=#5c3a1c]%s %s[/color]" % [K.img("pad_a", 8), "next" if overlay.idx < overlay.lines.size() - 1 else "close"], 6))
	else:
		tv.add_child(K.label("Click or press Enter for more" if overlay.idx < overlay.lines.size() - 1 else "Click or press Enter to close", 6, K.INK_SOFT))
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tv)
	var spk: Dictionary = overlay.get("speaker", {})
	if npc == "" and not spk.is_empty():
		line.custom_minimum_size = Vector2(290, 40)
		var pv2 := K.vbox(1)
		var frame2 := PanelContainer.new()
		frame2.add_theme_stylebox_override("panel", K.tsb("portrait", 5, 2) if K.textured else K.sb(Color("#8fbf70"), K.WOOD_DARK, 2, 2, K.OUTLINE, 1, 1))
		var pi2 := K.blinking(spk.look, 48 if MiChars.pg_available() else 40, Faces.mood_for(str(overlay.lines[overlay.idx])))
		if not MiChars.pg_available(): pi2.custom_minimum_size = Vector2(44, 38)
		frame2.add_child(pi2)
		pv2.add_child(frame2)
		var nl2 := K.label(str(spk.name), 8, K.WOOD_DARK)
		nl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pv2.add_child(nl2)
		h.add_child(pv2)
	if npc != "":
		var pv := K.vbox(1)
		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override("panel", K.tsb("portrait", 5, 2) if K.textured else K.sb(Color("#8fbf70"), K.WOOD_DARK, 2, 2, K.OUTLINE, 1, 1))
		var pi := K.blinking(Data.npcs[npc].look, 48 if MiChars.pg_available() else 40, Faces.mood_for(str(overlay.lines[overlay.idx])))
		if not MiChars.pg_available(): pi.custom_minimum_size = Vector2(44, 38)
		frame.add_child(pi)
		pv.add_child(frame)
		var nl := K.label(Data.npcs[npc].name.split(" ")[0], 8, K.WOOD_DARK)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pv.add_child(nl)
		pv.add_child(K.rich("[center]" + K.hearts(Game.hearts(npc)) + "[/center]", 5))
		h.add_child(pv)
	p.add_child(h)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.gui_input.connect(func(ev): if ev is InputEventMouseButton and ev.pressed: dialogue_next())
	return p

func _ov_confirm() -> Control:
	var pw := _window("", 220)
	var l := K.label(overlay.text, 8, null, true)
	l.custom_minimum_size.x = 200
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pw[1].add_child(l)
	var row := K.hbox()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(K.button("Yes", func(): _confirm(true), "big", 50))
	row.add_child(K.button("No", func(): _confirm(false), "", 50))
	pw[1].add_child(row)
	return pw[0]

func _ov_choice() -> Control:
	var pw := _window(overlay.title, 200)
	pw[1].add_child(K.label(overlay.text, 8, null, true))
	for c in overlay.choices:
		var fn: Callable = c.fn
		pw[1].add_child(K.button(c.label, func():
			close()
			fn.call()))
	return pw[0]

func _ov_death() -> Control:
	var p := K.panel(280)
	p.add_theme_stylebox_override("panel", K.tsb("panel_danger", 5, 8) if K.textured else K.sb(K.PARCH, Color("#6a1a14"), 3, 3, Color("#2a0a08"), 3, 8))
	var v := K.vbox(5)
	var turned: bool = overlay.get("turned", false)
	v.add_child(K.label("You turned" if turned else "You were bitten", 13, Color("#8a2a1e")))
	for t in [("The fever took you. Without an Antiviral, a bite is the end of the road in Survivor Mode." if turned else "An infected caught you. In Survivor Mode, a bite is the end of the road."),
		"You open your eyes in your own bed on the morning of %s. Everything since you last slept is gone: items, crops, progress and money are exactly as they were." % overlay.get("checkpoint", "your last save")]:
		var l := K.label(t, 7, null, true)
		l.custom_minimum_size.x = 260
		v.add_child(l)
	v.add_child(K.button("Get up", _finish_simple, "big"))
	p.add_child(v)
	return p

func _ov_collapse() -> Control:
	var pw := _window("Rescued", 260)
	var cause: String = {"starvation": "You collapsed from hunger.", "dehydration": "You collapsed from thirst.", "infected": "The infected overwhelmed you and you blacked out.", "bleeding": "You lost too much blood and blacked out.", "shot": "A raider's bullet put you down.", "raiders": "The raiders beat you down and left you in the dirt."}.get(overlay.cause, "You collapsed.")
	for t in [cause, "Someone from Brightwater found you and carried you home.%s You lost %d hours recovering." % [(" You lost %d gold along the way." % overlay.lost) if overlay.lost else "", Game.mode_cfg().collapse_hours_lost]]:
		var l := K.label(t, 7, null, true)
		l.custom_minimum_size.x = 240
		pw[1].add_child(l)
	pw[1].add_child(K.label("Your items, crops and progress are safe.", 7, K.INK_SOFT))
	pw[1].add_child(K.button("Continue", func():
		close()
		Game.recover_from_collapse(), "big"))
	return pw[0]

func _ov_report() -> Control:
	var r: Dictionary = overlay.report
	var pw := _window("You passed out..." if r.reason == "passout" else "Good morning", 340)
	var v: VBoxContainer = pw[1]
	v.add_child(K.label("%s. %s · %s" % [Game.weekday(), Game.date_label(), Data.weather_info[Game.state.weather].name], 7, K.INK_SOFT))
	if r.reason == "passout":
		v.add_child(K.label("You collapsed from exhaustion at 2:00 am and woke up at home%s." % ((", %d gold lighter" % r.lost) if r.lost else ""), 7, K.EMBER, true))
	v.add_child(K.label("Trade crate sales", 8, K.WOOD_DARK))
	if r.sales.is_empty():
		v.add_child(K.label("Nothing was shipped yesterday.", 7, K.INK_SOFT))
	else:
		var g := GridContainer.new()
		g.columns = 4
		for hdr in ["Item", "Qty", "Each", "Total"]:
			g.add_child(K.label(hdr, 7, K.WOOD_DARK))
		for l in r.sales:
			var hb := K.hbox(2)
			hb.add_child(K.icon(Art.get_icon(l.id), 10))
			hb.add_child(K.label(l.name, 7))
			hb.custom_minimum_size.x = 150
			g.add_child(hb)
			g.add_child(K.label(str(l.qty), 7))
			g.add_child(K.label(str(l.price), 7))
			g.add_child(K.label(str(l.total), 7))
		g.add_child(K.label("Total earnings", 8, K.WOOD_DARK)); g.add_child(Control.new()); g.add_child(Control.new())
		g.add_child(K.label(str(r.total), 8, K.WOOD_DARK))
		v.add_child(g)
	if not r.lines.is_empty():
		v.add_child(K.label("Overnight", 8, K.WOOD_DARK))
		for l in r.lines:
			var ll := K.label("• " + l, 7, null, true)
			ll.custom_minimum_size.x = 320
			v.add_child(ll)
	v.add_child(K.label("Game saved." if r.get("saved", false) else "The game could not be saved.", 7, K.MOSS if r.get("saved", false) else K.DANGER))
	v.add_child(K.button("Start the day", func(): _finish_simple(); morning_card(), "big"))
	return pw[0]

func _ov_notices() -> Control:
	var pw := _window("Brightwater Notice Board", 320)
	var v: VBoxContainer = pw[1]
	var st: Dictionary = Game.state
	var pins := ["Today: %s. %s. Weather: %s. Forecast tomorrow: %s." % [Game.weekday(), Game.date_label(), Data.weather_info[st.weather].name, Data.weather_info[st.weather_tomorrow].name]]
	for id in Data.shops:
		var s: Dictionary = Data.shops[id]
		pins.append("%s: %s to %s, closed %s. %s" % [s.name, Game.fmt_time(s.open), Game.fmt_time(s.close), ", ".join(s.closed_days), "Open now." if Game.is_shop_open(id) else "Closed now."])
	var up := upcoming(3)
	pins.append("Coming up: " + ("; ".join(up.map(func(e): return "%s (%s)" % [e.label, e.when])) if not up.is_empty() else "nothing scheduled") + ".")
	pins.append("From Ruth: \"Infected have been spotted on the ridge after dark. Stay in town at night, or carry something to defend yourself.\"")
	pins.append("From Ines: \"Bring Unusual Stones and ore to the forge. Five ore and one coal makes a bar.\"")
	var rdone := Restoration.PROJECTS.filter(func(p): return Restoration.done(p.id)).size()
	pins.append("Rebuilding Brightwater: %d of %d projects finished. Ruth's ledger is right next to this board." % [rdone, Restoration.PROJECTS.size()])
	for t in pins:
		var b := K.row_box(Color("#fff6e4"))
		var l := K.label(t, 7, null, true)
		l.custom_minimum_size.x = 290
		b.add_child(l)
		v.add_child(b)
	v.add_child(_close_btn())
	return pw[0]

# ---------------------------------------------------------------- rebuilding Brightwater
func _ov_restoration() -> Control:
	var pw := _window("Rebuilding Brightwater", 400)
	var v: VBoxContainer = pw[1]
	var n_done := Restoration.PROJECTS.filter(func(p): return Restoration.done(p.id)).size()
	v.add_child(K.label("Ruth's ledger. Bring what each project needs; when it has everything, the crews finish it overnight. %d of %d done.%s" % [n_done, Restoration.PROJECTS.size(),
		" Brightwater is alive again: 10% off at every shop." if Game.state.flags.get("brightwater_lives", false) else " Finish all five for a celebration."], 6, K.INK_SOFT, true))
	if overlay.has("msg"): v.add_child(K.label(str(overlay.msg), 6, K.MOSS, true))
	var list := K.vbox(3)
	for p in Restoration.PROJECTS:
		var box := K.row_box(Color("#e8f0d8") if Restoration.done(p.id) else Color("#fff6e4"))
		var col := K.vbox(1)
		var state_txt: String = (K.img("check", 7) + " [color=#3f7a2c]Done[/color]") if Restoration.done(p.id) else (K.img("sym_hourglass", 7) + " [color=#c87a1a]Crews finish it tonight[/color]" if Restoration.ready(p.id) else "")
		col.add_child(K.rich("[b]%s[/b]  [color=#5c3a1c](%s)[/color]  %s" % [p.name, p.who, state_txt], 7))
		col.add_child(K.label(p.desc + " Unlocks: " + p.unlock, 6, K.INK_SOFT, true))
		if not Restoration.done(p.id) and not Restoration.ready(p.id):
			var g := Restoration.given(p.id)
			var grid := GridContainer.new()
			grid.columns = 3
			for i in p.needs.size():
				var n: Array = p.needs[i]
				var full: bool = int(g[i]) >= int(n[1])
				var have: int = int(Game.state.money) if n[0] == "gold" else Restoration.matching(n).reduce(func(acc, s): return acc + int(Game.state.inventory[s].qty), 0)
				var lb := K.rich("%s%s: %d/%d[/color]" % ["[color=#3f7a2c]" if full else "[color=#4a2a12]", Restoration.need_name(n), int(g[i]), int(n[1])], 6)
				lb.custom_minimum_size.x = 120
				grid.add_child(lb)
				var hv := K.label("(you have %d)" % have if not full else "", 5, K.INK_SOFT)
				hv.custom_minimum_size.x = 70
				grid.add_child(hv)
				var pid: String = p.id
				var ii: int = i
				var btn := K.button("Give", func():
					var put := Restoration.give(pid, ii)
					overlay.msg = ("Gave %d %s." % [put, Restoration.need_name(Restoration.project(pid).needs[ii])]) if put > 0 else "You don't have any of that."
					render_overlay(), "small")
				btn.disabled = full or have <= 0
				grid.add_child(btn)
			col.add_child(grid)
		box.add_child(col)
		list.add_child(box)
	v.add_child(K.scroll(list, 200))
	v.add_child(_close_btn())
	return pw[0]

# ---------------------------------------------------------------- the refugee camp's needs (Refugees, Nov 22)
func _ov_camp() -> Control:
	var where: String = str(overlay.get("where", Refugees.where_now()))
	var pw := _window({"camp": "What the camp needs", "coast": "Mara's list", "row": "The Riverside Row board"}.get(where, "What the camp needs"), 380)
	var v: VBoxContainer = pw[1]
	var gw := Refugees.goodwill()
	var mood := "wary of the town" if gw < 10 else ("settling in" if gw < 40 else ("part of the town" if gw < 70 else "glad they came"))
	var face := K.mood("sad" if gw < 10 else ("ok" if gw < 40 else "good"), 8)
	if where == "row": face = K.mood(["bad", "ok", "good"][Riverside.tier()], 8)
	if face != "": v.add_child(K.rich(face + " " + ("[color=#5c3a1c]The Row is %s.[/color]" % Riverside.tier_name() if where == "row" else "[color=#5c3a1c]The camp is %s.[/color]" % mood), 7))
	var intro := "Nell's list, pinned to the camp board. Bring what you can; you'll see the difference the next morning. The camp is %s." % mood
	if where == "coast":
		intro = "Mara's list, nailed to a driftwood post. The families are wintering here until the town wants them back."
	elif where == "row":
		intro = "The Row's board. The Row is %s. Every job done lifts it, and you'll see the difference the next morning." % Riverside.tier_name()
	v.add_child(K.label(intro, 6, K.INK_SOFT, true))
	if overlay.has("msg"): v.add_child(K.label(str(overlay.msg), 6, K.MOSS, true))
	var list := K.vbox(3)
	for n in Refugees.needs_for(where):
		var ns := Refugees.need_state(n.id)
		var box := K.row_box(Color("#e8f0d8") if ns.done else Color("#fff6e4"))
		var col := K.vbox(1)
		var state_txt: String = (K.img("check", 7) + " [color=#3f7a2c]Done[/color]") if ns.done else (K.img("sym_hourglass", 7) + " [color=#c87a1a]Tomorrow[/color]" if ns.ready else "")
		col.add_child(K.rich("[b]%s[/b]  [color=#5c3a1c](%s)[/color]  %s" % [n.name, n.who, state_txt], 7))
		col.add_child(K.label(n.desc + " When it's done: " + n.unlock, 6, K.INK_SOFT, true))
		if not ns.done and not ns.ready:
			var grid := GridContainer.new()
			grid.columns = 3
			for i in n.needs.size():
				var nd: Array = n.needs[i]
				var full: bool = int(ns.given[i]) >= int(nd[1])
				var have: int = Restoration.matching(nd).reduce(func(acc, s): return acc + int(Game.state.inventory[s].qty), 0)
				var lb := K.rich("%s%s: %d/%d[/color]" % ["[color=#3f7a2c]" if full else "[color=#4a2a12]", Restoration.need_name(nd), int(ns.given[i]), int(nd[1])], 6)
				lb.custom_minimum_size.x = 120
				grid.add_child(lb)
				var hv := K.label("(you have %d)" % have if not full else "", 5, K.INK_SOFT)
				hv.custom_minimum_size.x = 70
				grid.add_child(hv)
				var nid: String = n.id
				var ii: int = i
				var btn := K.button("Give", func():
					var put := Refugees.give(nid, ii)
					overlay.msg = ("Gave %d %s." % [put, Restoration.need_name(Refugees.need(nid).needs[ii])]) if put > 0 else "You don't have any of that."
					render_overlay(), "small")
				btn.disabled = full or have <= 0
				grid.add_child(btn)
			col.add_child(grid)
		box.add_child(col)
		list.add_child(box)
	v.add_child(K.scroll(list, 190))
	# the shop button sits beside Close, so the window still fits the screen
	var row := K.hbox(6)
	if where == "row":
		row.add_child(K.button("Riverside Trading Post", func(): open("shop", {"shop": "camp_swap"}), "small"))
	elif where == "camp" and Refugees.need_state("work").get("done", false):
		row.add_child(K.button("Mara's swap blanket", func(): open("shop", {"shop": "camp_swap"}), "small"))
	var cb := _close_btn()
	cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for c in row.get_children(): c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(cb)
	v.add_child(row)
	return pw[0]

func _ov_museum() -> Control:
	var pw := _window("The Curio Cabinet: donations", 340)
	var v: VBoxContainer = pw[1]
	var mus := Restoration.museum()
	var total := 0
	for id in Data.items:
		if Restoration.donatable(id): total += 1
	var next := -1
	for mr in Relics.DESK_REWARDS:
		if mus.size() < int(mr[0]): next = int(mr[0]); break
	v.add_child(K.label("Mabel puts one of every relic, artifact and mineral in her cabinets. %d of %d donated.%s Gems and metal bars go on the wall." % [mus.size(), total, (" Next thank-you at %d." % next) if next > 0 else ""], 7, K.INK_SOFT, true))
	if overlay.has("msg"): v.add_child(K.label(str(overlay.msg), 7, K.MOSS, true))
	var list := K.vbox(2)
	var any := false
	for i in Game.state.inventory.size():
		var s = Game.state.inventory[i]
		if s == null or not Restoration.donatable(s.id) or mus.has(s.id): continue
		any = true
		var row := K.hbox(4)
		row.add_child(K.icon(Art.get_icon(s.id), 16))
		var nm := K.label(Data.items[s.id].name, 7)
		nm.custom_minimum_size.x = 200
		row.add_child(nm)
		var slot: int = i
		row.add_child(K.button("Donate", func(): overlay.msg = Restoration.donate(slot); render_overlay(), "small"))
		list.add_child(row)
	if not any:
		list.add_child(K.label("Nothing in your pack the cabinets don't already have.", 7, K.INK_SOFT, true))
	v.add_child(K.scroll(list, 150))
	v.add_child(_close_btn())
	return pw[0]

## The Harvest Showcase: pick up to three things you grew, cooked or made; the judges score them. You keep them.
func _ov_showcase() -> Control:
	var pw := _window("The Harvest Showcase", 360)
	var v: VBoxContainer = pw[1]
	if not overlay.has("picked"): overlay.picked = []
	var picked: Array = overlay.picked
	v.add_child(K.label("Pick up to three: crops, forage, fish, dishes, artisan goods or animal products. Better quality scores more. You keep your entries. %d for second prize, %d for first." % [Festivals.SHOW_SECOND, Festivals.SHOW_FIRST], 7, K.INK_SOFT, true))
	if overlay.has("msg"): v.add_child(K.label(str(overlay.msg), 7, K.MOSS, true))
	var list := K.vbox(2)
	var any := false
	for i in Game.state.inventory.size():
		var st = Game.state.inventory[i]
		if st == null or not Festivals.show_ok(st.id): continue
		any = true
		var row := K.hbox(4)
		row.add_child(K.icon(Art.get_icon(st.id), 16))
		var qn := Game.quality_of(st)
		var nm := K.label(("%s " % FarmCare.QUALITY[qn] if qn > 0 else "") + Data.items[st.id].name, 7)
		nm.custom_minimum_size.x = 200
		row.add_child(nm)
		var slot: int = i
		var on := picked.has(slot)
		row.add_child(K.button("Remove" if on else "Enter", func():
			if picked.has(slot): picked.erase(slot)
			elif picked.size() < 3: picked.append(slot)
			overlay.erase("msg")
			render_overlay(), "small"))
		list.add_child(row)
	if not any: list.add_child(K.label("Nothing in your pack to show. Bring crops, dishes, fish or animal products.", 7, K.INK_SOFT, true))
	v.add_child(K.scroll(list, 120))
	var entries := picked.map(func(sl): return [Game.state.inventory[sl].id, Game.quality_of(Game.state.inventory[sl])] if Game.state.inventory[sl] != null else ["", 0])
	v.add_child(K.label("Entered: %d of 3 · score %d" % [picked.size(), Festivals.show_score(entries)], 7, K.WOOD_DARK))
	v.add_child(K.button("Judge my entries", func(): overlay.msg = Festivals.enter_showcase(entries); overlay.picked = []; render_overlay()))
	v.add_child(_close_btn())
	return pw[0]

## The Warm Hearth Exchange: wrap a gift for the neighbour whose name you drew.
func _ov_hearth() -> Control:
	var pw := _window("The Warm Hearth Exchange", 340)
	var v: VBoxContainer = pw[1]
	var who := Festivals.hearth_pick()
	v.add_child(K.label("You drew %s from the hat. A gift at the exchange counts double, and someone has a present for you too." % Data.npcs[who].name, 7, K.INK_SOFT, true))
	if overlay.has("msg"):
		v.add_child(K.label(str(overlay.msg), 7, K.MOSS, true))
	else:
		var list := K.vbox(2)
		for i in Game.state.inventory.size():
			var st = Game.state.inventory[i]
			if st == null or not Festivals.hearth_ok(st.id): continue
			var row := K.hbox(4)
			row.add_child(K.icon(Art.get_icon(st.id), 16))
			var known: String = str(Game.state.npcs.get(who, {}).get("known", {}).get(st.id, ""))
			var nm := K.label(Data.items[st.id].name + ("  (%s)" % known if known != "" else ""), 7)
			nm.custom_minimum_size.x = 200
			row.add_child(nm)
			var gid: String = st.id
			row.add_child(K.button("Wrap it", func(): overlay.msg = Festivals.hearth_give(gid); render_overlay(), "small"))
			list.add_child(row)
		v.add_child(K.scroll(list, 140))
	v.add_child(_close_btn())
	return pw[0]

## The metal and gem wall: one bar of every metal, one of every gem.
func _ov_curio_wall() -> Control:
	var pw := _window("The metal and gem wall", 360)
	var v: VBoxContainer = pw[1]
	var wi := Relics.wall_items()
	var have := Relics.wall().size()
	v.add_child(K.label("One bar of every metal and one of every gem. %d of %d on the wall.%s" % [have, wi[0].size() + wi[1].size(),
		" Complete!" if Relics.wall_done() else " Mabel pays well for a full wall."], 7, K.INK_SOFT, true))
	if overlay.has("msg"): v.add_child(K.label(str(overlay.msg), 7, K.MOSS, true))
	for group in [["Metals", wi[0]], ["Gems", wi[1]]]:
		v.add_child(K.label(group[0], 7, K.WOOD_DARK))
		var grid := GridContainer.new()
		grid.columns = 6
		grid.add_theme_constant_override("h_separation", 3)
		grid.add_theme_constant_override("v_separation", 3)
		for id in group[1]:
			var cell := K.hbox(2)
			var ic := K.icon(Art.get_icon(id), 14)
			var on: bool = Relics.wall().has(id)
			if not on: ic.modulate = Color(0.3, 0.3, 0.3, 0.6)
			cell.add_child(ic)
			if not on and Game.count_item(id) > 0:
				var gid: String = id
				cell.add_child(K.button("Give", func(): overlay.msg = Relics.wall_give(gid); render_overlay(), "small"))
			cell.tooltip_text = Data.items[id].name + ("" if on else " (missing)")
			cell.mouse_filter = Control.MOUSE_FILTER_PASS
			grid.add_child(cell)
		v.add_child(grid)
	v.add_child(_close_btn())
	return pw[0]

# ---------------------------------------------------------------- Cole's contract board
static func contract_reward_text(c: Dictionary) -> String:
	var parts := []
	for it in c.reward.get("items", []):
		parts.append("[color=%s]%s[/color]" % [Arsenal.rarity_color(Data.items[it].get("rarity", "Normal")), Data.items[it].name])
	if c.reward.has("money"): parts.append("%d gold" % int(c.reward.money))
	return ", ".join(parts)

func _ov_contracts() -> Control:
	var pw := _window("", 390)
	var v: VBoxContainer = pw[1]
	v.add_child(_shop_head("cole", Data.npcs.cole.name, "Contract board"))
	var cs := Game.contract_state()
	var tab: String = overlay.get("tab", "posted")
	var tabs := K.hbox(2)
	var counts := {"posted": Contracts.CONTRACTS.filter(func(c): return Game.contract_available(c)).size(), "active": cs.active.size(), "done": cs.done.size()}
	for t in [["posted", "Posted"], ["active", "In progress"], ["done", "Done"]]:
		var tt: String = t[0]
		var b := K.button("%s (%d)" % [t[1], counts[tt]], func(): overlay.tab = tt; render_overlay(), "small" if tab != tt else "")
		tabs.add_child(b)
	v.add_child(tabs)
	var list := K.vbox(2)
	var shown := 0
	for c in Contracts.CONTRACTS:
		var show := false
		match tab:
			"posted": show = Game.contract_available(c)
			"active": show = cs.active.has(c.id)
			"done": show = cs.done.has(c.id)
		if not show: continue
		shown += 1
		var b := K.row_box(Color("#fff6e4"))
		var col := K.vbox(1)
		var kind_label: String = {"boss": "Boss", "kill": "Hunt", "find": "Search", "collect": "Gather", "fish": "Fishing", "waves": "Defend"}[c.kind]
		col.add_child(K.rich("[b]%s[/b]  [color=#8a3a2a]%s[/color]  [color=#5c3a1c]Posted by %s[/color]" % [c.title, kind_label, Data.npcs[c.giver].name.split(" ")[0]], 7))
		var dl := K.label(c.desc, 6, null, true)
		dl.custom_minimum_size.x = 330
		col.add_child(dl)
		col.add_child(K.rich("[color=#3f7a2c]Reward:[/color] %s" % contract_reward_text(c), 6))
		if tab == "active":
			col.add_child(K.rich("[color=#5a2c0e]Progress: %s[/color]" % Game.contract_progress_text(c), 6))
		if tab == "posted":
			var cid: String = c.id
			col.add_child(K.button("Take this contract", func(): Game.take_contract(cid); render_overlay(), "small"))
		b.add_child(col)
		list.add_child(b)
	if tab == "posted":
		for c in Contracts.CONTRACTS:
			if cs.active.has(c.id) or cs.done.has(c.id) or Game.contract_available(c) or c.get("hidden", false): continue
			var why := ""
			if c.has("needs") and not Game.state.unlocked.get(c.needs, false):
				why = "Opens with the %s." % Districts.DISTRICTS[c.needs].name
			elif c.has("after"):
				why = "After \"%s\"." % Contracts.get_def(c.after).title
			else:
				continue
			var b2 := K.row_box()
			b2.modulate = Color(1, 1, 1, 0.6)
			b2.add_child(K.rich("[b]%s[/b]  [color=#5c3a1c]%s[/color]" % [c.title, why], 6))
			list.add_child(b2)
			shown += 1
	if shown == 0:
		list.add_child(K.label({"posted": "Nothing new on the board.", "active": "No contracts in progress. Take one from the Posted list.", "done": "None finished yet."}[tab], 7, K.INK_SOFT))
	v.add_child(K.scroll(list, 180))
	v.add_child(_close_btn())
	return pw[0]

func upcoming(n: int) -> Array:
	var out := []
	var day := int(Game.state.day)
	for d in range(day, day + 60):
		if out.size() >= n: break
		var s := Game.season(d)
		var dd := Game.day_of_season(d)
		var when := "today" if d == day else ("tomorrow" if d == day + 1 else "%s %d" % [s.capitalize(), dd])
		for f in Data.festivals:
			if f.season == s and f.day == dd: out.append({"label": f.name, "when": when})
		for id in Data.npcs:
			var b: Dictionary = Data.npcs[id].birthday
			if b.season == s and b.day == dd: out.append({"label": Data.npcs[id].name.split(" ")[0] + "'s birthday", "when": when})
	return out.slice(0, n)

## The ham radio (Dec 2, Radio): today's bulletin from Lou, what's out there now, and the last few days' news.
const RADIO_HEADS := {"weather": "Weather", "town": "Brightwater", "horde": "Horde", "cache": "Supply cache", "recipe": "Recipe", "news": "Lou"}
func _ov_radio() -> Control:
	var pw := _window("Ham radio: %s" % Radio.STATION.capitalize(), 360)
	var v: VBoxContainer = pw[1]
	var body := K.vbox(4)
	var b: Dictionary = Radio.today()
	if b.is_empty():
		body.add_child(K.label("Just static this morning.", 7, K.INK_SOFT, true))
	else:
		body.add_child(K.label("\"%s\"" % b.intro, 7, K.INK_SOFT, true))
		for it in b.items:
			var ic: String = K.img(str(it.icon) if str(it.icon) != "weather" else "sym_clock", 8)
			var col: String = {"horde": "#a8321e", "cache": "#7a5a14", "recipe": "#3f6a2c"}.get(str(it.kind), "#3a2a1a")
			body.add_child(K.rich("%s [b][color=%s]%s:[/color][/b] %s" % [ic, col, RADIO_HEADS.get(str(it.kind), ""), it.text], 7))
		body.add_child(K.label("\"%s\"" % b.outro, 7, K.INK_SOFT, true))
	# what's out there right now
	var R := Radio.st()
	var live: Array = R.events.values().filter(func(ev): return not ev.get("done", false))
	if not live.is_empty():
		body.add_child(K.label("Out there now", 8, K.INK))
		for ev in live:
			var left: int = int(ev.until) - int(Game.state.day) + 1
			var days := "last day" if left <= 1 else "%d days left" % left
			var what: String = ("A horde, %d of %d left" % [int(ev.left), int(ev.total)]) if ev.kind == "horde" else "A supply cache with infected round it"
			body.add_child(K.rich("%s %s, at %s. [color=#5c3a1c](%s)[/color]" % [K.img("sym_bolt" if ev.kind == "horde" else "sym_box", 8), what, ev.where, days], 7))
	# the last few days' news
	var older := []
	for i in range(R.log.size() - 1, -1, -1):
		var ob: Dictionary = R.log[i]
		if int(ob.day) == int(Game.state.day): continue
		for it in ob.items:
			if str(it.kind) in ["horde", "cache", "recipe", "town"]:
				older.append("[color=#5c3a1c]%s:[/color] %s" % [Game.date_label(int(ob.day)), it.text])
		if older.size() >= 6: break
	if not older.is_empty():
		body.add_child(K.label("Earlier", 8, K.INK))
		for t in older.slice(0, 6):
			body.add_child(K.rich(t, 6))
	v.add_child(K.scroll(body, 190))
	v.add_child(_close_btn())
	return pw[0]

func _ov_lift() -> Control:
	var pw := _window("Mine lift", 180)
	var v: VBoxContainer = pw[1]
	var here: int = Game.map.floor_n if Game.map.mine else 0
	v.add_child(K.label("A lift stops on floor 1 and every %d floors you've reached. Deepest reached: %d of %d." % [Balance.mining.lift_every, Game.state.mine.deepest, Balance.mining.max_floor_phase1], 7, K.INK_SOFT, true))
	if here:
		v.add_child(K.button("Surface (Ridge Path)", func():
			close()
			Game.change_map("mountain", 23, 5, "down")))      # out of the lift doors beside the mine mouth (Dec 2)
	var floors: Array = Game.state.mine.lifts.duplicate()
	floors.sort()
	for f in floors:
		if f == here: continue
		var fl: int = f
		v.add_child(K.button("Floor %d  (%s)" % [f, MapBuilder.mine_band(f).name], func():
			close()
			Sfx.play("thunder")       # the old cage rattles and rumbles down
			Game.shake = 0.6
			Game.change_map("mine", 0, 0, "down", {"floor": fl})))
	v.add_child(_close_btn("Cancel"))
	return pw[0]

func _ov_name_animal() -> Control:
	var kind: String = overlay.kind
	var pw := _window("Name your new %s" % Data.animals[kind].name.to_lower(), 260)
	var v: VBoxContainer = pw[1]
	var h := K.hbox(8)
	var ic := K.icon(Art.get_animal(kind, 0, "down", 0, false), 32)
	ic.custom_minimum_size = Vector2(32, 32)
	h.add_child(ic)
	var le := LineEdit.new()
	le.text = overlay.name
	le.max_length = 14
	le.custom_minimum_size.x = 150
	le.text_changed.connect(func(t): overlay.name = t)
	le.text_submitted.connect(func(_t): _adopt())
	h.add_child(le)
	v.add_child(h)
	v.add_child(K.label("It will be waiting in your coop. Babies grow up in a few days.", 7, K.INK_SOFT, true))
	var row := K.hbox()
	row.add_child(K.button("Random name", func():
		overlay.name = Game.random_animal_name()
		render_overlay(), "small"))
	row.add_child(K.button("Done", _adopt, "big"))
	v.add_child(row)
	(func(): if is_instance_valid(le) and le.is_inside_tree(): le.grab_focus()).call_deferred()
	return pw[0]

func _adopt() -> void:
	var a := Game.adopt_animal(overlay.kind, str(overlay.name))
	close()
	toast("Welcome home, %s! Find them %s." % [a.name, {"house": "in your house", "doghouse": "by the doghouse"}.get(Livestock.home_of(a), "in your " + Livestock.home_of(a))])

func _ov_appearance() -> Control:
	if not overlay.has("look"):
		overlay.look = Game.state.character.look.duplicate(true)
	var pw := _window("Mirror", 440)
	pw[1].add_child(_creator(overlay.look, false))
	var row := K.hbox()
	row.add_child(_close_btn("Cancel"))
	row.add_child(K.button("Save look", save_look, "big"))
	pw[1].add_child(row)
	return pw[0]

func save_look() -> void:
	Game.state.character.look = overlay.look.duplicate(true)
	close()
	toast("Looking good.")

# ---------------------------------------------------------------- crate and chests
func _grid(list: Array, cols: int, on_click: Callable, lock_fn = null, drag := false) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	for i in list.size():
		var s = list[i]
		var idx: int = i
		var locked: bool = s != null and lock_fn != null and lock_fn.call(s.id)
		var tier := Game.tool_tier(Data.items[s.id].tool) if (s != null and Data.items[s.id].has("tool")) else 0
		var sl := K.slot(s, (func(btn): on_click.call(idx, btn)) if s != null and not locked else null, tier, false, locked, 20)
		if drag:
			_dnd(sl, list, idx)
		g.add_child(sl)
	return g

# ---------------------------------------------------------------- drag and drop, discarding
## Lets a slot be dragged onto another slot (pack, toolbar or a chest). Dropping on an empty slot moves
## the stack, on the same item tops that stack up, on anything else swaps the two.
func _dnd(sl: Control, list: Array, i: int) -> void:
	sl.set_drag_forwarding(
		func(_at): return _drag_start(sl, list, i),
		func(_at, d): return d is Dictionary and d.has("dnd_list") and not (is_same(d.dnd_list, list) and int(d.i) == i),
		func(_at, d): drop_stack(d.dnd_list, int(d.i), list, i))

func _drag_start(sl: Control, list: Array, i: int):
	var s = list[i]
	if s == null:
		return null
	var tier := Game.tool_tier(Data.items[s.id].tool) if Data.items[s.id].has("tool") else 0
	var pv := Control.new()
	var ic := K.icon(Art.get_icon(s.id, tier), 16)
	ic.position = Vector2(-8, -8)
	ic.modulate = Color(1, 1, 1, 0.85)
	pv.add_child(ic)
	sl.set_drag_preview(pv)
	Sfx.play("menu")
	return {"dnd_list": list, "i": i}

## Moves the stack at from[fi] onto to[ti]: fills an empty slot, tops up the same item, or swaps.
func drop_stack(from: Array, fi: int, to: Array, ti: int) -> void:
	var s = from[fi]
	if s == null or (is_same(from, to) and fi == ti):
		return
	var t = to[ti]
	var key := Game.stack_key(Game.stack_extras(s))
	if t != null and t.id == s.id and key != "#single" and Game.stack_key(Game.stack_extras(t)) == key and int(t.qty) < int(Data.items[s.id].stack):
		var a: int = min(int(Data.items[s.id].stack) - int(t.qty), int(s.qty))
		t.qty = int(t.qty) + a
		s.qty = int(s.qty) - a
		if int(s.qty) <= 0:
			from[fi] = null
	else:
		to[ti] = s
		from[fi] = t
	var inv: Array = Game.state.inventory
	if is_same(to, inv) and not is_same(from, inv):
		Game.mark_discovered(s.id)
	if is_same(to, inv):
		overlay.erase("pick")
		overlay.sel = ti
	Sfx.play("pickup")
	render_overlay()

## The bin beside "Sort pack": drop a stack here to throw it away (after an "Are you sure?").
func _trash_slot() -> Control:
	var b := K.icon_button("trash", func():
		var i: int = overlay.get("pick", overlay.get("sel", -1))
		if i >= 0 and i < Game.state.inventory.size() and Game.state.inventory[i] != null:
			_ask_discard(i, int(Game.state.inventory[i].qty))
		else:
			toast("Drag an item onto the bin to throw it away.", "", "warn"), "Throw away: drag an item here") if K.modern() else K.button("Bin", func(): toast("Drag an item onto the bin to throw it away.", "", "warn"), "small")
	# the pack's animated can: the lid flaps while the pointer (or a dragged item) is over it
	var tt := K.trash_textures()
	if not tt.is_empty() and K.modern():
		b.icon = tt[0]
		b.mouse_entered.connect(func(): b.icon = tt[1])
		b.mouse_exited.connect(func(): b.icon = tt[0])
	b.set_drag_forwarding(Callable(),
		func(_at, d):
			if not tt.is_empty() and b.icon != tt[1]: b.icon = tt[1]
			return d is Dictionary and d.has("dnd_list") and is_same(d.dnd_list, Game.state.inventory),
		func(_at, d): _ask_discard(int(d.i), int(Game.state.inventory[int(d.i)].qty) if Game.state.inventory[int(d.i)] != null else 0))
	return b

## "Are you sure?" before throwing items away. Protected items (quest items, starter tools) can't be.
func _ask_discard(i: int, n: int) -> void:
	var s = Game.state.inventory[i] if i >= 0 and i < Game.state.inventory.size() else null
	if s == null or n <= 0:
		return
	var nm: String = Data.items[s.id].name
	if Game.item_flags(s.id).protected:
		toast("You can't throw away the %s." % nm, s.id, "warn")
		return
	var saved := overlay.duplicate()
	var id: String = s.id
	var what := ("1 " + nm) if n == 1 else ("all %d %s" % [n, nm])
	confirm("Throw away %s? This can't be undone." % what,
		func():
			var cur = Game.state.inventory[i]
			if cur != null and cur.id == id:
				Game.remove_from_slot(i, min(n, int(cur.qty)))
				Sfx.play("drop")
				toast("Threw away %s." % ("1 " + nm if n == 1 else "%d %s" % [n, nm]), id)
			overlay = saved
			overlay.erase("pick")
			render_overlay(),
		func():
			overlay = saved
			render_overlay())

func _ov_ship() -> Control:
	var st: Dictionary = Game.state
	var pw := _window("Trade crate", 420)
	var v: VBoxContainer = pw[1]
	var l := K.label("Items left here sell overnight; you get an itemized report in the morning. Click an item to add the stack, right-click to add one. Click an item in the crate to take it back.", 7, K.INK_SOFT, true)
	l.custom_minimum_size.x = 400
	v.add_child(l)
	var h := K.hbox(10)
	var a := K.vbox()
	a.add_child(K.label("Your pack", 8, K.WOOD_DARK))
	a.add_child(_grid(st.inventory, 8, _ship_add, func(id): return not Game.item_flags(id).sellable))
	h.add_child(a)
	var b := K.vbox()
	var total := 0
	for s in st.shipping:
		total += Data.items[s.id].price * int(s.qty)
	b.add_child(K.label("In the crate (worth about %d gold)" % total, 8, K.WOOD_DARK))
	b.add_child(_grid(st.shipping, 6, func(i, _btn):
		var s: Dictionary = st.shipping[i]
		var left := Game.add_item(s.id, int(s.qty), {"silent": true})
		if left > 0: s.qty = left
		else: st.shipping.remove_at(i)
		render_overlay()) if not st.shipping.is_empty() else K.label("Empty", 7, K.INK_SOFT))
	h.add_child(b)
	v.add_child(h)
	if overlay.has("err"): v.add_child(K.label(overlay.err, 7, K.DANGER))
	v.add_child(_close_btn("Done"))
	return pw[0]

func _ship_add(i: int, btn: int) -> void:
	var st: Dictionary = Game.state
	var s = st.inventory[i]
	if s == null or not Game.item_flags(s.id).sellable:
		return
	var id: String = s.id
	var n: int = 1 if btn == 2 else int(s.qty)
	var do_ship := func():
		var cur = st.inventory[i]
		if cur == null or cur.id != id:
			return
		var q: int = min(n, int(cur.qty))
		var ex = null
		for x in st.shipping:
			if x.id == id: ex = x
		if ex != null: ex.qty = int(ex.qty) + q
		else: st.shipping.append({"id": id, "qty": q})
		Game.remove_from_slot(i, q)
		Sfx.play("pickup")
	var fl := Game.item_flags(id)
	var only: bool = Game.count_item(id) <= n
	if (fl.donatable and only) or Data.items[id].price >= 200:
		var saved := overlay.duplicate()
		confirm(("This is your only %s. The Archive may want one when it reopens. " % Data.items[id].name if fl.donatable and only else "This is a valuable item. ") + "Ship %d %s for %d gold?" % [n, Data.items[id].name, Data.items[id].price * n],
			func():
				do_ship.call()
				overlay = saved
				render_overlay(),
			func():
				overlay = saved
				render_overlay())
		return
	do_ship.call()
	render_overlay()

func _ov_chest() -> Control:
	var o: Dictionary = overlay.obj
	if not (o.get("items") is Array): o.items = []
	var def: Dictionary = Data.obj_defs.get(o.type, {})
	var size: int = int(o.get("slots", def.storage)) if typeof(def.get("storage")) == TYPE_INT else (Balance.inventory.fridge_slots if o.type == "fridge" else Balance.inventory.chest_slots)
	while o.items.size() < size: o.items.append(null)
	var pw := _window(overlay.title, 420)
	var v: VBoxContainer = pw[1]
	v.add_child(K.label("Click a stack to move it between your pack and the %s, or drag it to a slot." % ("fridge" if o.type == "fridge" else "chest"), 7, K.INK_SOFT))
	var h := K.hbox(10)
	var a := K.vbox()
	a.add_child(K.label("Your pack", 8, K.WOOD_DARK))
	a.add_child(_grid(Game.state.inventory, 8, func(i, _b): _move_stack(Game.state.inventory, o.items, i, false), null, true))
	h.add_child(a)
	var b := K.vbox()
	b.add_child(K.label(overlay.title, 8, K.WOOD_DARK))
	b.add_child(_grid(o.items, 6, func(i, _b): _move_stack(o.items, Game.state.inventory, i, true), null, true))
	h.add_child(b)
	v.add_child(h)
	var row := K.hbox(6)
	var qs := K.button("Quick stack", func():
		var n := Game.quick_stack(o.items)
		if n > 0: Sfx.play("pickup")
		else: Sfx.play("error")
		Game.toast("Put away %d item%s." % [n, "" if n == 1 else "s"] if n > 0 else "Nothing in your pack matches what's in here.", "", "" if n > 0 else "warn")
		render_overlay(), "small")
	qs.tooltip_text = "Put everything from your pack that this %s already holds into it" % ("fridge" if o.type == "fridge" else "chest")
	row.add_child(qs)
	var done := _close_btn("Done")
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(done)
	v.add_child(row)
	return pw[0]

func _move_stack(from: Array, to: Array, i: int, discover: bool) -> void:
	var s = from[i]
	if s == null: return
	var left := Game.add_item(s.id, int(s.qty), {"list": to, "silent": true})
	if left > 0: s.qty = left
	else: from[i] = null
	if discover: Game.mark_discovered(s.id)
	render_overlay()

# ---------------------------------------------------------------- shops and forge
## A line from whoever keeps the shop, picked by the day.
const SHOP_LINES := {
	"general": ["Seeds, tools, odds and ends. If I haven't got it, you probably don't need it.", "Fresh stock came in this morning. Well, fresh-ish.", "Pay what's on the tag. I'm too old to haggle before lunch."],
	"forge": ["Bars, tools, stones. Mind the sparks.", "If it's metal, I can probably fix it. Probably.", "Bring me something odd from the mine. I like odd."],
	"ranch": ["Healthy animals, good hay. Treat them right and they'll treat you right.", "Feed first, then pet. In that order.", "Fences hold animals in. Love keeps them happy."],
	"clinic": ["Bandages are cheaper than blood. Stock up.", "Clean every cut. I mean it.", "Come back in one piece, please."],
	"workshop": ["If it's broken, it's a job. If it's a job, it costs.", "Parts, power, the odd miracle.", "Measure twice. Buy once."],
	"guild": ["Gear for people who'd rather not get bitten.", "New arms come in every Monday.", "Pick something with reach. Trust me."],
	"baitshack": ["Bait's fresh. The fish don't know that, but still.", "Early morning's best for bass.", "Mom's tackle still works fine. Mostly."],
	"tavern": ["Sit down, eat something warm.", "Today's special is whatever we had the most of.", "Nobody leaves here hungry."],
}

## The shop menu: Buy, Services and Sell tabs; a list on the left and the chosen thing's details on the right.
## overlay keys: stab (tab), scat (category filter), skey (chosen entry), sslot (chosen pack slot), sqty, buyback.
func _shop_box(shop_id: String) -> Control:
	var st: Dictionary = Game.state
	var sh: Dictionary = Data.shops[shop_id]
	var stock := Game.shop_stock(shop_id)
	var goods: Array = stock.filter(func(e): return not e.has("service") or e.service in ["animal", "coop"])
	var services: Array = stock.filter(func(e): return e.has("service") and not e.service in ["animal", "coop"])
	var tab: String = overlay.get("stab", "buy")
	if tab == "services" and services.is_empty(): tab = "buy"
	if tab == "buy" and goods.is_empty(): tab = "services" if not services.is_empty() else "sell"
	var v := K.vbox(3)
	# tabs
	var tabs := K.hbox(2)
	var tab_list := [["buy", "Buy"]]
	if not services.is_empty(): tab_list.append(["services", "Services"])
	tab_list.append(["sell", "Sell"])
	for t in tab_list:
		var tid: String = t[0]
		var b := K.button(t[1], func():
			overlay.stab = tid
			overlay.erase("skey"); overlay.erase("sslot"); overlay.sqty = 1; overlay.err = ""
			render_overlay(), "small", 52)
		if tid == tab: b.modulate = Color(1.25, 1.2, 0.85)
		tabs.add_child(b)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(spacer)
	v.add_child(tabs)
	var body := K.hbox(6)
	if tab == "sell":
		body.add_child(_shop_sell_grid(shop_id))
		body.add_child(_shop_sell_detail(shop_id))
	else:
		var list: Array = goods if tab == "buy" else services
		body.add_child(_shop_list(list, tab == "buy"))
		body.add_child(_shop_buy_detail(shop_id, list))
	v.add_child(body)
	return v

func _shop_key(e: Dictionary) -> String:
	return str(e.get("id", "")) + "|" + str(e.get("animal", "")) + "|" + str(e.get("service", "")) + "|" + str(e.get("name", ""))

func _shop_cat(e: Dictionary) -> String:
	if e.get("service", "") == "animal": return "Animals"
	if e.get("service", "") == "coop": return "Buildings"
	if e.has("id"): return Data.categories[Data.items[e.id].cat].label
	return "Services"

func _shop_icon(e: Dictionary) -> Texture2D:
	match e.get("service", ""):
		"pack_upgrade":
			var nt := Game.next_pack_tier()
			var tex := K.ui_tex("pack_%d" % clampi((int(nt.get("size", 36)) - 24) / 12, 0, 5)) if K.modern() else null
			return tex if tex != null else Art.get_icon("hiking_pack")
		"animal": return Art.get_animal(e.animal, 0, "down", 0, true)
		"coop": return Art.get_icon("coop_kit")
		"house_repair", "house_upgrade": return Art.get_icon("builders_hammer")
		"repair": return Art.get_icon("toolbox")
		"treatment": return Art.get_icon("med_kit") if Data.items.has("med_kit") else Art.get_icon("bandage")
		"contracts", "bounty": return Art.get_icon("conspiracy_note")
	if e.has("id"): return Art.get_icon(e.id)
	return Art.get_icon("scrap")

func _shop_name(e: Dictionary) -> String:
	return Data.items[e.id].name if e.has("id") and not e.has("name") else str(e.get("name", Data.items[e.id].name if e.has("id") else "?"))

const SHOP_CAT_SHORT := {"Crafting Station": "Stations", "Ammunition": "Ammo", "Provisions": "Food", "Cooked Dish": "Dishes", "Farm Equipment": "Farm gear", "Placeable": "Things"}

## The list: a column of categories, then one compact row per thing (icon, name, price).
func _shop_list(list: Array, with_cats: bool) -> Control:
	var st: Dictionary = Game.state
	var v := K.vbox(2)
	var cat: String = overlay.get("scat", "All")
	var outer := K.hbox(3)
	var row_w := 250
	if with_cats:
		var cats := ["All"]
		for e in list:
			var c := _shop_cat(e)
			if not cats.has(c): cats.append(c)
		if not cats.has(cat): cat = "All"
		if cats.size() > 2:
			var ch := K.vbox(1)
			for c in cats:
				var cc: String = c
				var b := K.button(SHOP_CAT_SHORT.get(c, c), func():
					overlay.scat = cc
					overlay.erase("skey")
					overlay.sqty = 1
					render_overlay(), "small", 50)
				if c == cat: b.modulate = Color(1.25, 1.2, 0.85)
				ch.add_child(b)
			outer.add_child(ch)
			row_w = 196
	var rows := K.vbox(1)
	var key: String = overlay.get("skey", "")
	var shown := list.filter(func(e): return cat == "All" or _shop_cat(e) == cat)
	if not shown.is_empty() and not shown.any(func(e): return _shop_key(e) == key):
		key = _shop_key(shown[0])
		overlay.skey = key
	for e in shown:
		var ent: Dictionary = e
		var k := _shop_key(e)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(row_w, 16)
		var chosen := k == key
		var bg := Color("#fff4d6") if chosen else K.PARCH_2
		var sbn := K.sb(bg, Color("#e8402a") if chosen else K.PARCH_3, 1, 2, Color(0, 0, 0, 0), 0, 1)
		b.add_theme_stylebox_override("normal", sbn)
		b.add_theme_stylebox_override("pressed", sbn)
		var sbh: StyleBoxFlat = sbn.duplicate()
		sbh.border_color = K.GOLD
		b.add_theme_stylebox_override("hover", sbh)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var rh := K.hbox(3)
		rh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rh.offset_left = 2; rh.offset_right = -3
		rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := K.icon(_shop_icon(e), 14)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(ic)
		var nm := K.label(_shop_name(e), 6)
		nm.clip_text = true
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(nm)
		if e.get("sale", false):
			var sl := K.label("SALE", 6, K.DANGER)
			sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rh.add_child(sl)
		var afford: bool = int(st.money) >= int(e.final_price)
		var pr := K.label("%s g" % _num(int(e.final_price)), 6, Color("#6a4a10") if afford else K.DANGER)
		pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(pr)
		b.add_child(rh)
		b.pressed.connect(func():
			overlay.skey = k
			overlay.sqty = 1
			overlay.err = ""
			render_overlay())
		b.tooltip_text = "Right-click to buy one" if ent.has("id") and not ent.has("service") else ""
		b.gui_input.connect(func(ev):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT and ent.has("id") and not ent.has("service"):
				overlay.skey = k
				overlay.err = Game.shop_buy(_shop_id_now(), ent, 1)
				render_overlay())
		rows.add_child(b)
	if shown.is_empty():
		rows.add_child(K.label("Nothing here today.", 6, K.INK_SOFT))
	v.add_child(K.scroll(rows, 134))
	outer.add_child(v)
	return outer

func _shop_id_now() -> String:
	return "forge" if overlay.get("type", "") == "forge" else str(overlay.get("shop", ""))

## Largest number of this item that fits in the pack.
func _room_for(id: String, cap: int) -> int:
	var lo := 0
	var hi := cap
	while lo < hi:
		var mid := (lo + hi + 1) / 2
		if Game.can_fit(id, mid): lo = mid
		else: hi = mid - 1
	return lo

func _qty_stepper(q: int, mx: int) -> HBoxContainer:
	var h := K.hbox(2)
	var set_q := func(n: int):
		overlay.sqty = clampi(n, 1, maxi(1, mx))
		render_overlay()
	var minus := K.button("-", func(): set_q.call(q - 1), "small", 16)
	minus.disabled = q <= 1
	h.add_child(minus)
	var ql := K.label(str(q), 7)
	ql.custom_minimum_size.x = 20
	ql.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(ql)
	var plus := K.button("+", func(): set_q.call(q + 1), "small", 16)
	plus.disabled = q >= mx
	h.add_child(plus)
	var five := K.button("+5", func(): set_q.call(q + 5), "small")
	five.disabled = q >= mx
	h.add_child(five)
	var mb := K.button("Max", func(): set_q.call(mx), "small")
	mb.disabled = q >= mx
	h.add_child(mb)
	return h

## Extra facts for the details box: how a seed grows, what food restores, a weapon's numbers.
func _shop_facts(id: String) -> String:
	var it: Dictionary = Data.items[id]
	var lines := []
	if it.has("crop") and Data.crops.has(it.crop):
		var cr: Dictionary = Data.crops[it.crop]
		var seas: String = ", ".join(cr.seasons.map(func(x): return str(x).capitalize()))
		var right_now: bool = cr.seasons.has(Game.season())
		lines.append("[color=%s]Grows in %s[/color] · ready in %d days%s" % ["#3f7a2c" if right_now else "#b3392e", seas, int(cr.days), (" · regrows every %d days" % int(cr.regrow)) if int(cr.get("regrow", 0)) > 0 else ""])
		lines.append("Sells for about %d" % int(cr.get("sell", 0)))
	if it.has("edible"):
		var e: Dictionary = it.edible
		var parts := []
		if e.get("energy", 0): parts.append("%d energy" % e.energy)
		if e.get("hp", 0): parts.append("%d health" % e.hp)
		if Game.is_survivor() and e.get("hunger", 0): parts.append("%d hunger" % e.hunger)
		if Game.is_survivor() and e.get("thirst", 0): parts.append("%d thirst" % e.thirst)
		if not parts.is_empty(): lines.append("Restores " + ", ".join(parts))
	return "\n".join(lines)

func _shop_buy_detail(shop_id: String, list: Array) -> Control:
	var st: Dictionary = Game.state
	var box := K.row_box(Color("#fbe9c4"))
	box.custom_minimum_size = Vector2(150, 0)
	var v := K.vbox(3)
	var key: String = overlay.get("skey", "")
	var found := list.filter(func(e): return _shop_key(e) == key)
	if found.is_empty():
		v.add_child(K.label("Pick something on the left to see it here.", 6, K.INK_SOFT, true))
		box.add_child(v)
		return box
	var e: Dictionary = found[0]
	var outer_v := v
	v = K.vbox(3)
	var hh := K.hbox(4)
	hh.add_child(K.icon(_shop_icon(e), 32))
	var tv := K.vbox(0)
	var t := K.label(_shop_name(e), 7, null, true)
	t.custom_minimum_size.x = 104
	tv.add_child(t)
	var cl := K.label(_shop_cat(e), 6, Color(Data.categories[Data.items[e.id].cat].color) if e.has("id") and not e.has("service") else K.INK_SOFT)
	tv.add_child(cl)
	hh.add_child(tv)
	v.add_child(hh)
	if e.has("id") and not e.has("service") and (Data.items[e.id].has("weapon") or Data.items[e.id].has("gear")):
		var gi := K.rich(gear_info({"id": e.id, "qty": 1}), 5)
		gi.custom_minimum_size.x = 140
		v.add_child(gi)
	else:
		var dtext := str(e.get("desc", Data.items[e.id].desc if e.has("id") else ""))
		if e.has("mats"):
			# the materials are listed below with what you have, so leave them out of the description
			var rx := RegEx.create_from_string("\\s*Needs [^.]*\\.")
			dtext = rx.sub(dtext, "", true)
		var desc := K.label(dtext, 6, null, true)
		desc.custom_minimum_size.x = 140
		v.add_child(desc)
	if e.has("id") and not e.has("service"):
		var facts := _shop_facts(e.id)
		if facts != "":
			var fr := K.rich(facts, 6)
			fr.custom_minimum_size.x = 140
			v.add_child(fr)
		v.add_child(K.label("In your pack: %d" % Game.count_item(e.id), 6, K.INK_SOFT))
	if e.has("mats"):
		var mt := []
		for m in e.mats:
			var have := Game.count_item(m[0])
			mt.append("[color=%s]%d %s (have %d)[/color]" % ["#3f7a2c" if have >= int(m[1]) else "#b3392e", int(m[1]), Data.items[m[0]].name, have])
		var mr := K.rich("Also needs: " + ", ".join(mt), 6)
		mr.custom_minimum_size.x = 140
		v.add_child(mr)
	var price := int(e.final_price)
	if e.get("sale", false):
		v.add_child(K.rich("[color=#b3392e]On sale today[/color] (was %d)" % int(e.price), 6))
	outer_v.add_child(K.scroll(v, 96))
	v = outer_v
	var is_goods: bool = e.has("id") and not e.has("service")
	var q := 1
	var why := ""
	if is_goods:
		var by_money: int = int(st.money) / maxi(1, price)
		var mx: int = mini(99, mini(by_money, _room_for(e.id, 99)))
		q = clampi(int(overlay.get("sqty", 1)), 1, maxi(1, mx))
		v.add_child(_qty_stepper(q, mx))
		if _room_for(e.id, 1) < 1: why = "No room in your pack."
	if int(st.money) < price * q: why = "Not enough gold."
	var total := K.hbox(4)
	var tl := K.label("Total", 7)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	total.add_child(tl)
	total.add_child(K.label("%s g" % _num(price * q), 8, Color("#6a4a10") if why == "" else K.DANGER))
	v.add_child(total)
	var bb := K.button(("Buy %d" % q) if q > 1 else ("Buy" if is_goods else str(e.get("verb", "Get"))), func():
		overlay.err = Game.shop_buy(shop_id, e, q)
		if overlay.err == "" and is_goods:
			overlay.sqty = 1
			toast("Bought %d %s" % [q, _shop_name(e)], e.id)
		render_overlay(), "big")
	bb.disabled = why != ""
	v.add_child(bb)
	if why != "": v.add_child(K.label(why, 6, K.DANGER))
	box.add_child(v)
	return box

## Sell: your whole pack as a grid; things this shop won't take are faded.
func _shop_sell_grid(shop_id: String) -> Control:
	var st: Dictionary = Game.state
	var sh: Dictionary = Data.shops[shop_id]
	var v := K.vbox(3)
	v.add_child(K.label("%s buys: %s" % [sh.name, ", ".join(sh.buys.map(func(c): return Data.categories[c].label))], 6, K.INK_SOFT, true))
	var g := GridContainer.new()
	g.columns = 12
	g.add_theme_constant_override("h_separation", 1)
	g.add_theme_constant_override("v_separation", 1)
	var chosen: int = overlay.get("sslot", -1)
	for i in st.inventory.size():
		var s = st.inventory[i]
		var idx: int = i
		var ok: bool = s != null and Game.shop_buys_item(shop_id, s.id)
		var tier := Game.tool_tier(Data.items[s.id].tool) if (s != null and Data.items[s.id].has("tool")) else 0
		var sl := K.slot(s, func(_b):
			overlay.sslot = idx
			overlay.sqty = int(st.inventory[idx].qty) if st.inventory[idx] != null else 1
			overlay.err = ""
			render_overlay(), tier, chosen == i, s != null and not ok, 20)
		if s != null and not ok: sl.tooltip_text = "%s won't buy this." % sh.name
		g.add_child(sl)
	v.add_child(g)
	var bk = overlay.get("buyback")
	if bk != null and bk.shop == shop_id:
		var bh := K.hbox(4)
		var bl := K.label("Sold by mistake? %s x%d" % [Data.items[bk.stack.id].name, int(bk.stack.qty)], 6, K.INK_SOFT)
		bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bh.add_child(bl)
		var b := K.button("Buy back (%s g)" % _num(int(bk.price)), func():
			overlay.err = Game.shop_buyback(bk.stack, int(bk.price))
			if overlay.err == "": overlay.erase("buyback")
			render_overlay(), "small")
		b.disabled = int(st.money) < int(bk.price)
		bh.add_child(b)
		v.add_child(bh)
	return v

func _shop_sell_detail(shop_id: String) -> Control:
	var st: Dictionary = Game.state
	var box := K.row_box(Color("#fbe9c4"))
	box.custom_minimum_size = Vector2(150, 0)
	var v := K.vbox(3)
	var idx: int = overlay.get("sslot", -1)
	var s = st.inventory[idx] if idx >= 0 and idx < st.inventory.size() else null
	if s == null:
		v.add_child(K.label("Click something in your pack to sell it.", 6, K.INK_SOFT, true))
		var total := 0
		for x in st.inventory:
			if x != null and Game.shop_buys_item(shop_id, x.id): total += Game.sell_price(x) * int(x.qty)
		if total > 0:
			v.add_child(K.label("Everything they'd take: %s g" % _num(total), 6, K.INK_SOFT, true))
		box.add_child(v)
		return box
	var it: Dictionary = Data.items[s.id]
	var hh := K.hbox(4)
	hh.add_child(K.icon(Art.get_icon(s.id, Game.tool_tier(it.tool) if it.has("tool") else 0), 32))
	var qn := Game.quality_of(s)
	var t := K.rich("[b]%s%s[/b]\nx%d" % ["[color=%s]%s[/color] " % [FarmCare.QUALITY_COLOR[qn], FarmCare.QUALITY[qn]] if qn > 0 else "", Game.item_display_name(s.id), int(s.qty)], 7)
	t.custom_minimum_size.x = 104
	hh.add_child(t)
	v.add_child(hh)
	if not Game.shop_buys_item(shop_id, s.id):
		v.add_child(K.label("%s doesn't buy this." % Data.shops[shop_id].name, 6, K.DANGER, true))
		box.add_child(v)
		return box
	var each := Game.sell_price(s)
	v.add_child(K.label("They pay %s g each" % _num(each), 6))
	var q := clampi(int(overlay.get("sqty", int(s.qty))), 1, int(s.qty))
	v.add_child(_qty_stepper(q, int(s.qty)))
	var total := K.hbox(4)
	var tl := K.label("You get", 7)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	total.add_child(tl)
	total.add_child(K.label("%s g" % _num(each * q), 8, Color("#6a4a10")))
	v.add_child(total)
	var sb := K.button("Sell %d" % q, func():
		var copy: Dictionary = s.duplicate(true)
		copy.qty = q
		Game.shop_sell(shop_id, idx, q)
		overlay.buyback = {"shop": shop_id, "stack": copy, "price": each * q}
		if st.inventory[idx] == null: overlay.erase("sslot")
		overlay.sqty = 1
		render_overlay(), "big")
	v.add_child(sb)
	box.add_child(v)
	return box

func _shop_head(owner: Variant, title: String, sub: String) -> HBoxContainer:
	var h := K.hbox(6)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", K.tsb("portrait", 5, 2) if K.textured else K.sb(Color("#8fbf70"), K.WOOD_DARK, 2, 2, K.OUTLINE, 1, 1))
	var pi := K.icon(Art.get_portrait(owner if owner is Dictionary else Data.npcs[owner].look), 24 if MiChars.pg_available() else 26)
	pi.custom_minimum_size = Vector2(28, 25)
	frame.add_child(pi)
	h.add_child(frame)
	var tv := K.vbox(0)
	tv.add_child(K.title(title))
	tv.add_child(K.label(sub, 6, K.INK_SOFT))
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tv)
	var purse := K.row_box(Color("#fff0c8"))
	var ph := K.hbox(3)
	ph.add_child(K.pic("coin_big", 14))
	ph.add_child(K.label("%s gold" % _num(int(Game.state.money)), 8, Color("#6a4a10")))
	purse.add_child(ph)
	h.add_child(purse)
	return h

func _ov_shop() -> Control:
	var sh: Dictionary = Data.shops[overlay.shop]
	var pw := _window("", 440)
	var v: VBoxContainer = pw[1]
	if sh.get("resident", false):        # a shopkeeper who isn't a neighbour (Mabel at the Curio Cabinet)
		v.add_child(_shop_head(sh.look if not sh.look.is_empty() else Faces.look_for(str(sh.keeper)), sh.name, "%s · Open %s to %s%s" % [sh.keeper, Game.fmt_time(sh.open), Game.fmt_time(sh.close), (" · Closed " + ", ".join(sh.closed_days)) if not sh.closed_days.is_empty() else ""]))
	elif sh.has("keeper"):        # a visiting merchant (festivals): their own face and name, open today only
		var keeper_look: Dictionary = sh.look if not sh.look.is_empty() else Faces.look_for(str(sh.keeper))
		v.add_child(_shop_head(keeper_look if not keeper_look.is_empty() else Data.npcs[sh.owner].look, sh.name, "%s · Here today until %s" % [sh.keeper, Game.fmt_time(sh.close)]))
	else:
		v.add_child(_shop_head(sh.owner, sh.name, "%s · Open %s to %s%s" % [Data.npcs[sh.owner].name, Game.fmt_time(sh.open), Game.fmt_time(sh.close), (" · Closed " + ", ".join(sh.closed_days)) if not sh.closed_days.is_empty() else ""]))
	var lines: Array = SHOP_LINES.get(str(overlay.shop), [])
	if not lines.is_empty():
		# the keeper's line sits under the hours in the header
		var head: HBoxContainer = v.get_child(v.get_child_count() - 1)
		var tv: VBoxContainer = head.get_child(1)
		tv.add_child(K.label("\"%s\"" % lines[int(Game.state.day) % lines.size()], 6, K.MOSS))
	v.add_child(_shop_box(overlay.shop))
	if overlay.get("err", "") != "": v.add_child(K.label(overlay.err, 7, K.DANGER))
	v.add_child(_close_btn("Leave"))
	return pw[0]

func _ov_forge() -> Control:
	var st: Dictionary = Game.state
	var tab: String = overlay.get("tab", "geodes")
	var pw := _window("", 410)
	var v: VBoxContainer = pw[1]
	v.add_child(_shop_head("ines", "Varga Forge", "Ines Varga · Blacksmith"))
	var tabs := K.hbox(2)
	for t in [["geodes", "Crack Stones"], ["refine", "Refine Ore"], ["upgrade", "Upgrade Tools"], ["repair", "Repair"], ["shop", "Buy & Sell"]]:
		var tid: String = t[0]
		var b := K.button(t[1], func():
			overlay.tab = tid
			overlay.err = ""
			overlay.erase("result")
			render_overlay(), "small")
		if tid == tab: b.modulate = Color(1.25, 1.2, 0.9)
		tabs.add_child(b)
	v.add_child(tabs)
	var body := K.vbox(2)
	match tab:
		"geodes":
			body.add_child(K.label("Fee: %d gold per stone. Rarer stones hold rarer things, and where you found a stone shapes what's inside." % Balance.services.geode_fee, 7, K.INK_SOFT))
			var any := false
			for g in Data.geode_tables:
				if Game.count_item(g) <= 0: continue
				any = true
				var gid: String = g
				var row := K.row_box()
				var rh := K.hbox(4)
				rh.add_child(K.icon(Art.get_icon(g), 16))
				var nm := K.label("%s x%d" % [Data.items[g].name, Game.count_item(g)], 7)
				nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				rh.add_child(nm)
				var b := K.button("Crack one", func():
					var r := Game.forge_open_geode(gid)
					if r.has("error"): overlay.err = r.error
					else:
						overlay.result = r
						overlay.err = ""
					render_overlay(), "small")
				b.disabled = int(st.money) < Balance.services.geode_fee
				rh.add_child(b)
				row.add_child(rh)
				body.add_child(row)
			if not any: body.add_child(K.label("You have no Unusual Stones. Look for speckled rocks in the mine.", 7))
			if overlay.has("result"):
				var r: Dictionary = overlay.result
				var rb := K.row_box(Color("#fff4c8"))
				var rh := K.hbox(6)
				rh.add_child(K.icon(Art.get_icon(r.id), 32))
				rh.add_child(K.label("Inside: %d %s\n%s" % [r.qty, Data.items[r.id].name, Data.items[r.id].desc], 7, null, true))
				rh.get_child(1).custom_minimum_size.x = 300
				rb.add_child(rh)
				body.add_child(rb)
		"refine":
			body.add_child(K.label("Ines refines 5 ore and 1 coal into a bar overnight. Bars are ready the next morning.", 7, K.INK_SOFT, true))
			for bar in Data.refining:
				var r: Dictionary = Data.refining[bar]
				var fee: int = Balance.services.refine_fee_per_bar[bar]
				var can: int = min(Game.count_item(r.ore) / r.ore_qty, min(Game.count_item("coal") / r.coal, int(st.money) / fee))
				var bid: String = bar
				var row := K.row_box()
				var rh := K.hbox(3)
				rh.add_child(K.icon(Art.get_icon(bar), 14))
				var nm := K.label("%s: %d %s (have %d) + %d Coal (have %d) + %d gold" % [Data.items[bar].name, r.ore_qty, Data.items[r.ore].name, Game.count_item(r.ore), r.coal, Game.count_item("coal"), fee], 6, null, true)
				nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				rh.add_child(nm)
				var b1 := K.button("Refine 1", func(): overlay.err = Game.forge_refine(bid, 1); render_overlay(), "small")
				b1.disabled = can < 1
				rh.add_child(b1)
				var nmax: int = max(can, 1)
				var b2 := K.button("Refine %d" % nmax, func(): overlay.err = Game.forge_refine(bid, nmax); render_overlay(), "small")
				b2.disabled = can < 2
				rh.add_child(b2)
				row.add_child(rh)
				body.add_child(row)
			var ready: Array = st.forge.orders.filter(func(o): return int(o.ready_day) <= int(st.day))
			var pending: Array = st.forge.orders.filter(func(o): return int(o.ready_day) > int(st.day))
			if not ready.is_empty():
				var rh := K.hbox()
				rh.add_child(K.label("Ready to collect: " + ", ".join(ready.map(func(o): return "%d %s" % [o.qty, Data.items[o.bar].name])), 7, K.MOSS))
				rh.add_child(K.button("Collect", func(): Game.forge_collect(); render_overlay(), "small"))
				body.add_child(rh)
			if not pending.is_empty():
				body.add_child(K.label("In the furnace: " + ", ".join(pending.map(func(o): return "%d %s (ready %s)" % [o.qty, Data.items[o.bar].name, Game.date_label(int(o.ready_day))])), 7, K.INK_SOFT, true))
		"upgrade":
			body.add_child(K.label("Upgrades need refined bars, gold and your current tool. The tool stays with Ines until it is done.", 7, K.INK_SOFT, true))
			for t in Data.tool_defs:
				if not Data.tool_defs[t].upgradable: continue
				var tid: String = t
				var cur := Game.tool_tier(t)
				var up := Game.next_upgrade(t)
				var busy = Game.tool_busy(t)
				var row := K.row_box()
				var rh := K.hbox(3)
				rh.add_child(K.icon(Art.get_icon(t, cur), 16))
				var text := ""
				if busy != null:
					text = "[b]%s %s[/b]\nBeing upgraded to %s. Back on %s." % [Data.tool_tiers[cur].name, Data.tool_defs[t].name, Data.tool_tiers[int(busy.tier)].name, Game.date_label(int(busy.ready_day))]
				elif up.is_empty():
					text = "[b]%s %s[/b]\nFully upgraded." % [Data.tool_tiers[cur].name, Data.tool_defs[t].name]
				else:
					rh.add_child(K.label(">", 8))
					rh.add_child(K.icon(Art.get_icon(t, up.tier), 16))
					var ok_b: bool = Game.count_item(up.bar) >= up.bars
					var ok_m: bool = int(st.money) >= up.cost
					text = "[b]%s to %s %s[/b]\n[font_size=5]Now: %s Upgraded: %s[/font_size]\n[color=%s]%d %ss (have %d)[/color] · [color=%s]%d gold[/color] · %d days" % [
						Data.tool_tiers[cur].name, Data.tool_tiers[up.tier].name, Data.tool_defs[t].name, Game.tool_effect_text(t, cur), Game.tool_effect_text(t, up.tier),
						"#3f7a2c" if ok_b else "#b3392e", up.bars, Data.items[up.bar].name, Game.count_item(up.bar), "#3f7a2c" if ok_m else "#b3392e", up.cost, up.days]
				var rl := K.rich(text, 6)
				rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				rh.add_child(rl)
				if busy == null and not up.is_empty():
					var b := K.button("Upgrade", func():
						overlay.err = Game.forge_upgrade(tid)
						if overlay.err == "": toast("Ines took your %s. It will be ready in %d days." % [Data.tool_defs[tid].name, Data.tool_upgrades[Game.tool_tier(tid) + 1].days], tid)
						render_overlay(), "small")
					b.disabled = not (Game.count_item(up.bar) >= up.bars and int(st.money) >= up.cost)
					rh.add_child(b)
				row.add_child(rh)
				body.add_child(row)
		"repair":
			body.add_child(_repair_box())
		"shop":
			body.add_child(_shop_box("forge"))
	v.add_child(K.scroll(body, 170))
	if overlay.get("err", "") != "": v.add_child(K.label(overlay.err, 7, K.DANGER))
	v.add_child(_close_btn("Leave"))
	return pw[0]

# ---------------------------------------------------------------- crafting
func recipe_unlocked(r: Dictionary) -> bool:
	if Radio.knows(str(r.get("id", ""))): return true      # shared over the radio (Dec 2)
	if r.unlock.type == "start": return true
	if r.unlock.type == "skill": return Game.skill_level(r.unlock.skill) >= r.unlock.level
	if r.unlock.type == "friend": return Game.hearts(r.unlock.npc) >= r.unlock.hearts
	if r.unlock.type == "has_item": return Game.count_item(r.unlock.item) > 0
	if r.unlock.type == "reward": return Game.state.flags.get("recipe_" + r.out, false)
	if r.unlock.type == "contract": return Game.contract_state().done.has(r.unlock.contract)      # Dec 7
	return false

func unlock_text(r: Dictionary) -> String:
	if r.unlock.type == "skill": return "Locked: reach %s level %d." % [Data.skills[r.unlock.skill].name, r.unlock.level]
	if r.unlock.type == "friend": return "Locked: become friends with %s (%d hearts)." % [Data.npcs[r.unlock.npc].name.split(" ")[0], r.unlock.hearts]
	if r.unlock.type == "has_item": return "Locked: needs a %s in your pack." % Data.items[r.unlock.item].name
	if r.unlock.type == "reward": return "Locked: %s." % str(r.unlock.get("text", "a recipe reward"))
	if r.unlock.type == "contract": return "Locked: %s." % str(r.unlock.get("text", "a job first"))
	return "Locked."

const STATION_NAMES := {"stove": "Stove, Campfire or Cookstove", "hand": "By hand, anywhere", "ammo_bench": "Ammo Bench", "armory_bench": "Armory Bench",
	"workbench": "Workbench", "anvil": "Anvil", "electronics_bench": "Electronics Bench", "chem_station": "Chemistry Station", "sewing_table": "Sewing Table",
	"brick_furnace": "Brick Furnace", "loom": "Loom", "ferment_barrel": "Fermentation Barrel", "grain_mill": "Grain Mill"}

## Dec 5: long recipe lists (the journal's Crafting tab held every recipe in the game, over 2,000 controls, and took a
## third of a second to build on every click) show one group at a time, picked from a column on the left like the
## shop's categories. Short lists (most stations) show everything as before.
const RECIPE_GROUP_MIN := 14

func _recipe_groups(station: String, show_all: bool) -> Array:
	var out := []
	var n := 0
	for r in Data.recipes:
		if not show_all and r.station != station: continue
		if show_all and r.station == "stove": continue
		n += 1
		if not out.has(str(r.get("group", ""))): out.append(str(r.get("group", "")))
	return out if n > RECIPE_GROUP_MIN and out.size() > 1 else []

func _recipes_view(station: String, show_all: bool, h: float) -> Control:
	var groups := _recipe_groups(station, show_all)
	if groups.is_empty(): return K.scroll(_recipes(station, show_all), h)
	var g: String = overlay.get("rgroup", "")
	if not groups.has(g):
		# start on the first group with something you can make now, else something unlocked
		g = groups[0]
		var best := 0
		for r in Data.recipes:
			if (not show_all and r.station != station) or (show_all and r.station == "stove") or not recipe_unlocked(r): continue
			var score := (3 if craft_max(r) > 0 else 2) if r.station == station else 1
			if score > best: best = score; g = str(r.get("group", ""))
			if best == 3: break
		overlay.rgroup = g
	var outer := K.hbox(3)
	var ch := K.vbox(1)
	for gg in groups:
		var gn: String = gg
		var b := K.button(SHOP_CAT_SHORT.get(gn, gn) if gn != "" else "Other", func():
			overlay.rgroup = gn
			overlay.erase("err")
			render_overlay(), "small", 64)
		if gn == g: b.modulate = Color(1.25, 1.2, 0.85)
		ch.add_child(b)
	outer.add_child(K.scroll(ch, h) if groups.size() > 10 else ch)
	var rs := K.scroll(_recipes(station, show_all, g), h)
	rs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(rs)
	return outer

func _recipes(station: String, show_all: bool, only_group: Variant = null) -> VBoxContainer:
	var v := K.vbox(2)
	var last_group := ""
	for r in Data.recipes:
		if not show_all and r.station != station: continue
		if show_all and r.station == "stove": continue
		if only_group != null and str(r.get("group", "")) != str(only_group): continue
		if r.get("group", "") != last_group:
			last_group = r.get("group", "")
			v.add_child(K.label(last_group, 8, K.WOOD_DARK))
		var un := recipe_unlocked(r)
		var here: bool = r.station == station
		var row := K.row_box()
		var rh := K.hbox(3)
		var ic := K.icon(Art.get_icon(r.out), 16)
		if not un: ic.modulate = Color(1, 1, 1, 0.4)
		rh.add_child(ic)
		var ins := []
		for pair in r.inputs:
			var have := Game.count_near(pair[0])
			var nm: String = Game.spec_name(pair[0])
			ins.append("[color=%s]%d %s (%d)[/color]" % ["#3f7a2c" if have >= pair[1] else "#b3392e", pair[1], nm, have])
		var text := "[b]%s%s[/b]\n%s\n[font_size=5]%s · %s%s[/font_size]" % [Data.items[r.out].name, " x%d" % r.qty if r.qty > 1 else "",
			", ".join(ins) if un else unlock_text(r),
			STATION_NAMES.get(r.station, r.station), Data.items[r.out].desc, (" " + r.note) if r.has("note") else ""]
		var rl := K.rich(text, 6)
		rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rh.add_child(rl)
		if here:
			var most := craft_max(r) if un else 0
			var rec: Dictionary = r
			var bx := K.vbox(1)
			var b := K.button("Cook" if station == "stove" else "Make", func(): _craft(rec, 1), "small")
			b.disabled = most < 1
			bx.add_child(b)
			var bh := K.hbox(1)
			var b5 := K.button("x5", func(): _craft(rec, 5), "small")
			b5.disabled = most < 2
			b5.tooltip_text = "Make up to 5"
			var ba := K.button("All", func(): _craft(rec, 999), "small")
			ba.disabled = most < 2
			ba.tooltip_text = "Make as many as you can (%d)" % most
			bh.add_child(b5); bh.add_child(ba)
			bx.add_child(bh)
			rh.add_child(bx)
		else:
			rh.add_child(K.label("At the " + ("stove" if r.station == "stove" else str(STATION_NAMES.get(r.station, "ammo bench"))), 6, K.INK_SOFT))
		row.add_child(rh)
		v.add_child(row)
	return v

## How many times a recipe can be made right now: materials in your pack and nearby chests, and room for the result.
func craft_max(r: Dictionary) -> int:
	var n := 999
	for p in r.inputs:
		n = mini(n, Game.count_near(p[0]) / maxi(1, int(p[1])))
	if n > 0 and not Game.can_fit(r.out, int(r.qty) * n):
		n = _room_for(r.out, int(r.qty) * n) / maxi(1, int(r.qty))      # Dec 5: a quick search, not one step at a time
	return n

## Make a recipe up to `times` times (Nov 30: materials come from your pack, then chests nearby).
func _craft(r: Dictionary, times := 1) -> void:
	var n := mini(times, craft_max(r))
	if n < 1:
		overlay.err = "Missing ingredients or no room."
		render_overlay()
		return
	for p in r.inputs:
		Game.consume_near(p[0], int(p[1]) * n)
	Game.add_item(r.out, int(r.qty) * n)
	if r.station == "stove":
		Game.add_xp("cooking", 12 * n)
		Game.state.stats.meals = int(Game.state.stats.get("meals", 0)) + int(r.qty) * n
	if n > 1: Game.toast("Made %d %s." % [int(r.qty) * n, Data.items[r.out].name], r.out)
	Sfx.play("boiling" if r.station in ["stove", "cookstove", "campfire"] else "pick")
	overlay.err = ""
	render_overlay()

## Your own anvil: upgrade tools with 5 bars of the next metal, on the spot.
func _ov_anvil() -> Control:
	var pw := _window("Anvil", 380)
	var v: VBoxContainer = pw[1]
	v.add_child(K.label("Upgrade a tool with 5 bars of the next metal (Aurium also needs a Glimmerite). No fee, no wait.", 7, K.INK_SOFT, true))
	for t in Data.tool_defs:
		if not Data.tool_defs[t].upgradable: continue
		var up := Game.next_upgrade(t)
		var row := K.row_box()
		var rh := K.hbox(4)
		rh.add_child(K.icon(Art.get_icon(t, Game.tool_tier(t)), 16))
		var txt := "%s %s" % [Data.tool_tiers[Game.tool_tier(t)].name, Data.tool_defs[t].name]
		if not up.is_empty(): txt += "  >  %s (5 %s, you have %d)" % [Data.tool_tiers[int(up.tier)].name, Data.items[up.bar].name, Game.count_item(up.bar)]
		var nl := K.label(txt, 6)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rh.add_child(nl)
		if not up.is_empty():
			var tid: String = t
			rh.add_child(K.button("Upgrade", func():
				overlay.err = Game.anvil_upgrade(tid)
				if overlay.err == "": toast("Upgraded your %s." % Data.tool_defs[tid].name, tid, "gold")
				render_overlay(), "small"))
		row.add_child(rh)
		v.add_child(row)
	v.add_child(K.label("Also made here:", 7, K.WOOD_DARK))
	v.add_child(K.scroll(_recipes("anvil", false), 90))
	if overlay.get("err", "") != "": v.add_child(K.label(overlay.err, 7, K.DANGER))
	v.add_child(_close_btn())
	return pw[0]

func _ov_craft() -> Control:
	var pw := _window({"stove": "Cooking"}.get(overlay.station, STATION_NAMES.get(overlay.station, "Crafting")), 380)
	pw[1].add_child(_recipes_view(overlay.station, false, 170))
	if overlay.get("err", "") != "": pw[1].add_child(K.label(overlay.err, 7, K.DANGER))
	pw[1].add_child(_close_btn())
	return pw[0]

# ---------------------------------------------------------------- journal
func _ov_journal() -> Control:
	var tab: String = overlay.get("tab", "inventory")
	var p := K.panel(440, 226)
	var v := K.vbox(3)
	var tabs := K.hbox(1)
	for t in TABS:
		var tid: String = t
		var b := K.button(TABS[t], func():
			overlay.tab = tid
			overlay.erase("pick")
			render_overlay(), "small")
		if tid == tab:
			var tsel: StyleBox = K.tsb("tooltip", 3, 3) if K.textured else K.sb(K.PARCH, K.WOOD, 1, 2, Color(0, 0, 0, 0), 0, 3)
			if K.textured: tsel.content_margin_left = 7; tsel.content_margin_right = 7
			b.add_theme_stylebox_override("normal", tsel)
			b.add_theme_stylebox_override("hover", tsel)
			b.add_theme_color_override("font_color", K.WOOD_DARK)
			b.add_theme_constant_override("outline_size", 0)
		tabs.add_child(b)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(spacer)
	tabs.add_child(K.button("✕", close, "danger"))
	v.add_child(tabs)
	v.add_child(call("_tab_" + tab))
	p.add_child(v)
	return p

func _tab_inventory() -> Control:
	var st: Dictionary = Game.state
	var h := K.hbox(8)
	var left := K.vbox(3)
	var g := GridContainer.new()
	g.columns = 12
	for i in st.inventory.size():
		var s = st.inventory[i]
		var idx: int = i
		var tier := Game.tool_tier(Data.items[s.id].tool) if (s != null and Data.items[s.id].has("tool")) else 0
		var sl := K.slot(s, func(_b): _inv_click(idx), tier, overlay.get("pick", -1) == i or overlay.get("sel", -1) == i, false, 20)
		_dnd(sl, st.inventory, idx)
		if i < Balance.inventory.toolbar_size:
			sl.self_modulate = Color(1.05, 1.0, 0.85)
		g.add_child(sl)
	left.add_child(g)
	var row := K.hbox()
	row.add_child(K.with_glyph(K.button("Sort pack", func():
		Game.sort_inventory()
		overlay.erase("sel"); overlay.erase("pick")
		render_overlay(), "small"), "sort"))
	row.add_child(_trash_slot())
	var nt := Game.next_pack_tier()
	if K.modern() and K.ui_tex("pack_0") != null:
		row.add_child(K.pic("pack_%d" % clampi((st.inventory.size() - 24) / 12, 0, 5), 12))
	row.add_child(K.label("%d / %d slots used%s" % [st.inventory.filter(func(x): return x != null).size(), st.inventory.size(), "" if nt.is_empty() else " · Hal can enlarge it to %d" % int(nt.size)], 6, K.INK_SOFT))
	left.add_child(row)
	# Adventure Mode: the ammo pouch (ammo takes no pack slot; Dec 12)
	if str(st.get("mode", "")) == "adventure":
		var pouch := K.hbox(2)
		pouch.add_child(K.label("Ammo pouch:", 6, K.INK_SOFT))
		var ids: Array = st.get("ammo_pool", {}).keys().filter(func(a): return int(st.ammo_pool[a]) > 0 and Data.items.has(a))
		ids.sort()
		for a in ids:
			var ps := K.slot({"id": a, "qty": int(st.ammo_pool[a])}, func(_b): pass, 0, false, false, 16)
			ps.tooltip_text = "%s: %d (every weapon that takes it reloads from here)" % [Data.items[a].name, int(st.ammo_pool[a])]
			pouch.add_child(ps)
		if ids.is_empty(): pouch.add_child(K.label("empty. Ammo you pick up goes here, not in your pack.", 6, K.INK_SOFT))
		left.add_child(pouch)
	var eq := K.row_box()
	var eh := K.hbox(6)
	var face := K.icon(Art.get_char(st.character.look, "down", 0), 16)
	face.custom_minimum_size = Vector2(24, 48)
	eh.add_child(face)
	# what you're wearing: click a slot to see it or take it off
	var gv := K.vbox(1)
	var gslots := K.hbox(2)
	for slot in Arsenal.SLOTS:
		var sv := K.vbox(0)
		var sname: String = slot
		var es = st.equip.get(slot)
		var gsl := K.slot(es, func(_b):
			overlay.erase("pick"); overlay.erase("sel")
			overlay.eq = sname
			render_overlay(), 0, overlay.get("eq", "") == slot, false, 20)
		if es != null:
			gsl.tooltip_text = "%s: click to see it, right-click to take it off" % Data.items[es.id].name
			gsl.gui_input.connect(func(ev):
				if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
					Game.unequip(sname)
					overlay.erase("eq")
					render_overlay())
		sv.add_child(gsl)
		sv.add_child(K.label(Arsenal.SLOT_NAMES[slot], 5, K.INK_SOFT))
		gslots.add_child(sv)
	gv.add_child(gslots)
	var gt := Game.gear_total()
	var red: float = gt.armor / (gt.armor + Balance.armor.armor_k) * 100.0
	gv.add_child(K.label("Armor %d (-%d%% damage) · Max health %d · Bite resist %d%%\nSpeed %+d%% · Noise %+d%% · Extra pockets %d" % [int(gt.armor), int(red), int(Game.max_health()), int(gt.bite * 100), int(gt.move * 100), int(gt.noise * 100), int(gt.carry)], 6, null, true))
	if Keys.pad and K.ui_tex("pad_a") != null:
		gv.add_child(K.rich("[color=#5c3a1c]RT sprint · LT crouch · R3 dodge roll · %s shove · %s use · %s interact[/color]" % [K.img("pad_b", 6), K.img("pad_x", 6), K.img("pad_a", 6)], 5))
	else:
		gv.add_child(K.label("%s: sprint · %s: crouch · %s: dodge roll · %s: shove · %s: reload" % [Keys.label("sprint"), Keys.label("crouch"), Keys.label("dodge"), Keys.label("shove"), Keys.label("reload")], 5, K.INK_SOFT))
	eh.add_child(gv)
	eq.add_child(eh)
	left.add_child(eq)
	h.add_child(left)
	var det := K.row_box()
	det.custom_minimum_size.x = 150
	var dv := K.vbox(3)
	var sel = st.inventory[overlay.sel] if overlay.has("sel") and overlay.sel < st.inventory.size() else null
	var eq_slot: String = overlay.get("eq", "")
	if eq_slot != "" and sel == null:
		sel = st.equip.get(eq_slot)
	if sel == null and eq_slot != "":
		dv.add_child(K.label("Nothing worn on your %s. Click clothing or armour in your pack, then Wear." % Arsenal.SLOT_NAMES[eq_slot].to_lower(), 6, K.INK_SOFT, true))
	elif sel == null:
		dv.add_child(K.label("Click an item to see details, and to drop it or throw it away. Drag an item to another slot to move it, or onto the bin to throw it away (clicking two slots in a row works too). Right-click something you're wearing to take it off. The top row is your toolbar.", 6, K.INK_SOFT, true))
	else:
		var it: Dictionary = Data.items[sel.id]
		var fl := Game.item_flags(sel.id)
		var hh := K.hbox(4)
		hh.add_child(K.icon(Art.get_icon(sel.id, Game.tool_tier(it.tool) if it.has("tool") else 0), 24))
		var qn := Game.quality_of(sel)
		hh.add_child(K.rich("[b]%s%s[/b]\n[color=%s]%s[/color] · x%d" % ["[color=%s]%s[/color] " % [FarmCare.QUALITY_COLOR[qn], FarmCare.QUALITY[qn]] if qn > 0 else "", Game.item_display_name(sel.id), Data.categories[it.cat].color, Data.categories[it.cat].label, sel.qty], 7))
		hh.get_child(1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dv.add_child(hh)
		if it.has("weapon") or it.has("gear"):
			dv.add_child(K.rich(gear_info(sel), 6))
		else:
			dv.add_child(K.label(it.desc, 6, null, true))
			if it.has("buffs"):
				dv.add_child(K.label("Also: " + ", ".join(it.buffs.map(func(b): return Game.buff_text(str(b.stat), float(b.v), int(b.min)))), 6, K.MOSS, true))
			var od: Dictionary = Data.obj_defs.get(it.get("place", ""), {})
			var todo: String = str(it.get("todo", od.get("todo", "")))
			if todo != "":
				dv.add_child(K.label("Not in the game yet: " + todo, 6, Color("#9a8a7a"), true))
			if it.has("tackle") and Game.world != null:
				var on: bool = (Game.state.get("rig", []) as Array).has(sel.id)
				dv.add_child(K.label(("On your rod. Use it from the toolbar to take it off." if on else "Use it from the toolbar to put it on your rod (a Fiberglass rod holds 1 piece, Iron-Reel and Aurium rods 2)."), 6, K.MOSS if on else K.INK_SOFT, true))
			if it.has("sheet") and it.sheet.where != "" and not it.has("weapon"):
				dv.add_child(K.label(("Made at: " if it.sheet.source in ["Craft", "Cook", "Machine", "Upgrade"] else "Found: ") + str(it.sheet.where), 5, K.INK_SOFT, true))
		if it.has("tool") and Data.tool_defs[it.tool].upgradable:
			dv.add_child(K.label(Game.tool_effect_text(it.tool, Game.tool_tier(it.tool)), 6, K.INK_SOFT, true))
		if it.has("edible"):
			var e: Dictionary = it.edible
			var parts := []
			if e.get("energy", 0): parts.append("%d energy" % e.energy)
			if e.get("hp", 0): parts.append("%d health" % e.hp)
			if Game.is_survivor() and e.get("hunger", 0): parts.append("%d hunger" % e.hunger)
			if Game.is_survivor() and e.get("thirst", 0): parts.append("%d thirst" % e.thirst)
			if not parts.is_empty():
				dv.add_child(K.label("Restores: " + ", ".join(parts), 6, K.INK_SOFT, true))
		var tags := []
		if fl.sellable: tags.append("[bgcolor=#a87a10][color=white] Sellable (%d) [/color][/bgcolor]" % it.price)
		if it.has("treat"): tags.append("[bgcolor=#b03a3a][color=white] Treatment [/color][/bgcolor]")
		elif it.get("sleep_bag", false): tags.append("[bgcolor=#3a5a8a][color=white] Bedroll [/color][/bgcolor]")
		elif fl.edible: tags.append("[bgcolor=#c8642a][color=white] Edible [/color][/bgcolor]")
		if fl.donatable: tags.append("[bgcolor=#7a4aa0][color=white] Collectible [/color][/bgcolor]")
		if fl.placeable: tags.append("[bgcolor=#4a7a6a][color=white] Placeable [/color][/bgcolor]")
		if fl.plantable: tags.append("[bgcolor=#3f7a2c][color=white] Plantable [/color][/bgcolor]")
		if fl.tool or fl.weapon: tags.append("[bgcolor=#3f6fb5][color=white] %s [/color][/bgcolor]" % ("Tool (kept safe)" if fl.protected else "Equipment"))
		if Data.recipes.any(func(r): return r.inputs.any(func(p): return Game.matches(p[0], sel.id))): tags.append("[bgcolor=#6a5a4a][color=white] Crafting ingredient [/color][/bgcolor]")
		dv.add_child(K.rich(" ".join(tags), 5))
		var br := K.hbox()
		var sidx: int = overlay.get("sel", -1)
		if it.has("gear") and eq_slot != "" and sidx < 0:
			br.add_child(K.button("Take off", func():
				Game.unequip(eq_slot)
				overlay.erase("eq")
				render_overlay(), "small"))
			if Art.has_override("characters/mi/wear/%s.png" % sel.id):      # Dec 2: keep the bonus, hide the look
				var hid: bool = Game.wear_hidden(eq_slot)
				br.add_child(K.button("Show on me" if hid else "Hide on me", func():
					Game.set_wear_hidden(eq_slot, not hid)
					render_overlay(), "small"))
				if hid: dv.add_child(K.label("Hidden on your character. You still get everything it gives.", 5, K.INK_SOFT, true))
		elif it.has("gear"):
			br.add_child(K.button("Wear", func():
				Game.equip_from(sidx)
				overlay.erase("pick"); overlay.erase("sel")
				overlay.eq = Data.gear[it.id].slot
				render_overlay(), "small"))
		if fl.edible:
			br.add_child(K.button(it.get("use_word", "Drink" if it.get("drink", false) else "Eat"), func():
				var s2 = Game.state.inventory[sidx]
				if s2 != null: Game.eat_item(s2.id)
				overlay.erase("pick")
				render_overlay(), "small"))
		if not fl.protected and sidx >= 0:
			var many: bool = int(sel.qty) > 1
			br.add_child(K.button("Drop 1" if many else "Drop", func():
				Game.drop_from_slot(sidx, 1)
				if Game.state.inventory[sidx] == null: overlay.erase("sel"); overlay.erase("pick")
				render_overlay(), "small"))
			if many:
				br.add_child(K.button("Drop all", func():
					Game.drop_from_slot(sidx, 999)
					overlay.erase("sel"); overlay.erase("pick")
					render_overlay(), "small"))
			br.add_child(K.button("Throw away", func(): _ask_discard(sidx, int(sel.qty)), "danger"))
		elif fl.protected:
			dv.add_child(K.label("You need this, so it can't be dropped or thrown away.", 5, K.INK_SOFT, true))
		dv.add_child(br)
	det.add_child(dv)
	h.add_child(det)
	return h

## Stats, effects and story for a weapon or piece of gear.
func gear_info(s: Dictionary) -> String:
	var it: Dictionary = Data.items[s.id]
	var t := ""
	var rar: String = it.get("rarity", "Normal")
	if it.has("weapon"):
		var w: Dictionary = it.weapon
		t += "[color=%s]%s %s %s[/color]\n" % [Arsenal.rarity_color(rar), rar, w.category, w.type]
		var dmg := "%d" % int(w.damage) + (" x%d" % int(w.projectiles) if int(w.projectiles) > 1 else "")
		t += "Damage [b]%s[/b] · %s per second · Range %s tiles · Crit %d%%\n" % [dmg, str(snappedf(float(w.aps), 0.01)), str(snappedf(float(w.range), 0.1)), int(w.crit)]
		var extra := []
		if float(w.stamina) > 0: extra.append("Energy %s per attack" % str(snappedf(float(w.stamina) * Balance.weapons.stamina_to_energy, 0.1)))
		extra.append("Noise %d/5" % int(w.noise))
		if w.ammo != "":
			var an: Array = Arsenal.ammo_ids(w).map(func(a): return Data.items[a].name)
			extra.append("Ammo: " + " or ".join(an))
		if int(w.mag) > 1: extra.append("Loaded %d/%d" % [int(Game.mag_of(s)), int(w.mag)])
		if w.ammo != "" and s != null:
			var carried := 0
			for a in Arsenal.ammo_ids(w): carried += Game.count_item(a)
			var where := "in your ammo pouch" if Game.pooled(Arsenal.ammo_ids(w)[0]) else "in your pack"
			extra.append(("%d can%s %s (each fills the tank)" if w.mode == "saw" else "%d more %s") % ([carried, "" if carried == 1 else "s", where] if w.mode == "saw" else [carried, where]))
		if float(w.reload) > 0: extra.append("Reload %ss" % str(w.reload))
		t += " · ".join(extra) + "\n"
	else:
		var g: Dictionary = it.gear
		t += "[color=%s]%s %s (%s)[/color]\n" % [Arsenal.rarity_color(rar), rar, Arsenal.SLOT_NAMES[g.slot], g.weight]
		if not g.cosmetic:
			var parts := ["Armor %d" % int(g.armor)]
			if g.hp: parts.append("Health %+d" % int(g.hp))
			if g.move: parts.append("Speed %+d%%" % int(g.move * 100))
			if g.regen: parts.append("Stamina %+d%%" % int(g.regen * 100))
			if g.bite: parts.append("Bite resist %+d%%" % int(g.bite * 100))
			if g.noise: parts.append("Noise %+d%%" % int(g.noise * 100))
			if g.carry: parts.append("Pockets +%d" % int(g.carry))
			t += " · ".join(parts) + "\n"
	var md := Game.max_dur(s.id)
	if md > 0:
		t += ("[color=#c83a2a][b]Broken.[/b] Repair it at Varga Forge or Mercer Workshop.[/color]\n" if Game.is_broken(s) else "Durability %d/%d\n" % [Game.stack_dur(s), md])
	var d: Dictionary = it.get("weapon", it.get("gear", {}))
	var inactive: Array = d.get("inactive", [])
	for k in [["trait", "Trait"], ["passive", "Passive"], ["ability", "Ability"], ["bonus", "Legendary"]]:
		var txt: String = d.get(k[0], "")
		if txt == "" or txt == "Cosmetic only": continue
		var shown := []
		for part in txt.split(";"):
			var pt := part.strip_edges()
			if pt == "": continue
			shown.append(("[color=#9a8a7a]%s (not in the game yet)[/color]" % pt) if inactive.has(pt) and not _flavor(pt) else pt)
		t += "[color=#5c3a1c]%s:[/color] %s\n" % [k[1], "; ".join(shown)]
	if d.get("look", "") != "": t += "[i]%s[/i]\n" % d.look
	if d.get("flavor", "") != "": t += "[color=#6a5a4a][i]%s[/i][/color]\n" % d.flavor
	elif it.has("gear") and d.get("cosmetic", false): t += "Cosmetic. Changes nothing but how you feel.\n"
	t += "[color=#8a7a6a]Found: %s[/color]" % it.get("reward_of", d.get("how", ""))
	return t

## Descriptive text that isn't meant to do anything by itself.
func _flavor(t: String) -> bool:
	for w in ["pockets", "reach", "plating", "soles", "quiet", "light", "pattern", "rubber", "vest", "suit", "sprinting", "never jams", "sidearm", "firearm", "semi-auto", "handling", "belt-fed", "magazine", "stab", "one-handed", "breaks easily", "plentiful", "camouflage", "denim", "leather", "slippery", "footsteps", "knee armor", "accurate", "mailbag", "stopping", "draw stamina", "thrown as a pair"]:
		if t.to_lower().contains(w): return true
	return false

## A click on a pack slot only selects it, to see its details (Dec 3, Daniel: clicking one item and then another used
## to swap them). Moving things is drag and drop (`_dnd`, `drop_stack`).
func _inv_click(i: int) -> void:
	overlay.erase("eq")
	overlay.erase("pick")
	overlay.sel = i
	render_overlay()

func _tab_skills() -> Control:
	var g := GridContainer.new()
	g.columns = 2
	var t: Array = Balance.skills.xp_table
	for id in Data.skills:
		var s: Dictionary = Data.skills[id]
		var box := K.row_box()
		box.custom_minimum_size.x = 210
		var v := K.vbox(1)
		if s.phase > 1:
			box.modulate = Color(1, 1, 1, 0.6)
			v.add_child(K.rich("[b]%s[/b]  [color=#5c3a1c]Not yet available[/color]" % s.name, 7))
			v.add_child(K.label("%s. %s" % [s.gain, s.perk], 6, K.INK_SOFT, true))
		else:
			var lvl := Game.skill_level(id)
			var xp: int = int(Game.state.skills[id].xp)
			var nxt: int = t[min(lvl + 1, t.size() - 1)]
			v.add_child(K.rich("[b]%s[/b]  [color=#3f7a2c]Level %d[/color]" % [s.name, lvl], 7))
			# level pips as little squares (Dec 5: the font has no "■", and looking for one in the computer's own
			# fonts took over a tenth of a second each time the tab opened)
			var pips := K.hbox(1)
			for i in Balance.skills.max_level:
				var pip := ColorRect.new()
				pip.custom_minimum_size = Vector2(5, 5)
				pip.color = Color("#c8402a") if i < lvl else Color("#c8a888")
				pips.add_child(pip)
			v.add_child(pips)
			v.add_child(K.label("%d XP%s · Gain by: %s" % [xp, (" · %d to next level" % (nxt - xp)) if lvl < Balance.skills.max_level else " · max level", s.gain], 6, K.INK_SOFT, true))
			v.add_child(K.label(s.perk, 6, null, true))
			if id == "mining":
				for plvl in DeepMine.PERKS:
					var chosen: String = DeepMine.perks().get(str(plvl), "")
					if chosen != "":
						var pk: Dictionary = DeepMine.PERKS[plvl].filter(func(p): return p.id == chosen)[0]
						v.add_child(K.rich("[color=#3f7a2c]Level %d perk: [b]%s[/b][/color]. %s" % [plvl, pk.name, pk.desc], 6))
					elif lvl >= plvl:
						v.add_child(K.rich("[color=#b3392e][b]Choose a level %d perk:[/b][/color]" % plvl, 6))
						for pk2 in DeepMine.PERKS[plvl]:
							var pid: String = pk2.id
							var pl: int = plvl
							v.add_child(K.button("%s: %s" % [pk2.name, pk2.desc], func(): DeepMine.choose(pl, pid); render_overlay(), "small"))
					else:
						v.add_child(K.label("Level %d perk: choose one of %s." % [plvl, " or ".join(DeepMine.PERKS[plvl].map(func(p): return p.name))], 6, K.INK_SOFT, true))
		box.add_child(v)
		g.add_child(box)
	return K.scroll(g, 186)

func _tab_map() -> Control:
	var st: Dictionary = Game.state
	var h := K.hbox(8)
	var here := "mine" if Game.map.mine else ""
	for r in Data.regions:
		if r.has("maps") and r.maps.has(Game.map.id): here = r.id
	var cell := 26
	h.add_child(_picture_map(cell, here))
	var v := K.vbox(2)
	v.add_child(K.label("Current location", 8, K.WOOD_DARK))
	v.add_child(K.label(Game.location_name(), 7))
	v.add_child(K.label("Town services", 8, K.WOOD_DARK))
	for id in Data.shops:
		var s: Dictionary = Data.shops[id]
		if s.has("keeper"): continue        # festival traders are listed under today's festival
		var shut: String = ("closed " + ", ".join(s.closed_days)) if not s.closed_days.is_empty() else "every day"
		v.add_child(K.rich("[b]%s[/b]: %s to %s, %s. %s" % [s.name, Game.fmt_time(s.open), Game.fmt_time(s.close), shut, "[color=#3f7a2c]Open now[/color]" if Game.is_shop_open(id) else "[color=#b3392e]Closed now[/color]"], 6))
	v.add_child(K.label("Lantern Post tavern: boarded up for now.\nCommunity Archive: closed for restoration.", 6, null, true))
	v.add_child(K.label("Old Mine", 8, K.WOOD_DARK))
	v.add_child(K.label("North of town, up the Ridge Path. Deepest floor: %s. Hover a locked area to see why it's closed." % (str(st.mine.deepest) if int(st.mine.deepest) > 0 else "none yet"), 6, K.INK_SOFT, true))
	v.add_child(K.label("Districts", 8, K.WOOD_DARK))
	var how := {"residential": "Cole's task opens it", "industrial": "Jo can power the east gate", "riverlands": "Jo can rebuild the bridge"}
	for id in Districts.DISTRICTS:
		var open: bool = st.unlocked.get(id, false)
		v.add_child(K.label("%s: %s" % [Districts.DISTRICTS[id].name, "open" if open else how[id]], 6, K.INK_SOFT, true))
		if open:
			for nid in Hordes.at_map(id):
				var N: Dictionary = Hordes.NESTS[nid]
				var stand: String = "[color=#b3392e]active[/color]" if Game.nest_active(nid) else "[color=#3f7a2c]destroyed[/color], grows back in %d days" % Game.nest_regrow_in(nid)
				v.add_child(K.rich("   Horde nest in %s: %s" % [N.where, stand], 6))
	v.custom_minimum_size.x = 170
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Dec 2 (Daniel): the list scrolls instead of running off the bottom of the window
	var sc := K.scroll(v, 196)
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	var vb := sc.get_v_scroll_bar()
	var track := StyleBoxFlat.new(); track.bg_color = Color("#b89a6a"); track.set_corner_radius_all(2); track.content_margin_left = 3; track.content_margin_right = 3
	var grab := StyleBoxFlat.new(); grab.bg_color = Color("#6a4424"); grab.set_corner_radius_all(2)
	var grab_hi := grab.duplicate(); grab_hi.bg_color = Color("#8a5a30")
	vb.add_theme_stylebox_override("scroll", track)
	vb.add_theme_stylebox_override("grabber", grab)
	vb.add_theme_stylebox_override("grabber_highlight", grab_hi)
	vb.add_theme_stylebox_override("grabber_pressed", grab_hi)
	vb.custom_minimum_size.x = 6
	h.add_child(sc)
	return h

## The Map tab's picture (PictureMap) in a parchment frame, with region names and pins: where you are,
## the shops, today's festival and your tasks. Hover a pin or a closed region to read about it.
func _picture_map(cell: int, here: String) -> Control:
	var st: Dictionary = Game.state
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", K.sb(Color("#e8d6a8"), Color("#5c3a1c"), 3, 2, K.OUTLINE, 1, 0))
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var box := Control.new()
	box.custom_minimum_size = Vector2(9 * cell, 6 * cell)
	frame.add_child(box)
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(PictureMap.build(cell))
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(tr)
	for r in Data.regions:
		var unlocked: bool = st.unlocked.get(r.id, false) or r.id == "homestead"
		var name: String = st.property_name if r.id == "homestead" else r.name
		var hit := Control.new()           # hover area with the region's name (and why it's closed)
		hit.position = Vector2(int(r.gx) * cell, int(r.gy) * cell)
		hit.size = Vector2(int(r.gw) * cell, int(r.gh) * cell)
		var why: String = r.get("lock", Districts.UNLOCKS[r.id].locked if Districts.UNLOCKS.has(r.id) else "Locked")
		hit.tooltip_text = name if unlocked else name + ": " + why
		hit.mouse_filter = Control.MOUSE_FILTER_PASS
		box.add_child(hit)
		if int(r.gw) < 2: continue          # too small for a name: hover it instead
		var l := K.label(name, 5, Color("#3a2414") if unlocked else Color("#e8dcc8"))
		l.add_theme_color_override("font_outline_color", Color("#e8d6a8") if unlocked else Color("#2a1c12"))
		l.add_theme_constant_override("outline_size", 3)
		l.position = Vector2(int(r.gx) * cell + 2, int(r.gy) * cell + 1)
		# Dec 2 (Daniel: "Industrial District" ran off the map): the name stays inside its region, on two lines
		# if it has to, and is cut short only if even that won't fit
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.clip_text = true
		l.size = Vector2(int(r.gw) * cell - 4, int(r.gh) * cell - 2)
		l.custom_minimum_size = Vector2(int(r.gw) * cell - 4, 0)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(l)
	# pins
	var pin := func(pos: Vector2, col: Color, tip: String, big := false):
		var p := Panel.new()
		var sz := 6.0 if big else 4.0
		p.add_theme_stylebox_override("panel", K.sb(col, Color("#fff8e0") if big else Color("#3a2414"), 1, 3, Color(0, 0, 0, 0), 0, 0))
		p.position = pos - Vector2(sz, sz) / 2.0
		p.size = Vector2(sz, sz)
		p.tooltip_text = tip
		p.mouse_filter = Control.MOUSE_FILTER_PASS
		box.add_child(p)
	var town_r: Dictionary = {}
	for r in Data.regions:
		if r.id == "town": town_r = r
	if Game.maps.has("town") and not town_r.is_empty():
		for s0 in Game.maps.town.structures:
			var wp = s0.get("warp")
			if wp is Dictionary and wp.has("shop") and Data.shops.has(wp.shop):
				var sh: Dictionary = Data.shops[wp.shop]
				pin.call(PictureMap.to_picture(town_r, cell, "town", Vector2(int(s0.door_x), int(s0.door_y))), Color("#f0c040"), "%s: %s" % [sh.name, "open now" if Game.is_shop_open(wp.shop) else "closed now"])
		var fest := Festivals.today()
		if not fest.is_empty() and Festivals.center.x >= 0:
			pin.call(PictureMap.to_picture(town_r, cell, "town", Vector2(Festivals.center)), Color("#e070c0"), "Today: %s (%s to %s)" % [fest.name, Game.fmt_time(int(fest.open)), Game.fmt_time(int(fest.close))])
	var qi := 0
	for qid in st.quests.active:
		var d := Game.quest_def(qid)
		var rid: String = {"mine_floor": "mine", "geode": "mine", "catch": "homestead", "plant": "homestead", "harvest": "homestead", "kill": "residential"}.get(str(d.get("type", "")), "town")
		for r in Data.regions:
			if r.id == rid:
				pin.call(Vector2((int(r.gx) + int(r.gw)) * cell - 5 - qi * 6, (int(r.gy) + int(r.gh)) * cell - 5), Color("#d84030"), "Task: %s" % d.title)
		qi += 1
	# the radio's horde and supply cache (Dec 2)
	for rp in Radio.pins():
		for r in Data.regions:
			if PictureMap.region_map(r) == rp.map:
				pin.call(PictureMap.to_picture(r, cell, rp.map, Vector2(int(rp.x) + 0.5, int(rp.y) + 0.5)), Color("#a8321e") if rp.kind == "horde" else Color("#e0a020"), "Radio: %s" % rp.label, true)
	# you are here
	for r in Data.regions:
		if r.id != here: continue
		var mid := PictureMap.region_map(r)
		var at := Vector2((int(r.gx) + int(r.gw) / 2.0) * cell, (int(r.gy) + int(r.gh) / 2.0) * cell)
		if mid != "" and Game.map.id == mid:
			at = PictureMap.to_picture(r, cell, mid, Game.player.pos / 16.0)
		pin.call(at, Color("#e8402a"), "You are here: %s" % Game.location_name(), true)
		var you := K.label("You", 5, Color("#fff8e0"))
		you.add_theme_color_override("font_outline_color", Color("#7a1a10"))
		you.add_theme_constant_override("outline_size", 3)
		you.position = at + Vector2(4, -8)
		you.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(you)
	return frame

## Tasks you haven't looked at yet: the Journal button shows the pack's red "!" pip until you open the Journal tab.
func journal_news() -> bool:
	var q: Dictionary = Game.state.get("quests", {})
	var seen: Array = Game.state.get("flags", {}).get("journal_seen", [])
	for id in q.get("active", []):
		if not seen.has(id): return true
	return false

func _tab_quests() -> Control:
	var q: Dictionary = Game.state.quests
	Game.state.flags.journal_seen = (q.active as Array).duplicate()
	var v := K.vbox(2)
	v.add_child(K.label("Active tasks", 8, K.WOOD_DARK))
	if q.active.is_empty(): v.add_child(K.label("No active tasks.", 6, K.INK_SOFT))
	for id in q.active:
		var d := Game.quest_def(id)
		var r: Dictionary = d.get("reward", {})
		var rew := []
		if r.has("money"): rew.append("%d gold" % r.money)
		for pair in r.get("items", []): rew.append("%d %s" % [pair[1], Data.items[pair[0]].name])
		var b := K.row_box()
		b.add_child(K.rich("[b]%s[/b]  [color=#5a2c0e]%s[/color]\n%s\n[font_size=5][color=#5c3a1c]From: %s · Reward: %s[/color][/font_size]" % [d.title, Game.quest_progress_text(d), d.desc, Data.npcs[d.giver].name, ", ".join(rew)], 6))
		v.add_child(b)
	var cs := Game.contract_state()
	v.add_child(K.label("Contracts (Cole's board at the Combat Guild)", 8, K.WOOD_DARK))
	if cs.active.is_empty(): v.add_child(K.label("None in progress.", 6, K.INK_SOFT))
	for id in cs.active:
		var c := Contracts.get_def(id)
		var b0 := K.row_box()
		b0.add_child(K.rich("[b]%s[/b]  [color=#5a2c0e]%s[/color]\n%s\n[font_size=5][color=#5c3a1c]From: %s · Reward: %s[/color][/font_size]" % [c.title, Game.contract_progress_text(c), c.desc, Data.npcs[c.giver].name, contract_reward_text(c)], 6))
		v.add_child(b0)
	var ach: Array = Game.state.get("achievements", {}).get("done", [])
	v.add_child(K.label("Achievements (%d of %d)" % [ach.size(), Contracts.ACHIEVEMENTS.size()], 8, K.WOOD_DARK))
	for a in Contracts.ACHIEVEMENTS:
		var b1 := K.row_box()
		var got: bool = ach.has(a.id)
		var prog := ""
		if a.has("todo"):
			b1.modulate = Color(1, 1, 1, 0.55)
			prog = "[color=#9a8a7a]Not in the game yet: %s[/color]" % a.todo
		elif got:
			prog = "[color=#3f7a2c]Done[/color]"
		else:
			var val := Game.achievement_value(a.stat)
			prog = "%s / %s" % [str(snappedf(val, 0.1)) if a.stat == "sprint_km" else str(int(val)), str(int(a.goal))]
		var rw: String = Data.items[a.reward].name
		b1.add_child(K.rich("%s[b]%s[/b]  %s\n%s [color=#5c3a1c]Reward: [color=%s]%s[/color][/color]" % [(K.img("sym_star", 7) + " ") if got else "", a.title, prog, a.desc, Arsenal.rarity_color(Data.items[a.reward].get("rarity", "Normal")), rw], 6))
		v.add_child(b1)
	for ny in Contracts.NOT_YET:
		var b3 := K.row_box()
		b3.modulate = Color(1, 1, 1, 0.55)
		b3.add_child(K.rich("[b]%s[/b]  [color=#9a8a7a]Not in the game yet: %s[/color]\n[color=#5c3a1c]Reward: %s[/color]" % [ny[0], ny[1], ", ".join(ny[2].map(func(i): return Data.items[i].name))], 6))
		v.add_child(b3)
	v.add_child(K.label("Main story", 8, K.WOOD_DARK))
	for s in Data.story:
		var b := K.row_box()
		if s.get("locked", false): b.modulate = Color(1, 1, 1, 0.6)
		b.add_child(K.rich("[b]%s[/b]\n%s" % [s.title, s.text], 6))
		v.add_child(b)
	v.add_child(K.label("Completed", 8, K.WOOD_DARK))
	if q.done.is_empty(): v.add_child(K.label("Nothing yet.", 6, K.INK_SOFT))
	for id in q.done:
		v.add_child(K.rich(K.yes_no(true) + " [color=#%s]%s[/color]" % [K.MOSS.to_html(false), Game.quest_def(id).title], 6))
	for id in cs.done:
		v.add_child(K.rich(K.yes_no(true) + " [color=#%s]Contract: %s[/color]" % [K.MOSS.to_html(false), Contracts.get_def(id).title], 6))
	return K.scroll(v, 186)

func _tab_social() -> Control:
	var g := GridContainer.new()
	g.columns = 2
	var st: Dictionary = Game.state
	for id in Data.npcs:
		var d: Dictionary = Data.npcs[id]
		var rel: Dictionary = st.npcs[id]
		var b := K.row_box()
		b.custom_minimum_size.x = 210
		var h := K.hbox(4)
		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override("panel", K.tsb("portrait", 5, 2) if K.textured else K.sb(Color("#8fbf70"), K.WOOD_DARK, 1, 2, Color(0, 0, 0, 0), 0, 1))
		var pi := K.icon(Art.get_portrait(d.look), 24 if MiChars.pg_available() else 22)
		pi.custom_minimum_size = Vector2(24, 21)
		frame.add_child(pi)
		h.add_child(frame)
		var known := []
		for kk in rel.known:
			known.append("%s (%s)" % [Data.items[kk].name, rel.known[kk]])
		var where := "At home"
		var nm: String = Game.npcs[id].map
		if nm != "": where = st.property_name if nm == "homestead" else Data.location_names.get(nm, nm)
		var t := K.rich("[b]%s[/b] [font_size=5][color=#5c3a1c]%s[/color][/font_size]\n%s\n[font_size=5]Talked today: %s · Gift today: %s · Birthday: %s %d%s\nGift tastes: %s\nRecruitment: available in a later update.[/font_size]" % [
			d.name if rel.met else "???", d.role if rel.met else "Not met yet", K.hearts(Game.hearts(id)), K.yes_no(int(rel.talked_day) == int(st.day)), K.yes_no(int(rel.gifted_day) == int(st.day)),
			d.birthday.season.capitalize(), d.birthday.day, (" · Now: " + where) if rel.met else "", ", ".join(known) if not known.is_empty() else "give gifts to learn what they like"], 6)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(t)
		b.add_child(h)
		g.add_child(b)
	var wrap := K.vbox(4)
	wrap.add_child(g)
	wrap.add_child(_animals_box())
	return K.scroll(wrap, 186)

func _animals_box() -> Control:
	var v := K.vbox(2)
	var list: Array = Game.state.get("animals", [])
	v.add_child(K.label("Your animals (%d)" % list.size(), 8, K.WOOD_DARK))
	if list.is_empty():
		v.add_child(K.label("No animals yet. Build a coop and visit Marisol at Reyes Ranch, north of the town square.", 6, K.INK_SOFT, true))
		return v
	var g := GridContainer.new()
	g.columns = 2
	for a in list:
		var b := K.row_box()
		b.custom_minimum_size.x = 210
		var h := K.hbox(4)
		var ic := K.icon(Art.get_animal(a.type, int(a.color), "down", 0, Game.animal_mature(a)), 16)
		h.add_child(ic)
		var hearts := int(a.friendship) / 200
		var t := K.rich("[b]%s[/b] [font_size=5][color=#5c3a1c]%s%s[/color][/font_size]\n%s\n[font_size=5]Mood: %s · Petted today: %s[/font_size]" % [a.name, Data.animals[a.type].name, "" if Game.animal_mature(a) else " (baby)", K.hearts(hearts), "%s %s" % [K.mood({"happy": "good", "content": "ok", "shy": "sad", "hungry": "bad"}.get(Game.animal_mood(a), "ok"), 6), Game.animal_mood(a)], K.yes_no(int(a.petted_day) == int(Game.state.day))], 6)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(t)
		b.add_child(h)
		g.add_child(b)
	v.add_child(g)
	return v

func _tab_crafting() -> Control:
	var v := K.vbox(2)
	v.add_child(K.label("Hand recipes can be made anywhere. Ammunition is made at an Ammo Bench, weapons at the Armory Bench, bombs at the Chemistry Station; cooking at the stove in your house. New recipes unlock as your skills grow.", 6, K.INK_SOFT, true))
	v.add_child(_recipes_view("hand", true, 160))
	if overlay.get("err", "") != "": v.add_child(K.label(overlay.err, 7, K.DANGER))
	return v

func _tab_collections() -> Control:
	var v := K.vbox(3)
	var found: Dictionary = Game.state.collections.found
	# Dec 5: two shared slot frames instead of a new one for each of the hundreds of cells
	var cell_on: StyleBox = K.tinted("slot", 4, 1, Color.WHITE, Color.WHITE) if K.textured else K.sb(Color("#f0c88a"), Color("#c0803e"), 1, 1, Color(0, 0, 0, 0), 0, 1)
	var cell_off: StyleBox = K.tinted("slot", 4, 1, Color(0.5, 0.5, 0.5), Color.WHITE) if K.textured else K.sb(Color("#8a7a6a"), Color("#c0803e"), 1, 1, Color(0, 0, 0, 0), 0, 1)
	for col in Data.collections:
		var ids := Game.collection_items(col)
		var n := ids.filter(func(i): return found.has(i)).size()
		v.add_child(K.rich("[b]%s[/b]  [color=#5c3a1c]%d/%d (%d%%)[/color]" % [Data.collections[col], n, ids.size(), int(100.0 * n / max(1, ids.size()))], 7))
		var flow_c := HFlowContainer.new()
		for id in ids:
			var cell := PanelContainer.new()
			cell.add_theme_stylebox_override("panel", cell_on if found.has(id) else cell_off)
			cell.custom_minimum_size = Vector2(18, 18)
			cell.mouse_filter = Control.MOUSE_FILTER_PASS
			if found.has(id):
				cell.add_child(K.icon(Art.get_icon(id), 16))
				cell.tooltip_text = Data.items[id].name + ": " + Data.items[id].desc + (" Shipped: %d" % Game.state.collections.shipped[id] if Game.state.collections.shipped.has(id) else "")
			else:
				var q := K.label("?", 8, Color("#e8dcc8"))
				q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				cell.add_child(q)
				cell.tooltip_text = "Not discovered yet"
			flow_c.add_child(cell)
		v.add_child(flow_c)
	# the fish journal: how many of each fish you've landed and your biggest
	var flog: Dictionary = Game.state.get("fish_log", {}) if Game.state.get("fish_log") is Dictionary else {}
	v.add_child(K.rich("[b]Fish Journal[/b]  [color=#5c3a1c]%d/%d species landed[/color]" % [flog.size(), Data.fish.size()], 7))
	var fj := GridContainer.new()
	fj.columns = 3
	var fids: Array = Data.fish.keys()
	fids.sort_custom(func(a, b): return Data.fish[a].name < Data.fish[b].name)
	for fid in fids:
		var row := K.hbox(2)
		var ic2 := K.icon(Art.get_icon(fid), 12)
		if not flog.has(fid): ic2.modulate = Color(0, 0, 0, 0.45)
		row.add_child(ic2)
		var rng_in := Angling.size_range(fid)
		var txt2: String = ("%s  x%d, best %s" % [Data.fish[fid].name, int(flog[fid].n), Angling.fmt(float(flog[fid].best))]) if flog.has(fid) else "???"
		var lb := K.label(txt2, 5, K.INK if flog.has(fid) else K.INK_SOFT)
		lb.custom_minimum_size.x = 120
		row.add_child(lb)
		row.tooltip_text = ("%s: %s to %s" % [Data.fish[fid].name, Angling.fmt(rng_in.x), Angling.fmt(rng_in.y)]) if flog.has(fid) else "Not caught yet"
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		fj.add_child(row)
	v.add_child(fj)
	# shipping log: every crop, forage, fish and artisan good you've sent out in the trade crate
	var ship_ids := []
	for id in Data.items:
		if Data.items[id].cat in ["crop", "forage", "fish", "artisan"]: ship_ids.append(id)
	var shipped: Dictionary = Game.state.collections.shipped
	var sn := ship_ids.filter(func(i): return shipped.has(i)).size()
	v.add_child(K.rich("[b]Shipping Log[/b]  [color=#5c3a1c]%d/%d shipped (%d%%)[/color]" % [sn, ship_ids.size(), int(100.0 * sn / max(1, ship_ids.size()))], 7))
	var sf := HFlowContainer.new()
	for id in ship_ids:
		var cell := PanelContainer.new()
		cell.add_theme_stylebox_override("panel", cell_on if shipped.has(id) else cell_off)
		cell.custom_minimum_size = Vector2(18, 18)
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		var ic := K.icon(Art.get_icon(id), 16)
		if not shipped.has(id): ic.modulate = Color(0, 0, 0, 0.45)
		cell.add_child(ic)
		cell.tooltip_text = (Data.items[id].name + ": shipped %d" % int(shipped[id])) if shipped.has(id) else "Not shipped yet"
		sf.add_child(cell)
	v.add_child(sf)
	if Restoration.done("archive"):
		v.add_child(K.label("Museum: %d minerals, gems and artifacts donated to the Community Archive." % Restoration.museum().size(), 6, K.INK_SOFT, true))
	else:
		v.add_child(K.label("Museum donations: the Community Archive is closed until it's restored (see Ruth's ledger in the square). Keep your finest finds.", 6, K.INK_SOFT, true))
	return K.scroll(v, 186)

func _tab_calendar() -> Control:
	var st: Dictionary = Game.state
	var si: int = overlay.get("cal_season", Game.season_index())
	var season: String = Balance.calendar.seasons[si]
	var y := Game.year()
	var v := K.vbox(2)
	var hh := K.hbox()
	hh.alignment = BoxContainer.ALIGNMENT_CENTER
	hh.add_child(K.button("◀", func(): overlay.cal_season = (si + 3) % 4; render_overlay(), "small"))
	var tl := K.label("%s, Year %d" % [season.capitalize(), y], 9, K.WOOD_DARK)
	tl.custom_minimum_size.x = 100
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hh.add_child(tl)
	hh.add_child(K.button("▶", func(): overlay.cal_season = (si + 1) % 4; render_overlay(), "small"))
	v.add_child(hh)
	var g := GridContainer.new()
	g.columns = 7
	for d in range(1, 31):
		var ad := Game.abs_day(si, d, y)
		var c := PanelContainer.new()
		var today := ad == int(st.day)
		c.add_theme_stylebox_override("panel", (K.tsb("tooltip" if today else "row", 3, 4)) if K.textured else K.sb(Color("#fff4c8") if today else K.PARCH_2, Color("#e8402a") if today else K.PARCH_3, 1, 1, Color(0, 0, 0, 0), 0, 1))
		c.custom_minimum_size = Vector2(60, 24)
		if ad < int(st.day): c.modulate = Color(1, 1, 1, 0.55)
		var txt := "[b]%d[/b] [font_size=4]%s[/font_size]" % [d, Balance.calendar.weekdays[(ad - 1) % 7]]
		for f in Data.festivals:
			if f.season == season and f.day == d: txt += "\n[color=#8a5200][font_size=4]%s %s[/font_size][/color]" % [K.img("sym_star", 5), f.name]
		for id in Data.npcs:
			var b: Dictionary = Data.npcs[id].birthday
			if b.season == season and b.day == d: txt += "\n[color=#b0304a][font_size=4]%s %s's birthday[/font_size][/color]" % [K.img("sym_gift", 5), Data.npcs[id].name.split(" ")[0]]
		c.add_child(K.rich(txt, 6))
		g.add_child(c)
	v.add_child(g)
	var up := upcoming(4)
	v.add_child(K.label("Today is %s. %s. Upcoming: %s." % [Game.weekday(), Game.date_label(), "; ".join(up.map(func(e): return "%s (%s)" % [e.label, e.when])) if not up.is_empty() else "nothing soon"], 6, K.INK_SOFT, true))
	return K.scroll(v, 186)

func _tab_settings() -> Control:
	return K.scroll(_settings_box(true), 186)

func _settings_box(in_game: bool) -> Control:
	var v := K.vbox(3)
	var s: Dictionary = Game.settings
	v.add_child(K.label("Audio", 8, K.WOOD_DARK))
	for pair in [["music", "Music volume"], ["sfx", "Sound effects volume"], ["ambience", "Ambience volume"]]:
		var key: String = pair[0]
		var h := K.hbox()
		var l := K.label(pair[1], 7)
		l.custom_minimum_size.x = 110
		h.add_child(l)
		var sl := HSlider.new()
		sl.min_value = 0
		sl.max_value = 100
		sl.value = s.get(key, 60)
		sl.custom_minimum_size.x = 120
		sl.focus_mode = Control.FOCUS_NONE
		var val := K.label(str(s.get(key, 60)), 7)
		sl.value_changed.connect(func(x):
			Game.settings[key] = int(x)
			val.text = str(int(x))
			Game.save_settings())
		h.add_child(sl)
		h.add_child(val)
		v.add_child(h)
	# Dec 7: hold the run key, or press it to start and stop running
	var rr := K.hbox(3)
	rr.add_child(K.label("Run key:", 7))
	for opt in [["hold", "Hold to run"], ["toggle", "Press to start and stop"]]:
		var key6: String = opt[0]
		var b6 := K.button(("> " if str(s.get("run_mode", "hold")) == key6 else "") + str(opt[1]), func():
			Game.settings.run_mode = key6
			Game.save_settings()
			render_overlay(), "small")
		rr.add_child(b6)
	v.add_child(rr)
	# Dec 8: how much gore the infected show (decay, wounds, blood, bodies)
	var gr := K.hbox(3)
	gr.add_child(K.label("Gore:", 7))
	for opt in [["full", "Full"], ["mild", "Mild (no blood)"], ["off", "Off"]]:
		var key7: String = opt[0]
		var b7 := K.button(("> " if str(s.get("gore", "full")) == key7 else "") + str(opt[1]), func():
			Game.settings.gore = key7
			Game.save_settings()
			render_overlay(), "small")
		gr.add_child(b7)
	v.add_child(gr)
	# Dec 7: your character's voice (cries when hurt, grunts, gasps, coughs)
	var vr := K.hbox(3)
	vr.add_child(K.label("Your voice:", 7))
	for opt in Sfx.VOICES:
		var key5: String = opt[0]
		var b5 := K.button(("> " if str(s.get("voice", "m1")) == key5 else "") + str(opt[1]), func():
			Game.settings.voice = key5
			Game.save_settings()
			Sfx.voice("hit")
			render_overlay(), "small")
		vr.add_child(b5)
	v.add_child(vr)
	v.add_child(K.label("Display and controls", 8, K.WOOD_DARK))
	# how much of the screen the HUD takes (Nov 23)
	var lay := K.hbox(3)
	lay.add_child(K.label("Screen layout:", 7))
	for opt in [["compact", "Compact"], ["full", "Full"], ["minimal", "Minimal"]]:
		var key2: String = opt[0]
		var b2 := K.button(("> " if str(s.get("hud", "compact")) == key2 else "") + str(opt[1]), func():
			Game.settings.hud = key2
			Game.save_settings()
			build_hud()
			render_overlay(), "small")
		lay.add_child(b2)
	v.add_child(lay)
	v.add_child(K.label("Compact: small clock and goals, meters by the toolbar. Full: the big panels. Minimal: meters and time only.", 6, K.INK_SOFT, true))
	# interface theme (Dec 1): the Modern UI pack's two looks
	var thr := K.hbox(3)
	thr.add_child(K.label("Interface theme:", 7))
	for opt in K.THEMES:
		var key4: String = opt[0]
		var b4 := K.button(("> " if str(s.get("ui_theme", "warm")) == key4 else "") + str(opt[1]), func():
			Game.settings.ui_theme = key4
			Game.save_settings()
			Game.apply_settings()
			if Game.screen == "title": render_title()
			else:
				build_hud()
				render_overlay(), "small")
		thr.add_child(b4)
	v.add_child(thr)
	# text style (Dec 1): the default font is first, the rest are choices
	var tsr := K.hbox(3)
	tsr.add_child(K.label("Text style:", 7))
	for opt in K.TEXT_STYLES:
		var key3: String = opt[0]
		var b3 := K.button(("> " if str(s.get("text_style", "pixel")) == key3 else "") + str(opt[1]), func():
			Game.settings.text_style = key3
			Game.save_settings()
			Game.apply_settings()
			if Game.screen == "title": render_title()
			else:
				build_hud()
				render_overlay(), "small")
		tsr.add_child(b3)
	v.add_child(tsr)
	v.add_child(K.label("OS Pixel: the default. Clear: smooth and easy to read. Nico: rounder and playful. Pixelify: chunky pixel letters. Pixel: the original look.", 6, K.INK_SOFT, true))
	for pair in [["large_text", "Larger text (not for Pixel)"], ["high_contrast", "High-contrast interface"], ["show_target", "Show tool target outline"], ["pause_on_blur", "Pause when the window loses focus"], ["detail_art", "Detailed art (preview)"]]:
		var key: String = pair[0]
		var cb := CheckBox.new()
		cb.text = pair[1]
		cb.button_pressed = s[key]
		cb.focus_mode = Control.FOCUS_NONE
		cb.toggled.connect(func(on):
			Game.settings[key] = on
			Game.save_settings()
			if key in ["large_text", "high_contrast"]:
				Game.apply_settings()
				if Game.screen == "title": render_title()
				else:
					build_hud()
					render_overlay())
		v.add_child(cb)
	var fxc := CheckBox.new()
	fxc.text = "Small effects (dust, sparks, splashes, hit flashes)"
	fxc.button_pressed = s.get("effects", true)
	fxc.focus_mode = Control.FOCUS_NONE
	fxc.toggled.connect(func(on):
		Game.settings.effects = on
		Game.save_settings())
	v.add_child(fxc)
	var shc := CheckBox.new()      # Dec 2: shadows from lamps, fires and the flashlight (off on slow computers)
	shc.text = "Light shadows (walls, buildings and trees block light)"
	shc.button_pressed = s.get("light_shadows", true)
	shc.focus_mode = Control.FOCUS_NONE
	shc.toggled.connect(func(on):
		Game.settings.light_shadows = on
		Game.save_settings())
	v.add_child(shc)
	var fs := CheckBox.new()
	fs.text = "Fullscreen"
	fs.focus_mode = Control.FOCUS_NONE
	fs.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fs.toggled.connect(func(on): DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED))
	v.add_child(fs)
	v.add_child(_keys_box())
	if in_game:
		var st: Dictionary = Game.state
		var c: Dictionary = Balance.modes[st.mode]
		v.add_child(K.label("Difficulty", 8, K.WOOD_DARK))
		v.add_child(K.label("%s (%s). %s %s" % [c.label, c.difficulty, "Infected bites reload your last bed save." if c.bites_kill else "Infected cause normal damage.", "Hunger and thirst are active." if c.survival_meters else "No hunger or thirst requirements."], 6, null, true))
		v.add_child(K.label("Save", 8, K.WOOD_DARK))
		v.add_child(K.label("Slot %d. Saving happens when you sleep in your bed. Save files: %s" % [st.slot, ProjectSettings.globalize_path(Game.SAVE_DIR)], 6, null, true))
		var row := K.hbox()
		row.add_child(K.button("Back up save", func():
			var p := Game.export_slot(st.mode, int(st.slot))
			toast(("Backed up to " + p.get_file()) if p != "" else "Nothing saved yet. Sleep in your bed first.")))
		row.add_child(K.button("Open saves folder", func():
			DirAccess.make_dir_recursive_absolute(Game.SAVE_DIR)
			OS.shell_open(ProjectSettings.globalize_path(Game.SAVE_DIR))))
		row.add_child(K.button("Quit to title", _quit_confirm, "danger"))
		v.add_child(row)
	return v

## Settings: every rebindable key with a button to change it (Keys), and the controller layout.
func _keys_box() -> Control:
	var v := K.vbox(2)
	v.add_child(K.label("Keys (click one, then press the new key; Esc cancels)", 8, K.WOOD_DARK))
	var g := GridContainer.new()
	g.columns = 4
	for a in Keys.ACTIONS:
		var act: String = a[0]
		var l := K.label(a[1], 6, K.WOOD_DARK)
		l.custom_minimum_size.x = 96
		g.add_child(l)
		var b := K.button("Press a key..." if Keys.waiting == act else Keys.label(act), func():
			Keys.waiting = act
			refresh_settings())
		b.custom_minimum_size.x = 58
		g.add_child(b)
	v.add_child(g)
	var row := K.hbox()
	row.add_child(K.button("Reset keys", func():
		Keys.reset()
		refresh_settings()))
	v.add_child(row)
	v.add_child(K.label("Arrow keys always move and Enter always interacts. Mouse: left click uses, right click interacts, the wheel changes slot.", 6, K.INK_SOFT, true))
	v.add_child(K.label("Controller", 8, K.WOOD_DARK))
	if K.ui_tex("pad_controller") != null:
		# the pack's controller, with each button and what it does (Dec 1)
		var ch := K.hbox(8)
		ch.add_child(K.pic("pad_controller", 72))
		var leg := K.vbox(1)
		for row2 in [["pad_a", "Interact (and talk)"], ["pad_x", "Use your tool or weapon (hold to charge)"], ["pad_y", "Eat"], ["pad_b", "Shove (and close menus)"],
				["pad_stick", "Left stick: move. Right stick click: dodge roll"], ["pad_bumper", "LB / RB: toolbar slot"], ["pad_trigger", "Right trigger: sprint. Left trigger: crouch"],
				["pad_start", "Start: pause"], ["pad_back", "Back: journal"]]:
			var lr := K.hbox(3)
			lr.add_child(K.pic(row2[0], 9))
			lr.add_child(K.label(row2[1], 6))
			leg.add_child(lr)
		ch.add_child(leg)
		v.add_child(ch)
		v.add_child(K.label("Menus still need the mouse. Button hints change to these pictures while you play with a controller.", 6, K.INK_SOFT, true))
	else:
		v.add_child(K.label("Left stick or d-pad: move. A: interact. X: use (hold to charge). Y: eat. B: shove (and closes menus). LB / RB: toolbar slot. Right trigger: sprint. Left trigger: crouch. Start: pause. Back: journal. Menus still need the mouse.", 6, null, true))
	return v

## Redraw whichever screen is showing the settings (after a key change).
func refresh_settings() -> void:
	var keep := _scroll_of(root)
	if Game.screen == "game":
		render_overlay()
	else:
		render_title()
	var sc := _scroll_node(root)
	if sc != null and keep > 0:
		sc.set_deferred("scroll_vertical", keep)

func _scroll_node(n: Node) -> ScrollContainer:
	if n is ScrollContainer and n.is_visible_in_tree(): return n
	for c in n.get_children():
		var r := _scroll_node(c)
		if r != null: return r
	return null

func _scroll_of(n: Node) -> int:
	var sc := _scroll_node(n)
	return sc.scroll_vertical if sc != null else 0

func _controls_box() -> Control:
	var g := GridContainer.new()
	g.columns = 2
	var kl := func(a): return Keys.label(a)
	for pair in [["Move", "%s%s%s%s / Arrow keys" % [kl.call("up"), kl.call("left"), kl.call("down"), kl.call("right")]], ["Use tool or item", "%s / Left click (hold to charge or cast)" % kl.call("use")], ["Interact, talk, harvest", "%s / Enter / Right click" % kl.call("interact")],
		["Toolbar slot", "1-9, 0, -, =  ·  mouse wheel  ·  %s" % kl.call("next_slot")], ["Eat selected item", kl.call("eat")],
		["Aim a gun, bow or throw", "Point with the mouse and click (%s fires where you face)" % kl.call("use")], ["Sprint / Crouch", "Hold %s / hold %s" % [kl.call("sprint"), kl.call("crouch")]],
		["Shove (stomp if they're down)", kl.call("shove")], ["Reload", kl.call("reload")], ["Journal / Map / Tasks / Crafting", "%s or I / %s / %s / %s" % [kl.call("journal"), kl.call("map"), kl.call("tasks"), kl.call("crafting")]], ["Pause", "%s or P" % kl.call("pause")]]:
		g.add_child(K.label(pair[0], 6, K.WOOD_DARK))
		g.add_child(K.label(pair[1], 6))
	return g

func _help_box() -> Control:
	var v := K.vbox(3)
	for t in ["The daily loop: wake at 6:00 am, work your land, visit Brightwater, explore the mine, and get to bed before 2:00 am. Sleeping in your bed is how the game saves.",
		"Farming: clear weeds with the scythe, rocks with the pickaxe and branches with the axe. Till soil with the hoe, plant, and water every day (rain does it for you). Crops die when their season ends.",
		"Selling: drop goods in the trade crate beside your house to sell them overnight, or sell directly at shops during opening hours.",
		"The forge: the mine has stone, copper, iron, gems and Unusual Stones. Ines cracks the stones, refines 5 ore and 1 coal into a bar, and upgrades tools with bars and gold.",
		"Fishing: talk to Wren at the river to get a rod. Hold to cast, press when the \"!\" appears, then hold Space to keep the fish inside the green bar.",
		"The infected: they wind up before they lunge (watch for the red \"!\"). Hit them to knock them back. In Survivor Mode a bite reloads your last sleep, unless your gear stops it (see Bite resist).",
		"Weapons and gear wear out. Repair them at Varga Forge or Mercer Workshop: the closer something is to breaking, the more it costs. In Survivor Mode a broken item is gone for good.",
		"Noise draws the infected. Guns are loud. Crouch to sneak up on infected that haven't noticed you: a hit from behind does extra damage, and knives kill outright."]:
		var l := K.label(t, 7, null, true)
		l.custom_minimum_size.x = 320
		v.add_child(l)
	v.add_child(_controls_box())
	return v
