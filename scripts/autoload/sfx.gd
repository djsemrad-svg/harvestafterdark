extends Node
## Tiny synthesizer: builds every sound effect and the gentle background music
## from code, so the project has no audio files yet. Replace any entry in
## EFFECTS with load("res://assets/sounds/....ogg") later if you like.

const RATE := 22050
const MUSIC_RATE := 16000

# Each effect: list of parts [kind, freq, seconds, wave, volume, slide, delay]
const EFFECTS := {
	"hoe": [["noise", 0, 0.08, "", 0.3, 1.0, 0.0], ["tone", 140, 0.08, "tri", 0.3, 0.6, 0.0]],
	"chop": [["tone", 220, 0.07, "sq", 0.25, 0.5, 0.0], ["noise", 0, 0.05, "", 0.25, 1.0, 0.0]],
	"pick": [["tone", 900, 0.05, "sq", 0.15, 0.7, 0.0], ["noise", 0, 0.04, "", 0.2, 1.0, 0.0]],
	"break": [["noise", 0, 0.18, "", 0.4, 1.0, 0.0], ["tone", 120, 0.15, "tri", 0.3, 0.5, 0.0]],
	"water": [["noise", 0, 0.15, "", 0.15, 1.0, 0.0], ["tone", 600, 0.12, "sine", 0.15, 0.5, 0.0]],
	"pickup": [["tone", 660, 0.06, "sq", 0.15, 1.0, 0.0], ["tone", 990, 0.07, "sq", 0.15, 1.0, 0.05]],
	"coin": [["tone", 1200, 0.06, "sq", 0.15, 1.0, 0.0], ["tone", 1600, 0.1, "sq", 0.15, 1.0, 0.06]],
	"menu": [["tone", 520, 0.04, "sq", 0.1, 1.0, 0.0]],
	"eat": [["tone", 300, 0.06, "tri", 0.3, 1.0, 0.0], ["tone", 260, 0.06, "tri", 0.3, 1.0, 0.09]],
	"hurt": [["tone", 200, 0.2, "saw", 0.3, 0.4, 0.0]],
	"swing": [["noise", 0, 0.06, "", 0.15, 1.0, 0.0]],
	"hit": [["tone", 160, 0.08, "sq", 0.3, 0.5, 0.0], ["noise", 0, 0.05, "", 0.3, 1.0, 0.0]],
	"splash": [["noise", 0, 0.25, "", 0.3, 1.0, 0.0], ["tone", 400, 0.2, "sine", 0.15, 0.4, 0.0]],
	"bite": [["tone", 880, 0.08, "sq", 0.2, 1.0, 0.0], ["tone", 880, 0.08, "sq", 0.2, 1.0, 0.11]],
	"catch": [["tone", 523, 0.12, "sq", 0.15, 1.0, 0.0], ["tone", 659, 0.12, "sq", 0.15, 1.0, 0.09], ["tone", 784, 0.12, "sq", 0.15, 1.0, 0.18], ["tone", 1047, 0.14, "sq", 0.15, 1.0, 0.27]],
	"levelup": [["tone", 392, 0.15, "tri", 0.25, 1.0, 0.0], ["tone", 523, 0.15, "tri", 0.25, 1.0, 0.11], ["tone", 659, 0.15, "tri", 0.25, 1.0, 0.22], ["tone", 784, 0.2, "tri", 0.25, 1.0, 0.33]],
	"door": [["tone", 180, 0.1, "tri", 0.25, 0.7, 0.0]],
	"sleep": [["tone", 523, 0.3, "sine", 0.2, 1.0, 0.0], ["tone", 440, 0.3, "sine", 0.2, 1.0, 0.22], ["tone", 349, 0.3, "sine", 0.2, 1.0, 0.44], ["tone", 262, 0.4, "sine", 0.2, 1.0, 0.66]],
	"death": [["tone", 330, 0.35, "tri", 0.3, 1.0, 0.0], ["tone", 262, 0.35, "tri", 0.3, 1.0, 0.26], ["tone", 196, 0.35, "tri", 0.3, 1.0, 0.52], ["tone", 131, 0.5, "tri", 0.3, 1.0, 0.78]],
	"error": [["tone", 150, 0.12, "sq", 0.2, 1.0, 0.0]],
	"ladder": [["tone", 300, 0.1, "tri", 0.25, 0.5, 0.0]],
	"shot": [["noise", 0, 0.12, "", 0.5, 1.0, 0.0], ["tone", 110, 0.1, "sq", 0.3, 0.4, 0.0]],
	"shot_small": [["noise", 0, 0.07, "", 0.3, 1.0, 0.0], ["tone", 220, 0.05, "sq", 0.15, 0.5, 0.0]],
	"shot_big": [["noise", 0, 0.22, "", 0.6, 1.0, 0.0], ["tone", 70, 0.2, "sq", 0.4, 0.4, 0.0]],
	"twang": [["tone", 330, 0.12, "tri", 0.2, 0.7, 0.0], ["noise", 0, 0.03, "", 0.1, 1.0, 0.0]],
	"throw": [["noise", 0, 0.08, "", 0.12, 1.0, 0.0], ["tone", 500, 0.06, "sine", 0.08, 0.6, 0.0]],
	"reload": [["tone", 900, 0.03, "sq", 0.12, 1.0, 0.0], ["tone", 700, 0.04, "sq", 0.12, 1.0, 0.08]],
	"click": [["tone", 1200, 0.02, "sq", 0.1, 1.0, 0.0]],
	"dry_click": [["tone", 1200, 0.02, "sq", 0.1, 1.0, 0.0]],      # Dec 7: an empty gun, a reload (the button click is a file now)
	"saw": [["tone", 90, 0.12, "saw", 0.25, 1.2, 0.0], ["noise", 0, 0.1, "", 0.15, 1.0, 0.0]],
	"boom": [["noise", 0, 0.45, "", 0.7, 1.0, 0.0], ["tone", 55, 0.4, "sine", 0.5, 0.5, 0.0]],
	"fire": [["noise", 0, 0.3, "", 0.25, 1.0, 0.0]],
	"detector_beep": [["tone", 1760, 0.04, "sq", 0.08, 0.8, 0.0]],
	"detector_ping": [["tone", 1320, 0.07, "sq", 0.12, 0.8, 0.0], ["tone", 1980, 0.12, "sq", 0.12, 0.8, 0.08]],
	"zap": [["tone", 1400, 0.06, "saw", 0.15, 0.5, 0.0], ["noise", 0, 0.05, "", 0.15, 1.0, 0.02]],
	"scream": [["tone", 900, 0.5, "saw", 0.25, 1.6, 0.0], ["tone", 600, 0.5, "sq", 0.12, 1.4, 0.05]],
	"spit": [["noise", 0, 0.1, "", 0.2, 1.0, 0.0], ["tone", 260, 0.08, "sine", 0.15, 0.5, 0.0]],
	"crit": [["tone", 1300, 0.05, "sq", 0.15, 1.0, 0.0]],      # Dec 8: just the ping; the hit itself is hit_flesh / hit_kill
	"stomp": [["tone", 90, 0.1, "sq", 0.35, 0.5, 0.0], ["noise", 0, 0.08, "", 0.35, 1.0, 0.0]],
	"thunder": [["rumble", 0, 2.2, "", 0.55, 1.0, 0.0], ["rumble", 0, 1.4, "", 0.35, 1.0, 0.35], ["tone", 42, 1.6, "sine", 0.25, 0.7, 0.05]],
}

