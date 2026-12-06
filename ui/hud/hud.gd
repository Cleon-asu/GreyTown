class_name Hud
extends Control
## On-screen info while playing: alert badge, lead, clue counter, messages,
## the magnifier and phone buttons, the leave button, and the glowing markers
## for hidden spots while the magnifier is held.

signal magnifier_pressed
signal magnifier_released
## The evidence board (multiplayer).
signal phone_pressed
## Solo: an inventory slot was clicked ("phone", or a clue's id).
signal inventory_item(id: String)
## The inventory bar was opened (true) or closed (false).
signal inventory_toggled(open: bool)
signal leave_pressed
signal spot_clicked(spot: HiddenSpot)

const SPOT_SIZE := 76.0
const SPOT_LIFT := 44.0

## The clue the lens is held on, and how full its ring is (0..1).
var _progress_spot: HiddenSpot
var _progress := 0.0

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
## Phase 4: the survey counter ("Asked 2 / 5 · Afraid 1"), 0 total = off.
var _survey_total := 0
var _survey_text := ""
## The lead already said in the bottom line (phase 3), so it is said once.
var _bottom_lead := ""
var _t := 0.0
var _board_pulse := false
var _magnifier_on := false
## Solo: the inventory (round button, bar of slots, what is in it).
var _inv_button: Button
var _inv_panel: PanelContainer
var _inv_row: HBoxContainer
var _inv_items: Array = []
## Solo counter: objects picked up in town this case, of how many.
var _objects_found := 0
var _objects_total := 0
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
		_pulse_target().modulate = Color.WHITE.lerp(Color(1.25, 1.25, 1.25), 0.5 + 0.5 * sin(_t * 6.0))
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
		# Solo: picked-up objects, not what is inside them (the phone is one).
		_count_panel.visible = not _inv_items.is_empty()
		_count_label.text = "Clues  %d / %d" % [_objects_found, _objects_total]
		# Phase 4, in the hotel: the torn paper pieces on the floor.
		if GameState.current_case().has("puzzle") and _objects_total > 0:
			_count_panel.visible = true
			_count_label.text = "Paper pieces  %d / %d" % [_objects_found, _objects_total]
	_board_button.visible = total > 0 and Net.in_match
	_inv_button.visible = not Net.in_match and not _inv_items.is_empty()
	# Phase 4: the survey counter takes the place of the clue counter.
	if _survey_total > 0 and not Net.in_match:
		_count_panel.visible = true
		_count_panel.offset_left = -470
		_count_label.text = _survey_text
	else:
		_count_panel.offset_left = -334


## Phase 4: how many people were asked, and how many of them are afraid.
## total 0 switches the counter off.
func set_survey(asked: int, total: int, afraid: int) -> void:
	_survey_total = total
	_survey_text = "Asked  %d / %d   ·   Afraid  %d" % [asked, total, afraid]
	refresh()


## Solo: what the spy carries. items: Array of {id, title, kind}; "phone" is
## the phone itself, every other id a clue found in town.
func set_inventory(items: Array, found := 0, total := 0) -> void:
	_inv_items = items
	_objects_found = found
	_objects_total = total
	for child in _inv_row.get_children():
		child.queue_free()
	for item in items:
		_inv_row.add_child(_inv_slot(item))
	if items.is_empty():
		close_inventory()
	refresh()


## I or the inventory button: opens or closes the bar above the buttons.
func toggle_inventory() -> void:
	if _inv_panel.visible:
		close_inventory()
	elif not _inv_items.is_empty():
		_inv_panel.visible = true
		pulse_board(false)
		inventory_toggled.emit(true)


func close_inventory() -> void:
	if _inv_panel.visible:
		_inv_panel.visible = false
		inventory_toggled.emit(false)


## True while the inventory bar is open.
func inventory_open() -> bool:
	return _inv_panel.visible


# --- nudges: an icon hops and settles, to say "click me" ------------------------

