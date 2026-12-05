class_name Newspaper
extends Control
## A local paper's front page, drawn in the game's flat style: masthead,
## section bar, two short articles, two drawn pictures and a "check it in
## three steps" box. Built at a fixed size (PAGE) from a clue's data; the same
## page hangs small on the Town Hall wall (see NewspaperBoard) and opens big
## when the spy reads it.
##
## Data (a clue of kind "newspaper"): "paper", "sections", "articles"
## ([{tags, headline, text}]), "steps_title", "steps" ([[bold, rest]]),
## "steps_footer".

const PAGE := Vector2(1500, 1100)
const PAPER := Color("FBF8F0")
const GRID := Color("3B4A4D")
const BAND := Color("6B7680")
const ACCENT := Color("7A5A2E")


## Fills the page with the clue's content. Call once, before or after adding it.
func build(s: Dictionary) -> void:
	for c in get_children():
		c.queue_free()
	custom_minimum_size = PAGE
	size = PAGE
	mouse_filter = MOUSE_FILTER_IGNORE

	var bg := Panel.new()
	bg.add_theme_stylebox_override("panel", UIStyle.box(PAPER, 6))
	bg.set_anchors_preset(PRESET_FULL_RECT)
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bg)

	var page := VBoxContainer.new()
	page.position = Vector2(30, 30)
	page.size = PAGE - Vector2(60, 60)
	page.add_theme_constant_override("separation", 0)
	page.mouse_filter = MOUSE_FILTER_IGNORE
	page.clip_contents = true
	add_child(page)

	# Masthead: MAGAZINE | CASCAIS DAILY NEWS | NEWSLETTERS, boxed by thin lines.
	page.add_child(_line(2))
	var mast := HBoxContainer.new()
	mast.custom_minimum_size.y = 110
	mast.add_theme_constant_override("separation", 0)
	mast.add_child(_mast_cell("MAGAZINE", 22, 300))
	mast.add_child(_vline())
	var title := _mast_cell(s.get("paper", "CASCAIS DAILY NEWS"), 64, 0, true)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	mast.add_child(title)
	mast.add_child(_vline())
	mast.add_child(_mast_cell("NEWSLETTERS", 22, 300))
	page.add_child(mast)
	page.add_child(_line(2))

	# Section bar: dark pills.
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 6)
	nav.custom_minimum_size.y = 44
	for name in s.get("sections", []):
		var pill := PanelContainer.new()
		pill.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.INK, 3, 6))
		pill.size_flags_horizontal = SIZE_EXPAND_FILL
		pill.size_flags_vertical = SIZE_SHRINK_CENTER
		pill.mouse_filter = MOUSE_FILTER_IGNORE
		var l := UIStyle.label(name, 15, UIStyle.PAPER, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pill.add_child(l)
		nav.add_child(pill)
	page.add_child(_pad(nav, 6))
	page.add_child(_line(2))
	var band := ColorRect.new()
	band.color = BAND
	band.custom_minimum_size.y = 24
	band.mouse_filter = MOUSE_FILTER_IGNORE
	page.add_child(band)

	# Body: two rows of [text | picture] and [picture | steps].
	var articles: Array = s.get("articles", [])
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 0)
	top.custom_minimum_size.y = 340
	var left := VBoxContainer.new()
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 14)
	left.mouse_filter = MOUSE_FILTER_IGNORE
	for i in articles.size():
		if i > 0:
			left.add_child(_line(1, UIStyle.LINE))
		left.add_child(_article(articles[i], i == 0))
	top.add_child(_pad(left, 26))
	top.add_child(_picture(_draw_town_hall, Vector2(470, 340)))
	page.add_child(top)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 0)
	bottom.size_flags_vertical = SIZE_EXPAND_FILL
	var pic := _picture(_draw_fake_phone, Vector2(0, 0))
	pic.size_flags_horizontal = SIZE_EXPAND_FILL
	bottom.add_child(pic)
	var steps := VBoxContainer.new()
	steps.custom_minimum_size.x = 470
	steps.add_theme_constant_override("separation", 10)
	steps.mouse_filter = MOUSE_FILTER_IGNORE
	steps.add_child(_tags(["GLOBAL", "WORLD"]))
	steps.add_child(UIStyle.wrapped(s.get("steps_title", ""), 32, UIStyle.INK, 460, true))
	steps.add_child(_line(1, UIStyle.LINE))
	var n := 1
	for step in s.get("steps", []):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		var num := UIStyle.label("%d." % n, 20, UIStyle.INK, true)
		num.size_flags_vertical = SIZE_SHRINK_BEGIN
		row.add_child(num)
		var text := RichTextLabel.new()
		text.bbcode_enabled = true
		text.fit_content = true
		text.scroll_active = false
		text.custom_minimum_size.x = 430
		text.mouse_filter = MOUSE_FILTER_IGNORE
		text.add_theme_font_size_override("normal_font_size", 20)
		text.add_theme_font_size_override("bold_font_size", 20)
		text.add_theme_font_override("bold_font", UIStyle.bold_font())
		text.add_theme_color_override("default_color", UIStyle.SOFT)
		text.text = "[b][color=#%s]%s[/color][/b] %s" % [UIStyle.INK.to_html(false), step[0], step[1]]
		row.add_child(text)
		steps.add_child(row)
		n += 1
	steps.add_child(_spacer(6))
	steps.add_child(UIStyle.wrapped(s.get("steps_footer", ""), 22, UIStyle.INK, 460, true))
	bottom.add_child(_pad(steps, 18))
	page.add_child(bottom)

	# A strip of tape: pinned to the wall.
	var tape := ColorRect.new()
	tape.color = Color(0.93, 0.91, 0.84, 0.92)
	tape.size = Vector2(280, 56)
	tape.position = Vector2(PAGE.x / 2.0 - 140, -24)
	tape.rotation_degrees = -1.5
	tape.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(tape)


