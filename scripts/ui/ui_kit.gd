class_name UIKit
extends RefCounted
## Builds the game's look: warm wood-and-parchment panels with light wear
## (nails, tape, scuffs), plus small helpers for labels, buttons and slots.

# Interface colours. They follow the interface theme (Settings, Dec 1): "warm" is the Modern UI pack's wood and
# parchment (Style 1), "slate" its cool grey-lavender (Style 2). set_theme() swaps them; the art comes from
# art/ui/ or art/ui_slate/ (tools/mui_ui.py cuts both).
const THEMES := [["warm", "Warm wood"], ["slate", "Slate"]]
const THEME_COLOURS := {
	"warm": {"PARCH": "#f8d9a0", "PARCH_2": "#efc584", "PARCH_3": "#d9a35f", "WOOD": "#a8561b", "WOOD_DARK": "#5a2c0e", "OUTLINE": "#2e1607",
		"INK": "#4a2a12", "INK_SOFT": "#5c3a1c", "MOSS": "#3f7a2c"},
	"slate": {"PARCH": "#ece9f4", "PARCH_2": "#d9d5e8", "PARCH_3": "#b8b2d0", "WOOD": "#5c6a8e", "WOOD_DARK": "#2e3552", "OUTLINE": "#1a1e2e",
		"INK": "#262a3c", "INK_SOFT": "#454c66", "MOSS": "#2c6a3a"},
}
static var theme := "warm"
static var PARCH := Color("#f8d9a0")
static var PARCH_2 := Color("#efc584")
static var PARCH_3 := Color("#d9a35f")
static var WOOD := Color("#a8561b")
static var WOOD_DARK := Color("#5a2c0e")
static var OUTLINE := Color("#2e1607")
static var INK := Color("#4a2a12")
static var INK_SOFT := Color("#5c3a1c")
static var MOSS := Color("#3f7a2c")

static func set_theme(t: String) -> void:
	if not THEME_COLOURS.has(t): t = "warm"
	theme = t
	var c: Dictionary = THEME_COLOURS[t]
	PARCH = Color(c.PARCH); PARCH_2 = Color(c.PARCH_2); PARCH_3 = Color(c.PARCH_3)
	WOOD = Color(c.WOOD); WOOD_DARK = Color(c.WOOD_DARK); OUTLINE = Color(c.OUTLINE)
	INK = Color(c.INK); INK_SOFT = Color(c.INK_SOFT); MOSS = Color(c.MOSS)
const EMBER := Color("#c8642a")
const DANGER := Color("#b3392e")
const GOLD := Color("#e8b83a")
const PAPER_INK := Color("#f2e6d0")

## True when the pack interface art is installed (art/ui/) and high contrast is off: panels,
## buttons and slots then use Kenney's wood-and-parchment frames and the PostApocalypse slate cells.
static var textured := false

static func ui_tex(name: String) -> Texture2D:
	if theme == "slate":
		var t := Art.override("ui_slate/%s.png" % name)
		if t != null: return t
	return Art.override("ui/%s.png" % name)

## Frame widths (pixels) of the Modern User Interface pieces cut by tools/mui_ui.py. When that art is
## installed these win over the width a caller passes, since every piece has its own border.
## Values are [left, top, right, bottom] or one number for all four sides.
const FRAMES := {
	"window": 8, "panel_plain": 6, "panel": 6, "hud_panel": 6, "portrait": 6, "panel_danger": 6,
	"tooltip": 3, "row": 4, "slot": 4, "slot_hover": 4, "slot_selected": 4,
	"button": [4, 4, 4, 5], "button_hover": [4, 4, 4, 5], "button_pressed": [4, 5, 4, 4], "button_disabled": [4, 4, 4, 5],
	"button_green": [4, 4, 4, 5], "button_green_hover": [4, 4, 4, 5], "button_red": [4, 4, 4, 5], "button_red_hover": [4, 4, 4, 5],
	"badge": 4, "badge_bad": 4, "badge_good": 4, "bar_track": [4, 3, 4, 4], "slider_track": [5, 4, 5, 4],
}
static var _modern = null

## True when the Modern User Interface pieces are installed (art/ui/window.png).
static func modern() -> bool:
	if _modern == null:
		_modern = ui_tex("window") != null
	return _modern

## A nine-slice style from an interface picture: m = the frame's width in pixels.
static func tsb(name: String, m: int, pad := -1) -> StyleBoxTexture:
	var t := ui_tex(name)
	if t == null:
		return null
	var s := StyleBoxTexture.new()
	s.texture = t
	if modern() and FRAMES.has(name):
		var f = FRAMES[name]
		var e: Array = f if f is Array else [f, f, f, f]
		s.texture_margin_left = e[0]; s.texture_margin_top = e[1]
		s.texture_margin_right = e[2]; s.texture_margin_bottom = e[3]
		m = maxi(m, int(e.max()) - 1)
	else:
		s.set_texture_margin_all(m)
	s.set_content_margin_all(m if pad < 0 else pad)
	return s

