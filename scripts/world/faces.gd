class_name Faces
## Dec 14: the conversation faces from Daniel's portraits zip (art/faces/, one strip per person: nine moods, 24x24
## each). Not LimeZu. art/faces/looks.json says how that person's walking sprite has to look to match the face.
## A look with "face_id" shows that face; everything else (the player, the infected) keeps the old portrait.

const DIR := "res://art/faces/"
const MOODS := ["neutral", "happy", "excited", "surprised", "embarrassed", "concerned", "sad", "angry", "afraid"]
const SPARE := 32      # unassigned_extra_01..32, for people who'd otherwise be someone's twin
static var _looks := {}
static var _tex := {}

static func looks() -> Dictionary:
	if _looks.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string(DIR + "looks.json"))
		if j is Dictionary: _looks = j
	return _looks

static func _slug(who: String) -> String:
	return who.strip_edges().to_lower().replace(".", "").replace(" ", "_").replace("-", "_")

## The face for someone by name: "" when there isn't one. kid and vendor tell apart people who share a name.
static func id_for(who: String, kid := false, vendor := false) -> String:
	var s := _slug(who)
	if s == "": return ""
	s = {"mara": "mara_voss", "tomas": "tomas_voss", "ilse": "ilse_voss", "mabel": "mabel_quill", "dutch": "dutch_calloway"}.get(s, s)
	var order: Array = ["refugees", "residents", "story", "neighbors", "townsfolk", "festival", "children"]
	if vendor: order = ["festival", "refugees"]
	elif kid: order = ["children", "refugees"]
	for cat in order:
		if looks().has(cat + "_" + s): return cat + "_" + s
	return ""

## Change a look so the walking sprite matches the face, and remember which face it is.
static func wear(look: Dictionary, id: String) -> void:
	if not looks().has(id): return
	var l: Dictionary = looks()[id]
	for k in ["mi_acc_style", "mi_acc_color", "mi_hair_style", "mi_outfit_color", "mi_outfit_style", "mi_hair_tint", "mi_acc_tint", "mi_acc2_tint"]:
		look.erase(k)
	for k in l: look[k] = l[k]
	look["face_id"] = id

## A look for a face on its own (shop headers for keepers with no walking sprite of their own).
static func look_for(who: String) -> Dictionary:
	var id := id_for(who, false, true)
	if id == "": id = id_for(who)
	if id == "": return {}
	var l := {}
	wear(l, id)
	return l

## Everyone on a map gets their face. Two people who would share one get a spare face instead.
static func dress(folk: Array) -> void:
	var used := {}
	for f in folk:
		if f.look.has("face_id"): used[f.look.face_id] = true
	for f in folk:
		if f.look.has("face_id"): continue
		var id := id_for(str(f.name), f.look.get("child", false), str(f.role) == "merchant")
		if id == "" or (used.has(id) and id.begins_with("townsfolk_")):
			var start := absi(int(f.get("seed", 0)))
			var fits := spares_for(str(f.name))
			for i in fits.size():
				var spare := "unassigned_extra_%02d" % fits[(start + i) % fits.size()]
				if not used.has(spare):
					id = spare
					break
		if id == "": continue
		used[id] = true
		var police: bool = str(f.look.get("mi_acc", "")).begins_with("06_")
		var hat := str(f.look.get("mi_acc", ""))
		wear(f.look, id)
		if police and not str(f.look.mi_acc).begins_with("06_"): f.look.mi_acc = hat

## A second "Bea" gets a spare face that suits the name (no balding, grey-chinned Bea). The other names take any spare.
const MEN := ["abe", "bo", "cal", "dane", "eli", "ezra", "gus", "hal_jr", "ivo", "ned", "uri", "walt", "zeke"]
const WOMEN := ["bea", "cleo", "dot", "fay", "gwen", "hana", "mae", "ola", "pia", "rosa", "tess", "vi", "yara"]
const SPARE_MEN := [2, 4, 5, 7, 10, 11, 14, 16, 17, 18, 19, 20]
const SPARE_WOMEN := [1, 3, 6, 8, 9, 12, 13, 15, 21, 24, 25, 26, 28, 30]
const RESERVED := [22, 23, 32]      # Dec 21: kept for the farm hands (FarmHand.PEOPLE)

static func spares_for(who: String) -> Array:
	var s := _slug(who)
	if MEN.has(s): return SPARE_MEN
	if WOMEN.has(s): return SPARE_WOMEN
	return range(1, SPARE + 1).filter(func(i): return not RESERVED.has(i))

## The neighbours' looks (Data.npcs), once at start-up.
static func setup(data) -> void:
	for id in data.npcs:
		wear(data.npcs[id].look, "neighbors_" + id)

## Which face goes with a line.
static func mood_for(line: String) -> String:
	if Moods.LINES.has(line): return Moods.LINES[line]
	if line.begins_with("Thank") or line.contains(" thank"): return "happy"
	if line.ends_with("!"): return "excited"
	return "neutral"

static func texture(id: String, mood := "neutral") -> ImageTexture:
	var m := maxi(0, MOODS.find(mood))
	var k := "%s|%d" % [id, m]
	if not _tex.has(k):
		var strip: Texture2D = Art.override("faces/%s.png" % id)
		if strip == null: return null
		var im: Image = strip.get_image().duplicate()
		if im.is_compressed(): im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		_tex[k] = ImageTexture.create_from_image(im.get_region(Rect2i(m * 24, 0, 24, 24)))
	return _tex[k]
