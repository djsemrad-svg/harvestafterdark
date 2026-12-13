extends Node
## Saves screenshots of key screens to the folder given by --shots=<dir>
## (default user://shots). Needs a real window: run without --headless.

var main: Node
var out := "user://shots/"
var only := ""

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): out = a.substr(8) + "/"
		if a.begins_with("--only="): only = a.substr(7)
	DirAccess.make_dir_recursive_absolute(out)
	if OS.get_environment("OLD_ROOMS") == "1": Dresser.enabled = false      # Dec 2: before and after pictures
	Game.SAVE_DIR = "user://test_saves/"
	main = preload("res://scripts/main.gd").new()
	add_child(main)
	await frames(10)
	await shot("01_title")
	main.ui.flow = {"view": "mode"}; main.ui.render_title(); await shot("02_mode")
	main.ui.flow = {"view": "create", "mode": "survivor", "slot": 1, "look": Data.default_look.duplicate(true), "name": "Dana"}; main.ui.render_title(); await shot("03_create")
	Game.new_game({"mode": "survivor", "slot": 1, "name": "Dana", "look": Data.default_look.duplicate(true), "property_name": "Second Spring", "seed": int(OS.get_environment("SHOT_SEED")) if OS.get_environment("SHOT_SEED") != "" else randi() % 2147483647})
	if only == "growth":
		# Dec 5: objects kept growing with nothing open (about 20 a second). Which containers grow?
		main.ui.close_all()
		var targets := {}
		for al in ["Game", "Art", "Data", "Balance", "Sfx", "Soundscape", "MiChars", "Catalog", "Arsenal", "UIKit"]:
			var nn = get_node_or_null("/root/" + al)
			if nn != null: targets[al] = nn
		targets["main"] = main; targets["world"] = main.world; targets["view"] = main.world.view; targets["ui"] = main.ui
		var scripts := {}
		for cn in ProjectSettings.get_global_class_list():
			var sc = load(cn.path)
			if sc is Script: scripts[cn["class"]] = sc
		var measure := func() -> Dictionary:
			var out := {}
			for tk in targets:
				for pr in targets[tk].get_property_list():
					if pr.usage & PROPERTY_USAGE_SCRIPT_VARIABLE == 0: continue
					var v = targets[tk].get(pr.name)
					if v is Dictionary or v is Array: out[tk + "." + pr.name] = v.size()
			for cn in scripts:
				var sc: Script = scripts[cn]
				for pr in sc.get_script_property_list():
					var v = sc.get(pr.name) if pr.usage & PROPERTY_USAGE_SCRIPT_VARIABLE else null
					if v is Dictionary or v is Array: out[cn + "." + pr.name] = v.size()
				var cm: Dictionary = sc.get_script_constant_map()
				for k in cm:
					if cm[k] is Dictionary or cm[k] is Array: out[cn + "." + k] = cm[k].size()
			return out
		if OS.get_environment("GROW_MAP") != "":
			Game.state.time = int(OS.get_environment("GROW_TIME")) if OS.get_environment("GROW_TIME") != "" else 660
			Game.change_map(OS.get_environment("GROW_MAP"), 40, 30, "down", {"silent": true})
		var walker := func(f: int) -> void:
			# wander the player about, so walking frames, neighbours and townsfolk all get drawn
			if OS.get_environment("GROW_WALK") == "": return
			var dirs := [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]
			Game.player.pos += dirs[(f / 120) % 4] * 1.2
		for f in 600:
			walker.call(f)
			await get_tree().process_frame
		var a: Dictionary = measure.call()
		var tex0: Array = Art._tex.keys()
		var o0 := int(Performance.get_monitor(Performance.OBJECT_COUNT))
		for f in 60 * int(OS.get_environment("GROW_SECS") if OS.get_environment("GROW_SECS") != "" else "20"):
			walker.call(f)
			await get_tree().process_frame
		var b: Dictionary = measure.call()
		print("GROW objects %d -> %d" % [o0, int(Performance.get_monitor(Performance.OBJECT_COUNT))])
		for k in b:
			if b[k] != a.get(k, 0): print("GROW ", k, " ", a.get(k, 0), " -> ", b[k])
		var nk := 0
		for k in Art._tex.keys():
			if not tex0.has(k) and nk < 25: print("GROW new tex ", k); nk += 1
		get_tree().quit()
		return
	if only == "zoo":
		# Dec 6: before and after views of the places dressed with the Modern Zoo pack (same spots, same time)
		main.ui.close_all()
		Game.state.weather = "sun"
		Game.state.day = 40      # summer
		var after := Data.obj_defs.has("log_wall")
		var spots := [["dry_creek", 24, 15, "drycreek_gate"], ["dry_creek", 33, 21, "drycreek_east"], ["residential", 50, 33, "park_camp"],
			["residential", 49, 15, "cemetery"], ["riverlands", 11, 31, "campsite"], ["town", 41, 7, "ranch"], ["halvorsen", 27, 12, "halvorsen_lot"],
			["mountain", 31, 16, "ridge"], ["homestead", 30, 24, "farm_wall"]]
		var only_spot := OS.get_environment("ZOO_SPOT")
		for sp in spots:
			if only_spot != "" and only_spot != sp[3]: continue
			var t := MapScale.t(sp[0], sp[1], sp[2]) if MapScale.SCALED.has(sp[0]) else Vector2i(sp[1], sp[2])
			Game.change_map(sp[0], t.x, t.y, "down", {"silent": true})
			Game.state.time = 720
			Game.enemies.clear()
			if sp[0] == "homestead":
				# a little walled pen beside the player: wood fence before, the new log wall after
				var m: GameMap = Game.map
				for yy in range(-4, 0):
					for xx in range(-3, 4):
						var kx := t.x + xx; var ky := t.y + yy
						m.remove_obj(kx, ky)
						if yy == -4 or yy == -1 or xx == -3 or xx == 3:
							if not (yy == -1 and xx == 0): m.add_obj(kx, ky, "log_wall" if after else "fence")
			Wildlife.critters = []
			await frames(30)
			Wildlife.critters = []
			await frames(2)
			await shot("zoo_" + sp[3])
		get_tree().quit()
		return
	if only == "story":
		# Dec 7: the opening cards, Jo at the farmhouse the morning after the first raid, and a story conversation
		main.ui.open("story_card", {"page": 1}); await frames(4); await shot("story_card")
		main.ui.close_all()
		for id in Game.state.npcs: Game.state.npcs[id].met = true
		Game.state.flags.first_raid_day = int(Game.state.day)
		Game.state.time = 420
		Game.change_map("homestead", 39, 22, "up", {"silent": true})
		Game.sync_npcs()
		await frames(20); await shot("story_jo_visit")
		Game.state.day = 24; Game.state.time = 1000
		Game.change_map("town", 30, 20, "down", {"silent": true})
		Talk.play("story_wren_lantern")
		await frames(40); await shot("story_wren")
		get_tree().quit()
		return
	if only == "duncan":
		# Dec 7: Dutch at Dry Creek's gate (Choice 4): the opening line, then on to the first choice
		main.ui.close_all()
		for id in Game.state.npcs: Game.state.npcs[id].met = true
		Game.state.flags.duncan_quest = true; Game.state.flags.scout_freed = true
		Game.state.npcs.wren.points = 700
		Game.state.day = 80; Game.state.time = 700
		var t := MapScale.t("dry_creek", 24, 15)
		Game.change_map("dry_creek", t.x, t.y, "down", {"silent": true})
		await frames(40); await shot("duncan_1")
		var dlg = get_tree().root.get_node_or_null("Dialogic")
		for i in 4:
			if dlg != null: dlg.handle_next_event()
			await frames(30)
		await shot("duncan_2")
		get_tree().quit()
		return
	if only == "zoowild":
		# Dec 6: the new wild animals, set out round the player by the Riverlands water, then a fox asleep by day
		main.ui.close_all()
		Game.state.weather = "sun"; Game.state.day = 40; Game.state.time = 1140
		var t := MapScale.t("riverlands", 40, 24)
		Game.change_map("riverlands", t.x, t.y, "down", {"silent": true})
		Game.enemies.clear()
		await frames(20)
		var pp: Vector2 = Game.player.pos
		var set_out := func(kind: String, off: Vector2, state: String, face: int) -> void:
			Wildlife.critters.append({"kind": kind, "t": 0.0, "frame": 0, "vel": Vector2.ZERO, "state": state, "face": face, "pos": pp + off})
		Wildlife.critters = []
		set_out.call("fox", Vector2(-90, -30), "idle", 1)
		set_out.call("fox", Vector2(30, -70), "sleep", 1)
		set_out.call("raccoon", Vector2(60, -40), "idle", -1)
		set_out.call("skunk", Vector2(100, 10), "idle", -1)
		set_out.call("badger", Vector2(-20, -60), "idle", 1)
		set_out.call("beaver", Vector2(70, 60), "idle", -1)
		set_out.call("otter", Vector2(130, 70), "idle", -1)
		Wildlife.spawn_t = 999.0
		for c in Wildlife.critters: c.t = 0.0
		await frames(3)
		await shot("zoo_wildlife")
		get_tree().quit()
		return
	if only == "lagfix":
		# Dec 5: the windows changed by the lag fixes: skills (drawn level pips), crafting (one group at a time),
		# a finished quest line (tick picture), the forge upgrade arrow
		main.ui.close_all()
		Game.add_xp("farming", 400)
		for tb in ["skills", "crafting", "quests"]:
			main.ui.open("journal", {"tab": tb}); await frames(4); await shot("lag_" + tb)
		main.ui.open("journal", {"tab": "crafting", "rgroup": "Barriers"}); await frames(4); await shot("lag_crafting_barriers")
		main.ui.open("craft", {"station": "workbench"}); await frames(4); await shot("lag_workbench")
		main.ui.close_all()
		get_tree().quit()
		return
	if only == "uiparts":
		# Dec 5: which part of a window is slow to build: making the controls, or laying them out
		main.ui.close_all()
		main.ui.overlay = {"type": "journal", "tab": "skills"}
		for fn in ["_tab_skills", "_tab_collections", "_tab_crafting", "_tab_quests", "_tab_inventory"]:
			var t0 := Time.get_ticks_usec()
			var c: Control = main.ui.call(fn)
			var t1 := Time.get_ticks_usec()
			main.ui.overlay_root.add_child(c)
			var t2 := Time.get_ticks_usec()
			c.get_combined_minimum_size()
			var t3 := Time.get_ticks_usec()
			await get_tree().process_frame
			var t4 := Time.get_ticks_usec()
			print("PART %-18s make %6.1f  add %6.1f  minsize %6.1f  next frame %6.1f ms" % [fn, (t1 - t0) / 1000.0, (t2 - t1) / 1000.0, (t3 - t2) / 1000.0, (t4 - t3) / 1000.0])
			c.queue_free()
			await get_tree().process_frame
		var tl := Time.get_ticks_usec()
		for i in 50: var l: Control = UIKit.label("Gain by: chopping trees and clearing stumps. Some longer text here to wrap.", 6, UIKit.INK_SOFT, true); l.free()
		var tr := Time.get_ticks_usec()
		for i in 50: var r: Control = UIKit.rich("[b]Name[/b]  [color=#3f7a2c]Level 3[/color]", 7); r.free()
		var te := Time.get_ticks_usec()
		for i in 50: var b: Control = UIKit.button("Make", func(): pass, "small"); b.free()
		var tb := Time.get_ticks_usec()
		for i in 50: var rb: Control = UIKit.row_box(); rb.free()
		var tq := Time.get_ticks_usec()
		var kinds := {"label": func(): return UIKit.label("Gain by: chopping trees and clearing stumps. Some longer text here to wrap.", 6, UIKit.INK_SOFT, true),
			"label_nowrap": func(): return UIKit.label("Gain by: chopping trees", 6, UIKit.INK_SOFT),
			"rich": func(): return UIKit.rich("[b]Name[/b]  [color=#3f7a2c]Level 3[/color]", 7),
			"button": func(): return UIKit.button("Make", func(): pass, "small"),
			"row_box": func(): return UIKit.row_box(),
			"rich_squares": func(): return UIKit.rich("[color=#c8402a]■[/color][color=#c8a888]■[/color][color=#c8a888]■[/color]", 7),
			"rich_dot": func(): return UIKit.rich("Station · desc", 6),
			"label_dot": func(): return UIKit.label("Station · desc", 6)}
		for kn in kinds:
			var holder := VBoxContainer.new()
			holder.custom_minimum_size.x = 200
			var items := []
			for i in 50: items.append(kinds[kn].call())
			var ta := Time.get_ticks_usec()
			for it in items: holder.add_child(it)
			main.ui.overlay_root.add_child(holder)
			var tb2 := Time.get_ticks_usec()
			print("PART add 50 %-13s %6.1f ms" % [kn, (tb2 - ta) / 1000.0])
			holder.queue_free()
			await get_tree().process_frame
		print("PART 50 labels %.1f, 50 rich %.1f, 50 buttons %.1f, 50 row boxes %.1f ms" % [(tr - tl) / 1000.0, (te - tr) / 1000.0, (tb - te) / 1000.0, (tq - tb) / 1000.0])
		get_tree().quit()
		return
	if only == "menubench":
		# Dec 5: Daniel: "the game still lags a ton and sometimes crashes when using the menus". For each window: how
		# long building it takes (open, like a click), the average and worst frame while it sits open with the pointer
		# moving, and what's left behind after closing.
		main.ui.close_all()
		if OS.get_environment("BENCH_MAP") != "":
			Game.state.time = int(OS.get_environment("BENCH_TIME")) if OS.get_environment("BENCH_TIME") != "" else 660
			var bxy: PackedStringArray = (OS.get_environment("BENCH_XY") if OS.get_environment("BENCH_XY") != "" else "40,30").split(",")
			Game.change_map(OS.get_environment("BENCH_MAP"), int(bxy[0]), int(bxy[1]), "down", {"silent": true})
			for f in 120: await get_tree().process_frame
		if OS.get_environment("BENCH_RICH") != "":
			for id in ["wood", "stone", "potato", "river_chub", "bandage", "iron_bar", "copper_bar", "coal", "fiber", "cloth", "rope", "nails"]:
				Game.add_item(id, 20, {"silent": true})
		var specs := [["none", {}], ["journal", {"tab": "inventory"}], ["journal", {"tab": "quests"}], ["journal", {"tab": "map"}],
			["journal", {"tab": "social"}], ["journal", {"tab": "skills"}], ["journal", {"tab": "collections"}], ["journal", {"tab": "calendar"}],
			["journal", {"tab": "crafting"}], ["journal", {"tab": "settings"}], ["shop", {"shop": "general"}], ["craft", {"station": "hand"}],
			["forge", {}], ["pause", {}]]
		if OS.get_environment("BENCH_ONLY") != "": specs = specs.filter(func(x): return x[0] + ":" + str(x[1].values()[0] if not x[1].is_empty() else "") in OS.get_environment("BENCH_ONLY").split(","))
		var passes := int(OS.get_environment("BENCH_PASSES")) if OS.get_environment("BENCH_PASSES") != "" else 1
		var all_specs := []
		for pi in passes: all_specs.append_array(specs)
		for sp in all_specs:
			var n0 := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
			var ob0 := int(Performance.get_monitor(Performance.OBJECT_COUNT))
			var build := 0
			var reps := 10
			for i in reps:
				var t0 := Time.get_ticks_usec()
				if sp[0] != "none": main.ui.open(sp[0], sp[1])
				build += Time.get_ticks_usec() - t0
				await get_tree().process_frame
			var nodes_open := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
			var tot := 0
			var worst := 0
			var proc := 0.0
			var nf := 120
			Prof.on = true
			Prof.t = {}
			var vs: Vector2 = get_viewport().get_visible_rect().size
			for f in nf:
				var mp := Vector2(vs.x * 0.3 + fmod(f * 7.0, vs.x * 0.4), vs.y * 0.3 + fmod(f * 5.0, vs.y * 0.4))
				var mm := InputEventMouseMotion.new(); mm.position = mp; mm.global_position = mp; mm.relative = Vector2(7, 5)
				get_viewport().push_input(mm)
				var t1 := Time.get_ticks_usec()
				await get_tree().process_frame
				var dtu := Time.get_ticks_usec() - t1
				tot += dtu; worst = maxi(worst, dtu)
				proc += Performance.get_monitor(Performance.TIME_PROCESS)
			Prof.on = false
			var ps := ""
			for pk in Prof.t: ps += " %s %.1f" % [pk, Prof.t[pk] / 1000.0 / nf]
			print("PROF ", sp[0], ":", str(sp[1].values()[0] if not sp[1].is_empty() else ""), ps)
			main.ui.close_all()
			await get_tree().process_frame
			await get_tree().process_frame
			print("BENCH %-22s build %6.1f ms  open frame avg %5.1f worst %5.1f ms  scripts %5.1f ms  nodes %d open %d after %d  objects %d -> %d  orphans %d" % [
				sp[0] + ":" + str(sp[1].values()[0] if not sp[1].is_empty() else ""), build / 1000.0 / reps, tot / 1000.0 / nf, worst / 1000.0, proc * 1000.0 / nf,
				n0, nodes_open, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), ob0, int(Performance.get_monitor(Performance.OBJECT_COUNT)),
				int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))])
		get_tree().quit()
		return
	if only == "menusoak":
		# Dec 3: Daniel's freeze after a minute in the menus. Each menu is left open (and switched between tabs) for a
		# while, printing node counts, orphans, memory and the slowest frame, to find whatever keeps growing.
		main.ui.close_all()
		var specs := [["journal", {"tab": "inventory"}], ["journal", {"tab": "quests"}], ["journal", {"tab": "map"}], ["journal", {"tab": "social"}],
			["journal", {"tab": "skills"}], ["journal", {"tab": "collections"}], ["shop", {"shop": "general"}], ["craft", {"station": "hand"}], ["pause", {}]]
		if OS.get_environment("SOAK_ONLY") != "": specs = specs.filter(func(x): return x[0] + ":" + str(x[1].values()[0] if not x[1].is_empty() else "") in OS.get_environment("SOAK_ONLY").split(","))
		var secs := int(OS.get_environment("SOAK_SECS")) if OS.get_environment("SOAK_SECS") != "" else 30
		for sp in specs:
			main.ui.open(sp[0], sp[1])
			var n0 := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
			var o0 := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
			var m0 := int(Performance.get_monitor(Performance.MEMORY_STATIC))
			var worst := 0
			for f in secs * 60:
				var t0 := Time.get_ticks_usec()
				await get_tree().process_frame
				worst = maxi(worst, Time.get_ticks_usec() - t0)
				if OS.get_environment("SOAK_NAV") != "" and f % 30 == 0:
					main.ui.open(sp[0], sp[1])      # re-open, like clicking a tab again
				if OS.get_environment("SOAK_MOUSE") != "":
					# sweep the pointer over the window, with a left click now and then, like browsing slots
					var vs: Vector2 = get_viewport().get_visible_rect().size
					var mp := Vector2(fmod(f * 37.0, vs.x), fmod(f * 23.0, vs.y))
					var mm := InputEventMouseMotion.new(); mm.position = mp; mm.global_position = mp
					get_viewport().push_input(mm)
					if f % 45 == 0 and OS.get_environment("SOAK_CLICK") != "":
						for down in [true, false]:
							var mb := InputEventMouseButton.new(); mb.button_index = MOUSE_BUTTON_LEFT; mb.pressed = down; mb.position = mp; mb.global_position = mp
							get_viewport().push_input(mb)
						if not main.ui.overlay_open(): main.ui.open(sp[0], sp[1])
			print("SOAK %s %s nodes %d -> %d orphans %d -> %d mem %d -> %d KB worst frame %d ms" % [sp[0], str(sp[1]), n0,
				int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), o0, int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
				m0 / 1024, int(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1024, worst / 1000])
			main.ui.close_all()
		get_tree().quit()
		return
	if only == "restore":
		main.ui.close_all()
		Game.state.time = 1100
		Game.state.money = 1200
		Game.add_item("wood", 60, {"silent": true}); Game.add_item("potato", 12, {"silent": true}); Game.add_item("river_chub", 4, {"silent": true})
		Restoration.give("tavern", 0); Restoration.give("tavern", 3); Restoration.give("tavern", 4)
		Game.change_map("town", 26, 17, "up", {"silent": true})
		await frames(10)
		await shot("30_ledger_square")
		main.ui.open("restoration"); await frames(4); await shot("31_ledger_open")
		main.ui.close_all()
		for pid in ["tavern", "archive"]:
			Restoration.st()[pid] = {"given": [], "done": true, "ready": true}
			Restoration.apply_one(Game.maps, pid)
		Game.change_map("town", 22, 31, "up", {"silent": true})
		await frames(10)
		await shot("32_tavern_open")
		Game.sync_npcs()
		Game.change_map("tavern", 6, 9, "up", {"silent": true})
		Game.state.time = 1100; Game.sync_npcs()
		await frames(10)
		await shot("33_tavern_inside")
		Game.add_item("quartz", 1, {"silent": true})
		Game.change_map("archive", 6, 9, "up", {"silent": true})
		await frames(6)
		await shot("34_archive_inside")
		main.ui.open("museum"); await frames(4); await shot("35_museum")
		get_tree().quit()
		return
	if only == "portraits":
		# every neighbour's new portrait next to their walking sprite, plus a few townsfolk, saved as one picture
		var looks := []
		for n in Data.npcs:
			looks.append([n, Data.npcs[n].look])
		for i in 6:
			var rr := RandomNumberGenerator.new(); rr.seed = i * 7919 + 3
			looks.append(["folk%d" % i, Townsfolk._make(rr, "walk", Vector2i.ZERO, "down").look])
		var W := 56 * looks.size()
		var img := Image.create(W, 40, false, Image.FORMAT_RGBA8)
		img.fill(Color("#5a8a50"))
		for i in looks.size():
			var pt: Texture2D = Art.get_portrait(looks[i][1])
			var ch: Texture2D = Art.get_char(looks[i][1], "down", 0)
			var pi := pt.get_image(); pi.convert(Image.FORMAT_RGBA8)
			var ci := ch.get_image(); ci.convert(Image.FORMAT_RGBA8)
			img.blend_rect(pi, Rect2i(Vector2i.ZERO, pi.get_size()), Vector2i(i * 56 + 2, 8))
			img.blend_rect(ci, Rect2i(Vector2i.ZERO, ci.get_size()), Vector2i(i * 56 + 32, 4))
		img.resize(W * 4, 160, Image.INTERPOLATE_NEAREST)
		img.save_png(out + "portraits.png")
		print("PORTRAITS ", looks.map(func(l): return l[0]))
		main.ui.dialogue("hal", ["Morning! Need seeds?"])
		await frames(4)
		await shot("portrait_dialogue")
		get_tree().quit()
		return
	if only == "packweapons":
		# Dec 2: weapons in the pack, to see their menu pictures in real slots (list in WIDS)
		main.ui.close_all()
		for i in Game.state.inventory.size(): Game.state.inventory[i] = null
		for wid in OS.get_environment("WIDS").split(","):
			Game.add_item(wid, 1, {"silent": true})
		main.ui.open("journal", {"tab": "inventory"})
		await frames(6)
		await shot("packweapons")
		get_tree().quit()
		return
	if only == "pack":
		main.ui.close_all()
		Game.state.time = 600
		Game.sync_npcs()
		main.ui.open("shop", {"shop": "general"})
		await frames(4)
		var stack := [main.ui]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is ScrollContainer: n.scroll_vertical = 100000
			stack.append_array(n.get_children())
		await frames(2)
		await shot("pack_shop")
		main.ui.close_all()
		main.ui.open("journal", {"tab": "inventory"})
		await frames(4)
		await shot("pack_inventory")
		main.ui.close_all()
		Game.add_item("wood_crate", 1, {"silent": true})
		main.ui.open("craft", {"station": "hand"})
		await frames(4)
		await shot("pack_craft")
		get_tree().quit()
		return
	if only == "dnd":
		# a real mouse drag from one pack slot to another, with a shot mid-drag
		main.ui.close_all()
		var inv: Array = Game.state.inventory
		inv[12] = {"id": "potato", "qty": 6}
		inv[20] = null
		main.ui.open("journal", {"tab": "inventory"})
		await frames(4)
		var grid: GridContainer = null
		var stack := [main.ui]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is GridContainer and n.columns == 12: grid = n
			stack.append_array(n.get_children())
		var a: Control = grid.get_child(12)
		var b: Control = grid.get_child(20)
		var p0: Vector2 = a.get_global_rect().get_center()
		var p1: Vector2 = b.get_global_rect().get_center()
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = true; ev.position = p0; ev.global_position = p0
		get_viewport().push_input(ev, true)
		for k in 12:
			var mv := InputEventMouseMotion.new()
			var q: Vector2 = p0.lerp(p1, (k + 1) / 12.0)
			mv.position = q; mv.global_position = q; mv.button_mask = MOUSE_BUTTON_MASK_LEFT
			mv.relative = (p1 - p0) / 12.0
			get_viewport().push_input(mv, true)
			await frames(1)
		await shot("dnd_mid")
		var up := InputEventMouseButton.new()
		up.button_index = MOUSE_BUTTON_LEFT; up.pressed = false; up.position = p1; up.global_position = p1
		get_viewport().push_input(up, true)
		await frames(4)
		await shot("dnd_after")
		print("DND RESULT slot12=", inv[12], " slot20=", inv[20])
		get_tree().quit()
		return
	if only == "sandbox":
		Game.quit_to_title()
		Game.start_sandbox()
		await frames(10)
		await shot("sb_arena")
		Sandbox.spawn("shambler", 4); Sandbox.spawn("runner", 2); Sandbox.spawn("brute", 1)
		main.ui.open("sandbox")
		await frames(4)
		await shot("sb_menu")
		main.ui.close_all()
		await frames(60)
		await shot("sb_fight")
		Game.quit_to_title()
		get_tree().quit()
		return
	if only == "radio":
		# Dec 2: the ham radio in the farmhouse (blinking), its window with news, and a blizzard on the farm
		main.ui.close_all()
		Game.state.time = 720
		Game.change_map("house", 9, 5, "right", {"silent": true})
		var r := RandomNumberGenerator.new(); r.seed = 3
		Radio.start_horde(r, "mountain")
		Radio.start_cache(r, "mountain")
		var b: Dictionary = Radio.today()
		b.items.append({"kind": "recipe", "icon": "sym_book", "text": Radio.teach_recipe(r)})
		await frames(6)
		await shot("radio_house")
		main.ui.open("radio")
		await frames(6)
		await shot("radio_window")
		main.ui.open("journal", {"tab": "map"})
		await frames(6)
		await shot("radio_map")
		main.ui.close_all()
		Game.state.day = 95
		Game.state.weather = "blizzard"
		Game.change_map("homestead", 20, 20, "down", {"silent": true})
		await frames(30)
		await shot("radio_blizzard")
		get_tree().quit()
		return
	if only == "decorate_real":
		# Dec 2: moving furniture with real key presses and mouse clicks, as a player would
		main.ui.close_all()
		Game.state.time = 720
		Game.state.house_level = 1
		Game.rebuild_house()
		Game.change_map("house", 4, 7, "up", {"silent": true})
		main.world.view.snap_camera()
		await frames(4)
		var ch = null
		for kk in Game.map.objects:
			if Game.map.objects[kk].type in ["chair", "chair_l"]: ch = Game.map.objects[kk]
		var from := Vector2i(int(ch.x), int(ch.y))
		var to := Vector2i(3, 6)
		var key := func(code: int):
			for pr in [true, false]:
				var k := InputEventKey.new(); k.keycode = code; k.physical_keycode = code; k.pressed = pr
				Input.parse_input_event(k)
		var at := func(t: Vector2i) -> Vector2: return main.world.get_viewport().get_canvas_transform() * Vector2(t.x * 16 + 8, t.y * 16 + 8)
		var win := func(t: Vector2i) -> Vector2: return get_viewport().get_screen_transform() * at.call(t)
		var move := func(t: Vector2i):
			Input.warp_mouse(win.call(t))
			var mv := InputEventMouseMotion.new(); var q: Vector2 = win.call(t)
			mv.position = q; mv.global_position = q
			Input.parse_input_event(mv)
		var click := func(t: Vector2i):
			for pr in [true, false]:
				var ev := InputEventMouseButton.new(); var q: Vector2 = win.call(t)
				ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = pr; ev.position = q; ev.global_position = q
				Input.parse_input_event(ev)
		key.call(KEY_G)
		await frames(3)
		print("DEC on=", Decorate.on)
		move.call(from); await frames(2)
		print("DEC mouse_tile=", main.world.mouse_tile(), " want=", from, " screen=", get_viewport().get_screen_transform())
		await shot("decr_1_on")
		click.call(from); await frames(2)
		print("DEC held=", not Decorate.held.is_empty(), " cursor=", Decorate.cursor, " from=", from)
		move.call(to); await frames(2)
		await shot("decr_2_held")
		click.call(to); await frames(2)
		print("DEC moved=", Game.map.get_obj(to.x, to.y) != null, " old=", Game.map.get_obj(from.x, from.y))
		await shot("decr_3_placed")
		get_tree().quit()
		return
	if only == "decorate":
		# Dec 2: moving furniture at home: a chair held over a spot it fits, then over one it doesn't
		main.ui.close_all()
		Game.state.time = 720
		Game.state.house_level = 1
		Game.rebuild_house()
		Game.change_map("house", 4, 7, "up", {"silent": true})
		Decorate.toggle()
		var ch = null
		for kk in Game.map.objects:
			if Game.map.objects[kk].type in ["chair", "chair_l"]: ch = Game.map.objects[kk]
		Decorate.click(Vector2i(int(ch.x), int(ch.y)))
		Decorate.turn()
		Decorate.hover(Vector2i(3, 6))
		await frames(4)
		await shot("decorate_fits")
		Decorate.hover(Vector2i(int(ch.x) + 1, int(ch.y)))
		await frames(4)
		await shot("decorate_blocked")
		Decorate.finish()
		get_tree().quit()
		return
	if only == "farmposes":
		# Dec 2: harvesting and fishing poses for the player, every frame in 4 directions; then fishing at the pond
		var look: Dictionary = Game.state.character.look
		var anims := ["harvest", "fish_throw", "fish_idle", "fish_pull", "fish_caught"]
		var sheet := Image.create(9 * 4 * 17 + 2, anims.size() * 34, false, Image.FORMAT_RGBA8)
		sheet.fill(Color("#7aa060"))
		for ai in anims.size():
			var n: int = MiChars.farm_frames(anims[ai])
			var x := 1
			for d in ["right", "up", "left", "down"]:
				for f in n:
					var im: Image = MiChars.compose(look, d, f, anims[ai])
					if im != null: sheet.blend_rect(im, Rect2i(0, 0, 16, 32), Vector2i(x, ai * 34 + 1))
					x += 17
				x += 6
		sheet.resize(sheet.get_width() * 3, sheet.get_height() * 3, Image.INTERPOLATE_NEAREST)
		sheet.save_png(out + "farmposes.png")
		main.ui.close_all()
		var hm: GameMap = Game.maps.homestead
		var wt := Vector2i(-1, -1)
		for y in hm.h:
			for x in hm.w:
				if wt.x < 0 and hm.tile_at(x, y) == "water" and hm.tile_free(x - 2, y) and hm.tile_at(x - 1, y) == "water": wt = Vector2i(x, y)
		Game.change_map("homestead", wt.x - 3, wt.y, "right", {"silent": true})
		Game.state.time = 720
		# a real cast: stand two tiles from the water facing it, charge, let go, then the wait
		var stand := Vector2i(wt.x - 2, wt.y)
		Game.change_map("homestead", stand.x, stand.y, "right", {"silent": true})
		var rod_pick: String = OS.get_environment("ROD")      # Dec 2: fish with a given rod (its own colours)
		if rod_pick != "":
			Game.add_item(rod_pick, 1, {"silent": true})
			for i in Game.inv().size():
				if Game.inv()[i] != null and Game.inv()[i].id == rod_pick: Game.state.selected = i
		Game.player.dir = "right"
		main.world.start_fishing_charge()
		Game.fishing.power = 0.3
		await frames(2)
		await shot("fish_charge")
		main.world.release_cast()
		await frames(8)
		await shot("fish_cast")
		await frames(40)
		await shot("fish_wait")
		Game.fishing = null
		get_tree().quit()
		return
	if only == "sitting":
		# Dec 2: the player sitting on each kind of seat (Rosie's Diner chairs, the farmhouse armchair)
		main.ui.close_all()
		Game.state.time = 720
		Game.state.house_level = 1
		Game.rebuild_house()
		Game.change_map("house", 2, 4, "down", {"silent": true})
		await frames(4)
		var shots := 0
		for kk in Game.map.objects.keys():
			var o: Dictionary = Game.map.objects[kk]
			if o.type in ["chair", "chair_l", "chair_u", "armchair"] and shots < 4:
				Game.player.pos = Vector2(int(o.x) * 16 + 8, (int(o.y) + 1) * 16 + 8)
				main.world.sit_on(o)
				await frames(6)
				await shot("sit_%s_%d" % [o.type, shots])
				main.world.stand_up()
				shots += 1
		get_tree().quit()
		return
	if only == "dumpitems":
		# Dec 2: every item with its name, category, gear slot and current icon, for matching new icon packs
		var rows := []
		for id in Data.items:
			var it: Dictionary = Data.items[id]
			var ic = Art.get_icon(id)
			var path := out + "icons/%s.png" % id
			if ic is Texture2D:
				DirAccess.make_dir_recursive_absolute(out + "icons")
				ic.get_image().save_png(path)
			rows.append({"id": id, "name": str(it.get("name", id)), "cat": str(it.get("cat", "")), "slot": str(Data.gear[id].slot) if Data.gear.has(id) else "",
				"desc": str(it.get("desc", "")).substr(0, 90)})
		var f := FileAccess.open(out + "items.json", FileAccess.WRITE)
		f.store_string(JSON.stringify(rows))
		get_tree().quit()
		return
	if only == "portraithats":
		# Dec 2: portraits and sprites with the creator's hat and a worn hat together
		var worn := ["", "baseball_cap", "beanie", "cowboy_hat", "hard_hat", "military_helmet", "riot_helmet", "scouts_boonie_hat", "chefs_hat", "traffic_cone", "bike_helmet", "firefighters_helmet"]
		var accs := ["None", "06_Policeman_Hat", "11_Beanie", "15_Glasses"]
		var sheet := Image.create(accs.size() * 46 + 2, worn.size() * 34 + 2, false, Image.FORMAT_RGBA8)
		sheet.fill(Color("#c8b898"))
		for r in worn.size():
			for c in accs.size():
				var look: Dictionary = Data.default_look.duplicate(true)
				look.erase("mi_acc"); look.mi_acc_style = accs[c]; look.mi_acc_color = 1
				if worn[r] != "": look.wear = {"head": worn[r]}
				var pt: Image = MiChars.portrait(look, 0)
				var sp: Image = MiChars.compose(look, "down", 0, "idle")
				if pt != null: sheet.blend_rect(pt, Rect2i(Vector2i.ZERO, pt.get_size()), Vector2i(c * 46 + 2, r * 34 + 4))
				if sp != null: sheet.blend_rect(sp, Rect2i(0, 0, 16, 32), Vector2i(c * 46 + 28, r * 34 + 1))
		sheet.resize(sheet.get_width() * 3, sheet.get_height() * 3, Image.INTERPOLATE_NEAREST)
		sheet.save_png(out + "portraithats.png")
		get_tree().quit()
		return
	if only == "creatorhats":
		# Dec 2: the character creator's hats over every hairstyle (rows), each hat in 4 directions plus a chop frame
		var acc_hats := ["04_Snapback", "06_Policeman_Hat", "08_Detective_Hat", "11_Beanie", "18_Chef", "19_Party_Cone", "20_Worker_Helmet", "22_Scout_Snapback", "26_Postman_Hat", "27_Soldier_Helmet", "28_General_Hat"]
		var anim := OS.get_environment("HAT_ANIM") if OS.get_environment("HAT_ANIM") != "" else "idle"
		var hstyles := []
		for i in range(1, 30): hstyles.append("%02d" % i)
		var sheet := Image.create(acc_hats.size() * (16 * 4 + 3) + 2, 34 * hstyles.size(), false, Image.FORMAT_RGBA8)
		sheet.fill(Color("#c8b898"))
		for r in hstyles.size():
			var x := 1
			for ah in acc_hats:
				var look: Dictionary = Data.default_look.duplicate(true)
				look.erase("mi_hair"); look.erase("mi_acc")
				look.mi_hair_style = hstyles[r]; look.hair = "#5a3a22"
				look.mi_acc_style = ah; look.mi_acc_color = 1
				for d in ["down", "right", "up", "left"]:
					var im: Image = MiChars.compose(look, d, 2 if anim == "chop" else 0, anim)
					if im != null: sheet.blend_rect(im, Rect2i(0, 0, im.get_width(), im.get_height()), Vector2i(x, r * 34 + 1))
					x += 16
				x += 3
		sheet.save_png(out + "creatorhats_%s.png" % anim)
		get_tree().quit()
		return
	if only == "hats":
		# every hat on three hair styles, 4 directions, walk and idle: one row per hat
		var hats := []
		for g in Arsenal.DB.GEAR:
			if str(g.slot) == "head": hats.append(str(g.id))
		var hairs := [str(OS.get_environment("HAT_HAIR1")) if OS.get_environment("HAT_HAIR1") != "" else "13_04", "05_02", "21_06"]
		var sheet := Image.create((16 * 4 + 4) * hairs.size() + 2, 34 * (hats.size() + 1), false, Image.FORMAT_RGBA8)
		sheet.fill(Color("#7aa060"))
		for r in hats.size() + 1:
			var x := 1
			for hr in hairs:
				var look: Dictionary = Data.default_look.duplicate(true)
				look.mi_hair = hr
				if r > 0: look.wear = {"head": hats[r - 1]}
				for d in ["down", "right", "up", "left"]:
					var im: Image = MiChars.compose(look, d, 0, "idle")
					if im != null: sheet.blend_rect(im, Rect2i(0, 0, 16, 32), Vector2i(x, r * 34 + 1))
					x += 16
				x += 4
		sheet.resize(sheet.get_width() * 3, sheet.get_height() * 3, Image.INTERPOLATE_NEAREST)
		sheet.save_png(out + "hats.png")
		var f := FileAccess.open(out + "hats.txt", FileAccess.WRITE)
		f.store_string("\n".join(PackedStringArray(hats)))
		get_tree().quit()
		return
	if only == "wear":
		# worn gear on the character in every pose: one row per outfit, 4 directions x (walk, idle, hit, stab, pickup)
		var outfits := [{}, {"head": "baseball_cap", "chest": "denim_jacket", "legs": "jeans", "feet": "sneakers"},
			{"head": "riot_helmet", "chest": "juggernaut_riot_suit", "legs": "military_leg_guards", "feet": "combat_boots"},
			{"head": "grinning_saint", "chest": "the_briar_king", "legs": "kneecapper_guards", "feet": "stompers"},
			{"head": "gas_mask", "chest": "quarantine", "legs": "cargo_pants", "feet": "rain_boots"},
			{"head": "bandana_mask", "chest": "leather_jacket"}, {"head": "cowboy_hat", "chest": "hawaiian_shirt", "legs": "kilt", "feet": "flip_flops"},
			{"head": "the_lighthouse", "chest": "firefighter_coat", "legs": "snow_pants", "feet": "snow_boots"}]
		var poses := [["walk", 0], ["walk", 1], ["idle", 0], ["hit", 2], ["stab", 3], ["pickup", 5]]
		var sheet := Image.create(16 * 4 * poses.size() + 4 * poses.size(), 34 * outfits.size(), false, Image.FORMAT_RGBA8)
		sheet.fill(Color("#7aa060"))
		for r in outfits.size():
			var look: Dictionary = Data.default_look.duplicate(true)
			look.mi_hair = "13_04"
			if not (outfits[r] as Dictionary).is_empty(): look.wear = outfits[r]
			var x := 0
			for ps in poses:
				for d in ["down", "right", "up", "left"]:
					var im: Image = MiChars.compose(look, d, int(ps[1]), str(ps[0]))
					sheet.blend_rect(im, Rect2i(0, 0, 16, 32), Vector2i(x, r * 34 + 1))
					x += 16
				x += 4
		sheet.resize(sheet.get_width() * 4, sheet.get_height() * 4, Image.INTERPOLATE_NEAREST)
		sheet.save_png(out + "wear_poses.png")
		# and in the game, on the player
		Game.state.equip.head = {"id": "riot_helmet", "qty": 1}
		Game.state.equip.chest = {"id": "juggernaut_riot_suit", "qty": 1}
		Game.gear_changed()
		Game.change_map("town", 20, 22, "down", {"silent": true})
		Game.enemies.clear()
		main.ui.close_all()
		await frames(6)
		await shot("wear_ingame")
		main.ui.open("journal", {"tab": "inventory"})
		await frames(4)
		await shot("wear_inventory")
		get_tree().quit()
		return
	if only == "house":
		# the farmhouse inside at each upgrade level (HOUSE_LEVELS=1 shows only the current one)
		main.ui.close_all()
		main.ui.visible = false
		Game.state.time = 720
		for lv in range(0, 4):
			if Game.has_method("set_house_level"): Game.set_house_level(lv)
			elif lv > 0: break
			Game.change_map("house", 6, 8, "up", {"silent": true})
			var ol := []
			for kk in Game.map.objects:
				var oo: Dictionary = Game.map.objects[kk]
				if oo.type != "part": ol.append("%s@%d,%d" % [oo.type, int(oo.x), int(oo.y)])
			print("HOUSE ", lv, " ", ol)
			await frames(6)
			await shot("house_%d" % lv)
			if Game.maps.has("cellar"):
				Game.change_map("cellar", 6, 3, "down", {"silent": true})
				await frames(6)
				await shot("cellar_%d" % lv)
		get_tree().quit()
		return
	if only == "guide":
		# the first week's goals under the clock, on day 1 and day 2 (one done)
		Game.quit_to_title()
		Game.new_game({"mode": "survivor", "slot": 3, "name": "Tester", "look": Data.default_look.duplicate(true), "property_name": "Test Acres"})
		main.ui.close_all()
		Game.state.time = 480
		Game.change_map("homestead", 11, 11, "down", {"silent": true})
		await frames(8)
		await shot("guide_day1")
		Game.state.day = 2
		Game.state.npcs.hal.met = true
		await frames(8)
		await shot("guide_day2")
		get_tree().quit()
		return
	if only == "repairs":
		main.ui.close_all()
		main.ui.visible = false
		Game.state.time = 720
		var h: GameMap = Game.maps.homestead
		for x in range(28, 35):
			for y in range(25, 31): h.remove_obj(x, y)
		h.add_obj(29, 27, "sentry_turret", {"wear": 80})
		h.add_obj(31, 27, "generator", {"wear": 70})
		h.add_obj(33, 27, "nail_turret")
		Game.change_map("homestead", 31, 29, "up", {"silent": true})
		await frames(20)
		await shot("repairs")
		get_tree().quit()
		return
	if only == "bgallery":
		# building pictures at every condition (Nov 23 weathering), saved straight to the shots folder
		var kinds := OS.get_environment("BKINDS").split(",") if OS.get_environment("BKINDS") != "" else PackedStringArray(["tavern", "farmhouse", "archive", "workshop"])
		for k in kinds:
			for c in [0, 1, 2, 3, 4]:
				if k == "farmhouse": Game.state.flags["house_condition"] = c
				var t: Texture2D = Art.building_art({"kind": k, "condition": c}, "spring")
				if t != null: t.get_image().save_png(out + "bg_%s_%d.png" % [k, c])
		get_tree().quit()
		return
	if only == "limp":
		# Dec 8: two far-gone limpers with blood trails and two fresh walkers crossing the street, for a GIF
		main.ui.close_all()
		main.ui.visible = false
		Game.state.time = 760; Game.state.weather = "sun"
		Game.change_map("residential", 30, 22, "down", {"silent": true})
		Townsfolk.folk = []
		Game.enemies.clear()
		var t := Vector2i(int(Game.player.pos.x) / 16, int(Game.player.pos.y) / 16)
		var rng := RandomNumberGenerator.new()
		rng.seed = 9
		var ws := []
		for k in 4:
			var e: Dictionary = main.world.inf.spawn("shambler", t.x - 9, t.y - 3 + k * 2)
			ZombieDecay.roll(e.look, rng, 3 if k % 2 == 0 else 0, "reach")
			e.look.limp = k % 2 == 0
			e.look.trail = true
			e.look.wounds = e.look.wounds.filter(func(x): return not str(x).begins_with("no_arm"))
			e.hp = float(e.max_hp)
			ZombieDecay.apply_stats(e)
			ws.append(e)
		for f in 70:
			for k in 2:
				for e in ws:
					e.state = "wander"; e.wt = 99.0; e.notice = 0.0
					e.wander = Vector2(24.0, 0.0)
				Game.state.health = Game.max_health()
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			if f % 2 == 0: get_viewport().get_texture().get_image().save_png(out + "limp_%02d.png" % (f / 2))
		get_tree().quit()
		return
	if only == "decay2":
		# Dec 8: posture before and after, then a street of them walking at you (frames for a GIF), hits, bodies, night
		var save_atlas := func(lk: Dictionary, path: String):
			var at := Image.create(96, 128, false, Image.FORMAT_RGBA8)      # 24-wide cells: reaching arms stick out
			var rows := ["right", "up", "left", "down"]
			for r in 4:
				for c in 4:
					var im: Image = Art.char_image(lk, rows[r], c)
					im.convert(Image.FORMAT_RGBA8)
					var w: int = mini(im.get_width(), 24)
					var h: int = mini(im.get_height(), 32)
					at.blend_rect(im, Rect2i((im.get_width() - w) / 2, im.get_height() - h, w, h), Vector2i(c * 24 + (24 - w) / 2, r * 32 + 32 - h))
			at.save_png(path)
		var rng := RandomNumberGenerator.new()
		rng.seed = 12
		for ty in ["shambler", "lurcher", "runner", "spitter"]:
			for i in 2:
				var lk: Dictionary = Infected.make_look(ty, rng)
				save_atlas.call(lk, out + "pose_%s_%d_on.png" % [ty, i])
				var l0: Dictionary = lk.duplicate(true)
				l0.erase("pose")
				save_atlas.call(l0, out + "pose_%s_%d_off.png" % [ty, i])
		main.ui.close_all()
		main.ui.visible = false
		Game.state.time = 760; Game.state.weather = "sun"
		Game.change_map("residential", 30, 22, "down", {"silent": true})
		Townsfolk.folk = []
		Game.enemies.clear()
		var t := Vector2i(int(Game.player.pos.x) / 16, int(Game.player.pos.y) / 16)
		var crowd := []
		var rngc := RandomNumberGenerator.new()
		rngc.seed = 44
		var spots := [[-8, -4], [-5, -5], [-2, -5], [2, -5], [5, -4], [8, -3], [-8, 1], [8, 1], [-6, 4], [-2, 5], [2, 5], [6, 4]]
		var ctypes := ["shambler", "lurcher", "runner", "shambler", "lurcher", "shambler"]
		for k in spots.size():
			var e: Dictionary = main.world.inf.spawn(ctypes[k % ctypes.size()], t.x + spots[k][0], t.y + spots[k][1])
			if e.is_empty(): continue
			crowd.append(e)
		var walk := func(n: int, prefix: String):
			for f in n:
				for k in 6:
					for e in crowd:
						if not Game.enemies.has(e): continue
						var to: Vector2 = Game.player.pos - e.pos
						e.state = "wander"; e.wt = 99.0; e.notice = 0.0
						e.wander = to.normalized() * 14.0 if to.length() > 40.0 else Vector2.ZERO
					Game.state.health = Game.max_health()
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				if prefix != "": get_viewport().get_texture().get_image().save_png(out + "%s_%02d.png" % [prefix, f])
		await walk.call(24, "walk")
		# hits: a sledgehammer on two (arms may tear), arrows in one, two put down for good
		var sl: Dictionary = Data.weapons.sledgehammer
		for k in [0, 3]:
			if k < crowd.size():
				for i in 12: main.world.cb.damage(crowd[k], 1.0, Vector2.ZERO, {"info": {"wd": sl, "melee": true, "dir": Vector2.RIGHT}})
				crowd[k].look.wounds = crowd[k].look.wounds + (["no_arm_l"] if not (crowd[k].look.wounds.has("no_arm_l") or crowd[k].look.wounds.has("no_arm_r")) else [])
		if crowd.size() > 4:
			Gore.stick(crowd[4], "arrow"); Gore.stick(crowd[4], "arrow")
			main.world.cb.damage(crowd[4], 1.0, Vector2.ZERO, {"info": {"wd": Data.weapons.pistol_9mm, "melee": false}})
		for k in [1, 6, 9]:
			if k < crowd.size(): crowd[k].hp = 1.0
		await walk.call(10, "")
		for k in [2, 7]:
			if k < crowd.size() and Game.enemies.has(crowd[k]): main.world.kill_enemy(crowd[k])
		await walk.call(14, "after")
		# night: eyes in the dark
		Game.state.time = 1330
		await walk.call(8, "night")
		Game.state.time = 760
		for g in ["mild", "off"]:
			Game.settings.gore = g
			await walk.call(2, "gore_" + g)
		Game.settings.gore = "full"
		get_tree().quit()
		return
	if only == "decay":
		# Dec 8 pilot: zombies in stages of decay with wounds. Walk sheets (64x128: right, up, left, down x 4 frames)
		# for every stage, each wound on its own, the old look for comparison, and a street scene in the game.
		var save_atlas := func(lk: Dictionary, path: String):
			var at := Image.create(96, 128, false, Image.FORMAT_RGBA8)      # 24-wide cells: reaching arms stick out
			var rows := ["right", "up", "left", "down"]
			for r in 4:
				for c in 4:
					var im: Image = Art.char_image(lk, rows[r], c)
					im.convert(Image.FORMAT_RGBA8)
					var w: int = mini(im.get_width(), 24)
					var h: int = mini(im.get_height(), 32)
					at.blend_rect(im, Rect2i((im.get_width() - w) / 2, im.get_height() - h, w, h), Vector2i(c * 24 + (24 - w) / 2, r * 32 + 32 - h))
			at.save_png(path)
		var types := ["shambler", "shambler", "lurcher", "runner", "shambler", "lurcher", "spitter", "stalker", "charred", "soldier"]
		for s in 4:
			var rng := RandomNumberGenerator.new()
			rng.seed = 100 + s
			for i in types.size():
				var lk: Dictionary = Infected.make_look(types[i], rng)
				ZombieDecay.roll(lk, rng, s)
				save_atlas.call(lk, out + "st%d_%02d_%s__%s.png" % [s, i, types[i], "-".join(lk.wounds)])
		# the old look, same types
		ZombieDecay.enabled = false
		var rng0 := RandomNumberGenerator.new()
		rng0.seed = 100
		for i in types.size():
			save_atlas.call(Infected.make_look(types[i], rng0), out + "old_%02d_%s.png" % [i, types[i]])
		ZombieDecay.enabled = true
		# each wound on its own (a turning shambler, and a fresh one for the blood)
		var rngw := RandomNumberGenerator.new()
		rngw.seed = 7
		var base: Dictionary = Infected.make_look("shambler", rngw)
		base.shirt = "#7a8ea0"; base.face = "Plain"; base.shirt_style = "T-Shirt"; base.hair_style = "Short"
		for wk in ["teeth", "mouth_blood", "shirt_blood", "gunshot", "stab", "bite", "pus", "holes", "no_arm_r", "no_eye_l"]:
			for s in [0, 2, 3]:
				var lw: Dictionary = base.duplicate(true)
				ZombieDecay.roll(lw, rngw, s)
				lw.wounds = [wk]
				save_atlas.call(lw, out + "w_%s_st%d.png" % [wk, s])
		# a street in the Residential District with a crowd of them, frozen mid-walk
		main.ui.close_all()
		main.ui.visible = false
		Game.state.time = 720; Game.state.weather = "sun"
		Game.change_map("residential", 30, 22, "down", {"silent": true})
		Townsfolk.folk = []
		Game.enemies.clear()
		var t := Vector2i(int(Game.player.pos.x) / 16, int(Game.player.pos.y) / 16)
		var crowd := []
		var rngc := RandomNumberGenerator.new()
		rngc.seed = 31
		var spots := [[-7, -4], [-4, -5], [-1, -4], [3, -5], [6, -4], [-6, -1], [-3, -2], [4, -1], [7, -2], [-7, 3], [-4, 2], [-1, 3], [3, 3], [6, 2]]
		var ctypes := ["shambler", "lurcher", "runner", "shambler", "lurcher", "shambler", "runner"]
		for k in spots.size():
			var e: Dictionary = main.world.inf.spawn(ctypes[k % ctypes.size()], t.x + spots[k][0], t.y + spots[k][1])
			if e.is_empty(): continue
			ZombieDecay.roll(e.look, rngc, k % 4)
			crowd.append(e)
		for n in 30:
			for k in crowd.size():
				var e: Dictionary = crowd[k]
				e.state = "wander"; e.wt = 99.0; e.wander = Vector2.ZERO
				e.dir = ["down", "down", "right", "left", "up"][k % 5]; e.frame = k % 4
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "scene_street.png")
		# the same street with the old look
		ZombieDecay.enabled = false
		for e in crowd:
			for kk in ["rot", "dseed", "wounds"]: e.look.erase(kk)
			e.look.skin = str(e.look.get("skin_base", e.look.skin))
		for n in 10:
			for k in crowd.size():
				var e: Dictionary = crowd[k]
				e.state = "wander"; e.wt = 99.0; e.wander = Vector2.ZERO
				e.dir = ["down", "down", "right", "left", "up"][k % 5]; e.frame = k % 4
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "scene_street_old.png")
		get_tree().quit()
		return
	if only == "tutorial":
		# Dec 8: the trade crate (shut, lid lifting), its sign, and the first-steps tutorial at a few steps
		main.ui.close_all()
		Game.state.time = 370; Game.state.weather = "sun"; Game.state.day = 1
		Game.state.flags.erase("tut"); Game.state.flags.erase("tut_done")
		var m: GameMap = Game.maps.homestead
		var box = null
		for kk in m.objects:
			if str(m.objects[kk].get("type", "")) == "shipping_box": box = m.objects[kk]
		Game.change_map("homestead", int(box.x) - 3, int(box.y) + 3, "up", {"silent": true})
		Game.enemies.clear()
		Tutorial.saw_crate = false
		await frames(20)
		await shot("tut_1_move")
		Game.player.pos += Vector2(60, 0)
		await frames(10)
		await shot("tut_2_hal")
		Game.state.npcs.hal.met = true
		await frames(5)
		await shot("tut_3_hoe")
		for i in Game.state.inventory.size():
			var st = Game.state.inventory[i]
			if st != null and str(st.id) == "hoe": Game.state.selected = i
		await frames(10)
		await shot("tut_4_till")
		Game.state.flags.tut = 6
		Game.change_map("homestead", int(box.x) - 2, int(box.y) + 3, "up", {"silent": true})
		await frames(10)
		await shot("tut_5_crate")
		Tutorial.ship_open_until = Time.get_ticks_msec() + 3000
		await frames(30)
		await shot("crate_lid_up")
		Tutorial.ship_open_until = 0
		await frames(30)
		Game.state.flags.tut = 7
		await frames(5)
		await shot("tut_6_goals")
		get_tree().quit()
		return
	if only == "zgallery":
		# every infected type's look, three samples each, plus you, saved straight to the shots folder (Nov 23)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		Art.char_image(Game.state.character.look, "down", 0).save_png(out + "zg_player.png")
		for ty in Data.enemies:
			var d: Dictionary = Data.enemies[ty]
			if d.get("human", false) or d.get("ai", "") == "nest": continue
			for i in 3:
				var lk: Dictionary = Infected.make_look(ty, rng)
				Art.char_image(lk, "down", 0).save_png(out + "zg_%s_%d.png" % [ty, i])
		get_tree().quit()
		return
	if only == "crawler":
		# the Crawler in every direction and frame, saved straight to the shots folder, then three on the grass
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		for i in 3:
			var lk: Dictionary = Infected.make_look("crawler", rng)
			for dir in ["down", "up", "left", "right"]:
				for f in 4:
					Art.char_image(lk, dir, f).save_png(out + "cr_%d_%s_%d.png" % [i, dir, f])
					var lf: Dictionary = lk.duplicate()
					lf.erase("crawl")
					Art.char_image(lf, dir, f).save_png(out + "full_%d_%s_%d.png" % [i, dir, f])
		main.ui.close_all()
		main.ui.visible = false
		Game.state.time = 720; Game.state.weather = "sun"
		Game.change_map("residential", 30, 22, "down", {"silent": true})
		Townsfolk.folk = []
		Game.enemies.clear()
		var t := Vector2i(int(Game.player.pos.x) / 16, int(Game.player.pos.y) / 16)
		# a row of Crawlers on the grass below you, one facing each way, mid-crawl
		var crs := []
		for k in 4:
			var e: Dictionary = main.world.inf.spawn("crawler", t.x - 3 + k * 2, t.y + 3)
			crs.append(e)
		for n in 30:
			for k in 4:
				var e: Dictionary = crs[k]
				e.state = "wander"; e.wt = 99.0; e.wander = Vector2.ZERO
				e.dir = ["down", "up", "left", "right"][k]; e.frame = k
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "cr_scene.png")
		get_tree().quit()
		return
	if only == "hud":
		# the compact HUD (Nov 23): normal, goals opened, low health, minimal, full, and fading when you walk behind it
		main.ui.close_all()
		Game.state.time = 720; Game.state.weather = "sun"
		Game.change_map("town", 20, 22, "down", {"silent": true})
		Game.enemies.clear()
		Game.settings.hud = "compact"; main.ui.build_hud()
		await frames(20)
		await shot("hud_1_compact")
		main.ui.toggle_goals()
		await frames(5)
		await shot("hud_2_goals")
		main.ui.toggle_goals()
		Game.state.health = 18; Game.state.thirst = 30
		await frames(20)
		await shot("hud_3_low")
		Game.state.health = Game.max_health()
		Game.settings.hud = "minimal"; main.ui.build_hud()
		await frames(10)
		await shot("hud_4_minimal")
		Game.settings.hud = "full"; main.ui.build_hud()
		await frames(10)
		await shot("hud_5_full")
		Game.settings.hud = "compact"; main.ui.build_hud()
		var tm: GameMap = Game.maps.town
		Game.change_map("town", tm.w - 3, 2, "down", {"silent": true})
		main.world.view.snap_camera()
		await frames(40)
		await shot("hud_6_behind")
		get_tree().quit()
		return
	if only == "guns":
		# every gun in your hands, aiming right, left and up (Nov 23, the Starbound sheet)
		main.ui.close_all()
		main.ui.visible = false
		Game.state.time = 720; Game.state.weather = "sun"
		Game.change_map("town", 20, 22, "right", {"silent": true})
		Game.enemies.clear()
		Townsfolk.folk = []
		var ids: Array = JSON.parse_string(FileAccess.get_file_as_string("res://art/held/index.json")).keys()
		if OS.get_environment("WIDS") != "": ids = Array(OS.get_environment("WIDS").split(","))      # Dec 2: just these
		if OS.get_environment("WIDS") != "": main.world.mouse_inside = false      # no crosshair over the player
		for wid in ids:
			if not Data.items.has(wid): print("NO ITEM ", wid); continue
			Game.state.inventory[0] = null
			Game.add_item(wid, 1)
			for i in Game.state.inventory.size():
				var st = Game.state.inventory[i]
				if st != null and st.id == wid: Game.state.selected = i
			for aim in [["right", 0.0], ["left", PI], ["up", -PI / 2]]:
				Game.player.dir = aim[0]
				main.world.mouse_aim_t = 99.0
				Game.player.aim_a = aim[1]
				await frames(12)
				Game.player.flash = Combat.FLASH_TIME * 0.6 if aim[0] == "right" else 0.0
				await frames(1)
				await shot("gun_%s_%s" % [wid, aim[0]])
		get_tree().quit()
		return
	if only == "guncmp":
		# Nov 23: try other held gun pictures (folder in GUNSET) on the player, aiming right
		main.ui.close_all()
		main.ui.visible = false
		Game.state.time = 720; Game.state.weather = "sun"
		Game.change_map("town", 20, 22, "right", {"silent": true})
		Game.enemies.clear()
		Townsfolk.folk = []
		var dir_in := OS.get_environment("GUNSET")
		for wid in ["pistol_9mm", "compact_smg", "pump_shotgun", "assault_rifle", "sniper_50"]:
			var f: String = dir_in + "/" + wid + ".png"
			if dir_in != "" and FileAccess.file_exists(f):
				Art._ov["held/%s.png" % wid] = ImageTexture.create_from_image(Image.load_from_file(f))
			Game.state.inventory[0] = null
			Game.add_item(wid, 1)
			for i in Game.state.inventory.size():
				var st = Game.state.inventory[i]
				if st != null and st.id == wid: Game.state.selected = i
			for dir in ["right", "down"]:
				Game.player.dir = dir
				await frames(4)
				await shot("cmp_%s_%s" % [wid, dir])
		get_tree().quit()
		return
	if only == "aim":
		# held pictures of guns, bows, slingshots and the chainsaw in each direction
		main.ui.close_all()
		main.ui.visible = false
		Game.state.time = 720; Game.state.weather = "sun"
		Game.change_map("town", 20, 22, "down", {"silent": true})
		Game.enemies.clear()
		Townsfolk.folk = []
		for wid in ["pistol_9mm", "revolver_357", "compact_smg", "assault_rifle", "slingshot", "recurve_bow", "crossbow", "chainsaw"]:
			Game.state.inventory[0] = null
			Game.add_item(wid, 1)
			for i in Game.state.inventory.size():
				var st = Game.state.inventory[i]
				if st != null and st.id == wid: Game.state.selected = i
			for dir in ["down", "up", "left", "right"]:
				Game.player.dir = dir
				await frames(3)
				await shot("aim_%s_%s" % [wid, dir])
		get_tree().quit()
		return
	if only == "gunfx":
		# readable rounds on gun icons (hotbar and pack), and the muzzle flash by day and at night
		Game.state.time = 720; Game.state.weather = "sun"
		Game.change_map("town", 20, 22, "right", {"silent": true})
		Game.enemies.clear()
		Townsfolk.folk = []
		var guns := ["pistol_9mm", "revolver_357", "compact_smg", "carbine", "pump_shotgun", "bolt_action_rifle"]
		for i in guns.size():
			Game.state.inventory[i] = null
		for wid in guns:
			if Data.items.has(wid): Game.add_item(wid, 1)
		var k := 0
		for i in Game.state.inventory.size():
			var st = Game.state.inventory[i]
			if st != null and Data.weapons.has(st.id) and Data.weapons[st.id].mode == "shoot":
				st.mag = [0, 6, 25, 30, 3, 5][k % 6]
				k += 1
		Game.state.selected = 1
		main.ui.close_all()
		main.ui.visible = true
		await frames(5)
		await shot("gunfx_hotbar")
		main.ui.open("journal", {"tab": "inventory"})
		await frames(8)
		await shot("gunfx_pack")
		main.ui.close_all()
		main.ui.visible = false
		for t in [[720, "day"], [1320, "night"]]:
			Game.state.time = t[0]
			for i in [3, 4]:
				Game.state.selected = i
				Game.player.dir = "right"
				var st2 = Game.state.inventory[i]
				Game.player.flash = Combat.FLASH_TIME
				Game.player.flash_rot = 0.2
				Game.player.flash_size = 1.35 if st2 != null and st2.id == "pump_shotgun" else 1.0
				Game.paused = true      # hold the flash still for the picture
				await frames(2)
				await shot("gunfx_flash_%s_%d" % [t[1], i])
				Game.paused = false
		get_tree().quit()
		return
	if only == "aimturn":
		# the gun turned to eight aims round the player, with hands on it, plus a shot with recoil
		main.ui.close_all()
		main.ui.visible = false
		Game.state.time = 720; Game.state.weather = "sun"
		Game.change_map("residential", 30, 22, "down", {"silent": true})
		Game.enemies.clear()
		Townsfolk.folk = []
		var aw := ["pistol_9mm", "carbine", "pump_shotgun", "recurve_bow"]
		if OS.get_environment("AIM_WEAPONS") != "": aw = Array(OS.get_environment("AIM_WEAPONS").split(","))
		for wid in aw:
			Game.state.inventory[0] = null
			Game.add_item(wid, 1)
			for i in Game.state.inventory.size():
				var st = Game.state.inventory[i]
				if st != null and st.id == wid: Game.state.selected = i
			for k in 8:
				var a := k * PI / 4.0
				Game.player.aim_a = a
				Game.player.dir = (("right" if cos(a) > 0 else "left") if absf(cos(a)) >= absf(sin(a)) - 0.01 else ("down" if sin(a) > 0 else "up"))
				Game.player.recoil = 1.0 if k == 0 else 0.0
				Game.player.flash = Combat.FLASH_TIME if k == 0 and not wid.ends_with("bow") and wid != "whisper" else 0.0
				Game.paused = true
				await frames(2)
				await shot("aimturn_%s_%d" % [wid, k])
				Game.paused = false
		get_tree().quit()
		return
	if only == "toolpose":
		# axe, pickaxe, hoe and watering can in the farmer poses, every direction, frozen at points through the swing
		main.ui.close_all()
		main.ui.visible = false
		Game.state.time = 720; Game.state.weather = "sun"
		Game.change_map("homestead", 20, 20, "down", {"silent": true})
		Game.enemies.clear()
		Townsfolk.folk = []
		for tool in ["axe", "pickaxe", "hoe", "watering_can"]:
			for dir in ["down", "right", "up", "left"]:
				for k in 6:
					Game.player.dir = dir
					Game.player.swing = {"t": 0.0, "dur": 1.0, "tool": tool, "tier": 2 if tool == "axe" else 0, "applied": true, "apply": func(): pass}
					Game.player.swing.t = k / 6.0 + 0.05
					Game.paused = true
					await frames(2)
					await shot("toolpose_%s_%s_%d" % [tool, dir, k])
					Game.paused = false
		Game.player.swing = null
		get_tree().quit()
		return
	if only == "melee":
		# melee weapons on the body's hit and stab frames, each direction, every frame
		main.ui.close_all()
		main.ui.visible = false
		Game.state.time = 720; Game.state.weather = "sun"
		Game.change_map("residential", 30, 22, "down", {"silent": true})
		Game.enemies.clear()
		Townsfolk.folk = []
		var mw := ["kitchen_knife", "katana", "baseball_bat", "fire_axe", "sledgehammer", "makeshift_spear"]
		if OS.get_environment("MELEE_WEAPONS") != "": mw = Array(OS.get_environment("MELEE_WEAPONS").split(","))
		for wid in mw:
			for dir in ["down", "right", "up", "left"]:
				for k in 6:
					Game.player.dir = dir
					Game.player.swing = {"t": (k + 0.5) / 6.0, "dur": 1.0, "tool": wid, "weapon": wid, "tier": 0, "applied": true, "apply": func(): pass}
					Game.paused = true
					await frames(2)
					await shot("melee_%s_%s_%d" % [wid, dir, k])
					Game.paused = false
		Game.player.swing = null
		get_tree().quit()
		return
	if only == "camp":
		# the refugees: the family at the bridge, the camp by day and at dusk, Nell's list, a clue
		main.ui.close_all()
		Game.state.weather = "sun"; Game.state.time = 640
		Game.state.day = Refugees.ARRIVE_DAY
		Refugees.st().stage = 1; Refugees.st().arrived = Game.state.day
		Refugees.setup(Game.maps)
		Townsfolk.map_id = ""
		Game.change_map("town", 57, 72, "down", {"silent": true})
		Game.enemies.clear(); main.world.view.snap_camera()
		main.ui.visible = false
		await frames(20)
		await shot("66_camp_arrival")
		Game.state.day = Refugees.ARRIVE_DAY + 21
		Refugees.st().stage = 2; Refugees.st().camp_day = Refugees.ARRIVE_DAY
		Refugees.setup(Game.maps)
		Townsfolk.map_id = ""
		for t in [[640, "day"], [1180, "dusk"]]:
			Game.state.time = t[0]
			Game.change_map("town", 80, 72, "down", {"silent": true})
			Game.enemies.clear(); main.world.view.snap_camera()
			await frames(20)
			await shot("66_camp_%s" % t[1])
		main.ui.visible = true
		main.ui.open("camp")
		await frames(6)
		await shot("66_camp_needs")
		main.ui.close_all()
		get_tree().quit()
		return
	if only == "riverside":
		# Nov 30: the camp in winter, the Long Night Supper, the families at Gull Point, and Riverside Row at each tier
		main.ui.close_all()
		main.ui.visible = false
		var rs := Refugees.st()
		rs.stage = 2; rs.camp_day = Refugees.ARRIVE_DAY + 1; rs.goodwill = 60; rs.outcome = "cleared"; rs.theft = 3
		Refugees.need_state("warmth").done = true
		Refugees.need_state("shelter").done = true
		Game.state.day = Refugees.COLD_DAY; Game.state.weather = "snow"; Game.state.time = 1050
		Refugees.setup(Game.maps); Townsfolk.map_id = ""
		Game.change_map("town", 82, 75, "down", {"silent": true})
		Game.enemies.clear(); main.world.view.snap_camera()
		await frames(25)
		await shot("70_camp_winter")
		Game.state.day = Refugees.MOVE_DAY - 1; Game.state.weather = "sun"; Game.state.time = 1110
		Festivals.setup(Game.maps); Refugees.setup(Game.maps); Townsfolk.map_id = ""
		Game.change_map("town", Festivals.center.x - 1, Festivals.table_row + 2, "up", {"silent": true})
		Game.enemies.clear(); main.world.view.snap_camera()
		await frames(25)
		await shot("71_supper")
		rs.outcome = "left"
		Game.state.unlocked.coast = true
		Game.state.day = Refugees.MOVE_DAY - 20; Game.state.time = 700; Game.state.weather = "sun"
		Festivals.setup(Game.maps); Refugees.setup(Game.maps); Townsfolk.map_id = ""
		Game.change_map("coast", Refugees.COAST_FIRE.x, Refugees.COAST_FIRE.y + 3, "up", {"silent": true})
		Game.enemies.clear(); main.world.view.snap_camera()
		await frames(25)
		await shot("72_gull_point_families")
		rs.stage = 3; rs.outcome = "cleared"
		Game.state.day = Refugees.MOVE_DAY + 3; Game.state.time = 720; Game.state.weather = "sun"
		for gw in [[10, "struggling"], [60, "getting_by"], [110, "thriving"]]:
			rs.goodwill = gw[0]; rs.share_week = -1
			Refugees.setup(Game.maps); Townsfolk.map_id = ""
			for spot in [[Riverside.LANE_X, 12, "a"], [Riverside.LANE_X, 21, "b"]]:
				Game.change_map(Riverside.ID, spot[0], spot[1], "down", {"silent": true})
				Game.enemies.clear(); main.world.view.snap_camera()
				await frames(25)
				await shot("73_row_%s_%s" % [gw[1], spot[2]])
		Game.change_map("town", Riverside.TOWN_X, Refugees.CAMP.position.y + 1, "down", {"silent": true})
		main.world.view.snap_camera()
		await frames(20)
		await shot("74_path_down")
		main.ui.visible = true
		main.ui.open("camp", {"where": "row"})
		await frames(6)
		await shot("75_row_board")
		main.ui.open("shop", {"shop": "camp_swap"})
		await frames(6)
		await shot("76_trading_post")
		main.ui.close_all()
		get_tree().quit()
		return
	if only == "homes":
		# inside two neighbours' homes by day, with whoever lives there
		main.ui.close_all()
		Game.state.time = 640
		var homes: Array = Game.maps.town.structures.filter(func(st): return st.get("home", false) and st.has("idx"))
		for i in (homes.size() if OS.get_environment("ALL_HOMES") != "" else mini(2, homes.size())):
			Game.change_map("thome_%d" % int(homes[i].idx), 6, 8, "up", {"silent": true})
			await frames(30)
			print("HOME ", i, " ", Game.map.id, " ", homes[i].get("resident", homes[i].get("owner", "")), " layout=", Game.map.layout)
			await shot("67_home_%d" % i)
		Game.change_map("town", int(homes[0].door_x), int(homes[0].door_y) + 2, "up", {"silent": true})
		await frames(30)
		await shot("67_home_door")
		get_tree().quit()
		return
	if only == "hill":
		# the farm's hill with a second level, if this world got one
		main.ui.close_all()
		main.ui.visible = false
		Game.state.time = 720
		for id in ["homestead", "riverlands"]:
			var top: Array = Game.state.get("terrain", {}).get(id, []).filter(func(q): return int(q.lvl) == 2)
			print("HILL %s: %d" % [id, top.size()])
			if top.is_empty(): continue
			var t: Dictionary = top[0]
			var lo: Array = Game.state.terrain[id].filter(func(q): return int(q.lvl) == 1 and int(q.x) <= int(t.x) and int(q.x) + int(q.w) >= int(t.x) + int(t.w))
			var base: Dictionary = lo[0] if not lo.is_empty() else t
			var sx := int(base.stairs); var sy := int(base.y) + int(base.h) + 3
			Game.change_map(id, sx, sy, "up", {"silent": true})
			Game.player.pos = Vector2(sx * 16 + 16, sy * 16 + 12)
			main.world.view.snap_camera()
			Game.enemies.clear()
			await frames(20)
			await shot("68_hill_%s" % id)
		get_tree().quit()
		return
	if only == "farmbld":
		# the coop, barn and hutch pictures, doors shut then open, and in winter
		main.ui.close_all()
		main.ui.visible = false
		Game.state.mode = "adventure"
		Game.state.weather = "sun"
		Game.state.time = 640
		var hm: GameMap = Game.maps.homestead
		for xx in range(8, 40):
			for yy in range(16, 32):
				if hm.get_obj(xx, yy) != null: hm.remove_obj(xx, yy)
				hm.soil.erase(GameMap.k(xx, yy))
		Game.build_building("coop", Rect2i(10, 21, 6, 4))
		Game.build_building("barn", Rect2i(18, 20, 8, 5))
		Game.build_building("hutch", Rect2i(28, 22, 4, 3))
		for k in [["chicken", "Hen"], ["duck", "Puddles"], ["cow", "Bessie"], ["goat", "Gruff"], ["rabbit", "Thumper"]]:
			var a: Dictionary = Game.adopt_animal(k[0], k[1])
			a.born = int(Game.state.day) - 10
		Game.sync_animals(true)
		Game.change_map("homestead", 21, 28, "up", {"silent": true})
		await frames(30)
		await shot("fb1_shut")
		for kd in ["coop", "barn", "hutch"]: Game.get_building_rec(kd).door_open = true
		Game.sync_animals(true)
		await frames(30)
		await shot("fb2_open")
		Game.state.day = 100
		await frames(30)
		await shot("fb3_winter")
		get_tree().quit()
		return
	if only == "bridge":
		# the town bridge by day, at night and in winter; a Riverlands bridge
		main.ui.close_all()
		main.ui.visible = false
		Game.state.weather = "sun"
		for v in [["town", 57, 70, 720, 1, "day"], ["town", 57, 70, 1290, 1, "night"], ["town", 57, 70, 720, 100, "winter"], ["riverlands", 0, 0, 720, 1, "riverlands"]]:
			Game.state.time = int(v[3]); Game.state.day = int(v[4])
			var tx: int = int(v[1]); var ty: int = int(v[2])
			if v[0] == "riverlands":
				var bs: Array = Bridges.spans(Game.maps.riverlands)
				if bs.is_empty(): continue
				var r: Rect2i = bs[0][0]
				tx = r.position.x + r.size.x / 2; ty = r.position.y + r.size.y / 2
			Game.change_map(str(v[0]), tx, ty, "down", {"silent": true})
			Game.player.pos = Vector2(tx * 16 + 8, ty * 16 + 12)
			Game.enemies.clear(); main.world.view.snap_camera()
			Townsfolk.folk = []
			await frames(20)
			await shot("67_bridge_%s" % v[5])
		get_tree().quit()
		return
	if only == "crosshair":
		main.ui.close_all()
		Game.state.time = 720; Game.state.weather = "sun"
		Game.change_map("town", 40, 44, "down", {"silent": true})
		Game.enemies.clear()
		Game.add_item("pistol_22", 1)
		for i in Game.state.inventory.size():
			var st = Game.state.inventory[i]
			if st != null and st.id == "pistol_22": Game.state.selected = i
		get_viewport().warp_mouse(Vector2(320, 110))
		main.world.mouse_inside = true
		await frames(10)
		await shot("crosshair")
		get_tree().quit()
		return
	if only == "swing":
		# the swing frozen at points along the way, for each tool and direction (cropped and stitched later)
		main.ui.close_all()
		main.ui.visible = false
		Game.state.time = 720; Game.state.weather = "sun"
		Game.change_map("town", 20, 22, "down", {"silent": true})
		Game.enemies.clear()
		Townsfolk.folk = []
		var swing_list: Array = (["kitchen_knife", "crowbar", "balanced_scythe", "katana", "sledgehammer"] if OS.get_environment("SWING_WEAPONS") != "" else ["scythe", "axe", "pickaxe", "watering_can", "kitchen_knife", "baseball_bat"])
		if OS.get_environment("SWING_ONLY") != "": swing_list = Array(OS.get_environment("SWING_ONLY").split(","))
		var swing_tier := int(OS.get_environment("SWING_TIER")) if OS.get_environment("SWING_TIER") != "" else 0
		for tool in swing_list:
			var sdirs: Array = Array(OS.get_environment("SWING_DIRS").split(",")) if OS.get_environment("SWING_DIRS") != "" else ["down", "up", "left", "right"]
			var sprs: Array = [0.5] if OS.get_environment("SWING_ONE") != "" else [0.0, 0.2, 0.35, 0.5, 0.6, 0.8]
			for dir in sdirs:
				for pr in sprs:
					Game.player.dir = dir
					var sw := {"t": pr * 1000.0, "dur": 1000.0, "tool": tool, "tier": swing_tier, "applied": true, "apply": func(): pass}
					if Data.weapons.has(tool): sw.weapon = tool; sw.tool = "club"
					Game.player.swing = sw
					await frames(2)
					Game.player.swing.t = pr * 1000.0
					await shot("sw_%s_%s_%d" % [tool, dir, int(pr * 100)])
		get_tree().quit()
		return
	if only == "tiledump":       # a map's tiles, heights, objects and buildings as JSON (env DUMP_MAP), for looking things over
		var dm := OS.get_environment("DUMP_MAP") if OS.get_environment("DUMP_MAP") != "" else "town"
		var mm: GameMap = Game.maps[dm]
		var rows := []
		var hts := []
		for yy in mm.h:
			var r := []
			var hr := []
			for xx in mm.w:
				r.append(str(mm.tile_at(xx, yy)))
				hr.append(int(mm.height[yy * mm.w + xx]) if mm.height.size() == mm.w * mm.h else 0)
			rows.append(r); hts.append(hr)
		var objs := []
		for kk in mm.objects:
			var o: Dictionary = mm.objects[kk]
			objs.append({"t": o.type, "x": o.x, "y": o.y, "w": o.get("w", 1), "h": o.get("h", 1), "part": o.has("part_of")})
		var sts := []
		for b in mm.structures: sts.append({"kind": b.kind, "x": b.x, "y": b.y, "w": b.w, "h": b.h})
		var f := FileAccess.open("/tmp/dump_%s.json" % dm, FileAccess.WRITE)
		f.store_string(JSON.stringify({"w": mm.w, "h": mm.h, "tiles": rows, "height": hts, "objects": objs, "structures": sts, "rises": Game.state.get("terrain", {}).get(dm, [])}))
		f.close()
		print("DUMPED ", dm)
		get_tree().quit()
		return
	if only == "tavern":         # the Lantern Post once restored, evening, outside and in
		main.ui.close_all()
		main.ui.visible = false
		Restoration.st()
		Restoration.project("tavern")
		Game.state.restore["tavern"] = {"given": [], "done": true, "ready": false}
		Restoration.apply_one(Game.maps, "tavern")
		Game.state.weather = "sun"; Game.state.day = 3
		Game.state.time = 1110
		Game.sync_npcs()
		Game.change_map("tavern", Tavern.ENTRY.x, Tavern.ENTRY.y, "up", {"silent": true})
		Game.enemies.clear()
		await frames(30)
		await shot("tavern_in")
		# the whole room from four corners (stitched afterwards with the camera positions in tavern_cams.txt)
		var camf := FileAccess.open("/tmp/tavern_cams.txt", FileAccess.WRITE)
		Game.player.hidden_for_shot = true
		for ci in 4:
			Game.player.pos = Vector2((2 if ci % 2 == 0 else Tavern.W - 2) * 16, (2 if ci < 2 else Tavern.H - 2) * 16)
			main.world.view.snap_camera()
			await frames(10)
			await shot("tavern_c%d" % ci)
			camf.store_line("%d %f %f" % [ci, main.world.view.cam.position.x, main.world.view.cam.position.y])
		camf.close()
		Game.player.erase("hidden_for_shot")
		for spot in [[8, 9], [12, 6], [22, 11], [4, 5]]:
			Game.player.pos = Vector2(spot[0] * 16 + 8, spot[1] * 16 + 8)
			await frames(12)
			await shot("tavern_%d_%d" % [spot[0], spot[1]])
		Game.state.time = 1020
		Game.change_map("town", 20, 31, "up", {"silent": true})
		await frames(20)
		await shot("tavern_out")
		get_tree().quit()
		return
	if only == "sweep":         # Dec 12, 19:03: the LimeZu sweep, every swapped piece in a row, summer then winter
		main.ui.close_all()
		main.ui.visible = false
		Game.state.time = 720; Game.state.weather = "sun"
		Game.change_map("hollow", 23, 53, "down", {"silent": true})
		Game.enemies.clear()
		var hm: GameMap = Game.map
		var px: int = int(Game.player.pos.x / 16.0); var py: int = int(Game.player.pos.y / 16.0)
		for yy in range(py - 9, py + 7):
			for xx in range(px - 18, px + 19):
				if hm.in_bounds(xx, yy):
					hm.objects.erase(GameMap.k(xx, yy))
					if str(hm.tile_at(xx, yy)) != "grass": hm.set_tile(xx, yy, "grass")
		var rows := [
			[["tree", {"tk": 0}], ["tree", {"tk": 2}], ["tree", {"tk": 4}], ["pine", {"tk": 1}], ["pine", {"tk": 3}], ["dead_tree", {"wv": 0}], ["dead_tree", {"wv": 5}]],
			[["bush", {"v": 0}], ["bush", {"v": 1}], ["bush", {"v": 2}], ["bush", {"v": 3}], ["rock", {}], ["rock", {}], ["stump", {}], ["twig", {"wv": 0}], ["twig", {"wv": 4}], ["twig", {"wv": 9}]],
			[["barrel", {"v": 0}], ["barrel", {"v": 1}], ["barrel", {"v": 2}], ["traffic_cone", {"v": 0}], ["traffic_cone", {"v": 2}], ["tire_stack", {"v": 0}], ["tire_stack", {"v": 2}], ["trash_bags", {"v": 2}], ["suitcase", {}], ["chain_fence", {}], ["chain_fence", {}], ["chain_fence", {}]],
			[["loot_vault", {}], ["map_table", {}], ["armor_stand", {}], ["scarecrow_old", {}], ["well", {}], ["toppled_sign", {}], ["fest_target", {}]],
		]
		var ys := [py - 4, py - 1, py + 2, py + 5]
		for r in rows.size():
			var gap := 3 if r == 0 else 2
			var x0: int = px - int(rows[r].size() * gap / 2.0)
			for i in rows[r].size():
				var e: Array = rows[r][i]
				var ex: Dictionary = (e[1] as Dictionary).duplicate()
				var xx: int = x0 + i * gap
				if e[0] == "chain_fence": xx = x0 + (i - 9) + 9 * gap
				hm.add_obj(xx, ys[r], e[0], ex)
		Game.player.pos = Vector2(px * 16 + 8, (py + 1) * 16 + 8)
		for d in [31, 91]:
			Game.state.day = d
			await frames(30)
			await shot("sweep_%d" % d)
		get_tree().quit()
		return
	if only == "snowfall":         # Dec 12: the whimsical snow, three moments a little apart
		main.ui.close_all()
		Game.state.time = 1020
		Game.state.day = 100
		Game.state.weather = "snow"
		Game.change_map("town", 46, 62, "down", {"silent": true})
		Game.enemies.clear()
		await frames(120)
		for i in 3:
			await shot("snow_%d" % i)
			await frames(6)
		get_tree().quit()
		return
	if only == "weather":
		main.ui.close_all()
		Game.state.time = 720
		Game.change_map("town", 46, 62, "down", {"silent": true})
		Game.enemies.clear()
		for w in ["rain", "storm", "snow", "wind", "fog"]:
			Game.state.weather = w
			if w == "snow": Game.state.day = 100
			else: Game.state.day = 1
			await frames(90)
			await shot("wx_%s" % w)
		get_tree().quit()
		return
	if only == "dayone":
		main.ui.close_all()
		Game.state.weather = "sun"
		Game.state.time = 380
		Game.sync_npcs()
		Game.change_map("homestead", 40, 19, "right", {"silent": true})
		Game.enemies.clear()
		await frames(10)
		await shot("day1_00_gate")
		Game.state.time = 430
		Game.sync_npcs()
		for at in [[48, 30], [26, 36], [80, 32]]:
			Game.change_map("town", int(at[0]), int(at[1]), "down", {"silent": true})
			Game.enemies.clear()
			Townsfolk.refresh(Game.map)
			await frames(10)
			await shot("day1_%02d_town" % at[0])
		get_tree().quit()
		return
	if only == "water":
		main.ui.close_all()
		Game.state.time = 600; Game.state.weather = "sun"
		for id in ["residential", "industrial", "riverlands"]: Game.unlock_region(id, true)
		var n := 0
		for at in [["town", 40, 64], ["town", 80, 64], ["homestead", 40, 25], ["mountain", 8, 12], ["riverlands", 80, 36]]:
			Game.change_map(str(at[0]), int(at[1]), int(at[2]), "down", {"silent": true})
			Game.enemies.clear()
			await frames(8)
			await shot("water_%02d" % n)
			n += 1
		get_tree().quit()
		return
	if only == "dress":
		# up close: the square, a yard, a gate guard, the bridge
		main.ui.close_all()
		Game.state.time = 600; Game.state.weather = "sun"
		var n := 0
		for at in [[56, 33], [10, 37], [5, 38], [56, 7], [56, 61], [90, 37], [104, 39]]:
			Game.change_map("town", int(at[0]), int(at[1]), "down", {"silent": true})
			Game.enemies.clear()
			Townsfolk.refresh(Game.map)
			await frames(8)
			await shot("dress_%02d" % n)
			n += 1
		get_tree().quit()
		return
	if only == "townmap":
		# the whole town, stitched later from a grid of views (HUD hidden)
		main.ui.close_all()
		main.ui.visible = false
		Game.state.time = 720; Game.state.weather = "sun"
		var mid := "town"
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--map="): mid = a.substr(6)
		Game.change_map(mid, 10, 10, "down", {"silent": true})
		var m: GameMap = Game.map
		var gx := 0
		for cx in range(240, m.w * 16 + 240, 480):
			var gy := 0
			for cy in range(135, m.h * 16 + 135, 270):
				Game.player.pos = Vector2(cx, cy)
				Game.enemies.clear()
				await frames(6)
				await shot("tm_%02d_%02d" % [gx, gy])
				gy += 1
			gx += 1
		get_tree().quit()
		return
	if only == "wildlife":
		main.ui.close_all()
		Game.state.time = 700; Game.state.weather = "sun"
		Game.change_map("homestead", 30, 24, "down", {"silent": true})
		Game.enemies.clear()
		Wildlife.update(0.01)
		var pp: Vector2 = Game.player.pos
		Wildlife.critters = [
			{"kind": "flyer", "pos": pp + Vector2(-60, -40), "vel": Vector2(70, 0), "alt": 50.0, "t": 0.0, "frame": 0, "state": "fly", "face": 1},
			{"kind": "flyer", "pos": pp + Vector2(-90, -30), "vel": Vector2(70, 0), "alt": 56.0, "t": 0.07, "frame": 1, "state": "fly", "face": 1},
			{"kind": "pigeon", "pos": pp + Vector2(60, 20), "t": 0.0, "frame": 0, "state": "idle", "face": -1, "vel": Vector2.ZERO},
			{"kind": "crow", "pos": pp + Vector2(80, 30), "t": 0.0, "frame": 2, "state": "idle", "face": 1, "vel": Vector2.ZERO},
			{"kind": "rabbit", "pos": pp + Vector2(-50, 40), "t": 0.0, "frame": 0, "state": "idle", "face": 1, "vel": Vector2.ZERO},
			{"kind": "squirrel", "pos": pp + Vector2(30, 50), "tree": pp + Vector2(30, 50), "t": 0.0, "frame": 0, "state": "idle", "face": -1, "vel": Vector2.ZERO},
			{"kind": "rat", "pos": pp + Vector2(-20, 60), "t": 0.0, "frame": 1, "state": "idle", "face": 1, "vel": Vector2.ZERO},
			{"kind": "butterfly", "pos": pp + Vector2(40, -20), "home": pp + Vector2(40, -20), "alt": 10.0, "t": 0.0, "frame": 0, "state": "idle", "face": 1, "tint": Color("#f0d060")},
			{"kind": "butterfly", "pos": pp + Vector2(-30, -10), "home": pp + Vector2(-30, -10), "alt": 12.0, "t": 0.1, "frame": 1, "state": "idle", "face": 1, "tint": Color("#a0c0f0")}]
		main.set_process(false)
		await frames(4)
		await shot("95_wildlife")
		get_tree().quit()
		return
	if only == "folk":
		main.ui.close_all()
		Game.state.time = 700
		for spot in [["town", 26, 17], ["town", 40, 30], ["residential", 30, 22]]:
			Game.change_map(spot[0], MapScale.t(spot[0], spot[1], spot[2]).x, MapScale.t(spot[0], spot[1], spot[2]).y, "down", {"silent": true})
			Game.enemies.clear()
			Townsfolk.refresh(Game.map)
			# stand next to the first few townsfolk for the picture
			await frames(20)
			await shot("93_folk_%s_%d" % [spot[0], spot[1]])
		if not Townsfolk.folk.is_empty():
			Game.change_map("town", 26, 17, "down", {"silent": true})
			Townsfolk.refresh(Game.map)
			for f in Townsfolk.folk:
				Game.player.pos = f.pos + Vector2(0, 30)
				await frames(30)
				await shot("94_folk_%s" % f.role)
		get_tree().quit()
		return
	if only == "ranch":
		main.ui.close_all()
		for st in Game.maps.town.structures:
			if st.kind == "ranch":
				Game.change_map("town", int(st.door_x), int(st.door_y) + 3, "up", {"silent": true})
		Game.state.time = 700
		Game.enemies.clear()
		await frames(30)
		await shot("92_ranch")
		get_tree().quit()
		return
	if only == "mine":
		main.ui.close_all()
		for fl in [2, 7]:
			Game.change_map("mine", 0, 0, "down", {"silent": true, "floor": fl})
			Game.enemies.clear()
			Game.player.iframes = 999.0
			await frames(40)
			await shot("91_mine_%d" % fl)
		get_tree().quit()
		return
	if only == "animals":
		main.ui.close_all()
		var hm2: GameMap = Game.maps.homestead
		for xx in range(4, 34):
			for yy in range(10, 30):
				hm2.remove_obj(xx, yy)
				hm2.soil.erase(GameMap.k(xx, yy))
		Game.build_building("coop", Rect2i(6, 11, 6, 4))
		Game.build_building("barn", Rect2i(20, 10, 8, 5))
		hm2.add_obj(14, 19, "doghouse")
		var kinds := ["chicken", "chicken", "duck", "quail", "quail", "quail", "rabbit", "rabbit", "cow", "cow", "goat", "goat", "sheep", "sheep", "pig", "pig", "chicken", "cow", "sheep", "pig"]
		for i in kinds.size():
			Game.adopt_animal(kinds[i], "A%d" % i)
		for a in Game.state.animals:
			var ai: int = Game.state.animals.find(a)
			a.born = -10 if ai < 14 else int(Game.state.get("day", 1))
			a.color = ai % 2
		var fi := 0
		for fr in ["apple", "peach", "pear", "cherry", "plum", "walnut"]:
			hm2.add_obj(8 + fi * 3, 26, "fruit_tree", {"fruit": fr, "age": 40, "fruit_n": fi % 4})
			fi += 1
		hm2.add_obj(28, 26, "fruit_tree", {"fruit": "apple", "age": 2})
		hm2.add_obj(26, 20, "scarecrow")
		hm2.add_obj(28, 20, "water_trough")
		hm2.add_obj(29, 20, "feed_trough")
		hm2.add_obj(30, 20, "pressure_sprinkler")
		Game.get_building_rec("coop").door_open = true
		Game.get_building_rec("barn").door_open = true
		Game.state.time = 700; Game.state.weather = "sun"
		Game.sync_animals(true)
		Game.change_map("homestead", 17, 20, "up", {"silent": true})
		Game.sync_animals(true)
		await frames(240)
		await shot("90_animals")
		get_tree().quit()
		return
	if only == "hollow":
		# Dec 7: Cedar Hollow: the way in, the grove in summer and autumn, the camp, the bridge and meadow
		main.ui.close_all()
		Game.state.weather = "sun"
		Game.state.time = 640
		var spots := [["entry", 40, 6, Hollow.ENTRY_Y, 0], ["grove", 40, 20, 14, 0], ["grove_autumn", 70, 20, 14, 0], ["camp", 40, 68, 18, 0],
			["bridge", 40, 33, 34, 0], ["meadow", 40, 22, 50, 0], ["camp_winter", 100, 68, 18, 0], ["falls", 40, 70, 40, 0]]
		if OS.get_environment("HOLLOW_ONLY") != "": spots = spots.filter(func(sp): return sp[0] == OS.get_environment("HOLLOW_ONLY"))
		for sp in spots:
			Game.state.day = int(sp[1])
			Game.change_map("hollow", int(sp[2]), int(sp[3]), "down", {"silent": true})
			Game.enemies.clear()
			Game.player.pos = Vector2(int(sp[2]) * 16 + 8, int(sp[3]) * 16 + 12)
			main.world.view.snap_camera()
			await frames(30)
			await shot("hollow_%s" % sp[0])
		if OS.get_environment("HOLLOW_ONLY") != "": get_tree().quit()
		return
	if only == "decks":
		# Dec 8: buildings with a front deck: the deck, its steps and the door (env DECK_STAND=1 puts you on the deck)
		main.ui.close_all()
		Game.state.weather = "sun"
		Game.state.time = 640
		var done := {}
		for mid in Game.maps:
			for st in Game.maps[mid].structures:
				if not MapScale.DECKS.has(str(st.kind)) or done.has(str(st.kind)) or not st.has("warp"): continue
				done[str(st.kind)] = true
				Game.change_map(mid, int(st.door_x), int(st.door_y) + 3, "up", {"silent": true})
				Game.enemies.clear()
				var stand := Vector2i(int(st.door_x), int(st.door_y) + 1)      # on the deck, in front of the door
				if OS.get_environment("DECK_STAND") == "": stand = Vector2i(int(st.door_x) + 3, int(st.y) + int(st.h) + 2)
				Game.player.pos = Vector2(stand.x * 16 + 8, stand.y * 16 + 12)
				main.world.view.snap_camera()
				await frames(20)
				print("DECK ", st.get("id", st.kind), " x=", st.x, " y=", st.y, " w=", st.w, " h=", st.h, " door=", st.door_x, ",", st.door_y, " drop=", st.get("art_drop", 0))
				await shot("deck_%s" % st.kind)
		get_tree().quit()
		return
	if only == "minelights":
		# Dec 7: torches and lanterns on a lit floor; a pitch-dark floor with nothing, with a hard hat, with a flashlight
		main.ui.close_all()
		var lit := -1
		var dark := -1
		for fl in range(2, 60):
			var pd: bool = MineLights.pitch_dark(fl, int(Game.state.seed), int(Game.state.day))
			if pd and dark < 0: dark = fl
			if not pd and lit < 0 and fl >= 3 and fl % 10 != 0: lit = fl
		var pairs := [[lit, "lit"], [dark, "dark_nothing"], [dark, "dark_hardhat"], [dark, "dark_flashlight"]]
		if OS.get_environment("ML_ONLY") != "": pairs = pairs.filter(func(p): return p[1] == OS.get_environment("ML_ONLY"))
		for pair in pairs:
			Game.change_map("mine", 0, 0, "down", {"floor": int(pair[0]), "silent": true})
			Game.enemies.clear()
			Game.state.equip.erase("head")
			if pair[1] == "dark_hardhat": Game.state.equip["head"] = {"id": "hard_hat", "qty": 1}
			Game.gear_changed()
			if pair[1] == "dark_flashlight":
				Game.add_item("flashlight", 1)
				for i in Game.state.inventory.size():
					var st = Game.state.inventory[i]
					if st != null and st.id == "flashlight": Game.state.selected = i
			if pair[1] == "lit":
				# stand near a wall light
				var best := Vector2i(-1, -1)
				for k in Game.map.decor:
					if str(Game.map.decor[k]) in ["wall_torch", "wall_lantern"]:
						var p: PackedStringArray = str(k).split(",")
						best = Vector2i(int(p[0]), int(p[1])); break
				if best.x >= 0: Game.player.pos = Vector2(best.x * 16 + 8, (best.y + 3) * 16 + 12)
			main.world.view.snap_camera()
			await frames(30)
			await shot("mine_%s_%d" % [pair[1], int(pair[0])])
		return
	if only == "festgames":
		# Dec 12: Ada's range mid-round, and the lantern maze at night with its ghosts and a lit candle
		main.ui.close_all()
		Game.state.flags.tut_done = true
		Game.state.weather = "sun"
		Game.state.day = 53; Game.state.time = 600
		Festivals.setup(Game.maps)
		var t: GameMap = Game.maps.town
		var bench = null
		for kk in t.objects:
			if t.objects[kk].type == "fest_bench": bench = t.objects[kk]
		if bench != null:
			var gun := ""
			for wid in Data.weapons:
				if str(Data.weapons[wid].mode) == "shoot" and str(Data.weapons[wid].category) == "Firearm": gun = wid; break
			Game.change_map("town", int(bench.x), int(bench.y) + 1, "up", {"silent": true})
			Game.player.pos = Vector2(int(bench.x) * 16 + 8, (int(bench.y) - 1) * 16 + 8)
			Game.add_item(gun, 1, {"silent": true})
			for i in Game.inv().size():
				if Game.inv()[i] != null and Game.inv()[i].id == gun: Game.state.selected = i
			FestGames.use_bench()
			FestGames.rng.up = {1: 99.0, 3: 99.0}; FestGames.rng.kind = {1: "z", 3: "c"}; FestGames.rng.age = {1: 0.5, 3: 0.5}; FestGames.rng.next = 99.0
			Game.enemies.clear(); main.world.view.snap_camera()
			await frames(12)
			await shot("fg_range")
			FestGames.rng = {}
		Game.state.day = 85; Game.state.time = 1200
		Festivals.setup(Game.maps)
		var lay: Dictionary = FestGames.layout
		if not lay.is_empty():
			Game.change_map("hollow", lay.entry.x, lay.entry.y + 1, "up", {"silent": true})
			Game.enemies.clear(); main.world.view.snap_camera()
			await frames(12)
			await shot("fg_maze_door")
			FestGames.use_sign()
			Game.player.pos = FestGames._cell_px(Vector2i(int(lay.cw) / 2, int(lay.ch) / 2))
			var hm: GameMap = Game.maps.hollow
			for kk in hm.objects:
				if hm.objects[kk].type == "maze_candle": FestGames.use_candle(hm.objects[kk]); break
			main.world.view.snap_camera()
			for f in 30: await frames(2)
			await shot("fg_maze_inside")
		get_tree().quit()
		return
	if only == "fishspot":
		# Dec 12: bubbles and fish shadows on the water where the fish are biting
		main.ui.close_all()
		main.ui.visible = false
		Game.state.flags.tut_done = true
		Game.state.time = 720; Game.state.weather = "sun"
		for mid in ["town", "homestead", "riverlands"]:
			if mid == "riverlands": Game.unlock_region(mid, true)
			var mm: GameMap = Game.maps[mid]
			var sps: Array = FishSpots.spots(mm)
			for i in sps.size():
				Game.change_map(mid, sps[i].tile.x, sps[i].tile.y, "down", {"silent": true})
				Game.player.pos = Vector2(sps[i].tile.x * 16 + 8 - 64, sps[i].tile.y * 16 + 8)   # spot 4 tiles to your right
				Game.enemies.clear()
				main.world.view.snap_camera()
				for f in 3:
					await frames(9)
					await shot("fishspot_%s_%d_%d" % [mid, i, f])
		get_tree().quit()
		return
	if only == "softcut":
		# Dec 12: the reveal circle with its soft edge, behind three town buildings
		main.ui.close_all()
		Game.state.weather = "sun"
		Game.state.day = 40
		Game.state.time = 600
		Game.change_map("town", 26, 17, "down", {"silent": true})
		var n := 0
		for st in Game.map.structures:
			if n >= 3 or not st.has("warp") or int(st.h) < 4: continue
			Game.player.pos = Vector2((int(st.x) + int(st.w) / 2) * 16 + 8, (int(st.y) + 1) * 16 + 12)
			if main.world.box_blocked(Game.map, Game.player.pos, 5.0, 4.0): continue
			main.world.view.snap_camera()
			await frames(40)
			await shot("softcut_%d" % n)
			n += 1
	if only == "dec7c":
		# Dec 7 evening: kids at play, lawns and the ledger on the square, walking behind a house, a porch, a mine camp
		main.ui.close_all()
		Game.state.weather = "sun"
		Game.state.day = 40
		Game.state.time = 600
		Game.change_map("town", 26, 17, "down", {"silent": true})
		Townsfolk.refresh(Game.map)
		if not Townsfolk.groups.is_empty():
			var g: Dictionary = Townsfolk.groups[0]
			g.game = ""
			while str(g.game) != "ball":
				g.t = 0.0
				Townsfolk.update(0.05)
			for i in 40: Townsfolk.update(0.05)
			Game.player.pos = g.c + Vector2(0, 40)
			main.world.view.snap_camera()
			await frames(20)
			await shot("kids_ball")
		var led = null
		for k in Game.map.objects:
			if Game.map.objects[k].type == "town_ledger": led = Game.map.objects[k]
		if led != null:
			Game.player.pos = Vector2(int(led.x) * 16 + 8, (int(led.y) + 4) * 16 + 12)
			main.world.view.snap_camera()
			await frames(20)
			await shot("square_lawns")
		# behind a house, then on a porch
		for st in Game.map.structures:
			if st.get("porch", false) and st.has("warp"):
				Game.player.pos = Vector2((int(st.x) + int(st.w) / 2) * 16 + 8, (int(st.y) + 1) * 16 + 12)
				main.world.view.snap_camera()
				await frames(40)
				await shot("behind_house")
				Game.player.pos = Vector2(int(st.door_x) * 16 + 8, (int(st.door_y) + 1) * 16 + 12)
				Game.player.dir = "up"
				main.world.view.snap_camera()
				await frames(20)
				await shot("porch")
				break
		for fl in range(3, 80):
			Game.change_map("mine", 0, 0, "down", {"floor": fl, "silent": true})
			var crate = null
			for k in Game.map.objects:
				if Game.map.objects[k].type == "supply_crate" and Game.map.spawns.any(func(sp): return Data.enemies[str(sp.type)].get("human", false)):
					crate = Game.map.objects[k]
			if crate != null:
				Game.enemies = Game.enemies.filter(func(e): return Data.enemies[e.type].get("human", false))
				for e in Game.enemies: e.state = "asleep"
				Game.player.pos = Vector2(int(crate.x) * 16 + 40, (int(crate.y) + 7) * 16 + 12)
				main.world.view.snap_camera()
				await frames(30)
				await shot("mine_camp_%d" % fl)
				break
		return
	if only == "tallgrass":
		# Dec 7: tall grass on the Ridge, the Riverlands and the farm's edge, in summer and autumn; standing in it
		main.ui.close_all()
		Game.state.weather = "sun"
		for sd in [[40, "summer"]]:
			Game.state.day = sd[0]
			for mid in ["riverlands"]:
				Game.change_map(mid, 20, 20, "down", {"silent": true})
				Game.enemies.clear()
				Game.state.time = 720
				var best = null
				var best_n := -1
				var total := 0
				for k in Game.map.objects:
					var o: Dictionary = Game.map.objects[k]
					if o.type != "tall_grass": continue
					total += 1
					if int(o.x) < 16 or int(o.y) < 10 or int(o.x) > Game.map.w - 16 or int(o.y) > Game.map.h - 10: continue
					var nn := 0
					for dy in range(-2, 3):
						for dx in range(-2, 3):
							if TallGrass.is_grass(Game.map, int(o.x) + dx, int(o.y) + dy): nn += 1
					if nn > best_n: best_n = nn; best = o
				if best != null:
					Game.change_map(mid, int(best.x), int(best.y), "down", {"silent": true})
					Game.enemies.clear()
					Game.player.pos = Vector2(int(best.x) * 16 + 8, int(best.y) * 16 + 12)
					main.world.view.snap_camera()
					TallGrass.brush(Game.map, Game.player.pos)
					TallGrass.rustle["%d,%d" % [int(best.x) + 1, int(best.y)]] = 0.6
				print("TALLGRASS %s %s total=%d best_n=%d at %s" % [sd[1], mid, total, best_n, str(Vector2i(int(best.x), int(best.y))) if best != null else "-"])
				await frames(45)
				await shot("tg_%s_%s" % [sd[1], mid])
		# a waterfall pouring into a mine pool, and one on a cliff outside
		Game.state.day = 40
		for fl in range(5, 60):
			Game.change_map("mine", 0, 0, "down", {"floor": fl, "silent": true})
			var foam := Vector2i(-1, -1)
			for k in Game.map.tov:
				for pth in Game.map.tov[k]:
					if str(pth).begins_with("terrain/fall_foam_1"):
						var parts: PackedStringArray = str(k).split(",")
						foam = Vector2i(int(parts[0]), int(parts[1]))
			if foam.x >= 0:
				print("MINEFALL floor %d at %s" % [fl, str(foam)])
				Game.enemies.clear()
				Game.player.pos = Vector2(foam.x * 16 + 8, (foam.y + 3) * 16 + 12)
				Game.enemies.clear()
				Game.player.pos = Vector2(foam.x * 16 + 8, (foam.y + 3) * 16 + 12)
				main.world.view.snap_camera()
				await frames(45)
				await shot("minefall_%d" % fl)
				break
		for mid in ["homestead", "industrial"]:
			if not Game.maps.has(mid): continue
			var mm: GameMap = Game.maps[mid]
			for r in mm.rises:
				if int(r.get("fall", -1)) >= 0:
					print("CLIFFFALL %s at %d,%d" % [mid, int(r.fall), int(r.y) + int(r.h)])
					Game.change_map(mid, int(r.fall) + 1, int(r.y) + int(r.h) + 4, "down", {"silent": true})
					Game.enemies.clear()
					main.world.view.snap_camera()
					await frames(45)
					await shot("cliffall_%s" % mid)
					break
		return
	if only == "scenes":
		# daytime views of the farm, town, a district and the Riverlands, for colour checks
		main.ui.close_all()
		Game.state.weather = "sun"
		var tag := ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--tag="): tag = a.substr(6)
		for sd in [[1, "spring"], [29, "summer"]]:
			Game.state.day = sd[0]
			for spot in [["homestead", 30, 30], ["town", 26, 17], ["residential", 30, 22], ["riverlands", 30, 22]]:
				Game.change_map(spot[0], MapScale.t(spot[0], spot[1], spot[2]).x if spot[0] != "homestead" else spot[1], MapScale.t(spot[0], spot[1], spot[2]).y if spot[0] != "homestead" else spot[2], "down", {"silent": true})
				Game.state.time = 720
				Game.enemies.clear()
				if spot[0] == "homestead":
					var pp: Vector2 = Game.player.pos
					for yy in range(-5, -2):
						for xx in range(-4, 4):
							var kx := int(pp.x / 16) + xx; var ky := int(pp.y / 16) + yy
							Game.map.objects.erase(GameMap.k(kx, ky))
							Game.map.soil[GameMap.k(kx, ky)] = {"w": 1 if xx >= 0 else 0, "crop": null}
				await frames(30)
				await shot("sc_%s_%s%s" % [sd[1], spot[0], tag])
		# a car wreck next to the player, for size
		Game.state.day = 1
		Game.change_map("residential", MapScale.t("residential", 30, 22).x, MapScale.t("residential", 30, 22).y, "down", {"silent": true})
		Game.enemies.clear()
		var m: GameMap = Game.map
		var p: Vector2 = Game.player.pos
		var tx := int(p.x / 16) + 2; var ty := int(p.y / 16)
		for kk in m.objects.keys():
			var o: Dictionary = m.objects[kk]
			if abs(int(o.x) - tx) < 8 and abs(int(o.y) - ty) < 5: m.objects.erase(kk)
		var cw := {"type": "car_wreck", "x": tx, "y": ty, "v": 0, "w": 4, "h": 2}
		for kk2 in Data.obj_defs.get("car_wreck", {}): if kk2 in ["w", "h"]: cw[kk2] = Data.obj_defs.car_wreck[kk2]
		m.objects[GameMap.k(tx, ty)] = cw
		var bw := {"type": "bus_wreck", "x": tx + 6, "y": ty, "v": 0, "w": 7, "h": 3}
		for kk3 in Data.obj_defs.get("bus_wreck", {}): if kk3 in ["w", "h"]: bw[kk3] = Data.obj_defs.bus_wreck[kk3]
		m.objects[GameMap.k(tx + 4, ty)] = bw
		Game.state.time = 720
		await frames(30)
		await shot("sc_car_size%s" % tag)
		get_tree().quit()
		return
	if only == "people":
		main.ui.close_all()
		var outd := "/home/claude/packs_review/people/"
		DirAccess.make_dir_recursive_absolute(outd)
		for npc in Data.npcs:
			for d in ["down", "right", "up"]:
				Art.char_image(Data.npcs[npc].look, d, 0).save_png(outd + "npc_%s_%s.png" % [npc, d])
			Art.get_portrait(Data.npcs[npc].look).get_image().save_png(outd + "portrait_%s.png" % npc)
		for t in Data.enemies:
			if Data.enemies[t].get("nest", false): continue
			for k in 3:
				Art.char_image(Infected.make_look(t, Game.rng), "down", 0).save_png(outd + "enemy_%s_%d.png" % [t, k])
		Game.state.time = 640
		Game.state.weather = "sun"
		main.ui.flow = {"view": "create", "mode": "survivor", "slot": 1, "look": Data.default_look.duplicate(true), "name": "Dana"}
		Game.screen = "title"; main.ui.render_title(); await frames(4); await shot("63_creator")
		Game.screen = "game"; main.ui.close_all()
		Game.change_map("town", 26, 17, "up", {"silent": true})
		Game.state.time = 700; Game.sync_npcs()
		# line up every neighbour in the square for a group shot
		var i := 0
		for n in Game.npcs.values():
			n.pos = Game.player.pos + Vector2(-80 + i * 22, 30)
			n.dir = "down"
			i += 1
		await frames(6); await shot("64_neighbours")
		Game.change_map("residential", 30, 22, "down", {"silent": true})
		Game.enemies.clear()
		Game.player.iframes = 999.0
		var types := ["shambler", "lurcher", "runner", "brute", "spitter", "charred", "stalker", "riot", "soldier", "screamer", "crawler", "hazmat", "raider", "raider_gunner", "raider_captain"]
		for j in types.size():
			var e: Dictionary = main.world.spawn_enemy(types[j], 0, 0)
			e.pos = Game.player.pos + Vector2(-140 + (j % 8) * 40, -40 + (j / 8) * 56)
			e.state = "asleep"; e.dir = "down"
		await frames(6); await shot("65_infected_lineup")
		Game.enemies.clear()
		var bi := 0
		for b in ["boss_groundskeeper", "boss_undertaker", "boss_juggernaut", "boss_crash", "boss_inferno", "boss_briar_king", "boss_dutch", "boss_foreman"]:
			var e2: Dictionary = main.world.spawn_enemy(b, 0, 0)
			e2.pos = Game.player.pos + Vector2(-150 + bi * 42, 20)
			e2.state = "asleep"; e2.dir = "down"
			bi += 1
		await frames(6); await shot("66_bosses")
		get_tree().quit()
		return
	if only == "uiskin":
		main.ui.close_all()
		Game.state.time = 1000
		Game.state.weather = "sun"
		Game.sync_npcs()
		var hal := "hal"
		var ht: Vector2 = Game.npcs[hal].pos / 16.0
		Game.change_map(Game.npcs[hal].map, int(ht.x) - 2, int(ht.y), "right", {"silent": true})
		Game.sync_npcs()
		Game.enemies.clear()
		Game.emote(Game.npcs[hal], "heart", 30.0)
		var en: Dictionary = Game.world.spawn_enemy("shambler", int(ht.x) + 3, int(ht.y) + 2)
		en.state = "chase"
		Game.emote(en, "alarm", 30.0)
		Game.paused = false
		await frames(10)
		await shot("70_emotes")
		Game.enemies.clear()
		main.ui.dialogue(hal, ["Thanks! This is just what I needed."])
		await frames(4); await shot("71_dialogue")
		main.ui.close_all()
		main.ui.open("shop", {"shop": "general"}); await frames(4); await shot("72_shop")
		main.ui.close_all()
		main.ui.open("craft", {"station": "hand"}); await frames(4); await shot("73_craft")
		main.ui.close_all()
		main.ui.open_pause(); await frames(4); await shot("74_pause")
		get_tree().quit()
		return
	if only == "uiskin2":
		main.ui.close_all()
		Game.state.time = 1000
		Game.state.weather = "sun"
		Game.add_condition("bleed", true); Game.add_condition("fracture", true)
		var spt := MapScale.t("town", 26, 20)
		Game.change_map("town", spt.x, spt.y, "down", {"silent": true})
		Game.enemies.clear()
		var b: Dictionary = Game.world.spawn_enemy("boss_groundskeeper", spt.x + 4, spt.y + 3)
		b.hp = float(b.max_hp) * 0.6
		b.state = "chase"
		main.ui.toast("A storm is coming in tonight.", "", "warn")
		main.ui.toast("Sold 12 Potatoes for 240 gold", "potato", "gold")
		main.ui.toast("New discovery: Potato added to Collections", "potato")
		Game.paused = true
		await frames(10)
		await shot("75_hud_extras")
		Game.paused = false
		Game.enemies.clear()
		Game.add_item("potato", 3, {"silent": true}); Game.add_item("ruby", 1, {"silent": true})
		for t in ["map", "social", "collections", "calendar", "quests", "inventory", "skills", "crafting", "settings"]:
			main.ui.open("journal", {"tab": t}); await frames(4); await shot("76_tab_" + t)
			main.ui.close_all()
		main.ui.open("death", {"checkpoint": "Monday, Spring 1"}); await frames(4); await shot("77_death")
		get_tree().quit()
		return
	if only == "weapons":
		main.ui.close_all()
		Game.state.time = 1000
		Game.state.weather = "sun"
		var wp := ["assault_rifle", "pump_shotgun", "pistol_9mm", "crossbow", "recurve_bow", "smg_45", "machete", "baseball_bat", "fire_axe", "katana", "nail_bat", "sledgehammer",
			"revolver_357", "sniper_50", "double_barrel_shotgun", "kukri", "pitchfork", "hatchet", "thunderclap", "dead_mans_hand", "acid_etched_assault_rifle", "kitchen_knife", "scythe", "throwing_knives"]
		for i in wp.size():
			Game.state.inventory[i] = null
		for id in wp:
			Game.add_item(id, 1, {"silent": true})
		var spt := MapScale.t("town", 26, 20)
		Game.change_map("town", spt.x, spt.y, "right", {"silent": true})
		Game.enemies.clear()
		for i in 4:
			Game.state.selected = i
			Game.player.dir = ["right", "left", "down", "right"][i]
			await frames(6)
			await shot("80_held_%d" % i)
		main.ui.open("journal", {"tab": "inventory"}); await frames(4); await shot("81_weapons_inventory")
		get_tree().quit()
		return
	if only == "sa5":
		# Daniel's Selected Assets v5 on the farm: machines, turrets, the wind turbine, gates in fences
		main.ui.close_all()
		Game.state.time = 640
		Game.state.weather = "sun"
		Game.change_map("homestead", 24, 31, "down", {"silent": true})
		var m = Game.map
		for y in range(16, 46):
			for x in range(8, 58):
				m.objects.erase(GameMap.k(x, y))
				m.soil.erase(GameMap.k(x, y))
		var mach := ["ammo_bench", "anvil", "armory_bench", "brick_furnace", "butter_churn", "charcoal_kiln", "dehydrator", "grain_mill", "loom", "oil_press", "preserves_jar", "recycler", "seed_maker", "still", "tanning_rack"]
		for i in mach.size():
			m.objects[GameMap.k(10 + i, 22)] = {"type": mach[i], "x": 10 + i, "y": 22}
		var tur := ["nail_turret", "shotgun_turret", "crossbow_turret", "flame_turret", "sentry_turret", "arc_pylon"]
		for i in tur.size():
			m.objects[GameMap.k(10 + i * 2, 26)] = {"type": tur[i], "x": 10 + i * 2, "y": 26}
		m.objects[GameMap.k(26, 26)] = {"type": "wind_turbine", "x": 26, "y": 26}
		var rings := [["fence", "wood_gate"], ["stone_wall", "metal_gate"], ["reinforced_wall", "reinforced_wall"]]
		for ri in rings.size():
			var ox := 10 + ri * 6
			for xx in range(ox, ox + 5):
				for yy in [30, 34]:
					m.objects[GameMap.k(xx, yy)] = {"type": rings[ri][0], "x": xx, "y": yy}
			for yy in range(31, 34):
				m.objects[GameMap.k(ox, yy)] = {"type": rings[ri][0], "x": ox, "y": yy}
				m.objects[GameMap.k(ox + 4, yy)] = {"type": rings[ri][1] if yy == 32 else rings[ri][0], "x": ox + 4, "y": yy}
			m.objects[GameMap.k(ox + 2, 34)] = {"type": rings[ri][1], "x": ox + 2, "y": 34}
		Game.player.pos = Vector2(18 * 16 + 8, 28 * 16 + 8)
		await frames(6)
		await shot("sa5_farm")
		get_tree().quit()
		return
	if only == "lzswap":
		# Dec 12: the LimeZu crafting tables (placed by the real code), lone tires and the gates into locked areas
		main.ui.close_all()
		Game.state.flags.tut_done = true; Game.state.flags.erase("tut")
		Game.state.time = 640
		Game.state.weather = "sun"
		Game.change_map("homestead", 30, 30, "down", {"silent": true})
		var m = Game.map
		for y in range(16, 40):
			for x in range(8, 58):
				m.remove_obj(x, y)
				if m.soil.has(GameMap.k(x, y)): m.soil.erase(GameMap.k(x, y))
		var row := ["workbench", "armory_bench", "ammo_bench", "sewing_table", "loom", "cheese_press"]
		var x0 := 12
		for i in row.size():
			Game.add_item(row[i], 1)
			Game.player.dir = "up"
			Game.player.pos = Vector2(x0 * 16 + 8, 25 * 16 + 8)
			main.world.place_at(Vector2i(x0, 24), row[i])
			x0 += int(Data.obj_defs[row[i]].get("fw", 1)) + 1
		var row2 := ["brick_furnace", "charcoal_kiln", "smoker", "butter_churn", "ferment_barrel", "hay_bale", "tire_stack", "tire_stack", "tire_stack", "tire_stack"]
		x0 = 12
		for i in row2.size():
			Game.add_item(row2[i], 1) if Data.items.has(row2[i]) else null
			if Data.items.has(row2[i]) and Data.items[row2[i]].has("place"):
				Game.player.dir = "up"; Game.player.pos = Vector2(x0 * 16 + 8, 31 * 16 + 8)
				main.world.place_at(Vector2i(x0, 30), row2[i])
			else:
				m.add_obj(x0, 30, row2[i], {"v": i})
			x0 += int(Data.obj_defs.get(row2[i], {}).get("fw", 1)) + 1
		Game.player.pos = Vector2(26 * 16, 34 * 16)
		main.world.view.snap_camera()
		await frames(10)
		await shot("lz_benches")
		var pump = null
		for o in m.objects.values():
			if o is Dictionary and o.get("type", "") == "pump": pump = o
		if pump != null:
			Game.player.pos = Vector2(int(pump.x) * 16 + 8, (int(pump.y) + 2) * 16 + 8)
			main.world.view.snap_camera()
			await frames(6)
			await shot("lz_pump")
		main.ui.visible = false
		for gate in [["town", "residential"], ["town", "industrial"], ["town", "riverlands"], ["riverlands", "coast"]]:
			var gm = Game.maps[gate[0]]
			var at := Vector2i(-1, -1)
			for o in gm.objects.values():
				if o is Dictionary and o.get("type", "") == "district_gate" and str(o.get("region", "")) == gate[1]:
					at = Vector2i(int(o.x), int(o.y)); break
			if at.x < 0: continue
			var tiles := []
			for o in gm.objects.values():
				if o is Dictionary and o.get("type", "") == "district_gate" and str(o.get("region", "")) == gate[1]: tiles.append(Vector2i(int(o.x), int(o.y)))
			print("GATE ", gate, " ", tiles)
			Game.state.flags.erase("district_" + gate[1])
			Game.change_map(gate[0], at.x + 2, at.y + 2, "up", {"silent": true})
			Game.enemies.clear()
			var vert: bool = tiles.size() > 1 and tiles[0].x == tiles[1].x
			Game.player.pos = Vector2((at.x + (3 if gate[1] == "residential" else -3)) * 16 + 8, (at.y + tiles.size() / 2) * 16 + 8) if vert else Vector2((at.x + tiles.size() / 2) * 16 + 8, (at.y - 3) * 16 + 8)
			main.world.view.snap_camera()
			await frames(8)
			await shot("lz_gate_" + gate[1])
		var ridge = Game.maps.get("mountain")
		if ridge != null:
			Game.change_map("mountain", 15, 14, "up", {"silent": true})
			Game.enemies.clear()
			main.world.view.snap_camera()
			await frames(8)
			await shot("lz_ridge_tire")
		get_tree().quit()
		return
	if only == "objects":
		# a showroom of pack objects and fences on a cleared field
		main.ui.close_all()
		Game.state.time = 640
		Game.state.weather = "sun"
		Game.change_map("homestead", 30, 30, "down", {"silent": true})
		var m = Game.map
		for y in range(16, 46):
			for x in range(8, 58):
				m.objects.erase(GameMap.k(x, y))
		var row1 := ["generator", "battery_bank", "solar_panel", "floodlight", "landmine", "nail_mine", "campfire", "campfire_ring", "cookstove", "bee_house", "doghouse", "sleeping_bag", "bench", "ladder_up", "sign", "wood_sign", "notice_board", "crate", "loot_crate"]
		for i in row1.size():
			m.objects[GameMap.k(10 + i * 2, 19)] = {"type": row1[i], "x": 10 + i * 2, "y": 19}
		var row2 := ["tent", "field_tent", "medical_tent", "police_car", "boat", "log_pile"]
		for i in row2.size():
			m.objects[GameMap.k(10 + i * 4, 24)] = {"type": row2[i], "x": 10 + i * 4, "y": 24, "w": 2, "h": 1}
		m.objects[GameMap.k(36, 24)] = {"type": "fire_truck", "x": 36, "y": 24, "w": 3, "h": 1}
		m.objects[GameMap.k(42, 25)] = {"type": "heli_wreck", "x": 42, "y": 24, "w": 3, "h": 2}
		var row3 := ["fuel_pump", "sandbags", "barricade", "jersey_barrier", "fryer", "server_rack", "lab_bench", "cell_bars", "gravestone", "gravestone", "gravestone", "gravestone"]
		for i in row3.size():
			m.objects[GameMap.k(10 + i * 2, 29)] = {"type": row3[i], "x": 10 + i * 2, "y": 29, "v": i}
		# fences: a ring of each kind
		var kinds := ["fence", "electric_fence", "stone_wall", "sandbag_wall", "barbed_fence", "rail_fence"]
		for ki in kinds.size():
			var ox := 10 + ki * 7
			for xx in range(ox, ox + 5):
				for yy in [33, 37]:
					m.objects[GameMap.k(xx, yy)] = {"type": kinds[ki], "x": xx, "y": yy}
			for yy in range(34, 37):
				m.objects[GameMap.k(ox, yy)] = {"type": kinds[ki], "x": ox, "y": yy}
				m.objects[GameMap.k(ox + 4, yy)] = {"type": kinds[ki], "x": ox + 4, "y": yy}
			m.objects[GameMap.k(ox + 2, 40)] = {"type": kinds[ki], "x": ox + 2, "y": 40}
			m.objects[GameMap.k(ox + 2, 37)]["hp"] = 1
		for sp in [[25, 21], [25, 27], [16, 36], [40, 36]]:
			Game.player.pos = Vector2(sp[0] * 16 + 8, sp[1] * 16 + 8)
			main.world.view.snap_camera()
			await frames(8)
			await shot("88_objects_%d_%d" % [sp[0], sp[1]])
		get_tree().quit()
		return
	if only == "doors":
		# stand just below each building's door, then walk in
		main.ui.close_all()
		Game.state.time = 640
		Game.state.weather = "sun"
		var picks := {"town": ["ranch", "tavern", "store", "forge", "guild", "townhall", "clinic", "workshop", "archive"], "residential": ["d_diner", "d_police", "d_church", "d_school"], "industrial": ["d_firehouse", "d_bar", "d_warehouse"]}
		for id in ["residential", "industrial", "riverlands"]: Game.unlock_region(id, true)
		var n := 0
		for mid in picks:
			for st in Game.maps[mid].structures:
				if not picks[mid].has(st.kind) or not st.has("door_x"): continue
				Game.change_map(mid, int(st.door_x), int(st.y) + int(st.h) + 2, "up", {"silent": true})
				Game.enemies.clear()
				await frames(8)
				await shot("85_%02d_%s" % [n, st.kind])
				# walk up into the door
				var before: String = Game.map.id
				var said := ""
				for f in 90:
					Game.player.pos += Vector2(0, -1.0)
					main.world.step(1.0 / 60.0)
					await get_tree().process_frame
					if Game.map.id != before: break
					if main.ui.overlay_open():
						said = "message"
						break
				print("DOOR %s %s -> %s %s" % [mid, st.kind, Game.map.id, said])
				main.ui.close_all()
				n += 1
		get_tree().quit()
		return
	if only == "treeshift":
		# draws a dense stand of trees, steps one tile right, and checks the scene just slid over:
		# nothing in it may change apart from the shift (trees used to swap draw order)
		main.ui.close_all()
		Game.state.time = 1000
		Game.state.weather = "sun"
		var tmap := "riverlands"
		Game.unlock_region("riverlands", true)
		var m = Game.maps[tmap]
		var best := Vector2i(10, 10)
		var best_n := -1
		for y in range(10, m.h - 10):
			for x in range(18, m.w - 24):
				var n := 0
				for dy in range(-3, 4):
					for dx in range(-6, 7):
						var o = m.objects.get(GameMap.k(x + dx, y + dy))
						if o != null and o.type in ["tree", "tree2", "pine"]: n += 1
				if n > best_n: best_n = n; best = Vector2i(x, y)
		var diffs := []
		Game.change_map(tmap, best.x, best.y, "right", {"silent": true})
		Game.enemies.clear()
		await frames(180)     # let the map's colour grade settle
		for step in 8:
			Game.enemies.clear()
			main.world.view.snap_camera()
			await frames(4)
			await RenderingServer.frame_post_draw
			var cam0: Vector2 = main.world.view.cam.position
			var a: Image = get_viewport().get_texture().get_image()
			Game.player.pos += Vector2(16, 0)
			main.world.view.snap_camera()
			await frames(4)
			await RenderingServer.frame_post_draw
			var cam1: Vector2 = main.world.view.cam.position
			var b: Image = get_viewport().get_texture().get_image()
			var k: int = a.get_width() / 480
			var dx := int((cam1.x - cam0.x) * k)
			var bad := 0
			for y in range(270, a.get_height() - 220, 3):
				for x in range(10, a.get_width() - 10 - dx, 3):
					if abs(x - a.get_width() / 2) < 90 and abs(y - a.get_height() / 2) < 120: continue
					if a.get_pixel(x + dx, y) != b.get_pixel(x, y): bad += 1
			diffs.append(bad)
			if bad > 0 and not FileAccess.file_exists("/tmp/ts_a.png"):
				a.save_png("/tmp/ts_a.png"); b.save_png("/tmp/ts_b.png")
				print("TREESHIFT saved step ", step, " dx=", dx)
		print("TREESHIFT trees=%d at=%s changed pixels per step=%s" % [best_n, best, diffs])
		get_tree().quit()
		return
	if only == "packs":
		main.ui.close_all()
		Game.state.time = 640
		Game.state.weather = "sun"
		var dps: int = Balance.calendar.days_per_season
		var spots := [["town", 12, 20], ["town", 26, 17], ["town", 40, 24], ["homestead", 12, 14], ["residential", 40, 23], ["residential", 8, 31], ["residential", 20, 14], ["industrial", 44, 36], ["industrial", 22, 18], ["riverlands", 30, 14], ["riverlands", 10, 18], ["dry_creek", 25, 21], ["halvorsen", 30, 32]]
		for i in spots.size():
			var sp: Array = spots[i]
			var spt := MapScale.t(sp[0], sp[1], sp[2])
			Game.change_map(sp[0], spt.x, spt.y, "down", {"silent": true})
			Game.enemies.clear()
			await frames(10)
			await shot("60_%d_%s" % [i, sp[0]])
		for id in ["apple", "corn", "tomato", "potato", "pumpkin", "cheese", "egg", "fried_egg", "bread_loaf", "ruby", "emerald", "diamond", "iron_bar", "copper_bar", "gold_bar", "ammo_9mm", "buckshot", "ammo_556", "bandage", "med_kit", "canned_beans", "wood", "plank", "bone", "parsnip", "kale", "river_chub", "stone"]:
			Game.add_item(id, 3, {"silent": true})
		main.ui.open("journal", {"tab": "inventory"}); await frames(4); await shot("62_inventory")
		main.ui.close_all()
		for si in 4:
			Game.state.day = 1 + si * dps + 3
			Art._tex.clear(); Art._obj.clear(); Art._ovobj.clear()
			for sp in [["homestead", 12, 14], ["residential", 8, 22]]:
				var spt2 := MapScale.t(sp[0], sp[1], sp[2])
				Game.change_map(sp[0], spt2.x, spt2.y, "down", {"silent": true})
				Game.enemies.clear()
				await frames(10)
				await shot("61_%s_%s" % [Game.season(), sp[0]])
		get_tree().quit()
		return
	if only == "detail":
		main.ui.close_all()
		Game.state.time = 640
		Game.state.weather = "sun"
		for pass_on in [false, true]:
			Art.set_detail(pass_on)
			Game.change_map("town", 12, 20, "up", {"silent": true})
			Game.enemies.clear()
			await frames(10)
			await shot("40_town_" + ("detail" if pass_on else "before"))
			Game.change_map("homestead", 12, 14, "down", {"silent": true})
			Game.enemies.clear()
			await frames(10)
			await shot("41_farm_" + ("detail" if pass_on else "before"))
		get_tree().quit()
		return
	if only == "tackle":
		# Wren's shop with the new tackle, and a piece's details in the pack
		main.ui.close_all()
		Game.state.day = 2; Game.state.time = 600
		Game.state.money = 20000
		for id in ["fishing_rod_ironreel", "circle_hook", "spoon_lure"]: Game.add_item(id, 1, {"silent": true})
		Game.state.rig = ["spoon_lure"]
		Game.change_map("baitshack", 6, 7, "up", {"silent": true})
		await frames(10)
		main.ui.open("shop", {"shop": "baitshack"})
		await frames(4)
		await shot("61_wren_shop")
		var sc: ScrollContainer = null
		for n in main.ui.find_children("*", "ScrollContainer", true, false):
			if n.is_visible_in_tree(): sc = n; break
		if sc != null: sc.scroll_vertical = 2000
		await frames(4)
		await shot("61_wren_shop_end")
		main.ui.close_all()
		for i in Game.state.inventory.size():
			var st = Game.state.inventory[i]
			if st != null and st.id == "spoon_lure": Game.state.selected = i
		main.ui.open("journal", {"tab": "inventory", "sel": Game.state.selected})
		await frames(4)
		await shot("61_tackle_details")
		get_tree().quit()
		return
	if only == "coast":
		# Gull Point: the road in, the boardwalk, the beach, the pier, the lighthouse, the Wreckers, night
		main.ui.close_all()
		main.ui.visible = false
		Game.state.time = 720; Game.state.weather = "sun"
		Game.unlock_region("riverlands", true)
		Game.change_map("riverlands", 112, 40, "right", {"silent": true})
		Game.enemies.clear()
		await frames(20)
		await shot("coast_00_road_closed")
		Game.unlock_region("coast", true)
		Coast.daily_beach(Game.maps, Game.rng)
		var spots := [["01_arrive", 6, 15], ["02_boardwalk", 36, 31], ["03_beach", 40, 39], ["04_pier", 51, 50], ["05_pier_end", 50, 58],
			["06_harbor", 74, 36], ["07_lighthouse", 89, 44], ["08_wreckers", 10, 37]]
		for sp in spots:
			Game.change_map("coast", int(sp[1]), int(sp[2]), "down", {"silent": true})
			Game.enemies.clear()
			Game.player.pos = Vector2(int(sp[1]) * 16 + 8, int(sp[2]) * 16 + 14)
			main.world.view.snap_camera()
			await frames(30)
			await shot("coast_" + str(sp[0]))
		Game.state.time = 1290
		Game.change_map("coast", 40, 36, "down", {"silent": true})
		Game.enemies.clear()
		for k in 4:
			var dz: Dictionary = main.world.spawn_enemy("drowned", 32 + k * 5, Coast.shore_y(32 + k * 5) - 1)
			dz.state = "wander"; dz.wt = 99.0; dz.wander = Vector2.ZERO
		var wf: Dictionary = main.world.spawn_enemy("wrecker_flare", 30, 33)
		wf.state = "wander"; wf.wt = 99.0; wf.wander = Vector2.ZERO
		await frames(4)
		Game.paused = true
		await frames(20)
		await shot("coast_09_night")
		Game.paused = false
		get_tree().quit()
		return
	if only == "fonts":
		# Nov 30/Dec 1: the same screens in every text style (and slate theme, when THEMES is set)
		var themes: Array = OS.get_environment("THEMES").split(",") if OS.get_environment("THEMES") != "" else ["warm"]
		var styles: Array = OS.get_environment("STYLES").split(",") if OS.get_environment("STYLES") != "" else ["pixel", "pixelify", "clear"]
		Game.add_item("wood", 30, {"silent": true}); Game.add_item("stone", 12, {"silent": true})
		for th in themes:
			for stl in styles:
				Game.settings.text_style = stl
				Game.settings.ui_theme = th
				Game.settings.large_text = false
				Game.apply_settings()
				main.ui.close_all()
				main.ui.build_hud()
				Game.state.time = 700
				main.ui.open("journal", {"tab": "inventory"})
				await frames(6)
				await shot("font_%s_%s_inventory" % [th, stl])
				main.ui.open("shop", {"shop": "general"})
				await frames(6)
				await shot("font_%s_%s_shop" % [th, stl])
				main.ui.close_all()
				main.ui.say_as("Hal Brennan", Data.npcs.hal.look, "Morning. Seeds are in, and there's a fresh batch of nails if you're still fixing that fence of yours.")
				await frames(6)
				await shot("font_%s_%s_talk" % [th, stl])
				main.ui.close_all()
				main.ui.open("journal", {"tab": "settings"})
				await frames(6)
				await shot("font_%s_%s_settings" % [th, stl])
				var sc = main.ui._scroll_node(main.ui.root)
				if sc != null:
					sc.scroll_vertical = 100000
					await frames(4)
					await shot("font_%s_%s_settings_end" % [th, stl])
				for tb in ["social", "calendar", "quests"]:
					main.ui.open("journal", {"tab": tb})
					await frames(6)
					await shot("font_%s_%s_%s" % [th, stl, tb])
				main.ui.close_all()
				await frames(4)
				await shot("font_%s_%s_hud" % [th, stl])
		get_tree().quit()
		return
	if only == "detector":
		# Nov 30: the metal detector's signal over your head, then the flag it leaves on the spot
		main.ui.close_all()
		var dm: GameMap = Game.maps.homestead
		Game.change_map("homestead", 20, 30, "down", {"silent": true})
		for dx in range(-3, 6):
			for dy in range(-3, 4): dm.remove_obj(20 + dx, 30 + dy)
		Game.state.buried = {"homestead": {GameMap.k(23, 30): {"x": 23, "y": 30}}}
		Game.add_item("metal_detector", 1, {"silent": true})
		for i in Game.state.inventory.size():
			if Game.state.inventory[i] != null and Game.state.inventory[i].id == "metal_detector": Game.state.selected = i
		Game.enemies.clear(); main.world.view.snap_camera()
		await frames(10)
		await shot("det_signal")
		Game.player.pos = Vector2(22 * 16 + 8, 30 * 16 + 8)
		await frames(10)
		await shot("det_mark")
		get_tree().quit()
		return
	if only == "corefeel":
		# Nov 30: the two-row pack, a chest with Quick stack, crafting with x5 / All, and the dodge roll mid-dive
		main.ui.close_all()
		Game.state.time = 700
		Game.add_item("wood", 30, {"silent": true}); Game.add_item("stone", 12, {"silent": true}); Game.add_item("fiber", 8, {"silent": true})
		main.ui.open("journal", {"tab": "inventory"})
		await frames(6)
		await shot("cf_pack")
		var hm: GameMap = Game.maps.homestead
		var pt: Vector2i = Vector2i(Game.player.pos / 16.0)
		hm.remove_obj(pt.x + 1, pt.y)
		hm.add_obj(pt.x + 1, pt.y, "chest", {"items": [{"id": "wood", "qty": 20}, {"id": "stone", "qty": 40}]})
		var bx: Dictionary = hm.get_obj(pt.x + 1, pt.y)
		main.ui.open("chest", {"obj": bx, "title": "Chest"})
		await frames(6)
		await shot("cf_chest")
		main.ui.open("craft", {"station": "hand"})
		await frames(6)
		await shot("cf_craft")
		main.ui.close_all()
		main.ui.visible = true
		Game.change_map("homestead", 20, 30, "right", {"silent": true})
		for dx in range(-1, 6):
			for dy in range(-1, 5): hm.remove_obj(20 + dx, 30 + dy)
		Game.enemies.clear(); main.world.view.snap_camera()
		await frames(10)
		for d in [["right", Vector2(1, 0)], ["down", Vector2(0, 1)]]:
			Game.player.dir = d[0]; Game.player.roll_cd = 0.0; Game.state.energy = 100.0
			main.world.test_input = d[1]
			main.world.roll()
			await frames(1)
			main.world.test_input = Vector2.ZERO
			Game.paused = true            # hold it mid-roll for the picture
			Game.player.roll_t = Balance.movement.roll_sec * 0.5
			await shot("cf_roll_%s" % d[0])
			Game.paused = false
			await frames(30)
			Game.player.dir = "right"
		get_tree().quit()
		return
	if only == "invdrop":
		main.ui.close_all()
		Game.add_item("baseball_cap", 1, {"silent": true})
		Game.add_item("wood", 12, {"silent": true})
		var idx := -1
		for i in Game.state.inventory.size():
			if Game.state.inventory[i] != null and Game.state.inventory[i].id == "baseball_cap": idx = i
		main.ui.open("journal", {"tab": "inventory", "sel": idx})
		await frames(6)
		await shot("inv_hat")
		Game.equip_from(idx)
		main.ui.open("journal", {"tab": "inventory", "eq": "head"})
		await frames(6)
		await shot("inv_worn")
		get_tree().quit()
		return
	if only == "shopui":
		# the shop windows as they are, with a few things in the pack to sell
		main.ui.close_all()
		Game.state.time = 720
		Game.state.money = 1800
		Game.grow_pack(24)
		for id in ["parsnip", "egg", "copper_ore", "trout", "wood"]:
			Game.add_item(id, 6, {"silent": true})
		var views := [["general", {}], ["general", {"skey": "", "stab": "services"}], ["general", {"stab": "sell", "sslot": -1}], ["ranch", {"scat": "Animals"}], ["guild", {}], ["clinic", {}], ["baitshack", {}]]
		var n := 0
		for vw in views:
			var sid: String = vw[0]
			if not Data.shops.has(sid): continue
			main.ui.close_all()
			main.ui.open("shop", {"shop": sid})
			for k in vw[1]: main.ui.overlay[k] = vw[1][k]
			if vw[1].get("stab", "") == "sell":
				for i in Game.state.inventory.size():
					var st = Game.state.inventory[i]
					if st != null and Game.shop_buys_item(sid, st.id):
						main.ui.overlay.sslot = i
						main.ui.overlay.sqty = int(st.qty)
						break
			main.ui.render_overlay()
			await frames(6)
			await shot("shopui_%d_%s" % [n, sid])
			n += 1
		get_tree().quit()
		return
	if only == "shops":
		main.ui.close_all()
		Game.state.time = 720
		for rid in ["store", "ranch", "forge", "clinic", "workshop", "guild"]:
			Game.change_map(rid, 6, 8, "up", {"silent": true})
			Game.sync_npcs()
			Game.enemies.clear()
			await frames(10)
			await shot("51_shop_" + rid)
		get_tree().quit()
		return
	if only == "survival":
		main.ui.close_all()
		Game.state.time = 840; Game.state.weather = "sun"
		Game.change_map("town", 40, 40, "down", {"silent": true})
		var seen := {}
		for kk in Game.map.objects:
			var o: Dictionary = Game.map.objects[kk]
			if o.type in ["ration_stall", "range_target", "garden_bed", "watch_fire", "car_wreck"] and not seen.has(o.type):
				seen[o.type] = true
				Game.player.pos = Vector2(int(o.x) * 16 + 40, int(o.y) * 16 + 40)
				main.world.view.snap_camera()
				await frames(30)
				await shot("52_" + str(o.type))
		get_tree().quit()
		return
	if only == "curio":
		# the Curio Cabinet: the room half filled, the wall, Mabel's conversation, the shop and the donations
		main.ui.close_all()
		Game.state.day = 2; Game.state.time = 600
		Restoration.st().archive = {"given": [], "done": true, "ready": false}
		Restoration.apply_one(Game.maps, "archive")
		Relics.daily()
		var ids := Relics.ids()
		for i in 30: Restoration.museum()[ids[i]] = 1
		var wi := Relics.wall_items()
		for i in 7: Relics.wall()[wi[0][i]] = 1
		for i in 5: Relics.wall()[wi[1][i]] = 1
		for id in ["music_box", "gold_doubloon", "pewter_king", "ruby", "silver_bar", "heart_locket"]:
			Game.add_item(id, 1, {"silent": true})
		Townsfolk.map_id = ""
		Game.change_map("archive", 6, 7, "up", {"silent": true})
		main.ui.visible = false
		await frames(20)
		await shot("60_curio_room")
		main.ui.visible = true
		main.ui.open("curio_wall")
		await frames(4)
		await shot("60_curio_wall")
		main.ui.open("museum")
		await frames(4)
		await shot("60_curio_donate")
		main.ui.open("shop", {"shop": "curio"})
		await frames(4)
		await shot("60_curio_shop")
		main.ui.close_all()
		Talk.play("curio_mabel")
		await frames(40)
		await shot("60_curio_mabel")
		get_tree().quit()
		return
	if only == "terrain":
		# raised ground on each outdoor map: up to two views per map, centred on a rise's steps
		main.ui.close_all()
		main.ui.visible = false
		Game.state.weather = "sun"
		Game.state.time = 720
		for id in ["homestead", "town", "riverlands", "residential", "industrial", "mountain", "dry_creek", "halvorsen"]:
			var rs: Array = Game.state.get("terrain", {}).get(id, [])
			for i in mini(2, rs.size()):
				var r: Dictionary = rs[i]
				var sx := int(r.stairs); var sy := int(r.y) + int(r.h) + 3
				Game.change_map(id, sx, sy, "up", {"silent": true})
				Game.player.pos = Vector2(sx * 16 + 16, sy * 16 + 12)
				main.world.view.snap_camera()
				Game.enemies.clear()
				await frames(20)
				await shot("63_terrain_%s_%d" % [id, i])
		get_tree().quit()
		return
	if only == "boulder":
		# the boulder rises (Serene Village look): up to two per map, then one in winter
		main.ui.close_all()
		main.ui.visible = false
		Game.state.weather = "sun"
		Game.state.time = 720
		var last := {}
		for id in ["homestead", "riverlands", "mountain"]:
			var rs: Array = Game.state.get("terrain", {}).get(id, []).filter(func(q): return q.style == "boulder")
			print("BOULDER %s: %d" % [id, rs.size()])
			for i in mini(2, rs.size()):
				var r: Dictionary = rs[i]
				last = {"id": id, "r": r}
				var sx := int(r.stairs); var sy := int(r.y) + int(r.h) + 3
				Game.change_map(id, sx, sy, "up", {"silent": true})
				Game.player.pos = Vector2(sx * 16 + 16, sy * 16 + 12)
				main.world.view.snap_camera()
				Game.enemies.clear()
				await frames(20)
				await shot("66_boulder_%s_%d" % [id, i])
		if not last.is_empty():
			Game.state.day = 100
			var rw: Dictionary = last.r
			Game.change_map(last.id, int(rw.stairs), int(rw.y) + int(rw.h) + 3, "up", {"silent": true})
			Game.player.pos = Vector2(int(rw.stairs) * 16 + 16, (int(rw.y) + int(rw.h) + 3) * 16 + 12)
			main.world.view.snap_camera(); Game.enemies.clear()
			await frames(20)
			await shot("66_boulder_winter")
		get_tree().quit()
		return
	if only == "riverposts":
		# Dec 5: the raised banks on the town's south riverbank (Daniel: make them guard posts), each from below
		main.ui.close_all()
		main.ui.visible = false
		Game.state.weather = "sun"
		Game.state.time = int(OS.get_environment("RP_TIME")) if OS.get_environment("RP_TIME") != "" else 660
		for i in 8: main.world.step(0.25)
		var rs: Array = Game.state.get("terrain", {}).get("town", [])
		print("RIVERPOSTS %d banks: %s why=%s" % [rs.size(), str(rs.map(func(q): return [int(q.x), int(q.y), int(q.w), int(q.h), str(q.get("style", ""))])), str(Terrain.why)])
		for r in rs:
			var cx := int(r.x) + int(r.w) / 2
			var sy := int(r.y) + int(r.h) + 3
			Game.change_map("town", cx, sy, "up", {"silent": true})
			Game.player.pos = Vector2(cx * 16 + 8, sy * 16 + 40)
			main.world.view.snap_camera()
			Game.enemies.clear()
			await frames(30)
			await shot("riverpost_%d_%s" % [int(r.x), str(RiverPosts.layout_of(r).kind)])
		get_tree().quit()
		return
	if only == "spinclip":
		# Dec 13: frames for a clip of the farm windmill and the Ridge turbines turning (stitch with ffmpeg)
		main.ui.close_all()
		main.ui.visible = false
		Game.state.flags.tut_done = true
		Game.state.weather = "sun"; Game.state.day = 40; Game.state.time = 720
		Winter.setup(Game.maps)
		Game.change_map("homestead", 30, 24, "down", {"silent": true})
		Game.enemies.clear()
		for y in range(18, 24):
			for x in range(33, 38): Game.map.remove_obj(x, y)
		Game.map.add_obj(35, 23, "wind_turbine")
		Game.player.pos = Vector2(31 * 16 + 8, 22 * 16 + 8)
		main.world.view.snap_camera()
		await frames(10)
		Engine.time_scale = 0.17      # a rendered frame here takes about 0.6 s; this makes each shot about 0.1 s of game time
		for i in 32:
			await frames(1)
			print("SPIN t=%d spin=%.2f" % [Time.get_ticks_msec(), main.world.view._spin])
			await shot("spin_farm_%02d" % i)
		Game.change_map("mountain", 10, 22, "down", {"silent": true})
		Game.enemies.clear()
		Game.player.pos = Vector2(10 * 16 + 8, 22 * 16 + 8)
		main.world.view.snap_camera()
		await frames(10)
		for i in 32:
			await frames(1)
			await shot("spin_ridge_%02d" % i)
	if only == "prints":
		# Dec 13: footprints: the same spot before and after a walk, in snow, mud and sand
		main.ui.close_all()
		main.ui.visible = false
		Game.state.flags.tut_done = true
		Game.enemies.clear()
		var spots := [["snow", "homestead", 95, "sun", Vector2i(30, 25)], ["mud", "homestead", 40, "rain", Vector2i(10, 19)], ["sand", "coast", 40, "sun", Vector2i(30, 38)]]
		for sp in spots:
			Game.state.day = sp[2]; Game.state.weather = sp[3]; Game.state.time = 720
			Climate.freeze(Game.maps); Winter.setup(Game.maps)
			Game.change_map(sp[1], sp[4].x, sp[4].y, "right", {"silent": true})
			Prints.clear()
			Game.player.pos = Vector2(sp[4].x * 16 + 8, sp[4].y * 16 + 8)
			Game.player.dir = "right"
			main.world.view.snap_camera()
			await frames(6)
			await shot("prints_%s_before" % sp[0])
			for i in 14:
				Game.player.pos.x += 10.0
				main.world._footstep()
			Game.player.pos.x -= 70.0
			main.world.view.snap_camera()
			await frames(6)
			await shot("prints_%s_after" % sp[0])
	if only == "highlands":
		# Dec 13: Frostback Highlands at game scale, summer and winter: the way in, a terrace, the tarn, the lookout
		main.ui.close_all()
		main.ui.visible = false
		Game.state.flags.tut_done = true
		var spots := [["entry", 11, 106], ["shelfA", 40, 70], ["ranger", 80, 74], ["hillside", 30, 47], ["lodge", 80, 24], ["summit", 30, 11], ["outpost_gate", 81, 20], ["outpost_in", 81, 12]]
		var fi := 0
		for q in Game.state.terrain.get("highlands", []):      # Dec 13: each waterfall seen from the pool and from the lip
			if int(q.get("fall", -1)) < 0: continue
			fi += 1
			var fy1 := int(q.y) + int(q.h) - 1
			spots.append(["fall%d_pool" % fi, int(q.fall) + 1, fy1 + 12])
			spots.append(["fall%d_lip" % fi, int(q.fall) + 1, fy1 - 4])
		for sd in [["summer", 40], ["winter", 100]]:
			Game.state.day = sd[1]; Game.state.weather = "sun"; Game.state.time = 720
			Climate.freeze(Game.maps); Winter.setup(Game.maps)
			for sp in spots:
				if sp[1] < 0: Game.change_map("mountain", 6, 8, "up", {"silent": true}); Game.player.pos = Vector2(6 * 16 + 8, 8 * 16)
				else:
					Game.change_map("highlands", sp[1], sp[2], "up", {"silent": true})
					Game.player.pos = Vector2(sp[1] * 16 + 8, sp[2] * 16 + 8)
				Game.enemies.clear()
				main.world.view.snap_camera()
				await frames(8)
				await shot("hl_%s_%s" % [sp[0], sd[0]])
	if only == "winterfx":
		# Dec 13: winter: the frozen farm pond, icicles and snow caps, the town square's tree and lights, the northern
		# lights over the ridge, a sled and a snowball
		main.ui.close_all()
		main.ui.visible = false
		Game.state.flags.tut_done = true
		Game.state.weather = "sun"; Game.state.day = 95; Game.state.time = 720
		Climate.freeze(Game.maps); Winter.setup(Game.maps)
		Game.change_map("homestead", 40, 28, "down", {"silent": true})
		Game.enemies.clear()
		Game.player.pos = Vector2(40 * 16 + 8, 28 * 16 + 8)
		main.world.view.snap_camera()
		await frames(10)
		await shot("winter_pond")
		Game.player.pos = Vector2(12 * 16 + 8, 11 * 16 + 8)
		Game.player.sled = {"vel": Vector2(0, 120), "map": "homestead"}
		main.world.view.snap_camera()
		await frames(3)
		Game.projectiles.append({"pos": Game.player.pos + Vector2(40, -20), "vel": Vector2(200, 0), "life": 5.0, "owner": "player", "snowball": true, "dmg": 0.0, "kind": "snowball"})
		await frames(2)
		await shot("winter_farm_sled")
		Game.player.erase("sled")
		Game.change_map("town", 5, 5, "down", {"silent": true})
		var fc := Vector2i(40, 40)
		for kk in Game.map.objects:
			if Game.map.objects[kk].type == "holiday_tree": fc = Vector2i(int(Game.map.objects[kk].x) + 1, int(Game.map.objects[kk].y) + 3)
		Game.enemies.clear()
		Game.player.pos = Vector2(fc.x * 16 + 8, fc.y * 16 + 8)
		main.world.view.snap_camera()
		await frames(10)
		await shot("winter_town_day")
		Game.state.time = 1290
		await frames(10)
		await shot("winter_town_night")
		var dd := 91
		for d2 in range(91, 121):
			Game.state.day = d2; Game.state.time = 1350
			if Winter.aurora_night(Game.maps.mountain) > 0.5: dd = d2; break
		Game.state.day = dd; Game.state.time = 1350
		Game.change_map("mountain", 20, 20, "down", {"silent": true})
		Game.enemies.clear()
		main.world.view.snap_camera()
		await frames(10)
		await shot("winter_aurora")
		Game.state.time = 720
		Game.player.pos = Vector2(10 * 16 + 8, 22 * 16 + 8)
		main.world.view.snap_camera()
		await frames(10)
		await shot("winter_ridge_turbines")
		Game.state.day = 40
		Climate.freeze(Game.maps); Winter.setup(Game.maps)
		await frames(10)
		await shot("summer_ridge_turbines")
		Game.state.day = 95
		Climate.freeze(Game.maps); Winter.setup(Game.maps)
		Game.change_map("house", 2, 4, "down", {"silent": true})
		Game.state.time = 1100
		await frames(10)
		await shot("winter_house")
		get_tree().quit()
		return
	if only == "yard":
		# Dec 13: Jo's work yard at each tier (benches set in the bays for the third), then in winter and at night
		main.ui.close_all()
		main.ui.visible = false
		Game.state.flags.tut_done = true
		Game.state.time = 720; Game.state.weather = "sun"; Game.state.day = 12
		Game.state.flags.yard = true
		var hm: GameMap = Game.maps.homestead
		Game.change_map("homestead", 20, 12, "down", {"silent": true})
		for lv in [0, 2, 3]:
			Game.set_house_level(lv)
			if lv == 3:
				for b in [[15, 10, "workbench"], [20, 10, "armory_bench"], [15, 14, "ammo_bench"], [20, 14, "sewing_table"], [24, 14, "brick_furnace"]]:
					var fp: Array = Catalog.FOOTPRINT.get(b[2], [1, 1])
					hm.add_obj(b[0], b[1], b[2], {"w": fp[0], "h": fp[1]})
			Game.enemies.clear()
			Game.player.pos = Vector2(20 * 16 + 8, 13 * 16 + 8)
			main.world.view.snap_camera()
			await frames(10)
			await shot("yard_tier%d" % Yard.tier())
		Game.state.day = 95
		await frames(10)
		await shot("yard_winter")
		Game.state.day = 40; Game.state.time = 1290
		await frames(10)
		await shot("yard_night")
		get_tree().quit()
		return
	if only == "wholemap":
		# Dec 13: the whole of one map (env TOUR_MAP, TOUR_DAY, TOUR_TIME, TOUR_HOUSE house level), player hidden;
		# camera positions go to /tmp/wholemap_cams.txt for stitching with tools/stitch.py
		main.ui.close_all()
		main.ui.visible = false
		Game.state.flags.tut_done = true
		Game.state.time = int(OS.get_environment("TOUR_TIME")) if OS.get_environment("TOUR_TIME") != "" else 720
		Game.state.weather = OS.get_environment("TOUR_WEATHER") if OS.get_environment("TOUR_WEATHER") != "" else "sun"
		if OS.get_environment("TOUR_DAY") != "": Game.state.day = int(OS.get_environment("TOUR_DAY"))
		if OS.get_environment("TOUR_HOUSE") != "":
			Game.set_house_level(int(OS.get_environment("TOUR_HOUSE")))
		if OS.get_environment("TOUR_FLAGS") != "":
			for f in OS.get_environment("TOUR_FLAGS").split(","): Game.state.flags[f] = true
		var mid := OS.get_environment("TOUR_MAP") if OS.get_environment("TOUR_MAP") != "" else "homestead"
		if mid in ["residential", "industrial", "riverlands", "coast"]: Game.unlock_region(mid, true)
		Game.change_map(mid, 5, 5, "down", {"silent": true})
		var mm: GameMap = Game.map
		var vs: Vector2 = main.world.view.view_size()
		var camf := FileAccess.open("/tmp/wholemap_cams.txt", FileAccess.WRITE)
		camf.store_line("%d %d %d %d" % [mm.w, mm.h, int(vs.x), int(vs.y)])
		Game.player.hidden_for_shot = true
		var n := 0
		var yy := 0.0
		while true:
			var xx := 0.0
			while true:
				Game.enemies.clear()
				Game.player.pos = Vector2(xx + vs.x / 2.0, yy + vs.y / 2.0 + 16)
				main.world.view.snap_camera()
				await frames(6)
				if Game.map.id != mid:
					Game.change_map(mid, 5, 5, "down", {"silent": true})
					Game.player.hidden_for_shot = true
					continue
				await shot("wm_%03d" % n)
				camf.store_line("%d %f %f" % [n, main.world.view.cam.position.x, main.world.view.cam.position.y])
				n += 1
				if xx + vs.x >= mm.w * 16: break
				xx += vs.x - 8
			if yy + vs.y >= mm.h * 16: break
			yy += vs.y - 8
		camf.close()
		get_tree().quit()
		return
	if only == "tour":
		# Dec 12: a grid of views over one map (env TOUR_MAP, default town); TOUR_ONE=x,y for a single view
		main.ui.close_all()
		main.ui.visible = false
		Game.state.flags.tut_done = true
		Game.state.time = 720; Game.state.weather = "sun"
		if OS.get_environment("TOUR_DAY") != "": Game.state.day = int(OS.get_environment("TOUR_DAY"))   # 1 spring, 31 summer, 61 autumn, 91 winter
		var mid := OS.get_environment("TOUR_MAP") if OS.get_environment("TOUR_MAP") != "" else "town"
		if mid in ["residential", "industrial", "riverlands", "coast"]: Game.unlock_region(mid, true)
		Game.change_map(mid, 5, 5, "down", {"silent": true})
		var mm: GameMap = Game.map
		print("TOUR %s %dx%d" % [mid, mm.w, mm.h])
		var spots := []
		if OS.get_environment("TOUR_ONE") != "":
			var p: PackedStringArray = OS.get_environment("TOUR_ONE").split(",")
			spots.append(Vector2i(int(p[0]), int(p[1])))
		else:
			for gy in range(8, mm.h, 16):
				for gx in range(14, mm.w, 28): spots.append(Vector2i(gx, gy))
		for sp in spots:
			Game.enemies.clear()
			Game.player.pos = Vector2(sp.x * 16 + 8, sp.y * 16 + 8)
			main.world.view.snap_camera()
			await frames(8)
			if Game.map.id != mid:      # walked onto a door: back out and skip it
				Game.change_map(mid, 5, 5, "down", {"silent": true})
				continue
			await shot("tour_%s_%03d_%03d" % [mid, sp.y, sp.x])
		get_tree().quit()
		return
	if only == "dec12b":
		# Dec 12 10:04: the town camper, car wrecks of every kind, the scrapyard, Gull Point's rocks, buoys and plants,
		# and the new rounded shorelines (town river, Riverlands lake)
		main.ui.close_all()
		main.ui.visible = false
		Game.state.flags.tut_done = true
		Game.state.time = 720; Game.state.weather = "sun"
		for reg in ["residential", "industrial", "riverlands", "coast"]: Game.unlock_region(reg, true)
		var go := func(mid: String, x: int, y: int, name: String) -> void:
			Game.change_map(mid, x, y, "down", {"silent": true})
			Game.enemies.clear()
			Game.player.pos = Vector2(x * 16 + 8, y * 16 + 14)
			main.world.view.snap_camera()
		# the camper in town
		var vw = null
		for o in Game.maps.town.objects.values():
			if o is Dictionary and o.get("type", "") == "van_wreck": vw = o
		if vw != null:
			print("CAMPER at %d,%d v=%d" % [int(vw.x), int(vw.y), int(vw.get("v", 0))])
			go.call("town", int(vw.x) + 2, int(vw.y) + 3, "")
			await frames(20)
			await shot("d12_camper")
		# a row of every roadside wreck, laid out on the farm for a look
		Game.change_map("homestead", 30, 30, "down", {"silent": true})
		var hm: GameMap = Game.maps.homestead
		for y in range(16, 34):
			for x in range(14, 56):
				var o = hm.get_obj(x, y)
				if o != null: hm.remove_obj(int(o.x), int(o.y))
		var i := 0
		for wv in Art.WRECKS + [13, 14, 15, 16]:
			hm.add_obj(15 + (i % 8) * 5, 19 + (i / 8) * 5, "car_wreck", {"w": 4, "h": 2, "wv": wv})
			i += 1
		go.call("homestead", 34, 25, "")
		await frames(20)
		await shot("d12_wrecks")
		# the scrapyard and a residential street
		go.call("industrial", 42, 50, "")
		await frames(20)
		await shot("d12_scrapyard")
		go.call("residential", 40, 46, "")
		await frames(20)
		await shot("d12_street")
		# Gull Point
		for sp in [["beach", 30, 40], ["pier", 51, 50], ["point", 86, 50], ["west", 14, 44]]:
			go.call("coast", int(sp[1]), int(sp[2]), "")
			await frames(30)
			await shot("d12_coast_" + str(sp[0]))
		# shorelines
		for sp in [["town_river", "town", 60, 66], ["riverlands_lake", "riverlands", 70, 50], ["hollow", "hollow", 40, 36]]:
			go.call(str(sp[1]), int(sp[2]), int(sp[3]), "")
			await frames(20)
			await shot("d12_shore_" + str(sp[0]))
		Game.state.day = 100
		go.call("hollow", 40, 36, "")
		await frames(20)
		await shot("d12_shore_winter")
		get_tree().quit()
		return
	if only == "falls":
		# Dec 12 (Daniel: waterfalls need "common sense": real water above feeding them, real water below): every fall
		main.ui.close_all()
		main.ui.visible = false
		Game.state.flags.tut_done = true
		Game.state.weather = "sun"
		Game.state.time = 720
		for id in ["homestead", "town", "riverlands", "residential", "industrial", "mountain", "dry_creek", "halvorsen", "hollow", "coast", "riverside"]:
			if not Game.maps.has(id):
				Game.change_map(id, 5, 5, "down", {"silent": true})
			var mm: GameMap = Game.maps.get(id)
			if mm == null: continue
			for r in mm.rises:
				if int(r.get("fall", -1)) < 0: continue
				var fx := int(r.fall) + 1
				var fy := int(r.y) + int(r.h)
				print("FALL %s x=%d foot=%d rise=%s pond=%s into=%s" % [id, fx, fy, str([r.x, r.y, r.w, r.h]), str(r.get("pond", false)), str(r.get("into", false))])
				var row := []
				for x in range(fx - 4, fx + 6):
					var o = mm.get_obj(x, fy - 2)
					row.append("%s/%s/%s" % [mm.tile_at(x, fy - 2), o.type if o != null else "-", mm.is_clear(x, fy - 2)])
				print("  row above: stairs=%s %s" % [r.stairs, str(row)])
				Game.change_map(id, fx, fy + 2, "down", {"silent": true})
				Game.player.pos = Vector2(fx * 16 + 8, (fy + 2) * 16 + 8)
				Game.enemies.clear()
				main.world.view.snap_camera()
				await frames(20)
				await shot("fall_%s_%d_%d" % [id, fx, fy])
		var got := 0
		for fl in range(5, 80):
			if got >= 2: break
			Game.change_map("mine", 0, 0, "down", {"floor": fl, "silent": true})
			var foam := Vector2i(-1, -1)
			for k in Game.map.tov:
				for pth in Game.map.tov[k]:
					if str(pth).begins_with("terrain/fall_foam_1"):
						var parts: PackedStringArray = str(k).split(",")
						foam = Vector2i(int(parts[0]), int(parts[1]))
			if foam.x < 0: continue
			got += 1
			print("MINEFALL floor %d at %s" % [fl, str(foam)])
			Game.enemies.clear()
			Game.player.pos = Vector2(foam.x * 16 + 8, (foam.y + 4) * 16 + 12)
			main.world.view.snap_camera()
			await frames(30)
			await shot("fall_mine_%d" % fl)
		get_tree().quit()
		return
	if only == "terrain2":
		# second terrain pass: town's banks, every waterfall, trails, and one cliff in winter
		main.ui.close_all()
		main.ui.visible = false
		Game.state.weather = "sun"
		Game.state.time = 720
		var n := 0
		for id in ["town", "homestead", "riverlands", "residential", "industrial", "mountain", "dry_creek", "halvorsen"]:
			var rs: Array = Game.state.get("terrain", {}).get(id, [])
			print("TERRAIN %s: %d rises, falls %s, ways %s" % [id, rs.size(), str(rs.map(func(q): return int(q.get("fall", -1)))), str(rs.map(func(q): return str(q.get("way", "")))) ])
			for r in rs:
				var show: bool = id == "town" or int(r.get("fall", -1)) >= 0 or (str(r.get("way", "")) == "trail" and n < 6)
				if not show: continue
				n += 1
				var sx := int(r.stairs) if int(r.get("fall", -1)) < 0 else int(r.fall) + 1
				var sy := int(r.y) + int(r.h) + 4
				Game.change_map(id, sx, sy, "up", {"silent": true})
				Game.player.pos = Vector2(sx * 16 + 8, sy * 16 + 12)
				main.world.view.snap_camera()
				Game.enemies.clear()
				await frames(20)
				await shot("65_terrain2_%s_%d_%d" % [id, int(r.x), int(r.y)])
		# winter on the farm's first cliff
		var hs: Array = Game.state.get("terrain", {}).get("homestead", [])
		if not hs.is_empty():
			Game.state.day = 100; Game.state.weather = "sun"
			var r0: Dictionary = hs[0]
			Game.change_map("homestead", int(r0.stairs), int(r0.y) + int(r0.h) + 4, "up", {"silent": true})
			Game.player.pos = Vector2(int(r0.stairs) * 16 + 8, (int(r0.y) + int(r0.h) + 4) * 16 + 12)
			main.world.view.snap_camera(); Game.enemies.clear()
			await frames(20)
			await shot("65_terrain2_winter")
		get_tree().quit()
		return
	if only == "festivals2":
		# the six later festivals on the square: [day, time, name]
		main.ui.close_all()
		main.ui.visible = false
		for fd in [[39, 700, "fishing"], [53, 700, "trials"], [72, 700, "showcase"], [85, 1260, "hollow"], [98, 1150, "frostlight"], [112, 1000, "hearth"]]:
			Game.state.day = int(fd[0]); Game.state.time = int(fd[1])
			Game.state.weather = "snow" if int(fd[0]) > 90 else "sun"
			Festivals.setup(Game.maps)
			Townsfolk.map_id = ""
			Game.sync_npcs()
			var c: Vector2i = Festivals.center
			Game.change_map("town", c.x, c.y + 5, "up", {"silent": true})
			Game.sync_npcs()
			Game.enemies.clear()
			if fd[2] == "hollow":
				for kk in Game.map.objects:
					if Game.map.objects[kk].type == "whack_hole":
						Festivals.whack(Game.map.objects[kk])
						break
				Festivals.game.up = {0: 0.8, 4: 0.8, 7: 0.8}
			await frames(30)
			await shot("62_fest_%s" % fd[2])
			Festivals.game = {}
		get_tree().quit()
		return
	if only == "festival":
		main.ui.close_all()
		main.ui.visible = false
		Game.state.weather = "sun"
		Game.state.day = 10; Game.state.time = 660
		Festivals.setup(Game.maps)
		Game.sync_npcs()
		var c: Vector2i = Festivals.center
		Game.change_map("town", c.x, c.y + 4, "up", {"silent": true})
		Game.sync_npcs()
		await frames(40)
		await shot("53_seed_fair")
		Game.state.day = 24; Game.state.time = 1250
		Festivals.setup(Game.maps)
		Townsfolk.map_id = ""
		Game.sync_npcs()
		c = Festivals.center
		Game.change_map("town", c.x, c.y + 4, "up", {"silent": true})
		Game.sync_npcs()
		await frames(30)
		await shot("53_lantern_square")
		var bank := Festivals._bank(Game.map, c.x)
		Game.player.pos = Vector2(bank.x * 16 + 8, bank.y * 16 - 40)
		main.world.view.snap_camera()
		for i in 600:
			Festivals.update(1.0 / 30.0)
		await frames(10)
		await shot("53_lanterns")
		get_tree().quit()
		return
	if only == "maptab":
		Game.state.day = 10
		Festivals.setup(Game.maps)
		Game.unlock_region("residential", true)
		Game.change_map("town", 60, 40, "down", {"silent": true})
		main.ui.open("journal", {"tab": "map"}); await frames(6); await shot("54_map_tab")
		get_tree().quit()
		return
	if only == "settings":
		Game.change_map("town", 60, 40, "down", {"silent": true})
		main.ui.open("journal", {"tab": "settings"}); await frames(6); await shot("55_settings")
		Keys.waiting = "use"; main.ui.refresh_settings(); await frames(4)
		var stack: Array = [main.ui]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			stack.append_array(n.get_children())
			if n is ScrollContainer: n.scroll_vertical = 520
		await frames(4); await shot("55_settings_wait")
		Keys.waiting = ""
		get_tree().quit()
		return
	if only == "dialogic":
		main.ui.close_all()
		Game.state.weather = "sun"
		Game.state.day = 10; Game.state.time = 660
		Festivals.setup(Game.maps)
		var c: Vector2i = Festivals.center
		Game.change_map("town", c.x, c.y + 4, "up", {"silent": true})
		await frames(10)
		for f in Townsfolk.folk:
			if f.role == "merchant":
				Game.player.pos = f.pos + Vector2(0, 18)
				Townsfolk.talk(f)
		await frames(90)
		await shot("56_dialogic")
		get_tree().quit()
		return
	if only == "soak":
		# Dec 2 (Daniel: random freezes): walk through every place, day and night, moving, swinging tools, aiming
		# the flashlight and fighting, so any error in drawing or play shows up in the log
		main.ui.close_all()
		Game.settings.light_shadows = true
		var places: Array = ["homestead", "town", "mountain", "residential", "industrial", "riverlands", "house", "coop"]
		for k in Game.maps.keys():
			if not places.has(k) and not str(k).begins_with("mine"): places.append(k)
		var rnd := RandomNumberGenerator.new(); rnd.seed = 7
		var tools := ["axe", "pickaxe", "hoe", "scythe", "flashlight", "baseball_bat", "kitchen_knife"]
		var all_pl: Array = places + ["mine:1", "mine:10", "mine:25", "mine:55", "mine:75", "mine:95"]
		if OS.get_environment("SOAK_FROM") != "": all_pl = all_pl.slice(maxi(0, all_pl.find(OS.get_environment("SOAK_FROM"))))
		for pl in all_pl:
			for tm in [720, 1320]:
				Game.state.time = tm
				if str(pl).begins_with("mine:"):
					Game.change_map("mine", 0, 0, "down", {"silent": true, "floor": int(str(pl).split(":")[1])})
				else:
					var mm: GameMap = Game.maps.get(pl)
					if mm == null: continue
					var sp: Vector2i = mm.floor_tiles[0] if mm.mine and not mm.floor_tiles.is_empty() else Vector2i(mm.w / 2, mm.h / 2)
					Game.change_map(str(pl), sp.x, sp.y, "down", {"silent": true})
				print("SOAK ", pl, " ", tm)
				for step in 240:
					if step % 40 == 0:
						Game.state.inventory[0] = {"id": tools[rnd.randi() % tools.size()], "qty": 1}
						Game.state.selected = 0
						Game.player.dir = ["up", "down", "left", "right"][rnd.randi() % 4]
					var mv := Vector2(rnd.randf_range(-1, 1), rnd.randf_range(-1, 1))
					Game.player.pos += mv * 1.5
					if step % 20 == 5: main.world.use_selected(0, false)
					await get_tree().process_frame
		print("SOAK done")
		get_tree().quit()
		return
	if only == "lightperf":
		# rough cost of light shadows: frame time in town at night, off then on (software drawing here, so only the
		# difference means anything)
		main.ui.close_all()
		Game.state.time = 1320
		Game.change_map("town", 30, 30, "down", {"silent": true})
		Game.enemies.clear(); main.world.view.snap_camera()
		for on in [false, true, false, true]:
			Game.settings.light_shadows = on
			await frames(30)
			var t0 := Time.get_ticks_usec()
			await frames(120)
			print("LIGHTPERF shadows=%s ms_per_frame=%.2f occluders=%d" % [on, (Time.get_ticks_usec() - t0) / 120000.0, main.world.view.occ_root.get_child_count()])
		get_tree().quit()
		return
	if only == "shadows":
		# light shadows (Dec 2): the same views with shadows off then on; the mine with the flashlight
		main.ui.close_all()
		main.ui.visible = false
		Game.state.weather = "sun"
		var views := [["homestead", 22, 18, 1320, ""], ["town", 30, 30, 1320, "fire"], ["mine", 0, 0, 720, "1"], ["mine", 0, 0, 720, "50"]]
		var i := 0
		for vw in views:
			for on in [false, true]:
				Game.settings.light_shadows = on
				Game.state.time = int(vw[3])
				if vw[0] == "mine":
					Game.change_map("mine", 0, 0, "down", {"silent": true, "floor": int(vw[4])})
					Game.state.selected = 0
					Game.state.inventory[0] = {"id": "flashlight", "qty": 1}
					Game.player.dir = "right"
				else:
					Game.change_map(str(vw[0]), int(vw[1]), int(vw[2]), "down", {"silent": true})
					if vw[0] == "homestead":      # a campfire among a few trees, and the flashlight aimed into the dark
						for yy in range(14, 24):
							for xx in range(14, 34):
								Game.map.remove_obj(xx, yy)
						for tp in [[18, 16], [21, 15], [17, 20], [26, 21], [29, 16]]:
							Game.map.add_obj(int(tp[0]), int(tp[1]), "tree")
						Game.map.add_obj(22, 18, "campfire")
						Game.player.pos = Vector2(27 * 16 + 8, 18 * 16)
						Game.state.selected = 0
						Game.state.inventory[0] = {"id": "flashlight", "qty": 1}
						Game.player.dir = "right"
						Game.player.aim_a = -0.3
					if vw[4] == "fire":
						for kk in Game.map.objects:
							if Game.map.objects[kk].type == "watch_fire":
								Game.player.pos = Vector2(int(Game.map.objects[kk].x) * 16 + 40, int(Game.map.objects[kk].y) * 16 + 40)
								break
				Game.enemies.clear(); main.world.view.snap_camera()
				await frames(12)
				await shot("60_shadow_%d_%s" % [i, "on" if on else "off"])
			i += 1
		Game.settings.light_shadows = true
		get_tree().quit()
		return
	if only == "watchfire":
		# the town's watch fires (Dec 2): animated fire, woodpile, people warming their hands; two frames apart
		main.ui.close_all()
		main.ui.visible = false
		Game.state.weather = "sun"
		Game.state.time = int(OS.get_environment("WF_TIME")) if OS.get_environment("WF_TIME") != "" else 1110
		Game.change_map("town", 30, 30, "down", {"silent": true})
		Townsfolk.refresh(Game.map)
		var fires := []
		for kk in Game.map.objects:
			if Game.map.objects[kk].type == "watch_fire": fires.append(Game.map.objects[kk])
		var n := 0
		for f in fires:
			var near := Townsfolk.folk.filter(func(p): return str(p.role) == "fireside" and p.pos.distance_to(Vector2(int(f.x) * 16, int(f.y) * 16)) < 64)
			if near.is_empty() and n > 0: continue
			Game.player.pos = Vector2(int(f.x) * 16 + 8, int(f.y) * 16 + 72)
			Game.enemies.clear(); main.world.view.snap_camera()
			await frames(12)
			await shot("59_watchfire_%d_a" % n)
			await frames(5)
			await shot("59_watchfire_%d_b" % n)
			n += 1
			if n >= 2: break
		get_tree().quit()
		return
	if only == "mine2":
		# the redone mine (Dec 2): floors from every band, then the lift by the mine on the Ridge
		main.ui.close_all()
		main.ui.visible = false
		var fls: Array = [1, 10, 15, 30, 50, 70, 90]
		if OS.get_environment("FLOORS") != "": fls = Array(OS.get_environment("FLOORS").split(",")).map(func(f): return int(f))
		for fl in fls:
			Game.state.mine.box_days = {}
			Game.change_map("mine", 0, 0, "down", {"silent": true, "floor": fl})
			Game.enemies.clear()
			Game.player.iframes = 999.0
			main.world.view.snap_camera()
			await frames(30)
			await shot("58_mine_%d" % fl)
		Game.state.time = 720
		Game.change_map("mountain", 23, 7, "up", {"silent": true})
		Game.enemies.clear(); main.world.view.snap_camera()
		await frames(20)
		await shot("58_mine_ridge")
		get_tree().quit()
		return
	if only == "depths":
		main.ui.close_all()
		for fl in [25, 50, 70, 90]:
			Game.state.mine.box_days = {}
			Game.change_map("mine", 0, 0, "down", {"floor": fl})
			await frames(20)
			await shot("57_floor_%d" % fl)
		get_tree().quit()
		return
	if only == "rooms":
		main.ui.close_all()
		for rid in ["mh_house1", "mh_house2", "mh_house3", "mh_house4", "mh_guns", "mh_burger", "ind_garage", "hv_main"]:
			Game.change_map(rid, 6, 9, "up", {"silent": true})
			Game.enemies.clear()
			await frames(8)
			await shot("50_room_" + rid)
		get_tree().quit()
		return
	if only == "limezu":
		# LimeZu Office, Kitchen and Serene Village furniture: offices, the precinct, homes, the diner and bar,
		# Brightwater's square with its flower boxes, and field rocks and a vending machine outdoors
		main.ui.close_all()
		main.ui.visible = false
		Game.state.time = 720
		Game.state.weather = "sun"
		for rid in ["ind_scrap", "ind_lumber", "mh_police", "mh_house1", "mh_house2", "mh_house3", "mh_house4", "mh_diner", "ind_bar"]:
			Game.change_map(rid, 6, 9, "up", {"silent": true})
			Game.enemies.clear()
			main.world.view.snap_camera()
			await frames(10)
			await shot("64_lz_" + rid)
		Game.change_map("town", 56, 28, "up", {"silent": true})
		Game.enemies.clear(); main.world.view.snap_camera()
		await frames(20)
		await shot("64_lz_square")
		for id in ["residential", "industrial"]:
			var m: GameMap = Game.maps[id]
			var vm := Vector2i(-1, -1); var rk := Vector2i(-1, -1)
			for kk in m.objects:
				var o: Dictionary = m.objects[kk]
				if o.type == "vending_machine" and vm.x < 0: vm = Vector2i(int(o.x), int(o.y))
				if o.type == "rock" and rk.x < 0: rk = Vector2i(int(o.x), int(o.y))
			for p in [vm, rk]:
				if p.x < 0: continue
				Game.change_map(id, p.x, p.y + 2, "up", {"silent": true})
				Game.enemies.clear(); main.world.view.snap_camera()
				await frames(20)
				await shot("64_lz_%s_%d_%d" % [id, p.x, p.y])
		get_tree().quit()
		return
	if only == "outposts":
		main.ui.close_all()
		await outpost_shots()
		get_tree().quit()
		return
	if only == "raiders":
		main.ui.close_all()
		await raider_shots()
		get_tree().quit()
		return
	if only == "lab":
		main.ui.close_all()
		await lab_shots()
		get_tree().quit()
		return
	if only == "nests":
		main.ui.close_all()
		await nest_shots()
		get_tree().quit()
		return
	if only == "injuries":
		main.ui.close_all()
		await injury_shots()
		get_tree().quit()
		return
	if only == "crops":
		main.ui.close_all()
		await crop_shots()
		get_tree().quit()
		return
	if only == "barn":
		main.ui.close_all()
		await barn_shots()
		get_tree().quit()
		return
	if only == "contracts":
		main.ui.close_all()
		await contract_shots()
		get_tree().quit()
		return
	if only == "districts":
		main.ui.close_all()
		await district_shots()
		get_tree().quit()
		return
	await shot("04_intro")
	main.ui.close_all()
	Game.state.time = 600
	Game.change_map("homestead", 12, 12, "down", {"silent": true})
	await shot("05_homestead")
	Game.change_map("town", 30, 16, "down", {"silent": true})
	Game.sync_npcs()
	await shot("06_town")
	Game.change_map("town", 7, 19, "down", {"silent": true}); await shot("06b_town_gate")
	Game.change_map("town", 22, 31, "up", {"silent": true}); await shot("06c_town_tavern")
	Game.change_map("town", 46, 10, "up", {"silent": true}); await shot("06d_ruin")
	Game.change_map("town", 30, 16, "down", {"silent": true})
	Game.state.time = 1260
	await shot("07_town_night")
	Game.state.time = 600
	Game.change_map("house", 6, 5, "down", {"silent": true})
	await shot("08_house")
	Game.change_map("mine", 0, 0, "down", {"floor": 2})
	Game.enemies.clear()
	var e1: Dictionary = main.world.spawn_enemy("shambler", 0, 0); e1.pos = Game.player.pos + Vector2(28, 0); e1.dir = "left"
	var e2: Dictionary = main.world.spawn_enemy("lurcher", 0, 0); e2.pos = Game.player.pos + Vector2(-26, 10); e2.dir = "down"
	await shot("09_mine")
	Game.enemies.clear()
	Game.change_map("mountain", 19, 20, "down", {"silent": true})
	await frames(60)
	await shot("10_mountain")
	Game.change_map("homestead", 12, 12, "down", {"silent": true})
	main.ui.open("journal", {"tab": "inventory"}); await shot("11_journal")
	main.ui.close_all()
	Game.talk_to("ruth"); await shot("12_dialogue")
	main.ui.close_all()
	main.ui.open("shop", {"shop": "general"}); await shot("13_shop")
	main.ui.close_all()
	main.ui.open("journal", {"tab": "map"}); await shot("14_map")
	main.ui.close_all()
	# a defended homestead
	main.ui.close_all()
	var hm: GameMap = Game.maps.homestead
	for xx in range(16, 34):
		for yy in range(12, 24):
			hm.remove_obj(xx, yy)
	var row := ["fence", "fence", "wood_gate", "fence", "sandbag_wall", "sandbag_wall", "stone_wall", "stone_wall", "barbed_fence", "barbed_fence", "electric_fence", "electric_fence", "reinforced_wall", "reinforced_wall"]
	for i in row.size():
		hm.add_obj(18 + i, 13, row[i])
	hm.objects[GameMap.k(19, 13)].hp = 12
	hm.objects[GameMap.k(23, 13)].broken = true
	var things := [["nail_turret", 18, 16], ["shotgun_turret", 20, 16], ["sentry_turret", 22, 16], ["arc_pylon", 24, 16], ["generator", 26, 16], ["solar_panel", 28, 16], ["floodlight", 30, 16],
		["ammo_bench", 18, 19], ["recycler", 20, 19], ["charcoal_kiln", 22, 19], ["brick_furnace", 24, 19], ["rain_collector", 26, 19], ["smoker", 28, 19], ["preserves_jar", 30, 19],
		["bucket_sprinkler", 18, 22], ["pressure_sprinkler", 20, 22], ["drip_array", 22, 22], ["oil_lantern", 24, 22], ["chest", 26, 22], ["torch_post", 28, 22]]
	for t in things:
		hm.add_obj(t[1], t[2], t[0], {"fuel": 3} if t[0] == "generator" else {})
	hm.objects[GameMap.k(24, 19)].job = {"out": "copper_bar", "qty": 1, "ready": 999999}
	hm.objects[GameMap.k(30, 19)].job = {"out": "preserves", "qty": 1, "ready": 0}
	Game.state.time = 700
	Game.change_map("homestead", 24, 18, "down", {"silent": true})
	await frames(30)
	await shot("15_defenses")
	Game.state.time = 1340
	Game.state.raid = {"day": Game.state.day, "size": 4, "spawned": false, "killed": 0, "warned": true}
	main.world.spawn_raid(4)
	await frames(90)
	await shot("16_raid_night")
	main.ui.open("craft", {"station": "hand"}); await shot("17_crafting")
	main.ui.close_all()
	# coop and animals
	for xx in range(5, 15):
		for yy in range(12, 18):
			hm.remove_obj(xx, yy)
			hm.soil.erase(GameMap.k(xx, yy))
	Game.build_building("coop", Rect2i(6, 12, 6, 4))
	for i in 5:
		Game.adopt_animal("chicken" if i < 3 else "rabbit", "A%d" % i)
	for a in Game.state.animals: a.born = -10
	Game.get_building_rec("coop").door_open = true
	Game.state.time = 700; Game.state.weather = "sun"
	Game.sync_animals(true)
	Game.change_map("homestead", 9, 18, "up", {"silent": true})
	Game.sync_animals(true)
	await frames(40)
	await shot("18_coop_outside")
	Game.maps.coop.add_obj(3, 5, "animal_product", {"item": "egg"}); Game.maps.coop.add_obj(8, 6, "animal_product", {"item": "rabbit_fur"})
	Game.get_building_rec("coop").door_open = false
	Game.sync_animals(true)
	Game.change_map("coop", 6, 7, "up", {"silent": true})
	await frames(40)
	await shot("19_coop_inside")
	Game.state.time = 600
	Game.change_map("town", 37, 11, "up", {"silent": true})
	await frames(20)
	await shot("20_ranch")
	Game.change_map("ranch", 6, 7, "up", {"silent": true}); Game.sync_npcs()
	await frames(20)
	await shot("21_ranch_inside")
	main.ui.close_all()
	Game.state.time = 660; Game.sync_npcs()
	Game.change_map("town", 8, 11, "up", {"silent": true}); await frames(20); await shot("22_town_clinic")
	Game.change_map("town", 46, 18, "up", {"silent": true}); await frames(20); await shot("23_town_workshop")
	Game.change_map("town", 12, 32, "up", {"silent": true}); await frames(20); await shot("24_town_guild")
	for rid in ["clinic", "workshop", "guild"]:
		Game.change_map(rid, 6, 9, "up", {"silent": true}); Game.sync_npcs(); await frames(20); await shot("25_room_" + rid)
	Game.state.flags.greenhouse = true
	Game.change_map("greenhouse", 7, 9, "up", {"silent": true}); await frames(20); await shot("26_room_greenhouse")
	Game.change_map("homestead", 29, 11, "up", {"silent": true}); await frames(20); await shot("27_greenhouse_outside")
	await arsenal_shots()
	await district_shots()
	await contract_shots()
	await barn_shots()
	await crop_shots()
	get_tree().quit()