static func sb(bg: Color, border: Color, bw := 2, radius := 3, shadow := OUTLINE, shadow_size := 2, pad := 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.shadow_color = shadow
	s.shadow_size = shadow_size
	s.set_content_margin_all(pad)
	s.anti_aliasing = false
	return s

static var _ui_font: Font = null
static var _bold_font: Font = null
## Text style (Settings, Nov 30; Daniel found the pixel text hard to read):
##   "pixel": Tiny5, the original pixel font. Every size under 16 draws at its own 8 px size.
##   "pixelify": Pixelify Sans, a pixel-style font with bigger, clearer letters.
##   "clear": Atkinson Hyperlegible, a smooth font made for easy reading, with a real bold.
## The window is drawn at 3x, so the smooth fonts get sharp letters at 3x the detail of the pixel font.
##   "ospixel": OS Pixel Sans (Dec 14), the default. "nico": Nico Pups, a rounder, playful choice.
const TEXT_STYLES := [["ospixel", "OS Pixel"], ["clear", "Clear"], ["nico", "Nico"], ["pixelify", "Pixelify"], ["pixel", "Pixel"]]
const FONT_FILES := {"ospixel": "res://art/fonts/ospixel.ttf", "nico": "res://art/fonts/nico.ttf", "pixelify": "res://art/fonts/pixelify.ttf", "clear": "res://art/fonts/clear.ttf"}
const NEW_FONTS := ["ospixel", "nico"]
## Their dot size was nudged (units per em) so letters space evenly. Each has its own sizes: for asked sizes up to 5, 7, 9, 11, 16, 23 and over
const SIZE_LADDERS := {"ospixel": [13, 13, 13, 14, 20, 27, 33], "nico": [10, 10, 11, 11, 15, 20, 25]}
static var text_style := "pixel"
static var text_big := false

## Change the text style and size; the next theme build and every new label use it.
static func set_text(style: String, big: bool) -> void:
	if style != text_style or big != text_big:
		text_style = style if FONT_FILES.has(style) or style == "pixel" else "pixel"
		text_big = big
		_ui_font = null
		_bold_font = null

## True for the fonts that are drawn at any size (not the fixed-size pixel font).
static func scalable() -> bool:
	return text_style != "pixel" and ui_font() != ThemeDB.fallback_font

## The size to draw text asked for at `size`. The pixel font draws every small size the same, so callers picked
## sizes 4 to 11 freely; for the scalable fonts those map onto a readable ladder (and one step bigger with
## Large text).
static func fs(size: int) -> int:
	if not scalable():
		return crisp_size(size)
	if SIZE_LADDERS.has(text_style):
		return int(SIZE_LADDERS[text_style][_step(size)]) + (2 if text_big else 0)
	var out: int = [6, 7, 8, 9, 12, 16, 21][_step(size)]
	if text_style == "pixelify": out += 1      # Pixelify's letters sit a little small for their size
	return out + (1 if text_big else 0)

static func _step(size: int) -> int:
	var tops := [5, 7, 9, 11, 16, 23]
	for i in tops.size():
		if size <= tops[i]: return i
	return tops.size()

## BBCode with [font_size=N] tags mapped through fs(), and the warm theme's ink colours written into strings
## swapped for the current theme's.
static func fs_bbcode(t: String) -> String:
	if theme != "warm":
		for pair in [["#5c3a1c", INK_SOFT], ["#5a2c0e", WOOD_DARK], ["#4a2a12", INK]]:
			t = t.replace(pair[0], "#" + (pair[1] as Color).to_html(false))
	if not scalable() or not t.contains("[font_size="): return t
	var re := RegEx.create_from_string("\\[font_size=(\\d+)\\]")
	var out := ""
	var at := 0
	for m in re.search_all(t):
		out += t.substr(at, m.get_start() - at) + "[font_size=%d]" % fs(int(m.get_string(1)))
		at = m.get_end()
	return out + t.substr(at)

## An inline picture from the interface pack for BBCode text ("[img=0xH]...[/img]"), sized to sit in a line of
## text; "" when the picture isn't installed.
static func img(name: String, h := 7, tint := "") -> String:
	var path := "res://art/%s/%s.png" % ["ui_slate" if theme == "slate" and ResourceLoader.exists("res://art/ui_slate/%s.png" % name) else "ui", name]
	if not ResourceLoader.exists(path): return ""
	var hh: int = [6, 7, 8, 9, 12, 16, 21][_step(h)] + (1 if text_big else 0) if scalable() else h      # pictures keep their size whatever the font
	if tint != "": return "[img height=%d color=%s]%s[/img]" % [hh, tint, path]   # a faded copy (empty hearts)
	return "[img=0x%d]%s[/img]" % [hh, path]

## A small picture from the interface pack as a control (art/ui/<name>.png), or an empty one.
static func pic(name: String, h := 0) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = ui_tex(name)
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if h > 0 and tr.texture != null:
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.custom_minimum_size = Vector2(roundf(float(tr.texture.get_width()) * h / tr.texture.get_height()), h)
	return tr

static func bold_font() -> Font:
	if _bold_font != null: return _bold_font
	_bold_font = ui_font()
	if text_style in NEW_FONTS:      # no bold cut: thicken the letters by a pixel
		var fv := FontVariation.new()
		fv.base_font = _bold_font
		fv.variation_embolden = 0.5
		_bold_font = fv
	elif text_style == "clear" and ResourceLoader.exists("res://art/fonts/clear_bold.ttf"):
		var f = load("res://art/fonts/clear_bold.ttf")
		if f is FontFile:
			_smooth(f)
			_bold_font = f
	return _bold_font

static func _smooth(f: FontFile) -> void:
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	f.hinting = TextServer.HINTING_LIGHT
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	f.fixed_size = 0
	f.oversampling = 0.0

static func _even(f: FontFile) -> void:
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_ONE_QUARTER

## The game's text font for the chosen style (see TEXT_STYLES), or Godot's built-in font if it's missing.
static func ui_font() -> Font:
	if _ui_font != null: return _ui_font
	_ui_font = ThemeDB.fallback_font
	if FONT_FILES.has(text_style) and ResourceLoader.exists(FONT_FILES[text_style]):
		var sf = load(FONT_FILES[text_style])
		if sf is FontFile:
			var dup: FontFile = sf.duplicate()
			_smooth(dup)
			if text_style in NEW_FONTS: _even(dup)
			_ui_font = dup
			return _ui_font
	if ResourceLoader.exists("res://art/fonts/ui.ttf"):
		var f = load("res://art/fonts/ui.ttf")
		if f is FontFile:
			f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			f.hinting = TextServer.HINTING_NONE
			f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
			f.fixed_size = 8
			f.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY
			_ui_font = f
	return _ui_font

static func make_theme(large_text: bool, high_contrast: bool) -> Theme:
	var t := Theme.new()
	set_text(str(Game.settings.get("text_style", "pixel")), large_text)
	set_theme(str(Game.settings.get("ui_theme", "warm")))
	t.default_font = ui_font()
	t.default_font_size = fs(7)
	t.set_font("bold_font", "RichTextLabel", bold_font())
	t.set_font("normal_font", "RichTextLabel", ui_font())
	for sz in ["normal_font_size", "bold_font_size"]:
		t.set_font_size(sz, "RichTextLabel", fs(7))
	var parch := Color.WHITE if high_contrast else PARCH
	var ink := Color.BLACK if high_contrast else INK
	t.set_color("font_color", "Label", ink)
	t.set_color("default_color", "RichTextLabel", ink)
	t.set_stylebox("panel", "PanelContainer", sb(parch, Color.BLACK if high_contrast else WOOD, 2, 3, OUTLINE, 2, 9))
	t.set_stylebox("panel", "Panel", sb(parch, WOOD))
	# buttons: varnished wood plank
	var bn := sb(Color("#b8682a"), WOOD_DARK, 1, 2, OUTLINE, 1, 3)
	bn.content_margin_left = 6; bn.content_margin_right = 6
	var bh := bn.duplicate(); bh.bg_color = Color("#cf7c34")
	var bp := bn.duplicate(); bp.bg_color = Color("#8e4c1c")
	var bd := bn.duplicate(); bd.bg_color = Color("#9a7a60")
	for st in [["normal", bn], ["hover", bh], ["pressed", bp], ["disabled", bd], ["focus", StyleBoxEmpty.new()]]:
		t.set_stylebox(st[0], "Button", st[1])
	t.set_color("font_color", "Button", Color("#fff1d6"))
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color("#ffe7b8"))
	t.set_color("font_disabled_color", "Button", Color("#e8d8c0"))
	t.set_constant("outline_size", "Button", 2)
	t.set_color("font_outline_color", "Button", Color(0.18, 0.08, 0.02, 0.8))
	t.set_stylebox("normal", "LineEdit", sb(Color("#fff6e4"), WOOD, 1, 2, Color(0, 0, 0, 0), 0, 3))
	t.set_stylebox("focus", "LineEdit", sb(Color("#fff6e4"), GOLD, 1, 2, Color(0, 0, 0, 0), 0, 3))
	t.set_color("font_color", "LineEdit", ink)
	t.set_color("font_color", "CheckBox", ink)
	t.set_stylebox("panel", "TooltipPanel", sb(Color("#fff1d0"), WOOD, 1, 2, OUTLINE, 1, 3))
	t.set_color("font_color", "TooltipLabel", ink)
	t.set_font_size("font_size", "TooltipLabel", fs(7))
	t.set_stylebox("scroll", "VScrollBar", sb(PARCH_3, PARCH_3, 0, 2, Color(0, 0, 0, 0), 0, 0))
	t.set_stylebox("grabber", "VScrollBar", sb(WOOD, WOOD, 0, 2, Color(0, 0, 0, 0), 0, 0))
	t.set_stylebox("grabber_highlight", "VScrollBar", sb(EMBER, EMBER, 0, 2, Color(0, 0, 0, 0), 0, 0))
	textured = not high_contrast and ui_tex("panel") != null
	if textured:
		t.set_stylebox("panel", "PanelContainer", tsb("panel_plain", 5, 10))
		t.set_stylebox("panel", "Panel", tsb("panel_plain", 5, 10))
		for st in [["normal", "button"], ["hover", "button_hover"], ["pressed", "button_pressed"], ["disabled", "button_disabled"]]:
			var b := tsb(st[1], 4, 3)
			b.content_margin_left = 7; b.content_margin_right = 7
			t.set_stylebox(st[0], "Button", b)
		t.set_stylebox("panel", "TooltipPanel", tsb("tooltip", 4, 6))
		if modern():
			# Modern UI buttons are light cards: dark lettering reads better than outlined white.
			t.set_color("font_color", "Button", INK)
			t.set_color("font_hover_color", "Button", WOOD_DARK)
			t.set_color("font_pressed_color", "Button", INK_SOFT)
			t.set_color("font_disabled_color", "Button", Color("#6a6a6a"))
			t.set_constant("outline_size", "Button", 0)
			var on := ui_tex("switch_on")
			if on != null:
				for k in ["checked", "checked_disabled"]:
					t.set_icon(k, "CheckBox", on)
				for k in ["unchecked", "unchecked_disabled"]:
					t.set_icon(k, "CheckBox", ui_tex("switch_off"))
				t.set_constant("h_separation", "CheckBox", 4)
			if ui_tex("slider_track") != null:
				var tr := tsb("slider_track", 4, 0)
				tr.content_margin_top = 3; tr.content_margin_bottom = 3
				t.set_stylebox("slider", "HSlider", tr)
				var fill := tsb("slider_track", 4, 0)
				fill.modulate_color = Color(1.25, 1.1, 0.8)
				fill.content_margin_top = 3; fill.content_margin_bottom = 3
				t.set_stylebox("grabber_area", "HSlider", fill)
				t.set_stylebox("grabber_area_highlight", "HSlider", fill)
				t.set_icon("grabber", "HSlider", ui_tex("slider_knob"))
				t.set_icon("grabber_highlight", "HSlider", ui_tex("slider_knob"))
			t.set_stylebox("scroll", "VScrollBar", sb(Color("#a88c70"), Color("#3a3a50"), 1, 2, Color(0, 0, 0, 0), 0, 0))
			t.set_stylebox("grabber", "VScrollBar", sb(Color("#d89a4e"), Color("#3a3a50"), 1, 2, Color(0, 0, 0, 0), 0, 0))
			t.set_stylebox("grabber_highlight", "VScrollBar", sb(Color("#f0b860"), Color("#3a3a50"), 1, 2, Color(0, 0, 0, 0), 0, 0))
			t.set_stylebox("normal", "LineEdit", tsb("slot", 4, 3))
			t.set_stylebox("focus", "LineEdit", tsb("slot_selected", 4, 3))
	t.set_constant("separation", "VBoxContainer", 3)
	t.set_constant("separation", "HBoxContainer", 4)
	t.set_constant("h_separation", "GridContainer", 2)
	t.set_constant("v_separation", "GridContainer", 2)
	return t