## How high each bounce goes (px): every one lower than the last.
const NUDGE_HEIGHTS := [56.0, 34.0, 20.0, 10.0, 4.0]
## Seconds up and down for one bounce.
const NUDGE_UP := 0.15
const NUDGE_DOWN := 0.16
## The icon swells to this size on the first lift and settles back over the bounces.
const NUDGE_POP := 1.2
## The ring that spreads out from the icon when a nudge starts: seconds and final size.
const NUDGE_RING_TIME := 0.6
const NUDGE_RING_SCALE := 1.9
var _nudge_tweens := {}
var _scale_tweens := {}
var _nudge_rest := {}


func nudge_magnifier() -> void:
	_nudge(_mag_button)


func nudge_inventory() -> void:
	_nudge(_inv_button)


## The Phone slot of the open inventory bar. False if there is none to nudge.
func nudge_phone_slot() -> bool:
	if not _inv_panel.visible:
		return false
	for box in _inv_row.get_children():
		var b := box.get_child(0) as Button if box.get_child_count() > 0 else null
		if b != null and b.has_meta("item_id") and b.get_meta("item_id") == "phone":
			_nudge(b)
			return true
	return false


## The icon swells, hops up and comes down, lower every time, and rests exactly where it was;
## a ring spreads out from it as it starts.
func _nudge(c: Control) -> void:
	if c == null or not is_instance_valid(c) or not c.is_visible_in_tree():
		return
	if _nudge_tweens.has(c) and (_nudge_tweens[c] as Tween).is_valid():
		(_nudge_tweens[c] as Tween).kill()
		c.position.y = _nudge_rest.get(c, c.position.y)
	else:
		_nudge_rest[c] = c.position.y
	if _scale_tweens.has(c) and (_scale_tweens[c] as Tween).is_valid():
		(_scale_tweens[c] as Tween).kill()
	var rest: float = _nudge_rest[c]
	c.pivot_offset = c.size / 2.0
	var tw := create_tween()
	_nudge_tweens[c] = tw
	var total := 0.0
	for h in NUDGE_HEIGHTS:
		tw.tween_property(c, "position:y", rest - h, NUDGE_UP).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "position:y", rest, NUDGE_DOWN).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		total += NUDGE_UP + NUDGE_DOWN
	tw.tween_callback(func(): c.position.y = rest)
	# The swell: big on the first lift, back to normal by the last landing.
	var ts := create_tween()
	_scale_tweens[c] = ts
	ts.tween_property(c, "scale", Vector2.ONE * NUDGE_POP, NUDGE_UP).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ts.tween_property(c, "scale", Vector2.ONE, total - NUDGE_UP).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	ts.tween_callback(func(): c.scale = Vector2.ONE)
	_ring(c)