func clear_area(m: GameMap, cx: int, cy: int, rx: int, ry: int) -> void:
	for y in range(max(1, cy - ry), min(m.h - 1, cy + ry + 1)):
		for x in range(max(1, cx - rx), min(m.w - 1, cx + rx + 1)):
			if m.get_obj(x, y) != null: m.remove_obj(x, y)
			m.set_tile(x, y, "mfloor")

func arsenal_shots() -> void:
	var W = main.world
	Game.state.time = 700
	Game.change_map("mine", 0, 0, "down", {"floor": 2})
	var m: GameMap = Game.map
	var cx: int = m.w / 2
	var cy: int = m.h / 2
	clear_area(m, cx, cy, 13, 6)
	Game.player.pos = Vector2(cx * 16 + 8, cy * 16 + 30)
	Game.player.dir = "up"
	Game.enemies.clear()
	m.lights = [{"x": cx, "y": cy, "r": 220}]
	var types: Array = Data.enemies.keys()
	for i in types.size():
		var e: Dictionary = W.spawn_enemy(types[i], 0, 0)
		e.pos = Vector2((cx - 6) * 16 + (i % 6) * 34, (cy - 3) * 16 + (i / 6) * 40)
		e.state = "stun"; e.t = 999.0; e.vel = Vector2.ZERO; e.dir = ["down", "right", "left"][i % 3]
	await frames(4); await shot("28_infected_types")
	Game.enemies.clear()
	for i in 12:
		var e2: Dictionary = W.spawn_enemy("shambler", 0, 0)
		e2.pos = Vector2((cx - 6) * 16 + (i % 6) * 34, (cy - 3) * 16 + (i / 6) * 40)
		e2.state = "stun"; e2.t = 999.0; e2.vel = Vector2.ZERO; e2.dir = ["down", "right", "left", "down"][i % 4]
	await frames(4); await shot("29_shambler_variety")
	# a fight: assault rifle into a group, a molotov burning, a crawler and a knocked-down shambler
	Game.enemies.clear()
	Game.state.inventory[10] = {"id": "assault_rifle", "qty": 1}
	Game.state.selected = 10
	Game.add_item("ammo_556", 60, {"silent": true})
	Game.player.dir = "right"
	Game.player.pos = Vector2((cx - 6) * 16 + 8, cy * 16 + 14)
	var pos_list := [Vector2(90, -10), Vector2(110, 14), Vector2(130, -4), Vector2(60, 30)]
	var kinds := ["runner", "riot", "brute", "crawler"]
	for i in 4:
		var e3: Dictionary = W.spawn_enemy(kinds[i], 0, 0)
		e3.pos = Game.player.pos + pos_list[i]
		e3.state = "chase"; e3.dir = "left"
	var d: Dictionary = W.spawn_enemy("shambler", 0, 0)
	d.pos = Game.player.pos + Vector2(40, -30); d.state = "down"; d.t = 99.0
	W.cb.add_fire(Game.player.pos + Vector2(100, 30), 26.0, 8.0, 99.0, "fire")
	W.cb.add_dot(Game.enemies[1], "burn", [4, 99])
	W.use_selected(0, false)
	await frames(2)
	Game.player.cd = 0.0; W.use_selected(0, false)
	await frames(3)
	await shot("30_gunfight")
	Game.enemies.clear(); Game.projectiles.clear(); Game.fires.clear()
	# gear on, a few weapons in the pack, details open
	for g in ["military_helmet", "police_vest", "cargo_pants", "combat_boots"]:
		Game.add_item(g, 1, {"silent": true})
		for i in Game.inv().size():
			if Game.inv()[i] != null and Game.inv()[i].id == g:
				Game.equip_from(i)
				break
	for wid in ["katana", "pump_shotgun", "hunting_bow", "comet", "grave_digger", "pistol_9mm"]:
		Game.add_item(wid, 1, {"silent": true})
	Game.state.equip.chest.dur = 60
	Game.inv()[Game.inv().size() - 1] = {"id": "kintsugi", "qty": 1, "dur": 40}
	main.ui.open("journal", {"tab": "inventory", "sel": 10}); await frames(2); await shot("31_inventory_weapon")
	var ki := -1
	for i in Game.inv().size():
		if Game.inv()[i] != null and Game.inv()[i].id == "grave_digger": ki = i
	main.ui.overlay.sel = ki; main.ui.render_overlay(); await frames(2); await shot("32_inventory_legendary")
	main.ui.overlay.erase("sel"); main.ui.overlay.eq = "chest"; main.ui.render_overlay(); await frames(2); await shot("33_inventory_gear")
	main.ui.close_all()
	main.ui.open("forge", {"tab": "repair"}); await frames(2); await shot("34_repair")
	main.ui.close_all()
	main.ui.open("craft", {"station": "armory_bench"}); await frames(2); await shot("35_weapon_bench")
	main.ui.close_all()
	main.ui.open("shop", {"shop": "guild"}); await frames(2); await shot("36_guild_shop")
	main.ui.close_all()
	# things from the item sheet on the farm
	var hm: GameMap = Game.maps.homestead
	for xx in range(15, 33):
		for yy in range(22, 32):
			hm.remove_obj(xx, yy)
	var row1 := ["workbench", "anvil", "campfire", "cookstove", "sewing_table", "armory_bench", "electronics_bench", "chem_station", "grain_mill", "oil_press"]
	var row2 := ["ferment_barrel", "butter_churn", "loom", "dehydrator", "still", "water_purifier", "seed_maker", "compost_bin", "worm_bin", "bee_house"]
	var row3 := ["mushroom_log", "well", "scarecrow", "tin_scarecrow", "cold_frame", "crab_pot", "large_chest", "garden_gnome", "flower_pot", "bookshelf"]
	var row4 := ["spike_trap", "bear_trap", "landmine", "tripwire_alarm", "crossbow_turret", "flame_turret", "metal_gate", "concrete_wall", "spiked_barricade", "wind_turbine"]
	var rows := [row1, row2, row3, row4]
	for ri in rows.size():
		for ci in rows[ri].size():
			hm.add_obj(16 + ci * 2 - (1 if ri % 2 else 0), 23 + ri * 2, rows[ri][ci])
	hm.add_obj(17, 31, "fruit_tree", {"fruit": "apple", "age": 40, "fruit_n": 3})
	hm.add_obj(21, 31, "fruit_tree", {"fruit": "cherry", "age": 10})
	for kk in [Vector2i(25, 31), Vector2i(26, 31), Vector2i(27, 31)]: hm.add_obj(kk.x, kk.y, "brick_path")
	Game.state.time = 700
	Game.change_map("homestead", 24, 29, "up", {"silent": true}); await frames(20); await shot("37_item_sheet_objects")
	for it2 in ["honey", "cheese", "camp_coffee", "jerky", "carrot", "apple", "walleye", "sapphire", "dog_tags", "rotten_flesh", "circuit_board", "satchel", "pancakes", "antiseptic", "tin_ore", "steel_bar"]:
		Game.add_item(it2, 3, {"silent": true})
	main.ui.open("journal", {"tab": "inventory"})
	for i in Game.inv().size():
		if Game.inv()[i] != null and Game.inv()[i].id == "camp_coffee": main.ui.overlay.sel = i
	main.ui.render_overlay(); await frames(2); await shot("38_inventory_items")
	main.ui.close_all()
	main.ui.open("craft", {"station": "workbench"}); await frames(2); await shot("39_workbench")
	main.ui.close_all()
	Game.change_map("clinic", 7, 9, "up", {"silent": true}); Game.sync_npcs(); await frames(20); await shot("40_clinic_coded")

