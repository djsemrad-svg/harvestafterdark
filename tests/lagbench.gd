extends Node
## Roadmap 03a: how long each frame takes while the view moves over the farm and the town. Open tests/lagbench.tscn
## in Godot and press F6 (Run Current Scene). Same world, date, time, weather and route every run. The results are
## shown, copied to the clipboard and saved to user://lag_results.txt. Uses the test save folder, never your saves.

const FRAMES := 900          # measured frames in one pass
const SPEED := 1.6           # pixels the route moves each frame, so every computer sees the same views
const PLACES := [
	# name, map, time, the route's corners in tiles
	["Big farm, noon", "homestead", 720, [[14, 14], [58, 14], [58, 52], [14, 52]]],
	["Town, noon", "town", 720, [[34, 30], [74, 30], [74, 50], [34, 50]]],
	["Big farm, night", "homestead", 1290, [[14, 14], [58, 14], [58, 52], [14, 52]]],
	["Town, night", "town", 1290, [[34, 30], [74, 30], [74, 50], [34, 50]]],
]
## Prof's sections, grouped into plain words
const PARTS := {"game rules": ["step"], "screen text": ["hud"], "ground": ["ground", "water"],
	"objects and people": ["gather", "sort", "things"], "light and weather": ["rest"]}

var main: Node
var note: Label

func _ready() -> void:
	Game.SAVE_DIR = "user://test_saves/"
	main = preload("res://scripts/main.gd").new()
	add_child(main)
	await frames(10)
	Game.new_game({"mode": "adventure", "slot": 1, "name": "Bench", "look": Data.default_look.duplicate(true), "property_name": "Lag Test", "seed": 12345})
	Game.settings.pause_on_blur = false
	if OS.get_environment("LAG_SHADOWS") != "": Game.settings.light_shadows = OS.get_environment("LAG_SHADOWS") == "1"
	var n_frames := int(OS.get_environment("LAG_FRAMES")) if OS.get_environment("LAG_FRAMES") != "" else FRAMES
	var only := OS.get_environment("LAG_ONLY")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	note = Label.new()
	note.position = Vector2(8, 40)
	note.add_theme_color_override("font_outline_color", Color.BLACK)
	note.add_theme_constant_override("outline_size", 4)
	note.add_theme_font_size_override("font_size", 8)
	layer.add_child(note)
	var samples := {}
	var passes := int(OS.get_environment("LAG_PASSES")) if OS.get_environment("LAG_PASSES") != "" else 2
	for round_ in passes:
		for p in PLACES:
			if only != "" and not only in str(p[0]): continue
			note.text = "Measuring: %s (%d of %d). Please don't touch anything." % [p[0], round_ + 1, passes]
			if not samples.has(p[0]): samples[p[0]] = []
			await run(p, samples[p[0]], vp, n_frames)
	# Dec 14: your own farm too, from a COPY of your newest save (your real save is only read, never written)
	var mine := newest_save()
	if not mine.is_empty() and Game.load_game(mine.mode, mine.slot) == "":
		Game.settings.pause_on_blur = false
		for p in [["Your farm, noon", "homestead", 720, PLACES[0][3]], ["Your farm, night", "homestead", 1290, PLACES[0][3]]]:
			if only != "" and not only in str(p[0]): continue
			note.text = "Measuring: %s. Please don't touch anything." % p[0]
			samples[p[0]] = []
			await run(p, samples[p[0]], vp, n_frames * passes)
	Prof.on = false
	var text := report(samples, passes)
	print(text)
	var f := FileAccess.open("user://lag_results.txt", FileAccess.WRITE)
	f.store_string(text)
	f.close()
	DisplayServer.clipboard_set(text)
	main.ui.visible = false
	note.position = Vector2(6, 6)
	var short := "Done. The full results are copied.\nPaste them into the chat, then close this window.\n"
	for line in text.split("\n"):
		if ": typical" in line: short += "\n" + line.get_slice(", frames", 0)
	note.text = short
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.88)
	bg.size = get_viewport().get_visible_rect().size
	note.get_parent().add_child(bg)
	note.get_parent().move_child(bg, 0)
	if DisplayServer.get_name() == "headless" or OS.get_environment("LAG_QUIT") != "":
		get_tree().quit()