## A coral ring that spreads out from the icon and fades.
func _ring(c: Control) -> void:
	var ring := Control.new()
	ring.mouse_filter = MOUSE_FILTER_IGNORE
	ring.position = Vector2.ZERO
	ring.size = c.size
	ring.pivot_offset = c.size / 2.0
	var radius := c.size.x * 0.5 + 2.0
	ring.draw.connect(func(): ring.draw_arc(ring.size / 2.0, radius, 0.0, TAU, 48, UIStyle.CORAL, 5.0, true))
	c.add_child(ring)
	var tw := ring.create_tween().set_parallel()
	tw.tween_property(ring, "scale", Vector2.ONE * NUDGE_RING_SCALE, NUDGE_RING_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.0, NUDGE_RING_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(ring.queue_free)


## True while an icon is bouncing.
func is_nudging() -> bool:
	for c in _nudge_tweens:
		if (_nudge_tweens[c] as Tween).is_valid() and (_nudge_tweens[c] as Tween).is_running():
			return true
	return false


func set_lead(text: String) -> void:
	# Solo: phase 2 has no "Lead:" banner at all, and in phase 3 the lead is
	# said in the bottom message line instead of the top.
	var solo := not Net.in_match
	_lead_panel.visible = text != "" and not (solo and GameState.phase in [2, 3, 4])
	_lead_label.text = "Lead:  " + text
	if text == "":
		_bottom_lead = ""
	elif solo and GameState.phase == 3 and text != _bottom_lead:
		_bottom_lead = text
		say(text, 9.0)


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
		_pulse_target().modulate = Color.WHITE


## Something new to look at: the board pulses (multiplayer), the inventory solo.
func _pulse_target() -> Button:
	return _board_button if Net.in_match else _inv_button


## Shows a one-line message for a few seconds.
func say(text: String, seconds := 4.0) -> void:
	if text == "":
		return
	_message_label.text = text
	_message_time = seconds
	_message_panel.visible = true
	_message_panel.modulate.a = 1.0


## True when no message is showing right now.
func message_idle() -> bool:
	return _message_time <= 0.0


## Hides the message line, but only if it still shows `text`.
func clear_message(text: String) -> void:
	if _message_label.text == text:
		_message_time = 0.0
		_message_panel.visible = false


## spots: Array of [HiddenSpot, Vector2 screen position].
## Holding the lens on a clue: a ring fills around its flower.
func set_spot_progress(spot: HiddenSpot, progress: float) -> void:
	_progress_spot = spot
	_progress = clampf(progress, 0.0, 1.0)


func update_spots(spots: Array) -> void:
	while _spot_buttons.size() < spots.size():
		_spot_buttons.append(_make_spot_button())
		_spot_targets.append(null)
	for i in _spot_buttons.size():
		var b := _spot_buttons[i]
		if i < spots.size():
			_spot_targets[i] = spots[i][0]
			var pos: Vector2 = spots[i][1]
			# The flower floats above the object, not on top of it.
			b.position = pos - Vector2(SPOT_SIZE, SPOT_SIZE) / 2.0 - Vector2(0, SPOT_LIFT)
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

	# Scrap counter, top right (leaves room for the tiny mute button).
	_count_panel = UIStyle.panel(Color(UIStyle.INK, 0.92), 30, 12)
	_count_panel.set_anchors_preset(PRESET_TOP_RIGHT)
	_count_panel.offset_left = -334
	_count_panel.offset_right = -92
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
		"WASD: walk     Click: use     Hold Space or right mouse: magnifier     P: phone     Wheel: zoom",
		19, UIStyle.MIST)
	_hint.add_child(_hint_label)
	# Off: the controls line bottom left is not shown any more.
	_hint.visible = false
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
	# Solo: the round inventory button, left of the magnifier.
	_inv_button = _round_button(_draw_bag_icon)
	_inv_button.tooltip_text = "Inventory (I)"
	_inv_button.pressed.connect(toggle_inventory)
	_inv_button.visible = false
	row.add_child(_inv_button)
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

	# The inventory bar: opens above the buttons, one round slot per item.
	_inv_panel = UIStyle.panel(Color(UIStyle.INK, 0.85), 30, 12)
	_inv_panel.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	_inv_panel.grow_horizontal = GROW_DIRECTION_BEGIN
	_inv_panel.grow_vertical = GROW_DIRECTION_BEGIN
	_inv_panel.offset_left = -28
	_inv_panel.offset_right = -28
	_inv_panel.offset_top = -140
	_inv_panel.offset_bottom = -140
	_inv_row = HBoxContainer.new()
	_inv_row.add_theme_constant_override("separation", 14)
	_inv_panel.add_child(_inv_row)
	_inv_panel.visible = false
	add_child(_inv_panel)


## A 96 px round button like the magnifier, with a drawn icon.
func _round_button(draw_icon: Callable) -> Button:
	var b := UIStyle.button("", UIStyle.INK, UIStyle.PAPER, 24)
	b.custom_minimum_size = Vector2(96, 96)
	b.add_theme_stylebox_override("normal", UIStyle.box(UIStyle.INK, 48, 10))
	b.add_theme_stylebox_override("hover", UIStyle.box(UIStyle.TEAL_DEEP, 48, 10))
	b.add_theme_stylebox_override("pressed", UIStyle.box(UIStyle.CORAL, 48, 10))
	var icon := Control.new()
	icon.set_anchors_preset(PRESET_FULL_RECT)
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.draw.connect(draw_icon.bind(icon))
	b.add_child(icon)
	return b


