class_name ReportPanel
extends Control
## "Why are you reporting this account?": a thin line-art panel on the right of the screen, shown
## when the player taps Report. Only the right reason finishes the report; a wrong one says why it
## does not fit, and the player picks again. Nothing is lost for a wrong pick.
##
## Data (the case's "decide" -> "report"):
##   account: "@Handle", facts: ["NAME  @Handle", ...] (read-only file of the clues),
##   title: "WHY ARE YOU REPORTING THIS ACCOUNT?", sent: "REPORT SENT",
##   options: [{ text, right?: true, why? }, ...]  (shown in a different order each time)

## The right reason was picked and the "sent" line has been read.
signal confirmed
## Closed without reporting (Back, or Esc).
signal cancelled

const WIDTH := 470.0
const MARGIN_RIGHT := 48.0
const PAD := 22.0
const LINE := Color(0.82, 0.92, 1.0, 0.85)
const LINE_SOFT := Color(0.82, 0.92, 1.0, 0.40)
const FILL := Color(0.04, 0.09, 0.18, 0.66)
const CELL_FILL := Color(0.10, 0.20, 0.36, 0.45)
const HOVER_FILL := Color(0.18, 0.34, 0.56, 0.55)
const TEXT := Color(0.94, 0.97, 1.0)
const SOFT := Color(0.70, 0.83, 0.95)
const WRONG := Color("FF8F76")
const RIGHT := Color("86E6C6")
## How long "REPORT SENT" is read before the report goes through (s).
const SENT_TIME := 0.9

var _data: Dictionary
var _rows: Array[Button] = []
var _cells: Array[Label] = []
var _hint: Label
var _panel: PanelContainer
var _done := false
var _font: FontVariation


## Builds the panel from the case data and slides it in.
func open(data: Dictionary) -> void:
	_data = data
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_font = FontVariation.new()
	_font.base_font = ThemeDB.fallback_font
	_font.spacing_glyph = 1

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(row)
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	spacer.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size.x = WIDTH
	_panel.size_flags_vertical = SIZE_SHRINK_CENTER
	var box := StyleBoxFlat.new()
	box.bg_color = FILL
	box.border_color = LINE_SOFT
	box.set_border_width_all(1)
	box.content_margin_left = PAD
	box.content_margin_right = PAD
	box.content_margin_top = PAD - 4.0
	box.content_margin_bottom = PAD - 4.0
	_panel.add_theme_stylebox_override("panel", box)
	row.add_child(_panel)
	var margin := Control.new()
	margin.custom_minimum_size.x = MARGIN_RIGHT
	margin.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(margin)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	_panel.add_child(v)
	_header(v)
	_file(v)
	var title := _text(String(_data.get("title", "WHY ARE YOU REPORTING THIS ACCOUNT?")).to_upper(), 20, TEXT, WIDTH - PAD * 2)
	v.add_child(title)
	_options(v)
	_footer(v)

	# Thin corner marks (a small square with a cross), over the whole panel.
	var marks := Control.new()
	marks.mouse_filter = MOUSE_FILTER_IGNORE
	marks.draw.connect(func(): _draw_marks(marks))
	_panel.add_child(marks)

	# Slides in from the right while fading in.
	_panel.modulate.a = 0.0
	position.x = 70.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.25)
	tw.tween_property(self, "position:x", 0.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Closes without reporting.
func cancel() -> void:
	if _done:
		return
	cancelled.emit()


func _header(v: VBoxContainer) -> void:
	var head := HBoxContainer.new()
	head.mouse_filter = MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 10)
	var bars := Control.new()
	bars.custom_minimum_size = Vector2(46, 14)
	bars.mouse_filter = MOUSE_FILTER_IGNORE
	bars.draw.connect(func():
		bars.draw_rect(Rect2(0, 2, 46, 3), LINE)
		bars.draw_rect(Rect2(0, 9, 24, 2), LINE_SOFT))
	head.add_child(bars)
	var title := _text("REPORT", 16, TEXT, 0.0)
	head.add_child(title)
	var fill := Control.new()
	fill.size_flags_horizontal = SIZE_EXPAND_FILL
	fill.mouse_filter = MOUSE_FILTER_IGNORE
	head.add_child(fill)
	head.add_child(_text(String(_data.get("account", "")), 16, SOFT, 0.0))
	v.add_child(head)
	v.add_child(_rule())


## The read-only account file: the facts the clues showed.
func _file(v: VBoxContainer) -> void:
	var facts: Array = _data.get("facts", [])
	if facts.is_empty():
		return
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = LINE_SOFT
	sb.set_border_width_all(1)
	sb.set_content_margin_all(12)
	box.add_theme_stylebox_override("panel", sb)
	box.mouse_filter = MOUSE_FILTER_IGNORE
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 4)
	inner.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(inner)
	inner.add_child(_text("ACCOUNT FILE", 13, SOFT, 0.0))
	for f in facts:
		inner.add_child(_text(String(f), 17, TEXT, WIDTH - PAD * 2 - 24.0))
	v.add_child(box)