## A parchment panel with nails in the corners and a strip of tape: "lightly worn".
class WornPanel extends PanelContainer:
	var tape := true
	func _draw() -> void:
		if UIKit.textured:
			return
		var s := size
		for p in [Vector2(3, 3), Vector2(s.x - 5, 3), Vector2(3, s.y - 5), Vector2(s.x - 5, s.y - 5)]:
			draw_rect(Rect2(p, Vector2(2, 2)), Color("#6a6a72"))
			draw_rect(Rect2(p, Vector2(1, 1)), Color("#b8b8c0"))
		if tape and s.x > 120:
			draw_rect(Rect2(s.x * 0.72, -3, 22, 6), Color(0.93, 0.88, 0.72, 0.85))
			draw_rect(Rect2(s.x * 0.72, -3, 22, 1), Color(1, 1, 1, 0.4))
		# scuffs
		draw_rect(Rect2(8, s.y - 3, 10, 1), Color(0.55, 0.3, 0.1, 0.35))
		draw_rect(Rect2(s.x - 30, 2, 8, 1), Color(0.55, 0.3, 0.1, 0.25))

static func panel(min_w := 0.0, min_h := 0.0) -> WornPanel:
	var p := WornPanel.new()
	p.custom_minimum_size = Vector2(min_w, min_h)
	if textured and modern():
		p.add_theme_stylebox_override("panel", tsb("window", 8, 11))
	return p