## Recorded sounds (Daniel's Home Sound Effects, res://audio/sfx) used instead of the synth where they fit:
## effect -> [file, seconds to play (0 = all), where to start]
const FILES := {
	"water": ["pour", 0.9, 0.4], "drawer": ["drawer", 0.0, 0.0], "pages": ["pages", 0.0, 0.0], "drop": ["drop", 0.0, 0.0],
	"drag": ["drag", 0.0, 0.0], "boiling": ["boiling", 1.6, 1.0], "zipper": ["zipper", 1.0, 0.0], "writing": ["writing", 1.2, 0.0],
	"drip": ["drip", 0.0, 0.0], "slosh": ["slosh", 0.0, 0.0],
	# Dec 7: Daniel's second batch (NOX Sound samples)
	"door": ["door_open", 0.0, 0.0], "pickup": ["bag_pickup", 0.0, 0.0], "bag_drop": ["bag_drop", 0.0, 0.0],
	"unlock": ["key_unlock", 0.0, 0.0],
	"power_on": ["power_on", 0.0, 0.0, -4.0],      # Dec 7: a generator takes its coal
	# Dec 7: Daniel's cassette button click for menus and buttons (4th value: volume in dB)
	"click": ["ui_click", 0.0, 0.0, -8.0], "menu": ["ui_click", 0.0, 0.0, -6.0],
}
## Dec 7: effects with several recordings; one is picked at random each time, at this volume (dB)
const SETS := {
	"cloth_on": [["cloth_on_0", "cloth_on_1", "cloth_on_2"], -2.0],
	"cloth_off": [["cloth_off_0", "cloth_off_1", "cloth_off_2"], -2.0],
	# Dec 8: a weapon landing on one of the infected (Kenney's Impact Sounds, CC0): an ordinary hit, and the blow that kills
	"hit_flesh": [["hitfx_light_01", "hitfx_light_02", "hitfx_light_03", "hitfx_light_04", "hitfx_light_05", "hitfx_light_06", "hitfx_light_07", "hitfx_light_08", "hitfx_light_09", "hitfx_light_10"], -7.0],
	"hit_kill": [["hitfx_kill_01", "hitfx_kill_02", "hitfx_kill_03", "hitfx_kill_04", "hitfx_kill_05", "hitfx_kill_06", "hitfx_kill_07", "hitfx_kill_08", "hitfx_kill_09", "hitfx_kill_10"], -4.0],
}
## Dec 8: never the same recording twice in a row for one effect or voice kind (the last one picked, by key)
var _last_pick := {}
func _pick(key: String, list: Array) -> String:
	if list.size() == 1: return str(list[0])
	var choices: Array = list.filter(func(n): return n != _last_pick.get(key, ""))
	var nm: String = str(choices[randi() % choices.size()])
	_last_pick[key] = nm
	return nm