func _options(v: VBoxContainer) -> void:
	var options: Array = _data.get("options", [])
	var order := range(options.size())
	order.shuffle()
	for slot in order.size():
		var opt: Dictionary = options[order[slot]]
		var b := Button.new()
		b.custom_minimum_size.y = 62
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_stylebox_override("normal", _row_style(CELL_FILL, LINE))
		b.add_theme_stylebox_override("hover", _row_style(HOVER_FILL, TEXT))
		b.add_theme_stylebox_override("pressed", _row_style(HOVER_FILL, TEXT))
		b.add_theme_stylebox_override("disabled", _row_style(CELL_FILL, LINE_SOFT))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var inner := HBoxContainer.new()
		inner.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		inner.offset_left = 10
		inner.offset_right = -10
		inner.mouse_filter = MOUSE_FILTER_IGNORE
		inner.add_theme_constant_override("separation", 14)
		b.add_child(inner)
		var cell := _text("%02d" % (slot + 1), 17, TEXT, 0.0)
		cell.custom_minimum_size = Vector2(38, 38)
		cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cell.size_flags_vertical = SIZE_SHRINK_CENTER
		cell.add_theme_stylebox_override("normal", _row_style(Color(0, 0, 0, 0), LINE_SOFT))
		inner.add_child(cell)
		var label := _text(String(opt.get("text", "")), 19, TEXT, WIDTH - PAD * 2 - 38.0 - 14.0 - 24.0)
		label.size_flags_vertical = SIZE_SHRINK_CENTER
		inner.add_child(label)
		b.pressed.connect(_pick.bind(order[slot], b, cell, label))
		v.add_child(b)
		_rows.append(b)
		_cells.append(cell)


func _footer(v: VBoxContainer) -> void:
	_hint = _text("", 17, SOFT, WIDTH - PAD * 2)
	_hint.custom_minimum_size.y = 46
	v.add_child(_hint)
	v.add_child(_rule())
	var foot := HBoxContainer.new()
	foot.mouse_filter = MOUSE_FILTER_IGNORE
	var back := Button.new()
	back.text = "[ BACK ]"
	back.flat = true
	back.focus_mode = Control.FOCUS_NONE
	back.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back.add_theme_font_override("font", _font)
	back.add_theme_font_size_override("font_size", 16)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		back.add_theme_color_override(c, SOFT)
	back.add_theme_color_override("font_hover_color", TEXT)
	back.pressed.connect(cancel)
	foot.add_child(back)
	v.add_child(foot)


## A reason was picked.
func _pick(index: int, button: Button, cell: Label, label: Label) -> void:
	if _done:
		return
	var opt: Dictionary = (_data.get("options", []) as Array)[index]
	if opt.get("right", false):
		_done = true
		for r in _rows:
			r.disabled = true
		button.add_theme_stylebox_override("disabled", _row_style(Color(RIGHT, 0.18), RIGHT))
		cell.text = "OK"
		cell.add_theme_color_override("font_color", RIGHT)
		label.add_theme_color_override("font_color", RIGHT)
		_say(String(_data.get("sent", "REPORT SENT")), RIGHT)
		get_tree().create_timer(SENT_TIME).timeout.connect(func(): confirmed.emit())
	else:
		button.add_theme_stylebox_override("normal", _row_style(Color(WRONG, 0.12), WRONG))
		button.add_theme_stylebox_override("hover", _row_style(Color(WRONG, 0.20), WRONG))
		cell.text = "X"
		cell.add_theme_color_override("font_color", WRONG)
		_say(String(opt.get("why", "That is not it. Look at the clues again.")), WRONG)


func _say(text: String, color: Color) -> void:
	_hint.text = text
	_hint.add_theme_color_override("font_color", color)
	_hint.modulate.a = 0.0
	create_tween().tween_property(_hint, "modulate:a", 1.0, 0.2)


# --- drawing helpers ------------------------------------------------------

func _text(text: String, size: int, color: Color, width: float) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	if width > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = width
	return l


func _row_style(fill: Color, line: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = line
	sb.set_border_width_all(1)
	return sb


func _rule() -> Control:
	var r := ColorRect.new()
	r.color = LINE_SOFT
	r.custom_minimum_size.y = 1
	r.mouse_filter = MOUSE_FILTER_IGNORE
	return r


## Four small squares with a cross, on the corners of the panel.
func _draw_marks(c: Control) -> void:
	var s := 16.0
	var o := PAD - 4.0
	var rect := Rect2(Vector2(-o, -o), c.size + Vector2(o, o) * 2.0 + Vector2(0, 0))
	for corner in [rect.position, Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y), rect.end]:
		var r := Rect2(corner - Vector2(s, s) / 2.0, Vector2(s, s))
		c.draw_rect(Rect2(r.position, r.size), Color(FILL, 0.9), true)
		c.draw_rect(r, LINE, false, 1.5)
		c.draw_line(r.position + Vector2(3, 3), r.end - Vector2(3, 3), LINE_SOFT, 1.0)
		c.draw_line(Vector2(r.end.x - 3, r.position.y + 3), Vector2(r.position.x + 3, r.end.y - 3), LINE_SOFT, 1.0)