func district_shots() -> void:
	Game.state.time = 640
	Game.change_map("town", 3, 30, "left", {"silent": true}); await frames(20); await shot("41_town_maple_gate")
	Game.change_map("town", 28, 37, "down", {"silent": true}); await frames(20); await shot("41b_town_south_gate")
	Game.change_map("town", 52, 19, "right", {"silent": true}); await frames(20); await shot("42_town_east_gate")
	for id in ["residential", "industrial", "riverlands"]:
		Game.unlock_region(id, true)
	Game.change_map("town", 3, 30, "left", {"silent": true}); await frames(20); await shot("43_town_gate_open")
	var views := [["residential", 58, 22], ["residential", 38, 20], ["residential", 10, 21], ["residential", 48, 14], ["residential", 10, 35], ["residential", 50, 32],
		["industrial", 4, 19], ["industrial", 28, 18], ["industrial", 22, 26], ["industrial", 52, 18], ["industrial", 44, 36], ["industrial", 16, 34],
		["riverlands", 29, 4], ["riverlands", 14, 18], ["riverlands", 42, 22], ["riverlands", 28, 32], ["riverlands", 10, 33]]
	var i := 0
	for v in views:
		Game.change_map(v[0], v[1], v[2], "down", {"silent": true})
		Game.enemies.clear()
		await frames(20)
		await shot("5%02d_%s_%d_%d" % [i, v[0], v[1], v[2]])
		i += 1
	var rooms := []
	for id in Districts.DISTRICTS:
		for b in Districts.DISTRICTS[id].buildings:
			if b.has("room") and not rooms.any(func(r): return r[1] == b.room + str(b.get("swap", {}))):
				rooms.append([b.id, b.room + str(b.get("swap", {}))])
	Game.state.mode = "adventure"
	for r in rooms:
		Game.change_map(r[0], 6, 9, "up", {"silent": true})
		Game.state.health = 100.0
		for e in Game.enemies: e.state = "asleep"
		await frames(20)
		await shot("6%02d_room_%s" % [rooms.find(r), r[0]])
	Game.state.time = 1300
	Game.change_map("residential", 30, 22, "down", {"silent": true}); await frames(30); await shot("70_residential_night")

