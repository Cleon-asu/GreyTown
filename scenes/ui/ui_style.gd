class_name UIStyle
extends RefCounted
## The storyboard's palette and small builders for the code-made UI.

const INK := Color("14282B")
const PAPER := Color("F5F1E8")
const CARD := Color("FBF9F3")
const LINE := Color("E3DDCB")
const TEAL := Color("2F7F79")
const TEAL_DEEP := Color("1F5F5A")
const TEAL_TINT := Color("DCEBE6")
const CORAL := Color("E4694F")
const CORAL_TINT := Color("F7D3C8")
const SOFT := Color("4B5F5E")
const MIST := Color("A9C4BF")
const BOARD_BG := Color("E7F0EC")

static var _bold: FontVariation


static func bold_font() -> Font:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 0.8
	return _bold


static func box(bg: Color, radius := 16, pad := 0, border := Color.TRANSPARENT, border_width := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad * 1.4
	sb.content_margin_right = pad * 1.4
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	if border_width > 0:
		sb.border_color = border
		sb.set_border_width_all(border_width)
	sb.anti_aliasing = true
	return sb


static func label(text: String, size := 24, color := INK, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", bold_font())
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func wrapped(text: String, size := 24, color := INK, width := 600.0, bold := false) -> Label:
	var l := label(text, size, color, bold)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


static func button(text: String, bg := TEAL, fg := PAPER, size := 26) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_font_override("font", bold_font())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, fg)
	b.add_theme_stylebox_override("normal", box(bg, 30, 14))
	b.add_theme_stylebox_override("hover", box(bg.lightened(0.12), 30, 14))
	b.add_theme_stylebox_override("pressed", box(bg.darkened(0.15), 30, 14))
	b.add_theme_stylebox_override("hover_pressed", box(bg.darkened(0.15), 30, 14))
	b.add_theme_stylebox_override("disabled", box(bg.lerp(Color(0.6, 0.6, 0.6), 0.6), 30, 14))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE
	return b


static func panel(bg: Color, radius := 20, pad := 18) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, radius, pad))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## A full-screen dark layer that also swallows clicks.
static func dim(alpha := 0.6) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(INK, alpha)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	return r


## Places a control centered on its parent with a fixed size.
static func center(c: Control, size: Vector2) -> void:
	c.set_anchors_preset(Control.PRESET_CENTER)
	c.offset_left = -size.x / 2.0
	c.offset_right = size.x / 2.0
	c.offset_top = -size.y / 2.0
	c.offset_bottom = size.y / 2.0