## Snaps label sizes to 7, 14, 21 or 28. Since ui_font() draws whole-pixel sizes only, every size under 16
## (4 to 15) looks exactly the same and is crisp (checked Nov 23); this just keeps sizes tidy.
static func crisp_size(size: int) -> int:
	if size <= 7: return size
	return clampi(int(round(size / 7.0)) * 7, 7, 28)

static func label(text: String, size := 0, color = null, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	if size > 0:
		l.add_theme_font_size_override("font_size", fs(size))
	if color != null:
		l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func rich(bbcode: String, size := 0) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = fs_bbcode(bbcode)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if size > 0:
		r.add_theme_font_size_override("normal_font_size", fs(size))
		r.add_theme_font_size_override("bold_font_size", fs(size))
	return r

static func title(text: String, size := 14) -> Label:
	var l := label(text, size, WOOD_DARK)
	return l

## Single-symbol buttons that become Modern UI icon buttons when that art is installed.
const GLYPH_BUTTONS := {"✕": ["close", "Close"], "◀": ["left", "Previous"], "▶": ["right", "Next"]}

## A square icon button from the Modern UI pack (art/ui/ib_<name>.png); brighter on hover, dimmer when pressed.
static func icon_button(name: String, cb: Callable, tip := "") -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.icon = ui_tex("ib_" + name)
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(16, 16)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_theme_color_override("icon_hover_color", Color(1.18, 1.14, 1.08))
	b.add_theme_color_override("icon_pressed_color", Color(0.85, 0.82, 0.8))
	b.add_theme_color_override("icon_disabled_color", Color(0.6, 0.6, 0.6, 0.7))
	b.pressed.connect(func():
		Sfx.play("menu")
		cb.call())
	return b

## The pack's animated trash can (art/ui/trash_anim.png, 9 frames): [still frame, the lid flapping open and shut].
static func trash_textures() -> Array:
	var strip := ui_tex("trash_anim")
	if strip == null: return []
	var n := strip.get_width() / 16
	var at := AtlasTexture.new()
	at.atlas = strip
	at.region = Rect2(0, 0, 16, 16)
	var anim := AnimatedTexture.new()
	anim.frames = n
	for i in n:
		var f := AtlasTexture.new()
		f.atlas = strip
		f.region = Rect2(i * 16, 0, 16, 16)
		anim.set_frame_texture(i, f)
		anim.set_frame_duration(i, 0.07)
	return [at, anim]

## Puts a small dark symbol (art/ui/glyph_<name>.png) in front of a text button's label.
static func with_glyph(b: Button, name: String) -> Button:
	if textured and modern() and ui_tex("glyph_" + name) != null:
		b.icon = ui_tex("glyph_" + name)
		b.add_theme_constant_override("h_separation", 3)
	return b

static func button(text: String, cb: Callable, kind := "", min_w := 0.0) -> Button:
	if textured and modern() and GLYPH_BUTTONS.has(text) and ui_tex("ib_" + GLYPH_BUTTONS[text][0]) != null:
		return icon_button(GLYPH_BUTTONS[text][0], cb, GLYPH_BUTTONS[text][1])
	var b := Button.new()
	b.text = {"✕": "X", "◀": "<", "▶": ">"}.get(text, text)      # Dec 5: the fonts have none of these symbols
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.x = min_w
	if textured and kind in ["big", "danger"]:
		var nm := "button_green" if kind == "big" else "button_red"
		for st in [["normal", nm], ["hover", nm + "_hover"], ["pressed", nm]]:
			var ts := tsb(st[1], 4, 3)
			ts.content_margin_left = 10 if kind == "big" else 7; ts.content_margin_right = ts.content_margin_left
			if kind == "big": ts.content_margin_top = 4; ts.content_margin_bottom = 4
			b.add_theme_stylebox_override(st[0], ts)
		if kind == "big": b.add_theme_font_size_override("font_size", fs(9))
		if modern():
			b.add_theme_color_override("font_color", Color("#fff6e4"))
			b.add_theme_color_override("font_hover_color", Color.WHITE)
			b.add_theme_color_override("font_pressed_color", Color("#fff6e4"))
			b.add_theme_constant_override("outline_size", 2)
			b.add_theme_color_override("font_outline_color", Color(0.15, 0.1, 0.12, 0.85))
	elif kind == "big":
		var s := sb(Color("#5e9a44"), Color("#2c5a1c"), 1, 2, OUTLINE, 1, 4)
		s.content_margin_left = 10; s.content_margin_right = 10
		b.add_theme_stylebox_override("normal", s)
		var h := s.duplicate(); h.bg_color = Color("#6eae52"); b.add_theme_stylebox_override("hover", h)
		var p := s.duplicate(); p.bg_color = Color("#4a8434"); b.add_theme_stylebox_override("pressed", p)
		b.add_theme_font_size_override("font_size", fs(9))
	elif kind == "danger":
		var s := sb(Color("#a8443a"), Color("#5a1a14"), 1, 2, OUTLINE, 1, 3)
		s.content_margin_left = 6; s.content_margin_right = 6
		b.add_theme_stylebox_override("normal", s)
		var h := s.duplicate(); h.bg_color = Color("#bc5448"); b.add_theme_stylebox_override("hover", h)
	elif kind == "small":
		b.add_theme_font_size_override("font_size", fs(6))
	b.pressed.connect(func():
		Sfx.play("menu")
		cb.call())
	return b

## A conversation portrait that blinks now and then (Portrait Generator heads only).
static func blinking(look: Dictionary, px: int, mood := "neutral") -> TextureRect:
	var t := icon(Art.get_portrait(look, 0, mood), px)
	if MiChars.pg_available() and not look.get("infected", false) and not look.has("face_id"):
		var open_tex := Art.get_portrait(look)
		var shut := Art.get_portrait(look, 2)
		var tw := t.create_tween().set_loops()
		tw.tween_interval(2.6)
		tw.tween_callback(func(): t.texture = shut)
		tw.tween_interval(0.14)
		tw.tween_callback(func(): t.texture = open_tex)
	return t

static func icon(tex: Texture2D, px := 16) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(px, px)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

static func hbox(sep := -1) -> HBoxContainer:
	var h := HBoxContainer.new()
	if sep >= 0: h.add_theme_constant_override("separation", sep)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h

static func vbox(sep := -1) -> VBoxContainer:
	var v := VBoxContainer.new()
	if sep >= 0: v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v

static func scroll(child: Control, h: float) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.custom_minimum_size.y = h
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(child)
	return s

## A pack frame tinted toward a colour (base = the frame's own fill colour), or null without pack art.
static func tinted(name: String, m: int, pad: int, color: Color, base := PARCH_2) -> StyleBoxTexture:
	var ts := tsb(name, m, pad)
	if ts != null and color != base:
		ts.modulate_color = Color(color.r / maxf(base.r, 0.01), color.g / maxf(base.g, 0.01), color.b / maxf(base.b, 0.01), color.a)
	return ts

static func row_box(color := PARCH_2) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", tinted("row", 3, 6, color) if textured else sb(color, PARCH_3, 1, 2, Color(0, 0, 0, 0), 0, 5))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

## An item slot: icon + quantity. on_click(button_index) gets 1 for left, 2 for right.
static func slot(stack, on_click = null, tier := 0, selected := false, locked := false, size := 20) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(size, size)
	if textured:
		var ts := tsb("slot_selected" if selected else "slot", 4, 1)
		b.add_theme_stylebox_override("normal", ts)
		b.add_theme_stylebox_override("pressed", ts)
		b.add_theme_stylebox_override("hover", tsb("slot_selected" if selected else "slot_hover", 4, 1))
	else:
		var bg := Color("#fbe3b4") if selected else Color("#f0c88a")
		var s := sb(bg, Color("#e8402a") if selected else Color("#c0803e"), 1, 1, Color(0, 0, 0, 0), 0, 1)
		b.add_theme_stylebox_override("normal", s)
		var h := s.duplicate(); h.border_color = GOLD; b.add_theme_stylebox_override("hover", h)
		b.add_theme_stylebox_override("pressed", s)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if stack != null and Data.items.has(stack.id):
		var it: Dictionary = Data.items[stack.id]
		var ic := icon(Art.get_icon(stack.id, tier), size - 4)
		ic.position = Vector2(2, 2)
		ic.size = Vector2(size - 4, size - 4)
		if locked or (it.has("tool") and Game.tool_busy(it.tool) != null) or Game.is_broken(stack):
			ic.modulate = Color(1, 1, 1, 0.35)
		b.add_child(ic)
		# rarity corner, durability bar and loaded rounds for weapons and gear
		var rar: String = it.get("rarity", "")
		if rar != "" and rar != "Normal":
			var rc := ColorRect.new()
			rc.color = Color(Arsenal.rarity_color(rar))
			rc.size = Vector2(3, 3)
			rc.position = Vector2(1, 1)
			rc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(rc)
		var ql := Game.quality_of(stack)
		if ql > 0:
			# crop quality: a small silver or gold star in the bottom-left corner
			var qc := Color(FarmCare.QUALITY_COLOR[ql])
			for pt in [[2, size - 6, 3, 1], [3, size - 7, 1, 3], [2, size - 5, 1, 1], [4, size - 5, 1, 1]]:
				var st := ColorRect.new()
				st.color = qc
				st.position = Vector2(pt[0], pt[1]); st.size = Vector2(pt[2], pt[3])
				st.mouse_filter = Control.MOUSE_FILTER_IGNORE
				b.add_child(st)
		var md := Game.max_dur(stack.id)
		if md > 0 and (stack.has("dur") or Game.is_broken(stack)):
			var frac: float = clampf(float(Game.stack_dur(stack)) / float(md), 0.0, 1.0)
			var bg2 := ColorRect.new()
			bg2.color = Color(0, 0, 0, 0.5)
			bg2.size = Vector2(size - 4, 2)
			bg2.position = Vector2(2, size - 3)
			bg2.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(bg2)
			var fg := ColorRect.new()
			fg.color = Color("#e04030") if frac < 0.25 else (Color("#e8c030") if frac < 0.6 else Color("#60c040"))
			fg.size = Vector2(maxf(1.0, (size - 4) * frac), 2)
			fg.position = Vector2(2, size - 3)
			fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(fg)
		if Data.weapons.has(stack.id):
			var wd: Dictionary = Data.weapons[stack.id]
			var takes_ammo: bool = not Arsenal.ammo_ids(wd).is_empty()
			if (int(wd.mag) > 1 or takes_ammo) and wd.mode in ["shoot", "throw", "saw"]:
				# what it can still fire (Dec 12: loaded plus the ammo you carry for it, shared by every weapon that uses
				# it): crisp 7 px digits on a dark tab in the top-right corner (amber, red when empty)
				var rounds := Game.ammo_total(stack) if takes_ammo else int(Game.mag_of(stack))
				var txt := str(rounds)
				var tw: float = ui_font().get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(7)).x
				var tab := ColorRect.new()
				tab.color = Color(0.08, 0.06, 0.05, 0.85)
				tab.size = Vector2(ceilf(tw) + 3, 8)
				tab.position = Vector2(size - tab.size.x - 1, 1)
				tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
				b.add_child(tab)
				var ml := label(txt, 7, Color("#ff6a50") if rounds == 0 else Color("#ffd860"))
				ml.position = Vector2(tab.position.x + 2, 0)
				ml.size = Vector2(tw + 2, 9)
				ml.mouse_filter = Control.MOUSE_FILTER_IGNORE
				b.add_child(ml)
		if int(stack.qty) > 1:
			# stack count: crisp 7 px digits with a hard dark shadow (a thick outline smeared them)
			var qtxt := str(stack.qty)
			var q := label(qtxt, 7, Color.WHITE)
			q.add_theme_color_override("font_shadow_color", Color(0.05, 0.03, 0.02, 0.95))
			q.add_theme_constant_override("shadow_offset_x", 1)
			q.add_theme_constant_override("shadow_offset_y", 1)
			q.add_theme_constant_override("shadow_outline_size", 1)
			var qw: float = ui_font().get_string_size(qtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(7)).x
			q.position = Vector2(size - 2 - ceilf(qw), size - 11)
			b.add_child(q)
		b.tooltip_text = Game.item_display_name(stack.id) + ("" if it.price <= 0 else "  (%d gold each)" % it.price) + ("  [BROKEN]" if Game.is_broken(stack) else "") + "\n" + it.desc
	if on_click != null:
		# Right-click acts on press; left-click on release over the slot, so a press can still start a drag.
		b.gui_input.connect(func(ev):
			if not (ev is InputEventMouseButton):
				return
			var right: bool = ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed
			var left: bool = ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed and Rect2(Vector2.ZERO, b.size).has_point(ev.position)
			if right or left:
				Sfx.play("menu")
				on_click.call(1 if left else 2)
				b.accept_event())
	return b