func contract_shots() -> void:
	Game.state.mode = "adventure"
	for id in Districts.DISTRICTS: Game.unlock_region(id, true)
	Game.state.time = 700
	Game.change_map("guild", 6, 8, "up", {"silent": true}); Game.sync_npcs()
	main.ui.open("contracts"); await frames(4); await shot("80_contract_board")
	main.ui.close_all()
	for c in ["hallowed_ground", "the_briar_king", "crash", "the_juggernaut", "overpass", "the_last_sheriff"]:
		Game.take_contract(c)
	main.ui.open("contracts", {"tab": "active"}); await frames(4); await shot("81_contracts_active")
	main.ui.close_all()
	var lairs := [["residential", 46, 17, 1250, "boss_groundskeeper"], ["riverlands", 14, 22, 700, "boss_briar_king"], ["industrial", 21, 26, 700, "boss_crash"], ["industrial", 43, 37, 700, "boss_juggernaut"]]
	var i := 0
	for L in lairs:
		Game.state.time = int(L[3])
		Game.change_map(L[0], L[1], L[2], "right", {"silent": true})
		var keep := Game.enemies.filter(func(e): return e.type == L[4])
		Game.enemies = keep
		for e in keep:
			e.pos = Game.player.pos + Vector2(44, -6)
			e.state = "chase"
			e.hp = float(e.max_hp) * 0.7
		Game.player.iframes = 99.0
		await frames(10)
		await shot("8%d_boss_%s" % [2 + i, L[4]])
		i += 1
	Game.state.time = 700
	Game.change_map("residential", 31, 6, "down", {"silent": true})
	Game.enemies.clear()
	Game.start_waves("overpass")
	Game.player.iframes = 99.0
	await frames(240)
	await shot("86_overpass_waves")
	Game.event = {}
	Game.enemies.clear()
	Game.state.stats.sprint_px = 3.1 * 16000.0
	Game.state.stats.meals = 41
	main.ui.open("journal", {"tab": "quests"}); await frames(4)
	await shot("87_journal_contracts")

