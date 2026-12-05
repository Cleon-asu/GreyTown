class_name PhotoCompare
extends Control
## "Spot the difference": two photos side by side, over the whole screen. The
## spy looks at both (the magnifier lens follows the pointer) and picks the one
## that is real. A wrong pick only says to look again; the right one ends it.
## Data comes from the case's "compare" entry:
##   title, prompt, button, right_line, wrong_line,
##   left / right: {art, label, spots?}, real: "left" or "right".

## The right photo was picked, and the line about it has been read.
signal solved

const READ_TIME := 2.6

var _data: Dictionary
var _buttons: Array[Button] = []
var _feedback: Label
var _done := false
var _photo_size := Vector2(520, 340)


func open(data: Dictionary, spot_source: Array = []) -> void:
	_data = data
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var dim := UIStyle.dim(0.9)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dim)

	# Everything sits in the middle of the screen. The photos are as big as the
	# window allows: two side by side, with the title above and the buttons below.
	var screen := get_viewport_rect().size
	var gap := 40.0
	var w := minf((screen.x - gap - 120.0) / 2.0, 700.0)
	var h := minf(w * 0.66, screen.y - 300.0)
	_photo_size = Vector2(h / 0.66, h)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.mouse_filter = MOUSE_FILTER_IGNORE
	center.add_child(col)

	var title := UIStyle.label(data.get("title", "Spot the difference"), 50, UIStyle.PAPER, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var prompt := UIStyle.label(data.get("prompt", "Which photo is the real one?"), 26, UIStyle.MIST)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(prompt)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(gap))
	row.mouse_filter = MOUSE_FILTER_IGNORE
	col.add_child(row)
	for side in ["left", "right"]:
		row.add_child(_side(side, data.get(side, {}), spot_source))

	_feedback = UIStyle.wrapped("", 24, UIStyle.PAPER, _photo_size.x * 2.0 + gap, true)
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.custom_minimum_size.y = 64
	col.add_child(_feedback)


func _side(side: String, d: Dictionary, spot_source: Array) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.CARD, 14, 8))
	var art := PhotoArt.new()
	art.custom_minimum_size = _photo_size
	art.setup(d.get("art", ""), d.get("spots", spot_source if d.get("with_spots", false) else []), true)
	art.spot_picked.connect(func(i: int):
		var spots: Array = art.spots
		_say(spots[i].get("label", ""), UIStyle.MIST))
	frame.add_child(art)
	v.add_child(frame)
	var b := UIStyle.button("%s is real" % d.get("label", ""), UIStyle.TEAL, UIStyle.PAPER, 26)
	b.size_flags_horizontal = SIZE_SHRINK_CENTER
	b.custom_minimum_size.x = 300
	b.pressed.connect(_pick.bind(side))
	_buttons.append(b)
	v.add_child(b)
	return v


func _pick(side: String) -> void:
	if _done:
		return
	if side == _data.get("real", "left"):
		_done = true
		for b in _buttons:
			b.disabled = true
		_say(_data.get("right_line", "Right. That is the real photo."), UIStyle.TEAL_TINT)
		await get_tree().create_timer(READ_TIME).timeout
		solved.emit()
	else:
		_say(_data.get("wrong_line", "Look again. Compare the two photos closely."), UIStyle.CORAL_TINT)


func _say(text: String, color: Color) -> void:
	_feedback.text = text
	_feedback.add_theme_color_override("font_color", color)