## Copy the most recently played save into the test folder. Returns its mode and slot, or nothing.
func newest_save() -> Dictionary:
	var best := ""
	var when := 0
	for f in DirAccess.get_files_at("user://saves/"):
		var parts := f.trim_suffix(".json").split("_")
		if not f.ends_with(".json") or parts.size() != 2 or not parts[1].is_valid_int(): continue
		var t := FileAccess.get_modified_time("user://saves/" + f)
		if t > when:
			when = t
			best = f
	if best == "": return {}
	DirAccess.make_dir_recursive_absolute(Game.SAVE_DIR)
	if DirAccess.copy_absolute("user://saves/" + best, Game.SAVE_DIR + best) != OK: return {}
	var p := best.trim_suffix(".json").split("_")
	return {"mode": p[0], "slot": int(p[1])}

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func run(p: Array, out: Array, vp: RID, n_frames: int) -> void:
	var pts := []
	for c in p[3]: pts.append(Vector2(int(c[0]) * 16 + 8, int(c[1]) * 16 + 8))
	Game.state.time = int(p[2])
	Game.state.weather = "sun"
	Game.change_map(str(p[1]), int(p[3][0][0]), int(p[3][0][1]), "right", {"silent": true})
	main.ui.close_all()
	Game.enemies.clear()
	main.world.view.snap_camera()
	var travelled := 0.0
	for i in 180:          # warm up: let pictures load and the first frames settle
		hold(p, pts, travelled)
		travelled += SPEED
		await get_tree().process_frame
	Prof.on = true
	Prof.t.clear()
	travelled = 0.0
	hold(p, pts, travelled)
	await get_tree().process_frame
	Prof.t.clear()
	var last := Time.get_ticks_usec()
	for i in n_frames:
		travelled += SPEED
		hold(p, pts, travelled)
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var s := {"frame": (now - last) / 1000.0, "gpu": RenderingServer.viewport_get_measured_render_time_gpu(vp),
			"send": RenderingServer.viewport_get_measured_render_time_cpu(vp),
			"calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)}
		for part in PARTS:
			var us := 0
			for k in PARTS[part]: us += int(Prof.t.get(k, 0))
			s[part] = us / 1000.0
		Prof.t.clear()
		out.append(s)
		last = now
	Prof.on = false

## Put the player that far along the route, with the clock and weather held still.
func hold(p: Array, pts: Array, d: float) -> void:
	Game.state.time = int(p[2])
	Game.state.weather = "sun"
	var total := 0.0
	for i in pts.size(): total += (pts[(i + 1) % pts.size()] as Vector2).distance_to(pts[i])
	var left := fmod(d, total)
	for i in pts.size():
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		var len := a.distance_to(b)
		if left <= len:
			Game.player.pos = a.lerp(b, left / len)
			return
		left -= len

func report(samples: Dictionary, passes: int) -> String:
	var out := "HARVEST AFTERDARK LAG CHECK\n%s | %s | %s | window %s | light shadows %s | %d passes\n" % [
		OS.get_name(), RenderingServer.get_video_adapter_name(), OS.get_processor_name(),
		str(DisplayServer.window_get_size()), "on" if Game.settings.get("light_shadows", true) else "off", passes]
	out += "Times are thousandths of a second (ms). Under 16.7 is smooth.\n"
	for name in samples:
		var rows: Array = samples[name]
		var fr := []
		for s in rows: fr.append(s.frame)
		fr.sort()
		var n := fr.size()
		var slow_from: float = fr[int(n * 0.95)]
		var slow := 0
		var over := 0
		for v in fr:
			if v > 16.7: over += 1
		out += "\n%s: typical %.1f, slow %.1f, worst %.1f, frames over 16.7: %d%%\n" % [name, fr[n / 2], slow_from, fr[n - 1], int(round(100.0 * over / n))]
		var all := []
		var bad := []
		for key in PARTS.keys() + ["send", "gpu", "calls"]:
			var a := 0.0
			var b := 0.0
			slow = 0
			for s in rows:
				a += s[key]
				if s.frame >= slow_from:
					b += s[key]
					slow += 1
			var label: String = {"send": "sending drawing", "gpu": "graphics card", "calls": "draw calls"}.get(key, key)
			all.append("%s %.1f" % [label, a / n])
			bad.append("%s %.1f" % [label, b / maxi(slow, 1)])
		out += "  average: " + ", ".join(PackedStringArray(all)) + "\n"
		out += "  slow frames: " + ", ".join(PackedStringArray(bad)) + "\n"
	return out