const STEP_DB := {"walk": -15.0, "run": -12.0}
var _steps := {}      # "step_<surface>_<walk|run>" -> its recordings, found once in res://audio/sfx

## Dec 7: a footstep on this surface ("snow", "snow_hard", "tile"...): one of the recordings named
## step_<surface>_<walk|run>_NN, a little louder running. No recordings for that surface: no sound.
func step(surface: String, run: bool) -> void:
	if _steps.is_empty():
		var da := DirAccess.open("res://audio/sfx")
		if da != null:
			for f in da.get_files():
				var nm := f.trim_suffix(".import").trim_suffix(".ogg")
				if not f.ends_with(".ogg") and not f.ends_with(".ogg.import"): continue
				if not nm.begins_with("step_") or nm.length() < 4: continue
				var key := nm.substr(0, nm.rfind("_"))
				if not _steps.has(key): _steps[key] = []
				if not _steps[key].has(nm): _steps[key].append(nm)
		if _steps.is_empty(): _steps["_none"] = []
	var kind := "run" if run else "walk"
	var list: Array = _steps.get("step_%s_%s" % [surface, kind], _steps.get("step_%s_walk" % surface, []))
	if list.is_empty(): return
	var path := "res://audio/sfx/%s.ogg" % list[randi() % list.size()]
	if not _file_cache.has(path): _file_cache[path] = load(path) if ResourceLoader.exists(path) else null
	if _file_cache[path] == null: return
	for p in _players:
		if not p.playing:
			p.stream = _file_cache[path]
			p.volume_db = float(STEP_DB[kind])
			p.pitch_scale = randf_range(0.95, 1.05)
			p.play()
			return
var _file_cache := {}