## One slot in the inventory bar: a round button with the item's icon, its
## name underneath.
func _inv_slot(item: Dictionary) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var b := UIStyle.button("", UIStyle.PAPER, UIStyle.INK, 20)
	b.custom_minimum_size = Vector2(76, 76)
	b.size_flags_horizontal = SIZE_SHRINK_CENTER
	b.add_theme_stylebox_override("normal", UIStyle.box(UIStyle.PAPER, 38))
	b.add_theme_stylebox_override("hover", UIStyle.box(UIStyle.TEAL_TINT, 38))
	b.add_theme_stylebox_override("pressed", UIStyle.box(UIStyle.MIST, 38))
	b.tooltip_text = item.get("title", "")
	var kind: String = item.get("kind", "")
	var icon := Control.new()
	icon.set_anchors_preset(PRESET_FULL_RECT)
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.draw.connect(_draw_item_icon.bind(icon, kind))
	b.add_child(icon)
	var id: String = item.get("id", "")
	b.set_meta("item_id", id)
	b.pressed.connect(func():
		close_inventory()
		inventory_item.emit(id))
	box.add_child(b)
	var caption := UIStyle.label(item.get("title", ""), 15, UIStyle.PAPER, true)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.custom_minimum_size.x = 96
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(caption)
	return box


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


## A satchel: body, flap and handle.
func _draw_bag_icon(icon: Control) -> void:
	var c := icon.size / 2.0
	var body := Rect2(c + Vector2(-22, -10), Vector2(44, 32))
	icon.draw_arc(c + Vector2(0, -10), 11.0, PI, TAU, 20, UIStyle.PAPER, 5.0, true)
	icon.draw_rect(body, UIStyle.PAPER)
	icon.draw_rect(Rect2(body.position, Vector2(44, 10)), UIStyle.MIST)
	icon.draw_rect(Rect2(c + Vector2(-4, -2), Vector2(8, 8)), UIStyle.INK)


## Item icons in the inventory bar: the phone, or a clue by its kind.
func _draw_item_icon(icon: Control, kind: String) -> void:
	var c := icon.size / 2.0
	if kind == "phone":
		icon.draw_rect(Rect2(c + Vector2(-13, -23), Vector2(26, 46)), UIStyle.INK)
		icon.draw_rect(Rect2(c + Vector2(-10, -18), Vector2(20, 32)), UIStyle.TEAL)
		icon.draw_circle(c + Vector2(0, 19), 2.5, UIStyle.PAPER)
		return
	var letter: String = {"post": "P", "profile": "@", "photo": "I", "list": "#"}.get(kind, "N")
	icon.draw_circle(c, 28.0, UIStyle.TEAL_TINT)
	var font := UIStyle.bold_font()
	var w := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	icon.draw_string(font, c + Vector2(-w / 2.0, 11), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, UIStyle.TEAL_DEEP)


func _draw_magnifier_icon(icon: Control) -> void:
	var c := icon.size / 2.0 - Vector2(5, 5)
	icon.draw_arc(c, 18.0, 0.0, TAU, 40, UIStyle.PAPER, 5.0, true)
	icon.draw_line(c + Vector2(13, 13), c + Vector2(27, 27), UIStyle.PAPER, 7.0, true)


func _draw_spot(b: Button) -> void:
	# A small yellow flower, no background, bobbing gently above the object.
	var c := b.size / 2.0 + Vector2(0, 3.0 * sin(_t * 3.0))
	var petal := Color(1.0, 0.82, 0.18)
	var petal_light := Color(1.0, 0.92, 0.45)
	for i in 8:
		var a := TAU * i / 8.0 + PI / 8.0
		var tip := c + Vector2(cos(a), sin(a)) * 15.0
		b.draw_circle(tip, 8.5, Color(UIStyle.INK, 0.55))
	for i in 8:
		var a := TAU * i / 8.0 + PI / 8.0
		b.draw_circle(c + Vector2(cos(a), sin(a)) * 15.0, 7.0, petal)
	b.draw_circle(c, 10.0, petal_light)
	b.draw_circle(c, 5.0, petal)
	# Held on with the lens: a ring fills clockwise; full, the clue opens.
	var i := _spot_buttons.find(b)
	if _progress_spot and i >= 0 and _spot_targets[i] == _progress_spot and _progress > 0.0:
		b.draw_arc(c, 32.0, 0.0, TAU, 48, Color(UIStyle.INK, 0.35), 6.0, true)
		b.draw_arc(c, 32.0, -PI / 2.0, -PI / 2.0 + TAU * _progress, 48, petal, 6.0, true)
