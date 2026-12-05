class_name TipCard
extends Control
## The card shown when a case is solved: what the player did, the giveaways,
## and one habit for next time.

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

	# Same look as the phone and the decide card: paper, a dark outline,
	# coral and teal accents.
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.CARD, 32, 34, UIStyle.INK, 4))
	UIStyle.center(card, Vector2(640, 400))
	_layer.add_child(card)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 20)
	card.add_child(v)

	# A case can say in its own words what the player did ("result"); else
	# the card shows the skill and the habit.
	var result: Dictionary = case_data.get("result", {})
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 10)
	var check := Control.new()
	check.custom_minimum_size = Vector2(26, 26)
	check.draw.connect(_draw_check.bind(check))
	head.add_child(check)
	head.add_child(UIStyle.label(result.get("eyebrow", case_data.get("verdict", "")).to_upper(), 18, UIStyle.TEAL_DEEP, true))
	v.add_child(head)

	var title := UIStyle.wrapped(result.get("title", case_data.get("skill", "")), 38, UIStyle.INK, 560, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)

	var body := UIStyle.wrapped(result.get("text", case_data.get("habit", "")), 22, UIStyle.SOFT, 540)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(body)

	if result.has("tip"):
		var tip := PanelContainer.new()
		tip.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.PAPER, 16, 12, UIStyle.LINE, 2))
		var tl := UIStyle.wrapped("Next time: " + String(result["tip"]), 20, UIStyle.SOFT, 520)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tip.add_child(tl)
		v.add_child(tip)

	var button := UIStyle.button("Continue", UIStyle.CORAL, UIStyle.PAPER, 26)
	button.size_flags_horizontal = SIZE_SHRINK_CENTER
	button.custom_minimum_size = Vector2(240, 58)
	button.pressed.connect(_on_continue)
	v.add_child(button)
	visible = true


func _on_continue() -> void:
	visible = false
	continued.emit()


func _draw_check(c: Control) -> void:
	var center := c.size / 2.0
	c.draw_circle(center, 13.0, UIStyle.TEAL)
	c.draw_polyline(PackedVector2Array([center + Vector2(-6, 0), center + Vector2(-2, 5),
		center + Vector2(7, -5)]), UIStyle.PAPER, 3.0, true)