## Dec 7: voices (Daniel's recordings). `voice(kind)` speaks for your character in the voice picked in Settings
## (settings.voice: m1, m2, f1, f2 or off); `voice(kind, who)` for someone else (raiders use m1 or m2).
## Kinds: hit, pain, attack, effort, gasp, shocked, frozen, cough. Files voice_<who>_<kind>_NN; a kind the voice
## has no takes for borrows the other voice of the same sex. Each speaker-and-kind waits a moment between lines.
const VOICES := [["m1", "Male 1"], ["m2", "Male 2"], ["f1", "Female 1"], ["f2", "Female 2"], ["off", "Off"]]
const VOICE_GAP := {"hit": 0.45, "pain": 1.2, "attack": 0.9, "effort": 0.8, "gasp": 1.0, "shocked": 1.0, "frozen": 6.0, "cough": 4.0}
var _voices := {}
var _voice_t := {}
var last_voice := ""      # for tests: the last line asked for ("<who>_<kind>")

## Dec 7: the infected's voices (Daniel's ZOMBIE VOICES pack): zvoice_<kind>_NN, kinds idle, walk, chase, attack,
## hurt, dead. Quieter the farther away (nothing past 14 tiles). Each kind waits a moment between sounds so a horde
## doesn't drown everything out.
const ZGAP := {"idle": 2.5, "walk": 3.0, "chase": 0.9, "attack": 0.5, "hurt": 0.25, "dead": 0.2}
## Dec 8: how high or deep each kind of infected sounds (1.0 = the recording as made). Each one also gets its own
## small offset the first time it makes a sound, so two shamblers don't sound like twins. Unlisted kinds: 1.0,
## bosses 0.75.
const ZPITCH := {"shambler": 1.0, "lurcher": 0.94, "runner": 1.12, "brute": 0.78, "spitter": 1.06, "spitter_brute": 0.82,
	"charred": 0.9, "stalker": 1.15, "riot": 0.92, "soldier": 0.95, "screamer": 1.2, "crawler": 1.08, "drowned": 0.88,
	"hazmat": 0.9, "boss_foreman": 0.72}
const ZPITCH_SPREAD := 0.06      # each infected's own offset, up or down
var _zv := {}
var _zt := {}
var last_zombie := ""      # for tests
var last_zombie_pitch := 1.0      # for tests
var last_zombie_file := ""      # for tests
## The voice pitch for this infected: its kind's pitch times its own offset (kept on it as "vp").
static func zombie_pitch(e: Dictionary) -> float:
	if e.is_empty(): return 1.0
	if not e.has("vp"): e.vp = randf_range(1.0 - ZPITCH_SPREAD, 1.0 + ZPITCH_SPREAD)
	var t: String = str(e.get("type", ""))
	var base: float = float(ZPITCH.get(t, 0.75 if t.begins_with("boss") else 1.0))
	var stage_v: float = float(ZombieDecay.VOICE[clampi(int(e.get("look", {}).get("rot", 1)), 0, 3)]) if e.get("look", {}).has("rot") else 1.0      # Dec 8
	return base * float(e.vp) * stage_v
func zombie(kind: String, at: Vector2, e := {}) -> bool:
	var tiles: float = at.distance_to(Game.player.pos) / 16.0 if not Game.state.is_empty() else 0.0
	if tiles > 14.0: return false
	var now := Time.get_ticks_msec() / 1000.0
	if now < float(_zt.get(kind, -99.0)): return false
	_zt[kind] = now + float(ZGAP.get(kind, 0.5))
	last_zombie = kind
	if _zv.is_empty():
		var da := DirAccess.open("res://audio/sfx")
		if da != null:
			for f in da.get_files():
				if not f.ends_with(".ogg") and not f.ends_with(".ogg.import"): continue
				var nm := f.trim_suffix(".import").trim_suffix(".ogg")
				if not nm.begins_with("zvoice_"): continue
				var k := nm.substr(7, nm.rfind("_") - 7)
				if not _zv.has(k): _zv[k] = []
				if not _zv[k].has(nm): _zv[k].append(nm)
		if _zv.is_empty(): _zv["_none"] = []
	var list: Array = _zv.get(kind, [])
	if list.is_empty(): return false
	var zf := _pick("z_" + kind, list)
	last_zombie_file = zf
	var path := "res://audio/sfx/%s.ogg" % zf
	if not _file_cache.has(path): _file_cache[path] = load(path) if ResourceLoader.exists(path) else null
	if _file_cache[path] == null: return false
	last_zombie_pitch = zombie_pitch(e) * randf_range(0.97, 1.03)
	for p in _players:
		if not p.playing:
			p.stream = _file_cache[path]
			p.volume_db = -4.0 - tiles * 1.4
			p.pitch_scale = last_zombie_pitch
			p.play()
			return true
	return false
