class_name ReportPanel
extends Control
## "Why are you reporting this account?": a thin line grows out of the Report button, crosses the
## phone's edge, turns up and frames an open box (no fill, no bottom edge) with the question and a
## numbered list of reasons. Only the right reason finishes the report; a wrong one says why it does
## not fit, and the player picks again. Nothing is lost for a wrong pick.
##
## Data (the case's "decide" -> "report"):
##   title: "Why are you reporting this account?", sent: "Report sent.",
##   options: [{ text, right?: true, why? }, ...]  (shown in a different order each time)

## The right reason was picked and the "sent" line has been read.
signal confirmed
## Closed without reporting (Esc, a click outside, or Report tapped again).
signal cancelled

const WIDTH := 430.0
const PAD := 26.0
## How far above the Report button's height the box starts (px).
const RISE := 190.0
const LINE := Color("F5F1E8")
const CASING := Color("14282B")
const LINE_WIDTH := 2.5
const CASING_WIDTH := 6.0
const TEXT := Color("F5F1E8")
const HOVER := Color("9FE3D0")
const WRONG := Color("FF8F76")
const RIGHT := Color("86E6C6")
const GROW_TIME := 0.5
## How long "Report sent." is read before the report goes through (s).
const SENT_TIME := 0.9

var _data: Dictionary
var _from := Vector2.ZERO
var _box: VBoxContainer
var _hint: Label
var _rows: Array[Label] = []
var _progress := 0.0
var _done := false
var _top := 0.0
var _left := 0.0


## `from_point`: where the line starts (the Report button's right middle) and `left_x`: where the
## box's left edge stands, both in screen (global) coordinates.
func open(data: Dictionary, from_point: Vector2, left_x: float) -> void:
	_data = data
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var to_local := get_global_transform().affine_inverse()
	_from = to_local * from_point + Vector2(6, 0)
	_left = (to_local * Vector2(left_x, 0.0)).x
	var screen := get_viewport_rect().size
	_top = clampf(_from.y - RISE, 24.0, maxf(24.0, screen.y - 340.0))

	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 14)
	_box.mouse_filter = MOUSE_FILTER_IGNORE
	_box.position = Vector2(_left + PAD, _top + 22.0)
	_box.custom_minimum_size.x = WIDTH
	_box.resized.connect(queue_redraw)
	add_child(_box)
	_box.add_child(_label(String(_data.get("title", "Why are you reporting this account?")), 24, TEXT, true))
	var options: Array = _data.get("options", [])
	var order := range(options.size())
	order.shuffle()
	for slot in order.size():
		var opt: Dictionary = options[order[slot]]
		var row := _label("%d.  %s" % [slot + 1, String(opt.get("text", ""))], 21, TEXT, false)
		row.mouse_filter = MOUSE_FILTER_STOP
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.mouse_entered.connect(func(): _hover(row, true))
		row.mouse_exited.connect(func(): _hover(row, false))
		row.gui_input.connect(func(e: InputEvent) -> void:
			var mb := e as InputEventMouseButton
			if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				_pick(order[slot], row))
		_box.add_child(row)
		_rows.append(row)
	_hint = _label("", 18, WRONG, false)
	_hint.visible = false
	_box.add_child(_hint)

	# The line grows out of the button, then the words come in.
	_box.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_method(_set_progress, 0.0, 1.0, GROW_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_box, "modulate:a", 1.0, 0.25)


## Closes without reporting.
func cancel() -> void:
	if _done:
		return
	cancelled.emit()


func _set_progress(p: float) -> void:
	_progress = p
	queue_redraw()


func _hover(row: Label, on: bool) -> void:
	if _done or row.has_meta("wrong"):
		return
	row.add_theme_color_override("font_color", HOVER if on else TEXT)


## A reason was picked.
func _pick(index: int, row: Label) -> void:
	if _done:
		return
	var opt: Dictionary = (_data.get("options", []) as Array)[index]
	if opt.get("right", false):
		_done = true
		row.add_theme_color_override("font_color", RIGHT)
		_say(String(_data.get("sent", "Report sent.")), RIGHT)
		get_tree().create_timer(SENT_TIME).timeout.connect(func(): confirmed.emit())
	else:
		row.set_meta("wrong", true)
		row.add_theme_color_override("font_color", WRONG)
		_say(String(opt.get("why", "That is not it. Look at the clues again.")), WRONG)


func _say(text: String, color: Color) -> void:
	_hint.text = text
	_hint.add_theme_color_override("font_color", color)
	_hint.visible = true
	_hint.modulate.a = 0.0
	create_tween().tween_property(_hint, "modulate:a", 1.0, 0.2)


func _label(text: String, size: int, color: Color, bold: bool) -> Label:
	var l := UIStyle.wrapped(text, size, color, WIDTH, bold)
	l.add_theme_color_override("font_outline_color", CASING)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	return l


# --- the line -----------------------------------------------------------------

func _draw() -> void:
	if _box == null:
		return
	var right := _left + PAD * 2.0 + maxf(_box.size.x, WIDTH)
	var bottom := _box.position.y + _box.size.y + 12.0
	var pts := PackedVector2Array([
		_from,
		Vector2(_left, _from.y),
		Vector2(_left, _top),
		Vector2(right, _top),
		Vector2(right, bottom)])
	var part := _first_part(pts, _progress)
	if part.size() < 2:
		return
	# A dark casing under the light line, so it reads over the white phone screen and the dark bezel.
	draw_polyline(part, CASING, CASING_WIDTH, true)
	draw_polyline(part, LINE, LINE_WIDTH, true)


## The first `k` (0 to 1) of the way along a polyline, as a shorter polyline.
func _first_part(pts: PackedVector2Array, k: float) -> PackedVector2Array:
	var total := 0.0
	for i in pts.size() - 1:
		total += pts[i].distance_to(pts[i + 1])
	var left := total * clampf(k, 0.0, 1.0)
	var out := PackedVector2Array([pts[0]])
	for i in pts.size() - 1:
		var seg := pts[i].distance_to(pts[i + 1])
		if left >= seg:
			out.append(pts[i + 1])
			left -= seg
		else:
			out.append(pts[i].lerp(pts[i + 1], left / seg))
			break
	return out