static func hearts(n: int) -> String:
	var s := ""
	var full := img("heart_small", 6)
	var empty := img("heart_small", 6, "#00000038")
	for i in Balance.friendship.max_hearts:
		if full != "": s += full if i < n else empty
		else: s += "[color=#e0405a]*[/color]" if i < n else "[color=#c8a888]*[/color]"
	return s

## A mood face from the interface pack: good, ok, bad or sad (Dec 1).
static func mood(kind: String, h := 7) -> String:
	return img("mood_" + kind, h)

## A tick or a cross picture for yes / no in lists.
static func yes_no(on: bool) -> String:
	var t := img("check_small", 6) if on else ""
	return t if t != "" else ("Yes" if on else "[color=#00000060]-[/color]")

## A HUD bar from the PostApocalypse pack: an icon, then a framed track with a coloured fill.
class HudBar extends Control:
	var kind := "health"
	var frac := 1.0
	var text := ""  # the bar's name, shown as its tooltip
	func _init(k: String, f: float, w := 52.0) -> void:
		kind = k
		text = k.capitalize()
		tooltip_text = text
		frac = clampf(f, 0.0, 1.0)
		custom_minimum_size = Vector2(15 + w, 13 if UIKit.modern() else 12)
		mouse_filter = Control.MOUSE_FILTER_PASS
	func _draw() -> void:
		var h := size.y
		var ic := UIKit.ui_tex("icon_" + kind)
		if ic != null:
			draw_texture(ic, Vector2(0, roundf((h - ic.get_height()) / 2.0)))
		var tw := size.x - 15
		var tr := UIKit.tsb("bar_track", 4, 0)
		var fill := UIKit.ui_tex("bar_" + kind)
		if UIKit.modern():
			# Modern UI: dark track with an orange rim; the glossy fill sits in the dark part (3 px in, rows 2-7).
			draw_style_box(tr, Rect2(15, 0, tw, 13))
			var mw := roundf((tw - 6) * frac)
			if fill != null and mw > 0:
				var fs := StyleBoxTexture.new()
				fs.texture = fill
				fs.texture_margin_left = 2; fs.texture_margin_right = 2
				draw_style_box(fs, Rect2(18, 2, maxf(mw, 4), 6))
			return
		tr.texture_margin_top = 4; tr.texture_margin_bottom = 4; tr.texture_margin_left = 3; tr.texture_margin_right = 3
		draw_style_box(tr, Rect2(15, 0, tw, 12))
		var fw := roundf((tw - 4) * frac)
		if fill != null and fw > 0:
			draw_texture_rect(fill, Rect2(17, 4, fw, 4), false)