func voice(kind: String, who := "") -> bool:
	if who == "": who = str(Game.settings.get("voice", "m1"))
	if who == "off": return false
	var now := Time.get_ticks_msec() / 1000.0
	var key := who + "_" + kind
	if now < float(_voice_t.get(key, -99.0)): return false
	if _voices.is_empty():
		var da := DirAccess.open("res://audio/sfx")
		if da != null:
			for f in da.get_files():
				if not f.ends_with(".ogg") and not f.ends_with(".ogg.import"): continue
				var nm := f.trim_suffix(".import").trim_suffix(".ogg")
				if not nm.begins_with("voice_"): continue
				var k := nm.substr(6, nm.rfind("_") - 6)
				if not _voices.has(k): _voices[k] = []
				if not _voices[k].has(nm): _voices[k].append(nm)
		if _voices.is_empty(): _voices["_none"] = []
	var list: Array = _voices.get(key, [])
	if list.is_empty() and who.length() == 2:
		list = _voices.get("%s%s_%s" % [who[0], "2" if who[1] == "1" else "1", kind], [])
	_voice_t[key] = now + float(VOICE_GAP.get(kind, 0.6))
	last_voice = key
	if list.is_empty(): return false
	var path := "res://audio/sfx/%s.ogg" % list[randi() % list.size()]
	if not _file_cache.has(path): _file_cache[path] = load(path) if ResourceLoader.exists(path) else null
	if _file_cache[path] == null: return false
	for p in _players:
		if not p.playing:
			p.stream = _file_cache[path]
			p.volume_db = -3.0 if who == str(Game.settings.get("voice", "m1")) else -7.0
			p.pitch_scale = randf_range(0.97, 1.03)
			p.play()
			return true
	return false

var _cache := {}
var _players: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _music_cache := {}
var _track := ""

func _ready() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)

func set_volumes(sfx_pct: float, music_pct: float) -> void:
	_set_bus("SFX", sfx_pct / 100.0 * 0.6)
	_set_bus("Music", music_pct / 100.0 * (0.7 if ResourceLoader.exists("res://audio/music/joyful.ogg") else 0.35))

func _set_bus(bus_name: String, linear: float) -> void:
	var i := AudioServer.get_bus_index(bus_name)
	if i < 0:
		return
	AudioServer.set_bus_mute(i, linear <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(max(linear, 0.001)))

func play(effect: String) -> void:
	if SETS.has(effect):
		var sd: Array = SETS[effect]
		var names: Array = sd[0]
		var nm: String = _pick(effect, names)
		var spath := "res://audio/sfx/%s.ogg" % nm
		if not _file_cache.has(spath): _file_cache[spath] = load(spath) if ResourceLoader.exists(spath) else null
		if _file_cache[spath] == null: return
		for p in _players:
			if not p.playing:
				p.stream = _file_cache[spath]
				p.volume_db = float(sd[1])
				p.pitch_scale = randf_range(0.94, 1.06)
				p.play()
				return
		return
	for p in _players:
		if not p.playing: p.volume_db = 0.0; p.pitch_scale = 1.0
	if FILES.has(effect):
		var fd: Array = FILES[effect]
		var path := "res://audio/sfx/%s.ogg" % fd[0]
		if not _file_cache.has(path): _file_cache[path] = load(path) if ResourceLoader.exists(path) else null
		if _file_cache[path] != null:
			for p in _players:
				if not p.playing:
					p.stream = _file_cache[path]
					p.volume_db = float(fd[3]) if fd.size() > 3 else 0.0
					p.play(float(fd[2]))
					if float(fd[1]) > 0.0:
						get_tree().create_timer(float(fd[1])).timeout.connect(func(): if p.stream == _file_cache[path]: p.stop())
					return
			return
	if not EFFECTS.has(effect):
		return
	if not _cache.has(effect):
		_cache[effect] = _build(EFFECTS[effect], RATE)
	for p in _players:
		if not p.playing:
			p.stream = _cache[effect]
			p.play()
			return