func _article(a: Dictionary, first: bool) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	if first:
		v.add_child(_tags(a.get("tags", [])))
	v.add_child(UIStyle.wrapped(a.get("headline", ""), 40, UIStyle.INK, 800, true))
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.scroll_active = false
	text.custom_minimum_size.x = 800
	text.mouse_filter = MOUSE_FILTER_IGNORE
	text.add_theme_font_size_override("normal_font_size", 21)
	text.add_theme_font_size_override("bold_font_size", 21)
	text.add_theme_font_override("bold_font", UIStyle.bold_font())
	text.add_theme_color_override("default_color", UIStyle.SOFT)
	text.text = a.get("text", "")
	v.add_child(text)
	return v


## Small section tags with a round icon, underlined in brown.
func _tags(names: Array) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.size_flags_horizontal = SIZE_SHRINK_BEGIN
	v.mouse_filter = MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	for name in names:
		var tag := HBoxContainer.new()
		tag.add_theme_constant_override("separation", 6)
		tag.mouse_filter = MOUSE_FILTER_IGNORE
		var icon := Control.new()
		icon.custom_minimum_size = Vector2(18, 18)
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		icon.draw.connect(func():
			icon.draw_arc(Vector2(9, 9), 7.5, 0, TAU, 20, UIStyle.INK, 1.6, true)
			icon.draw_line(Vector2(1.5, 9), Vector2(16.5, 9), UIStyle.INK, 1.2, true)
			icon.draw_arc(Vector2(9, 9), 3.5, -PI / 2, PI / 2, 10, UIStyle.INK, 1.2, true))
		tag.add_child(icon)
		tag.add_child(UIStyle.label(name, 14, UIStyle.INK, true))
		row.add_child(tag)
	v.add_child(row)
	var rule := ColorRect.new()
	rule.color = ACCENT
	rule.custom_minimum_size.y = 3
	rule.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(rule)
	return v


