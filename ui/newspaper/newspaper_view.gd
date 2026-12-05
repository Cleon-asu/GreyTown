class_name NewspaperView
extends Control
## The newspaper read up close: the front page over a dark layer, scaled to
## fit the screen, with a close button under it.
## Esc, I or a click on the dark layer closes it.

signal closed
## The link under the page was pressed (a clue id, e.g. the real account).
signal link_pressed(clue: String)


func open(s: Dictionary) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var dim := UIStyle.dim(0.7)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			close()
	)
	add_child(dim)

	var paper := Newspaper.new()
	paper.build(s)
	add_child(paper)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	var x := UIStyle.button("Close", UIStyle.CORAL, UIStyle.PAPER, 24)
	x.tooltip_text = "Close (I or Esc)"
	x.pressed.connect(close)
	row.add_child(x)
	add_child(row)

	var fit := func() -> void:
		var view := get_viewport_rect().size
		var k := minf((view.x - 160.0) / Newspaper.PAGE.x, (view.y - 190.0) / Newspaper.PAGE.y)
		paper.scale = Vector2(k, k)
		paper.position = Vector2((view.x - Newspaper.PAGE.x * k) / 2.0, 50.0)
		row.reset_size()
		row.position = Vector2((view.x - row.size.x) / 2.0, 50.0 + Newspaper.PAGE.y * k + 26.0)
	fit.call_deferred()
	get_viewport().size_changed.connect(fit)


func close() -> void:
	closed.emit()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode in [KEY_ESCAPE, KEY_I, KEY_P]:
		get_viewport().set_input_as_handled()
		close()