func _wave(kind: String, phase: float) -> float:
	match kind:
		"sq": return 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
		"tri": return 4.0 * abs(fmod(phase, 1.0) - 0.5) - 1.0
		"saw": return 2.0 * fmod(phase, 1.0) - 1.0
		_: return sin(phase * TAU)

func _build(parts: Array, rate: int) -> AudioStreamWAV:
	var total := 0.0
	for pt in parts:
		total = max(total, pt[6] + pt[2])
	var buf := PackedFloat32Array()
	buf.resize(int(total * rate) + 1)
	for pt in parts:
		_add_part(buf, pt[0], pt[1], pt[2], pt[3], pt[4], pt[5], int(pt[6] * rate), rate)
	return _to_wav(buf, rate)

func _add_part(buf: PackedFloat32Array, kind: String, freq: float, dur: float, wave: String, vol: float, slide: float, offset: int, rate: int) -> void:
	var n := int(dur * rate)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		var env := pow(1.0 - t, 2.0)
		var s: float
		if kind == "noise":
			s = randf_range(-1.0, 1.0)
		elif kind == "rumble":
			# low, rolling noise: white noise through a slow low-pass, swelling as it goes
			phase += (randf_range(-1.0, 1.0) - phase) * 0.025
			s = clampf(phase * 7.0, -1.0, 1.0) * (0.6 + 0.4 * sin(t * 9.0))
		else:
			var f = freq * lerp(1.0, slide, t)
			phase += f / rate
			s = _wave(wave, phase)
		var j := offset + i
		if j < buf.size():
			buf[j] += s * vol * env

func _to_wav(buf: PackedFloat32Array, rate: int, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clamp(buf[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = buf.size()
	return w

## Gentle generative loop per season (built once, then cached).
func play_music(season: String) -> void:
	if ResourceLoader.exists("res://audio/music/joyful.ogg"):
		return      # Daniel's music packs are in: Soundscape picks the music (this synth music is the fallback)
	if _track == season and _music.playing:
		return
	_track = season
	if not _music_cache.has(season):
		_music_cache[season] = _build_music(season)
	_music.stream = _music_cache[season]
	_music.play()

func stop_music() -> void:
	_music.stop()
	_track = ""

func _build_music(season: String) -> AudioStreamWAV:
	var scales := {"spring": [0, 2, 4, 7, 9], "summer": [0, 2, 4, 5, 7, 9], "autumn": [0, 2, 3, 7, 8], "winter": [0, 3, 5, 7, 10]}
	var sc: Array = scales.get(season, scales.spring)
	var root := 262.0 if season != "winter" else 220.0
	var step := 0.34
	var steps := 32
	var rate := MUSIC_RATE
	var buf := PackedFloat32Array()
	buf.resize(int(steps * step * rate) + rate * 2)
	var chord_roots := [0, 5, 3, 4]
	var pattern := [0, 2, 4, 2, 1, 3, 4, 3]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(season)
	for i in steps:
		var bar := i / 8
		var st := i % 8
		var cr: int = sc[chord_roots[bar] % sc.size()]
		var off := int(i * step * rate)
		if st == 0:
			_add_part(buf, "tone", root * pow(2.0, (cr - 12) / 12.0), 2.4, "tri", 0.35, 1.0, off, rate)
		_add_part(buf, "tone", root * pow(2.0, (cr + sc[pattern[st] % sc.size()]) / 12.0), 0.5, "sine", 0.22, 1.0, off, rate)
		if rng.randf() > 0.78:
			_add_part(buf, "tone", root * pow(2.0, (cr + 12 + sc[(st + 2) % sc.size()]) / 12.0), 0.4, "tri", 0.1, 1.0, off, rate)
	# fold the tail back into the start so the loop is seamless
	var loop_len := int(steps * step * rate)
	for i in range(loop_len, buf.size()):
		buf[i - loop_len] += buf[i]
	buf.resize(loop_len)
	return _to_wav(buf, rate, true)
