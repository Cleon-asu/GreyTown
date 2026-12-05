class_name Hud
extends Control
## On-screen info while playing: alert badge, lead, clue counter, messages,
## the magnifier and phone buttons, the leave button, and the glowing markers
## for hidden spots while the magnifier is held.

signal magnifier_pressed
signal magnifier_released
## The phone (solo) or the evidence board (multiplayer).
signal phone_pressed
signal leave_pressed
signal spot_clicked(spot: HiddenSpot)

const SPOT_SIZE := 76.0

var _alert_panel: PanelContainer
var _alert_dot: Control
var _lead_panel: PanelContainer
var _lead_label: Label
var _count_panel: PanelContainer
var _count_label: Label
var _message_panel: PanelContainer
var _message_label: Label
var _inside_panel: PanelContainer
var _inside_label: Label
var _board_button: Button
var _mag_button: Button
var _hint: PanelContainer
var _hint_label: Label
var _spot_root: Control
var _spot_buttons: Array[Button] = []
var _spot_targets: Array[HiddenSpot] = []
var _message_time := 0.0
var _t := 0.0
var _board_pulse := false
var _magnifier_on := false
## Multiplayer only: the Town Panic bar.
var _panic: Meter


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_build()


func _process(delta: float) -> void:
	_t += delta
	_alert_dot.queue_redraw()
	if _message_time > 0.0:
		_message_time -= delta
		_message_panel.modulate.a = clampf(_message_time / 0.4, 0.0, 1.0)
		_message_panel.visible = _message_time > 0.0
	if _board_pulse:
		_board_button.modulate = Color.WHITE.lerp(Color(1.25, 1.25, 1.25), 0.5 + 0.5 * sin(_t * 6.0))
	for b in _spot_buttons:
		if b.visible:
			b.queue_redraw()


# --- public -------------------------------------------------------------

func refresh() -> void:
	var total := GameState.scrap_count()
	_count_panel.visible = total > 0
	if Net.in_match:
		# Vex's fakes count too, so the total would give them away.
		_count_label.text = "Clues found  %d" % GameState.collected.size()
	else:
		_count_label.text = "Clues  %d / %d" % [GameState.found_count(), total]
	_board_button.visible = total > 0


func set_lead(text: String) -> void:
	_lead_panel.visible = text != ""
	_lead_label.text = "Lead:  " + text


func set_alert(on: bool) -> void:
	_alert_panel.visible = on


## Multiplayer: the town's panic, 0 to 100 (Minister Vex wins at 100).
func set_panic(value: float) -> void:
	if _panic == null:
		_panic = Meter.new("TOWN PANIC", UIStyle.CORAL, 420.0)
		_panic.position = Vector2(28, 104)
		add_child(_panic)
	_panic.set_value(value / 100.0, "%d%%" % roundi(value), value >= 80.0)


func set_inside(place: String) -> void:
	_inside_panel.visible = place != ""
	_inside_label.text = place


func set_magnifier(on: bool) -> void:
	_magnifier_on = on
	_mag_button.add_theme_stylebox_override("normal",
		UIStyle.box(UIStyle.CORAL if on else UIStyle.INK, 46, 10))
	if not on:
		update_spots([])


func set_hint_visible(on: bool) -> void:
	_hint.visible = on


## The controls line, bottom left (shorter before the spy has the magnifier).
func set_hint(text: String) -> void:
	_hint_label.text = text


## The magnifier button, once the spy has the magnifier.
func set_magnifier_available(on: bool) -> void:
	_mag_button.visible = on


func pulse_board(on: bool) -> void:
	_board_pulse = on
	if not on:
		_board_button.modulate = Color.WHITE


## Shows a one-line message for a few seconds.
func say(text: String, seconds := 4.0) -> void:
	if text == "":
		return
	_message_label.text = text
	_message_time = seconds
	_message_panel.visible = true
	_message_panel.modulate.a = 1.0