func barn_shots() -> void:
	Game.state.mode = "adventure"
	Game.state.time = 640
	Game.state.weather = "sun"
	Game.state.money = 99999
	var hm: GameMap = Game.maps.homestead
	for xx in range(14, 34):
		for yy in range(18, 32):
			var o = hm.get_obj(xx, yy)
			if o != null: hm.remove_obj(xx, yy)
			hm.soil.erase(GameMap.k(xx, yy))
	Game.build_building("barn", Rect2i(17, 21, 8, 5))
	Game.build_building("hutch", Rect2i(27, 22, 4, 3))
	hm.add_obj(14, 24, "doghouse")
	var kinds := [["cow", "Bessie"], ["cow", "Clover"], ["goat", "Gruff"], ["sheep", "Woolly"], ["pig", "Truffles"], ["barn_cat", "Mittens"], ["guard_dog", "Rex"], ["rabbit", "Thumper"]]
	for k in kinds:
		var a: Dictionary = Game.adopt_animal(k[0], k[1])
		a.born = int(Game.state.day) - 10
	Game.state.animals[0].ready = true
	Game.state.animals[3].ready = true
	Game.get_building_rec("barn").door_open = true
	Game.sync_animals(true)
	Game.change_map("homestead", 21, 29, "up", {"silent": true})
	await frames(30)
	await shot("90_barn_outside")
	Game.get_building_rec("barn").door_open = false
	Game.sync_animals(true)
	Game.change_map("barn", 6, 8, "up", {"silent": true})
	await frames(30)
	await shot("91_barn_inside")
	main.ui.open("shop", {"shop": "ranch"}); await frames(4); await shot("92_ranch_animals")
	main.ui.close_all()