func _picture(draw: Callable, min_size: Vector2) -> Control:
	var c := Control.new()
	c.custom_minimum_size = min_size
	c.clip_contents = true
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.draw.connect(draw.bind(c))
	c.resized.connect(c.queue_redraw)
	return c


## Picture 1: the Town Hall in the evening sun, white walls, blue roofs.
## Drawn in a 470 x 340 design space, scaled to cover the picture.
func _draw_town_hall(c: Control) -> void:
	var d := Vector2(470, 340)
	var k := maxf(c.size.x / d.x, c.size.y / d.y)
	c.draw_set_transform((c.size - d * k) / 2.0, 0.0, Vector2(k, k))
	c.draw_rect(Rect2(Vector2.ZERO, d), Color("BFD9EC"))
	c.draw_circle(Vector2(390, 70), 30, Color("FFF3C4"))
	c.draw_rect(Rect2(0, 290, d.x, 50), Color("E8E1CF"))
	var base := 290.0
	_house(c, Rect2(30, base - 120, 110, 120), Color("3A6FC4"))
	_house(c, Rect2(330, base - 110, 110, 110), Color("3A6FC4"))
	var x := 160.0
	c.draw_rect(Rect2(x, base - 160, 150, 160), Color.WHITE)
	c.draw_rect(Rect2(x + 150, base - 160, 18, 160), Color("D9DEE2"))
	c.draw_rect(Rect2(x + 45, base - 240, 60, 80), Color.WHITE)
	c.draw_colored_polygon(PackedVector2Array([Vector2(x + 35, base - 240),
		Vector2(x + 75, base - 295), Vector2(x + 115, base - 240)]), Color("3A6FC4"))
	c.draw_circle(Vector2(x + 75, base - 205), 15, Color("F4EFE1"))
	c.draw_line(Vector2(x + 75, base - 205), Vector2(x + 75, base - 215), UIStyle.INK, 2.5)
	c.draw_line(Vector2(x + 75, base - 205), Vector2(x + 83, base - 205), UIStyle.INK, 2.5)
	c.draw_rect(Rect2(x + 55, base - 64, 40, 64), Color("6E4B32"))
	for i in 3:
		c.draw_rect(Rect2(x + 18 + i * 44, base - 130, 22, 30), Color("2E4146"))
	c.draw_rect(Rect2(x + 104, base - 58, 24, 18), Color("FBF8F0"))
	c.draw_line(Vector2(x + 75, base - 295), Vector2(x + 75, base - 322), UIStyle.INK, 2)
	c.draw_colored_polygon(PackedVector2Array([Vector2(x + 75, base - 322),
		Vector2(x + 102, base - 315), Vector2(x + 75, base - 308)]), UIStyle.CORAL)
	c.draw_set_transform(Vector2.ZERO)


func _house(c: Control, r: Rect2, roof: Color) -> void:
	c.draw_rect(r, Color.WHITE)
	c.draw_colored_polygon(PackedVector2Array([r.position + Vector2(-10, 0),
		r.position + Vector2(r.size.x / 2.0, -44), r.position + Vector2(r.size.x + 10, 0)]), roof)
	c.draw_rect(Rect2(r.position + Vector2(r.size.x / 2.0 - 14, r.size.y - 46), Vector2(28, 46)), Color("6E4B32"))
	c.draw_rect(Rect2(r.position + Vector2(16, 26), Vector2(18, 22)), Color("2E4146"))
	c.draw_rect(Rect2(r.position + Vector2(r.size.x - 34, 26), Vector2(18, 22)), Color("2E4146"))