## spots: Array of [HiddenSpot, Vector2 screen position].
func update_spots(spots: Array) -> void:
	while _spot_buttons.size() < spots.size():
		_spot_buttons.append(_make_spot_button())
		_spot_targets.append(null)
	for i in _spot_buttons.size():
		var b := _spot_buttons[i]
		if i < spots.size():
			_spot_targets[i] = spots[i][0]
			var pos: Vector2 = spots[i][1]
			b.position = pos - Vector2(SPOT_SIZE, SPOT_SIZE) / 2.0
			b.visible = true
		else:
			_spot_targets[i] = null
			b.visible = false


# --- building -----------------------------------------------------------

func _build() -> void:
	_spot_root = Control.new()
	_spot_root.set_anchors_preset(PRESET_FULL_RECT)
	_spot_root.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_spot_root)

	# Alert badge, top left.
	_alert_panel = UIStyle.panel(Color(UIStyle.INK, 0.92), 30, 12)
	_alert_panel.position = Vector2(28, 28)
	var alert_row := HBoxContainer.new()
	alert_row.add_theme_constant_override("separation", 12)
	_alert_dot = Control.new()
	_alert_dot.custom_minimum_size = Vector2(26, 26)
	_alert_dot.mouse_filter = MOUSE_FILTER_IGNORE
	_alert_dot.draw.connect(_draw_alert_dot)
	alert_row.add_child(_alert_dot)
	alert_row.add_child(UIStyle.label("ALERT ON", 24, UIStyle.PAPER, true))
	_alert_panel.add_child(alert_row)
	add_child(_alert_panel)

	# Lead, top center.
	_lead_panel = UIStyle.panel(Color(UIStyle.INK, 0.92), 30, 14)
	_lead_panel.set_anchors_preset(PRESET_CENTER_TOP)
	_lead_panel.offset_left = -520
	_lead_panel.offset_right = 520
	_lead_panel.offset_top = 28
	_lead_label = UIStyle.label("", 26, UIStyle.PAPER, true)
	_lead_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lead_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lead_panel.add_child(_lead_label)
	add_child(_lead_panel)

	# Scrap counter, top right.
	_count_panel = UIStyle.panel(Color(UIStyle.INK, 0.92), 30, 12)
	_count_panel.set_anchors_preset(PRESET_TOP_RIGHT)
	_count_panel.offset_left = -270
	_count_panel.offset_right = -28
	_count_panel.offset_top = 28
	_count_label = UIStyle.label("", 26, UIStyle.PAPER, true)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_panel.add_child(_count_label)
	add_child(_count_panel)

	# Message line, bottom center.
	_message_panel = UIStyle.panel(UIStyle.CARD, 26, 16)
	_message_panel.set_anchors_preset(PRESET_CENTER_BOTTOM)
	_message_panel.offset_left = -560
	_message_panel.offset_right = 560
	_message_panel.offset_top = -190
	_message_panel.offset_bottom = -120
	_message_label = UIStyle.label("", 28, UIStyle.INK, true)
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message_panel.add_child(_message_label)
	_message_panel.visible = false
	add_child(_message_panel)

	# Inside a building: the place name and the way out, bottom left.
	_inside_panel = UIStyle.panel(Color(UIStyle.INK, 0.92), 30, 12)
	_inside_panel.set_anchors_preset(PRESET_BOTTOM_LEFT)
	_inside_panel.offset_left = 28
	_inside_panel.offset_top = -120
	_inside_panel.offset_bottom = -28
	_inside_panel.mouse_filter = MOUSE_FILTER_PASS
	var inside_row := HBoxContainer.new()
	inside_row.add_theme_constant_override("separation", 18)
	_inside_label = UIStyle.label("", 26, UIStyle.PAPER, true)
	inside_row.add_child(_inside_label)
	var leave := UIStyle.button("Leave  (Esc)", UIStyle.TEAL, UIStyle.PAPER, 22)
	leave.pressed.connect(func(): leave_pressed.emit())
	inside_row.add_child(leave)
	_inside_panel.add_child(inside_row)
	_inside_panel.visible = false
	add_child(_inside_panel)

	# Controls hint, bottom left (hidden while inside).
	_hint = UIStyle.panel(Color(UIStyle.INK, 0.8), 22, 10)
	_hint.set_anchors_preset(PRESET_BOTTOM_LEFT)
	_hint.offset_left = 28
	_hint.offset_top = -76
	_hint.offset_bottom = -28
	_hint_label = UIStyle.label(
		"WASD: move     Click: use     Hold Space or right mouse: magnifier     P: phone     Wheel: zoom",
		19, UIStyle.MIST)
	_hint.add_child(_hint_label)
	add_child(_hint)

	# Phone and magnifier buttons, bottom right.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	row.offset_left = -420
	row.offset_right = -28
	row.offset_top = -124
	row.offset_bottom = -28
	row.alignment = BoxContainer.ALIGNMENT_END
	_board_button = UIStyle.button("Phone  (P)" if not Net.in_match else "Board  (B)", UIStyle.INK, UIStyle.PAPER, 24)
	_board_button.size_flags_vertical = SIZE_SHRINK_CENTER
	_board_button.pressed.connect(func(): phone_pressed.emit())
	row.add_child(_board_button)
	_mag_button = UIStyle.button("", UIStyle.INK, UIStyle.PAPER, 24)
	_mag_button.custom_minimum_size = Vector2(96, 96)
	_mag_button.add_theme_stylebox_override("normal", UIStyle.box(UIStyle.INK, 48, 10))
	_mag_button.add_theme_stylebox_override("hover", UIStyle.box(UIStyle.TEAL_DEEP, 48, 10))
	_mag_button.add_theme_stylebox_override("pressed", UIStyle.box(UIStyle.CORAL, 48, 10))
	_mag_button.tooltip_text = "Magnifier: click to switch on and off, or hold Space or the right mouse button"
	_mag_button.button_down.connect(func(): magnifier_pressed.emit())
	_mag_button.button_up.connect(func(): magnifier_released.emit())
	var icon := Control.new()
	icon.set_anchors_preset(PRESET_FULL_RECT)
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.draw.connect(_draw_magnifier_icon.bind(icon))
	_mag_button.add_child(icon)
	row.add_child(_mag_button)
	add_child(row)