func crop_shots() -> void:
	Game.state.mode = "adventure"
	Game.state.day = 33
	Game.state.time = 640
	Game.state.weather = "sun"
	var hm: GameMap = Game.maps.homestead
	for xx in range(14, 34):
		for yy in range(18, 32):
			if hm.get_obj(xx, yy) != null: hm.remove_obj(xx, yy)
			hm.soil.erase(GameMap.k(xx, yy))
	var crops := ["snapbean", "potato", "tomato", "corn", "melon"]
	for y in range(21, 28):
		for x in range(16, 30):
			if x == 22 or y == 24: continue
			var cid: String = crops[(x / 3) % crops.size()]
			if not Data.crops.has(cid): cid = "potato"
			hm.soil[GameMap.k(x, y)] = {"w": 1 if (x + y) % 3 else 0, "crop": {"id": cid, "g": (x * 3 + y) % 9}, "fixed": true}
	for x in range(16, 19):
		hm.soil[GameMap.k(x, 21)].crop = {"id": "snapbean", "g": 99}
		hm.add_obj(x, 21, "trellis")
	for k in [GameMap.k(24, 25), GameMap.k(25, 25), GameMap.k(24, 26)]:
		hm.soil[k].crop.pests = 30
	for x in range(26, 29):
		hm.soil[GameMap.k(x, 22)].frost_until = 40
	hm.add_obj(20, 26, "cold_frame")
	for y in range(21, 24):
		for x in range(23, 26):
			hm.soil[GameMap.k(x, y)].raised = true
			hm.soil[GameMap.k(x, y)].fert = "quality2"
	hm.add_obj(22, 24, "scarecrow")
	Game.change_map("homestead", 22, 29, "up", {"silent": true})
	Game.state.inventory = []; Game.state.inventory.resize(int(Game.state.inv_size))
	Game.add_item("potato", 5, {"silent": true}); Game.add_item("potato", 3, {"silent": true, "extra": {"q": 1}}); Game.add_item("potato", 2, {"silent": true, "extra": {"q": 2}})
	Game.add_item("pest_spray", 3, {"silent": true}); Game.add_item("frost_cloth", 2, {"silent": true}); Game.add_item("quality_fertilizer", 10, {"silent": true})
	await frames(20)
	await shot("95_farm_care")
	main.ui.open("journal", {"tab": "inventory", "sel": 13}); await frames(4); await shot("96_quality_inventory")
	main.ui.close_all()

