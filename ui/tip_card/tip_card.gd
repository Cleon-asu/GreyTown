class_name TipCard
extends Control
## The tip card shown when a case is solved: the skill, one habit, and the
## color that comes back.

signal continued

var _layer: Control


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false


func open(case_data: Dictionary, color_info: Dictionary) -> void:
	if _layer:
		_layer.queue_free()
	_layer = Control.new()
	_layer.set_anchors_preset(PRESET_FULL_RECT)
	_layer.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_layer)
	_layer.add_child(UIStyle.dim(0.65))

	var color: Color = color_info.get("color", UIStyle.TEAL)
	var card := PanelContainer.new()
	var sb := UIStyle.box(UIStyle.PAPER, 28, 36)
	sb.border_width_top = 34
	sb.border_color = color
	sb.content_margin_top = 60
	card.add_theme_stylebox_override("panel", sb)
	UIStyle.center(card, Vector2(820, 600))
	_layer.add_child(card)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 18)
	card.add_child(v)
	# A case can say in its own words what the player did ("result"); else
	# the card shows the skill and the habit.
	var result: Dictionary = case_data.get("result", {})
	var eyebrow := UIStyle.label(result.get("eyebrow", "TIP CARD  ·  " + case_data.get("verdict", "")), 22, UIStyle.SOFT, true)
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(eyebrow)
	var check := Control.new()
	check.custom_minimum_size = Vector2(0, 90)
	check.draw.connect(_draw_check.bind(check, color))
	v.add_child(check)
	var skill := UIStyle.wrapped(result.get("title", case_data.get("skill", "")), 40 if result else 46, UIStyle.INK, 700, true)
	skill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(skill)
	var habit := UIStyle.wrapped(result.get("text", case_data.get("habit", "")), 26 if result else 28, UIStyle.SOFT, 700)
	habit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(habit)
	if result.has("tip"):
		var tip := UIStyle.wrapped(result["tip"], 24, color, 700, true)
		tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(tip)
	var fg := UIStyle.PAPER if color_info.get("light_text", true) else UIStyle.INK
	var button := UIStyle.button("Continue", color, fg, 30)
	button.size_flags_horizontal = SIZE_SHRINK_CENTER
	button.pressed.connect(_on_continue)
	v.add_child(button)
	visible = true


func _on_continue() -> void:
	visible = false
	continued.emit()


func _draw_check(c: Control, color: Color) -> void:
	var center := Vector2(c.size.x / 2.0, 45)
	c.draw_circle(center, 40.0, color)
	c.draw_polyline(PackedVector2Array([center + Vector2(-18, 0), center + Vector2(-5, 14),
		center + Vector2(20, -14)]), UIStyle.PAPER, 8.0, true)
