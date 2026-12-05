class_name VexHud
extends Control
## Minister Vex's screen (multiplayer): Panic and Spin, the spy's case and
## whereabouts, Signal Pings, the four abilities and Peek Inside.

signal ability_pressed(index: int)
signal peek_pressed

const SLOT_SIZE := Vector2(250, 120)
const ABILITY_TIPS := [
	"Click walkable ground to plant a fake clue that glows in the spy's magnifier. Up to 2 at once.",
	"Click to drop a jammer: within 7 m the spy's magnifier shrinks and fills with static, for 12 s.",
	"Click a building to lock its door for 8 s, or click the ground to send a panicking crowd there (slows the spy).",
	"Instant: +4% Panic, and 3 bot posts pile onto the spy's evidence board.",
]

var _panic: Meter
var _spin: Meter
var _case_label: Label
var _where_label: Label
var _ping_panel: PanelContainer
var _ping_label: Label
var _ping_time := 0.0
var _slots: Array[Button] = []
var _slot_names: Array[Label] = []
var _slot_costs: Array[Label] = []
var _peek: Button
var _message_panel: PanelContainer
var _message_label: Label
var _message_time := 0.0


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	_build()


func _process(delta: float) -> void:
	if _message_time > 0.0:
		_message_time -= delta
		_message_panel.modulate.a = clampf(_message_time / 0.4, 0.0, 1.0)
		_message_panel.visible = _message_time > 0.0
	if _ping_time > 0.0:
		_ping_time -= delta
		_ping_panel.modulate.a = clampf(_ping_time / 0.4, 0.0, 1.0)
		_ping_panel.visible = _ping_time > 0.0


# --- public -------------------------------------------------------------

func set_meters(panic: float, spin: float, stun: float) -> void:
	_panic.set_value(panic / 100.0, "%d%%" % roundi(panic), panic >= 80.0)
	if stun > 0.0:
		_spin.set_value(spin / 100.0, "frozen %ds" % ceili(stun), true)
	else:
		_spin.set_value(spin / 100.0, "%d" % floori(spin))


## names/costs per slot; cooldowns in seconds; armed: slot index or -1.
func set_slots(names: Array, costs: Array, cooldowns: Array, spin: float, armed: int) -> void:
	for i in _slots.size():
		var cd: float = cooldowns[i]
		var usable: bool = cd <= 0.0 and spin >= costs[i]
		_slot_names[i].text = "%d  %s" % [i + 1, names[i]]
		if cd > 0.0:
			_slot_costs[i].text = "Recharging  %ds" % ceili(cd)
			_slot_costs[i].add_theme_color_override("font_color", UIStyle.CORAL)
		else:
			_slot_costs[i].text = "%d Spin" % costs[i]
			_slot_costs[i].add_theme_color_override("font_color", UIStyle.MIST)
		var bg := UIStyle.INK if usable else Color(UIStyle.INK, 0.6)
		var border := UIStyle.CORAL if i == armed else (UIStyle.MIST if usable else Color(UIStyle.MIST, 0.25))
		var sb := UIStyle.box(bg, 22, 12, border, 6 if i == armed else 3)
		for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			_slots[i].add_theme_stylebox_override(s, sb)
		_slots[i].modulate.a = 1.0 if usable or i == armed else 0.7


func set_case(text: String) -> void:
	_case_label.text = text


## place: the building's name, or "" when the spy is outdoors.
func set_spy_where(place: String, peeking: bool) -> void:
	if place == "":
		_where_label.text = "Spy: somewhere outdoors (hidden)"
	else:
		_where_label.text = "Spy: inside %s" % place
	_peek.visible = place != "" or peeking
	_peek.text = "Back to town  (Tab)" if peeking else "Peek inside  (Tab)"


func show_ping(text: String) -> void:
	_ping_label.text = text
	_ping_time = 3.0
	_ping_panel.visible = true
	_ping_panel.modulate.a = 1.0


func say(text: String, seconds := 3.5) -> void:
	if text == "":
		return
	_message_label.text = text
	_message_time = seconds
	_message_panel.visible = true
	_message_panel.modulate.a = 1.0


# --- building -----------------------------------------------------------