func outpost_shots() -> void:
	Game.state.mode = "adventure"
	Game.state.day = 40
	Game.state.time = 1000
	for id in ["residential", "industrial", "riverlands"]: Game.unlock_region(id, true)
	Game.change_map("residential", 37, 11, "up", {"silent": true})
	Game.enemies.clear()
	await frames(20)
	await shot("60_burger_barn")
	Game.change_map("mh_burger", 6, 9, "up", {"silent": true})
	Game.player.iframes = 999.0
	await frames(20)
	await shot("61_burger_inside")
	Game.enemies.clear()
	Game.add_item("sleeping_bag", 1, {"silent": true})
	for i in Game.state.inventory.size():
		var st = Game.state.inventory[i]
		if st != null and st.id == "sleeping_bag": main.ui.open("journal", {"tab": "inventory", "sel": i})
	await frames(6)
	await shot("62_sleeping_bag")
	main.ui.close_all()
	# a raid on the farm
	Game.change_map("homestead", 20, 30, "down", {"silent": true})
	var hm: GameMap = Game.maps.homestead
	hm.remove_obj(18, 27)
	hm.add_obj(18, 27, "chest", {"items": [{"id": "iron_bar", "qty": 5}, {"id": "wood", "qty": 40}, {"id": "stone", "qty": 20}]})
	Game.state.flags.met_raiders_day = 1
	Game.state.raider_raid = {"day": int(Game.state.day), "size": 2, "warned": true}
	Game.state.time = 1300
	Game.end_day("sleep")
	await frames(6)
	await shot("63_raid_report")
	main.ui.close_all()
	Game.change_map("dry_creek", 19, 26, "up", {"silent": true})
	Game.enemies.clear()
	await frames(10)
	await shot("64_stolen_goods")