## Picture 2: a phone with a shark alert, a magnifier on the sender's name
## and a red "FAKE?" stamp. Drawn in a 960 x 470 design space.
func _draw_fake_phone(c: Control) -> void:
	var d := Vector2(960, 470)
	var k := maxf(c.size.x / d.x, c.size.y / d.y)
	c.draw_set_transform((c.size - d * k) / 2.0, 0.0, Vector2(k, k))
	c.draw_rect(Rect2(Vector2.ZERO, d), Color("2B4C5A"))
	for i in 8:
		c.draw_line(Vector2(0, 30 + i * 64), Vector2(d.x, i * 64 - 40), Color(1, 1, 1, 0.05), 18)
	var ph := Rect2(330, 36, 300, 470)
	c.draw_style_box(UIStyle.box(UIStyle.INK, 38), ph)
	var scr := ph.grow(-12)
	c.draw_style_box(UIStyle.box(Color("FDFCF8"), 28), scr)
	c.draw_style_box(UIStyle.box(UIStyle.INK, 10), Rect2(scr.position + Vector2(scr.size.x / 2.0 - 40, 10), Vector2(80, 20)))
	var font := UIStyle.bold_font()
	var x0 := scr.position.x + 18
	var y0 := scr.position.y + 44
	c.draw_circle(Vector2(x0 + 18, y0 + 22), 18, UIStyle.TEAL)
	c.draw_string(font, Vector2(x0 + 44, y0 + 18), "Cascais Town Hal1", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UIStyle.INK)
	c.draw_string(font, Vector2(x0 + 44, y0 + 38), "@CascaisTownHal1", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UIStyle.CORAL)
	c.draw_string(font, Vector2(x0, y0 + 84), "SHARK ALERT!", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, UIStyle.INK)
	for i in 2:
		c.draw_rect(Rect2(x0, y0 + 102 + i * 20, scr.size.x - 36 - i * 60, 9), UIStyle.LINE)
	var pic := Rect2(x0, y0 + 150, scr.size.x - 36, 150)
	c.draw_style_box(UIStyle.box(Color("1E9BD7"), 14), pic)
	c.draw_colored_polygon(PackedVector2Array([pic.position + Vector2(100, 110),
		pic.position + Vector2(122, 55), pic.position + Vector2(136, 110)]), Color("5B6770"))
	c.draw_colored_polygon(PackedVector2Array([pic.position + Vector2(140, 110),
		pic.position + Vector2(152, 75), pic.position + Vector2(162, 110)]), Color("5B6770"))
	# The magnifier, held over the sender's odd name, from the right.
	var m := Vector2(scr.end.x - 10, y0 + 26)
	c.draw_circle(m, 52, Color(1, 1, 1, 0.22))
	c.draw_arc(m, 52, 0, TAU, 48, UIStyle.INK, 10, true)
	c.draw_line(m + Vector2(38, 36), m + Vector2(110, 104), UIStyle.INK, 18, true)
	# Stamp.
	c.draw_set_transform((c.size - d * k) / 2.0 + Vector2(760, 300) * k, -0.25, Vector2(k, k))
	c.draw_style_box(UIStyle.box(Color.TRANSPARENT, 10, 0, UIStyle.CORAL, 7), Rect2(-120, -46, 240, 92))
	c.draw_string(font, Vector2(-92, 22), "FAKE?", HORIZONTAL_ALIGNMENT_LEFT, -1, 60, UIStyle.CORAL)
	c.draw_set_transform(Vector2.ZERO)


func _mast_cell(text: String, size: int, width: float, bold := false) -> Control:
	var l := UIStyle.label(text, size, UIStyle.INK if bold else UIStyle.SOFT, bold)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = width
	return l


func _line(h: float, color := GRID) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size.y = h
	r.mouse_filter = MOUSE_FILTER_IGNORE
	return r


func _vline() -> ColorRect:
	var r := ColorRect.new()
	r.color = GRID
	r.custom_minimum_size.x = 2
	r.mouse_filter = MOUSE_FILTER_IGNORE
	return r


func _pad(c: Control, m: int) -> MarginContainer:
	var p := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		p.add_theme_constant_override("margin_" + side, m)
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = c.size_flags_horizontal
	p.add_child(c)
	return p


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = MOUSE_FILTER_IGNORE
	return c