func _make_spot_button() -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = FOCUS_NONE
	b.size = Vector2(SPOT_SIZE, SPOT_SIZE)
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.tooltip_text = "Hidden clue: click to collect"
	for s in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.draw.connect(_draw_spot.bind(b))
	b.pressed.connect(_on_spot_button.bind(b))
	b.visible = false
	_spot_root.add_child(b)
	return b


func _on_spot_button(b: Button) -> void:
	var i := _spot_buttons.find(b)
	if i >= 0 and _spot_targets[i]:
		spot_clicked.emit(_spot_targets[i])


# --- drawing ------------------------------------------------------------

func _draw_alert_dot() -> void:
	var c := _alert_dot.size / 2.0
	var k := 0.5 + 0.5 * sin(_t * 6.0)
	_alert_dot.draw_circle(c, 7.0 + 6.0 * k, Color(UIStyle.CORAL, 0.35 * (1.0 - k)))
	_alert_dot.draw_circle(c, 7.0, UIStyle.CORAL)


func _draw_magnifier_icon(icon: Control) -> void:
	var c := icon.size / 2.0 - Vector2(5, 5)
	icon.draw_arc(c, 18.0, 0.0, TAU, 40, UIStyle.PAPER, 5.0, true)
	icon.draw_line(c + Vector2(13, 13), c + Vector2(27, 27), UIStyle.PAPER, 7.0, true)


func _draw_spot(b: Button) -> void:
	var c := b.size / 2.0
	var k := 0.5 + 0.5 * sin(_t * 5.0)
	b.draw_circle(c, 30.0, Color(UIStyle.CORAL, 0.22 + 0.14 * k))
	b.draw_arc(c, 22.0 + 8.0 * k, 0.0, TAU, 40, UIStyle.INK, 7.0, true)
	b.draw_arc(c, 22.0 + 8.0 * k, 0.0, TAU, 40, UIStyle.CORAL, 4.0, true)
	b.draw_circle(c, 9.0, UIStyle.INK)
	b.draw_circle(c, 6.5, UIStyle.PAPER)
