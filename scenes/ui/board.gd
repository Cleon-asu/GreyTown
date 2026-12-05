class_name Board
extends Control
## The evidence board. Click two scraps to link them: a right link locks in with
## its reason, a wrong one bounces back with a one-line reason and no penalty.
## When every right link is found, "Close the case" appears.

signal closed
signal case_closed

const PANEL_SIZE := Vector2(1560, 900)
const CARD_SIZE := Vector2(480, 128)
const AREA_SIZE := Vector2(1440, 560)

var _panel: PanelContainer
var _title: Label
var _question: Label
var _area: Control
var _lines: Control
var _message: Label
var _progress: Label
var _close_case: Button
var _cards := {}
var _centers := {}
var _selected := ""
var _bounce := {}
var _color := UIStyle.TEAL


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	_build()


func open() -> void:
	var c := GameState.current_case()
	_color = GameState.phase_color()["color"]
	_title.text = "Evidence board  ·  Case %d: %s" % [GameState.phase, c.get("case", "")]
	_question.text = c.get("question", "")
	_selected = ""
	_bounce = {}
	_build_cards()
	_update_footer()
	if GameState.is_solved():
		_message.text = c.get("verdict", "")
	else:
		_message.text = "Click two scraps to link them."
	_message.add_theme_color_override("font_color", UIStyle.SOFT)
	visible = true


func close() -> void:
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode in [KEY_ESCAPE, KEY_B]:
		get_viewport().set_input_as_handled()
		close()


func _process(delta: float) -> void:
	if not visible or _bounce.is_empty():
		return
	_bounce["t"] -= delta
	if _bounce["t"] <= 0.0:
		_bounce = {}
	_lines.queue_redraw()


# --- building -----------------------------------------------------------

func _build() -> void:
	add_child(UIStyle.dim(0.72))
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.BOARD_BG, 28, 28))
	UIStyle.center(_panel, PANEL_SIZE)
	add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	_panel.add_child(col)

	var head := HBoxContainer.new()
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = SIZE_EXPAND_FILL
	_title = UIStyle.label("", 38, UIStyle.INK, true)
	_question = UIStyle.label("", 26, UIStyle.TEAL_DEEP, true)
	titles.add_child(_title)
	titles.add_child(_question)
	head.add_child(titles)
	var close_button := UIStyle.button("Close  (B)", UIStyle.INK, UIStyle.PAPER, 22)
	close_button.size_flags_vertical = SIZE_SHRINK_CENTER
	close_button.pressed.connect(close)
	head.add_child(close_button)
	col.add_child(head)

	_area = Control.new()
	_area.custom_minimum_size = AREA_SIZE
	_area.mouse_filter = MOUSE_FILTER_IGNORE
	col.add_child(_area)
	_lines = Control.new()
	_lines.set_anchors_preset(PRESET_FULL_RECT)
	_lines.mouse_filter = MOUSE_FILTER_IGNORE
	_lines.draw.connect(_draw_lines)
	_area.add_child(_lines)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 20)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	_progress = UIStyle.label("", 24, UIStyle.SOFT, true)
	_message = UIStyle.label("", 30, UIStyle.SOFT, true)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(_progress)
	texts.add_child(_message)
	foot.add_child(texts)
	_close_case = UIStyle.button("Close the case", UIStyle.CORAL, UIStyle.PAPER, 28)
	_close_case.size_flags_vertical = SIZE_SHRINK_CENTER
	_close_case.pressed.connect(_on_close_case)
	foot.add_child(_close_case)
	col.add_child(foot)


func _build_cards() -> void:
	for c in _cards.values():
		c.queue_free()
	_cards.clear()
	_centers.clear()
	var all := GameState.scraps()
	var rows := ceili(all.size() / 2.0)
	# Two staggered columns, spread over the area and centered vertically.
	var stagger := 70.0
	var gap_y := 0.0
	if rows > 1:
		gap_y = minf((AREA_SIZE.y - CARD_SIZE.y - stagger) / (rows - 1), 250.0)
	var top := (AREA_SIZE.y - (CARD_SIZE.y + stagger + gap_y * (rows - 1))) / 2.0
	for i in all.size():
		var s: Dictionary = all[i]
		var column := i % 2
		var row := floori(i / 2.0)
		var pos := Vector2(80 + column * (AREA_SIZE.x - CARD_SIZE.x - 160),
			top + row * gap_y + column * stagger)
		var card := _make_card(s)
		card.position = pos
		_area.add_child(card)
		_cards[s["id"]] = card
		_centers[s["id"]] = pos + CARD_SIZE / 2.0
	_lines.queue_redraw()