## The compact HUD's four meters (Nov 23): slim upright bars side by side, each with its icon underneath
## (art/ui/icon_<kind>.png). They fade back while nothing is wrong, wake for a few seconds when a value
## changes, and a bar under a quarter pulses. Hover a bar for its name and numbers.
class Meters extends Control:
	const COL := 14
	const BAR_H := 26
	const COLOURS := {"health": Color("#d8453a"), "energy": Color("#e8c03a"), "hunger": Color("#d8823a"), "thirst": Color("#3a90d8")}
	var rows: Array = []      # [kind, value, max]
	var wake := 0.0
	var _prev := {}
	var t := 0.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
	func set_rows(r: Array) -> void:
		for b in r:
			var k: String = b[0]
			if _prev.has(k) and absf(float(_prev[k]) - float(b[1])) >= 1.0: wake = 3.0
			_prev[k] = float(b[1])
		rows = r
		custom_minimum_size = Vector2(COL * rows.size(), BAR_H + 14)
		queue_redraw()
	func needs_attention() -> bool:
		for b in rows:
			if float(b[1]) / maxf(1.0, float(b[2])) < 0.5: return true
		return wake > 0.0
	func tick(dt: float) -> void:
		t += dt
		wake = maxf(0.0, wake - dt)
		for b in rows:
			if float(b[1]) / maxf(1.0, float(b[2])) <= 0.25:
				queue_redraw()
				break
	func _get_tooltip(at: Vector2) -> String:
		var i := int(at.x / COL)
		if i < 0 or i >= rows.size(): return ""
		var b: Array = rows[i]
		return "%s %d / %d" % [String(b[0]).capitalize(), int(ceil(float(b[1]))), int(b[2])]
	func _draw() -> void:
		for i in rows.size():
			var b: Array = rows[i]
			var k: String = b[0]
			var frac := clampf(float(b[1]) / maxf(1.0, float(b[2])), 0.0, 1.0)
			var x := i * COL
			var low := frac <= 0.25
			var pulse := 0.5 + 0.5 * sin(t * 7.0) if low else 1.0
			# track: a dark slot with a light rim
			var tr := Rect2(x + 4, 0, 6, BAR_H)
			draw_rect(tr, Color(0.08, 0.06, 0.05, 0.85))
			draw_rect(tr, Color(0.55, 0.42, 0.28, 0.9), false, 1.0)
			var fh := roundf((BAR_H - 2) * frac)
			if fh > 0:
				var c: Color = COLOURS.get(k, Color.WHITE)
				if low: c = c.lerp(Color.WHITE, 0.45 * (1.0 - pulse))
				draw_rect(Rect2(x + 5, 1 + BAR_H - 2 - fh, 4, fh), c)
				draw_rect(Rect2(x + 5, 1 + BAR_H - 2 - fh, 1, fh), c.lightened(0.35))
			var ic := UIKit.ui_tex("icon_" + k)
			if ic != null:
				draw_texture(ic, Vector2(x + (COL - ic.get_width()) / 2.0, BAR_H + 1), Color(1, 1, 1, 0.6 + 0.4 * pulse) if low else Color.WHITE)