func _build() -> void:
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	left.position = Vector2(28, 28)
	var badge := UIStyle.panel(UIStyle.CORAL, 26, 10)
	badge.add_child(UIStyle.label("MINISTER VEX", 26, UIStyle.PAPER, true))
	badge.size_flags_horizontal = SIZE_SHRINK_BEGIN
	left.add_child(badge)
	_panic = Meter.new("TOWN PANIC", UIStyle.CORAL)
	left.add_child(_panic)
	_spin = Meter.new("SPIN", Color("B48CD9"))
	left.add_child(_spin)
	add_child(left)

	var top := UIStyle.panel(Color(UIStyle.INK, 0.92), 30, 14)
	top.set_anchors_preset(PRESET_CENTER_TOP)
	top.offset_left = -440
	top.offset_right = 440
	top.offset_top = 28
	var tv := VBoxContainer.new()
	_case_label = UIStyle.label("", 26, UIStyle.PAPER, true)
	_case_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(_case_label)
	_where_label = UIStyle.label("", 22, UIStyle.MIST, true)
	_where_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(_where_label)
	top.add_child(tv)
	add_child(top)

	_ping_panel = UIStyle.panel(UIStyle.CORAL, 26, 12)
	_ping_panel.set_anchors_preset(PRESET_CENTER_TOP)
	_ping_panel.offset_left = -330
	_ping_panel.offset_right = 330
	_ping_panel.offset_top = 150
	_ping_label = UIStyle.label("", 26, UIStyle.PAPER, true)
	_ping_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ping_panel.add_child(_ping_label)
	_ping_panel.visible = false
	add_child(_ping_panel)

	_message_panel = UIStyle.panel(UIStyle.CARD, 26, 16)
	_message_panel.set_anchors_preset(PRESET_CENTER_BOTTOM)
	_message_panel.offset_left = -560
	_message_panel.offset_right = 560
	_message_panel.offset_top = -250
	_message_panel.offset_bottom = -180
	_message_label = UIStyle.label("", 28, UIStyle.INK, true)
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message_panel.add_child(_message_label)
	_message_panel.visible = false
	add_child(_message_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.set_anchors_preset(PRESET_CENTER_BOTTOM)
	var width := SLOT_SIZE.x * 4 + 16 * 3
	row.offset_left = -width / 2.0
	row.offset_right = width / 2.0
	row.offset_top = -SLOT_SIZE.y - 28
	row.offset_bottom = -28
	for i in 4:
		row.add_child(_make_slot(i))
	add_child(row)

	var bottom_left := VBoxContainer.new()
	bottom_left.add_theme_constant_override("separation", 10)
	bottom_left.set_anchors_preset(PRESET_BOTTOM_LEFT)
	bottom_left.offset_left = 28
	bottom_left.offset_top = -200
	bottom_left.offset_bottom = -28
	bottom_left.alignment = BoxContainer.ALIGNMENT_END
	_peek = UIStyle.button("Peek inside  (Tab)", UIStyle.TEAL, UIStyle.PAPER, 24)
	_peek.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_peek.pressed.connect(func(): peek_pressed.emit())
	_peek.visible = false
	bottom_left.add_child(_peek)
	add_child(bottom_left)

	var hint := UIStyle.panel(Color(UIStyle.INK, 0.8), 22, 10)
	hint.set_anchors_preset(PRESET_TOP_RIGHT)
	hint.offset_left = -28
	hint.offset_right = -28
	hint.offset_top = 28
	hint.grow_horizontal = GROW_DIRECTION_BEGIN
	var lines := VBoxContainer.new()
	lines.add_child(UIStyle.label("WASD or drag: move    Wheel: zoom", 19, UIStyle.MIST))
	lines.add_child(UIStyle.label("1-4: abilities    Esc: cancel    Tab: peek", 19, UIStyle.MIST))
	hint.add_child(lines)
	add_child(hint)


func _make_slot(i: int) -> Button:
	var b := UIStyle.button("", UIStyle.INK, UIStyle.PAPER, 24)
	b.custom_minimum_size = SLOT_SIZE
	b.tooltip_text = ABILITY_TIPS[i]
	b.pressed.connect(func(): ability_pressed.emit(i))
	var v := VBoxContainer.new()
	v.set_anchors_preset(PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = MOUSE_FILTER_IGNORE
	var name_label := UIStyle.label("", 26, UIStyle.PAPER, true)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_label)
	var cost := UIStyle.label("", 22, UIStyle.MIST, true)
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(cost)
	b.add_child(v)
	_slots.append(b)
	_slot_names.append(name_label)
	_slot_costs.append(cost)
	return b