func _make_card(s: Dictionary) -> PanelContainer:
	var found := GameState.is_collected(s["id"])
	var card := PanelContainer.new()
	card.custom_minimum_size = CARD_SIZE
	card.size = CARD_SIZE
	card.mouse_filter = MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = CURSOR_POINTING_HAND if found else CURSOR_ARROW
	card.set_meta("id", s["id"])
	_style_card(card, false)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = MOUSE_FILTER_IGNORE
	if found:
		v.add_child(UIStyle.label(s["title"], 30, UIStyle.INK, true))
		v.add_child(UIStyle.label(s.get("detail", ""), 24, UIStyle.SOFT))
	else:
		v.add_child(UIStyle.label("?  Not found yet", 28, UIStyle.SOFT, true))
		v.add_child(UIStyle.label("Search with the magnifier", 22, UIStyle.SOFT))
		card.modulate.a = 0.6
	card.add_child(v)
	var pin := Control.new()
	pin.mouse_filter = MOUSE_FILTER_IGNORE
	pin.draw.connect(_draw_pin.bind(pin))
	card.add_child(pin)
	card.gui_input.connect(_on_card_input.bind(s["id"]))
	return card


func _draw_pin(pin: Control) -> void:
	# The pin sits on the card's top edge; undo the panel's content margin.
	var c := Vector2(CARD_SIZE.x / 2.0, 0.0) - pin.position
	pin.draw_circle(c, 11.0, _color)
	pin.draw_arc(c, 11.0, 0.0, TAU, 24, UIStyle.INK, 3.0, true)


func _style_card(card: PanelContainer, selected: bool) -> void:
	var border := _color if selected else UIStyle.LINE
	card.add_theme_stylebox_override("panel",
		UIStyle.box(UIStyle.CARD, 18, 18, border, 6 if selected else 3))


# --- linking ------------------------------------------------------------

func _on_card_input(event: InputEvent, id: String) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if GameState.is_solved():
		return
	if not GameState.is_collected(id):
		_say("You haven't found this scrap yet. Keep searching.", UIStyle.SOFT)
		return
	if _selected == "":
		_selected = id
		_style_card(_cards[id], true)
		return
	if _selected == id:
		_style_card(_cards[id], false)
		_selected = ""
		return
	var a := _selected
	_style_card(_cards[a], false)
	_selected = ""
	var r := GameState.try_link(a, id)
	match r["result"]:
		"right":
			_say(r["text"], UIStyle.TEAL_DEEP)
		"again":
			_say(r["text"], UIStyle.SOFT)
		_:
			_say(r["text"], UIStyle.CORAL)
			_bounce = {"a": a, "b": id, "t": 0.9}
			_shake(_cards[a])
			_shake(_cards[id])
	_update_footer()
	_lines.queue_redraw()
	if GameState.is_solved():
		_say(GameState.current_case().get("verdict", "Case solved") + "!  " + r["text"], UIStyle.TEAL_DEEP)


func _update_footer() -> void:
	_progress.text = "Links  %d / %d" % [GameState.found_links.size(), GameState.links().size()]
	_close_case.visible = GameState.is_solved()


func _say(text: String, color: Color) -> void:
	_message.text = text
	_message.add_theme_color_override("font_color", color)


func _shake(card: Control) -> void:
	var base := card.position
	var tw := create_tween()
	for dx in [14.0, -12.0, 8.0, -5.0, 0.0]:
		tw.tween_property(card, "position", base + Vector2(dx, 0), 0.05)


func _on_close_case() -> void:
	visible = false
	case_closed.emit()


func _draw_lines() -> void:
	var all := GameState.links()
	for i in all.size():
		if not GameState.is_link_found(i):
			continue
		var l: Array = all[i]
		var a: Vector2 = _centers.get(l[0], Vector2.ZERO)
		var b: Vector2 = _centers.get(l[1], Vector2.ZERO)
		_lines.draw_line(a, b, _color, 10.0, true)
		_lines.draw_circle(a, 12.0, _color)
		_lines.draw_circle(b, 12.0, _color)
	if not _bounce.is_empty():
		var alpha := clampf(_bounce["t"] / 0.9, 0.0, 1.0)
		var a: Vector2 = _centers.get(_bounce["a"], Vector2.ZERO)
		var b: Vector2 = _centers.get(_bounce["b"], Vector2.ZERO)
		var col := Color(UIStyle.CORAL, alpha)
		_lines.draw_dashed_line(a, b, col, 8.0, 18.0)
		var m := (a + b) / 2.0
		_lines.draw_line(m + Vector2(-16, -16), m + Vector2(16, 16), col, 8.0, true)
		_lines.draw_line(m + Vector2(16, -16), m + Vector2(-16, 16), col, 8.0, true)