func raider_shots() -> void:
	Game.state.mode = "adventure"
	Game.state.day = 40
	Game.state.time = 1000
	Game.unlock_region("industrial", true)
	Game.change_map("dry_creek", 22, 8, "down", {"silent": true})
	Game.player.pos = Vector2(24 * 16 + 8, 21 * 16 + 8)
	for e in Game.enemies: e.state = "asleep"
	await frames(20)
	await shot("70_dry_creek_camp")
	Game.player.iframes = 999.0
	for e in Game.enemies:
		e.state = "chase"
		e.spit_cd = 0.0
	await frames(50)
	await shot("71_raiders_shooting")
	Game.change_map("dc_clubhouse", 6, 8, "up", {"silent": true})
	Game.enemies.clear()
	await frames(10)
	await shot("72_clubhouse")

func lab_shots() -> void:
	Game.state.mode = "adventure"
	Game.state.day = 40
	Game.state.time = 1000
	Game.unlock_region("riverlands", true)
	Game.change_map("halvorsen", 16, 17, "down", {"silent": true})
	Game.enemies.clear()
	Game.player.pos = Vector2(22 * 16 + 8, 17 * 16 + 8)
	await frames(20)
	await shot("80_halvorsen_campus")
	Game.player.pos = Vector2(31 * 16 + 8, 30 * 16 + 8)
	await frames(10)
	await shot("81_lab6_outside")
	Game.state.flags.lab6_open = true
	Game.change_map("hv_lab6", 6, 8, "up", {"silent": true})
	Game.player.iframes = 99.0
	await frames(30)
	await shot("82_lab6_inside")
	Game.change_map("hv_vault", 6, 8, "up", {"silent": true})
	Game.enemies.clear()
	Game.player.iframes = 99.0
	await frames(20)
	await shot("83_vault")
	Game.change_map("halvorsen", 11, 20, "down", {"silent": true})
	Game.enemies.clear()
	Game.state.time = 1320
	await frames(20)
	await shot("84_pond_night")

func nest_shots() -> void:
	Game.state.mode = "adventure"
	Game.state.day = 40
	Game.state.time = 960
	for id in ["residential", "industrial", "riverlands"]: Game.unlock_region(id, true)
	Game.change_map("riverlands", 17, 30, "down", {"silent": true})
	for e in Game.enemies.duplicate():
		if not e.has("nest_id"): Game.enemies.erase(e)
	var nest = null
	for e in Game.enemies:
		if e.type == "horde_nest": nest = e
	Game.player.pos = nest.pos + Vector2(-72, -6)
	Game.state.flags["nest_found_nest_woods"] = true
	await frames(20)
	await shot("90_nest_asleep")
	for e in Game.enemies:
		if e.has("nest_id") and e.type != "horde_nest": e.state = "chase"
	nest.hp = float(nest.hp) * 0.6
	Game.player.iframes = 99.0
	await frames(4)
	nest.spawn_t = 0.0
	await frames(40)
	await shot("91_nest_awake")
	Game.enemies.clear()
	main.ui.open("journal", {"tab": "map"}); await frames(4); await shot("92_nest_map")
	main.ui.close_all()

func injury_shots() -> void:
	Game.state.day = 40
	Game.state.time = 840
	Game.change_map("homestead", 22, 29, "up", {"silent": true})
	Game.add_condition("bleed", true)
	Game.add_condition("fracture", true)
	Game.add_condition("sick", true)
	Game.conditions().blood_loss = 20
	Game.state.health = 55.0
	Game.add_item("bandage", 3, {"silent": true}); Game.add_item("splint", 1, {"silent": true}); Game.add_item("antibiotics", 2, {"silent": true})
	await frames(40)
	await shot("97_injuries_hud")
	main.ui.open("journal", {"tab": "inventory", "sel": 0}); await frames(4)
	for i in Game.state.inventory.size():
		var st = Game.state.inventory[i]
		if st != null and st.id == "splint": main.ui.open("journal", {"tab": "inventory", "sel": i})
	await frames(4); await shot("98_splint_details")
	main.ui.close_all()

func frames(n: int) -> void:
	for i in n:
		main.world.step(1.0 / 60.0)
		main.ui.update_hud(1.0 / 60.0)
		await get_tree().process_frame

func shot(name: String) -> void:
	await frames(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + name + ".png")
