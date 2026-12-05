class_name Lobby
extends Control
## Multiplayer (1v1) room: host or join with a 5-character code, then the host
## picks roles (Spy or Minister Vex) and Quick or Full, and starts the match.

signal closed

const CARD_SIZE := Vector2(1100, 820)

var _body: VBoxContainer
var _status: Label
var _code_field: LineEdit


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	add_child(UIStyle.dim(0.55))
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.PAPER, 30, 40))
	UIStyle.center(card, CARD_SIZE)
	add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	card.add_child(col)
	col.add_child(UIStyle.label("MULTIPLAYER  ·  1 VS 1", 24, UIStyle.CORAL, true))
	col.add_child(UIStyle.label("The Spy vs. Minister Vex", 60, UIStyle.INK, true))
	col.add_child(UIStyle.wrapped("One player hunts for the truth and brings back the colors. The other plays Minister Vex, spreading lies to push the town's panic to 100%.",
		26, UIStyle.SOFT, 1000))
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 18)
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(_body)
	_status = UIStyle.wrapped("", 24, UIStyle.TEAL_DEEP, 1000, true)
	col.add_child(_status)
	Net.lobby_changed.connect(_render)
	Net.status_changed.connect(_on_status)


func open() -> void:
	visible = true
	_status.text = Net.notice
	_render()


func _render() -> void:
	if not visible:
		return
	for c in _body.get_children():
		c.queue_free()
	_code_field = null
	if Net.in_room:
		_render_room()
	elif Net.busy:
		_body.add_child(UIStyle.label("Connecting...", 34, UIStyle.INK, true))
		_body.add_child(_spacer())
		var cancel := UIStyle.button("Cancel", UIStyle.INK, UIStyle.PAPER, 26)
		cancel.size_flags_horizontal = SIZE_SHRINK_BEGIN
		cancel.pressed.connect(Net.leave)
		_body.add_child(cancel)
	else:
		_render_menu()


func _render_menu() -> void:
	var host := UIStyle.button("Host a room", UIStyle.CORAL, UIStyle.PAPER, 32)
	host.size_flags_horizontal = SIZE_SHRINK_BEGIN
	host.pressed.connect(_on_host)
	_body.add_child(host)
	_body.add_child(UIStyle.label("or join with a code from player 1:", 24, UIStyle.SOFT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_code_field = LineEdit.new()
	_code_field.placeholder_text = "CODE"
	_code_field.max_length = 5
	_code_field.custom_minimum_size = Vector2(260, 0)
	_code_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code_field.add_theme_font_size_override("font_size", 38)
	_code_field.add_theme_font_override("font", UIStyle.bold_font())
	_code_field.add_theme_color_override("font_color", UIStyle.INK)
	_code_field.add_theme_stylebox_override("normal", UIStyle.box(UIStyle.CARD, 18, 12, UIStyle.LINE, 3))
	_code_field.add_theme_stylebox_override("focus", UIStyle.box(UIStyle.CARD, 18, 12, UIStyle.TEAL, 3))
	_code_field.text_changed.connect(_on_code_changed)
	_code_field.text_submitted.connect(_on_join.unbind(1))
	row.add_child(_code_field)
	var join := UIStyle.button("Join", UIStyle.TEAL, UIStyle.PAPER, 32)
	join.pressed.connect(_on_join)
	row.add_child(join)
	_body.add_child(row)
	_body.add_child(_spacer())
	var back := UIStyle.button("Back", UIStyle.INK, UIStyle.PAPER, 26)
	back.size_flags_horizontal = SIZE_SHRINK_BEGIN
	back.pressed.connect(_on_back)
	_body.add_child(back)


func _render_room() -> void:
	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 20)
	code_row.add_child(UIStyle.label("Room code", 28, UIStyle.SOFT, true))
	var code := UIStyle.label(Net.room_code, 56, UIStyle.INK, true)
	code_row.add_child(code)
	if Net.is_host:
		var copy := UIStyle.button("Copy", UIStyle.TEAL, UIStyle.PAPER, 22)
		copy.size_flags_vertical = SIZE_SHRINK_CENTER
		copy.pressed.connect(func(): DisplayServer.clipboard_set(Net.room_code))
		code_row.add_child(copy)
	_body.add_child(code_row)

	var roles := HBoxContainer.new()
	roles.add_theme_constant_override("separation", 20)
	var mine := Net.my_role()
	roles.add_child(_role_card("You", mine))
	var them := "Waiting for player 2..." if Net.remote_id == 0 else "Player 2"
	roles.add_child(_role_card(them, Net.other_role(mine)))
	_body.add_child(roles)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	if Net.is_host:
		var swap := UIStyle.button("Swap roles", UIStyle.INK, UIStyle.PAPER, 24)
		swap.pressed.connect(func(): Net.set_host_role(Net.other_role(Net.host_role)))
		row.add_child(swap)
		var quick := UIStyle.button("Quick: 2 cases" if Net.quick_mode else "Full: 4 cases",
			UIStyle.TEAL_DEEP, UIStyle.PAPER, 24)
		quick.tooltip_text = "Quick: two random cases, then The Daily Tide (about 3 minutes). Full: all four (5 to 6 minutes)."
		quick.pressed.connect(func(): Net.set_quick(not Net.quick_mode))
		row.add_child(quick)
	else:
		row.add_child(UIStyle.label("Match: " + ("Quick, 2 cases" if Net.quick_mode else "Full, 4 cases"),
			26, UIStyle.INK, true))
	_body.add_child(row)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	if Net.is_host:
		var start := UIStyle.button("Start match", UIStyle.CORAL, UIStyle.PAPER, 32)
		start.disabled = Net.remote_id == 0
		start.pressed.connect(Net.start_match)
		actions.add_child(start)
	var leave := UIStyle.button("Leave room", UIStyle.INK, UIStyle.PAPER, 26)
	leave.size_flags_vertical = SIZE_SHRINK_CENTER
	leave.pressed.connect(Net.leave)
	actions.add_child(leave)
	_body.add_child(actions)


func _role_card(who: String, role: int) -> PanelContainer:
	var spy := role == Net.Role.SPY
	var card := PanelContainer.new()
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	var sb := UIStyle.box(UIStyle.CARD, 18, 16)
	sb.border_width_left = 10
	sb.border_color = UIStyle.TEAL if spy else UIStyle.CORAL
	card.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.add_child(UIStyle.label(who, 22, UIStyle.SOFT, true))
	v.add_child(UIStyle.label("THE SPY" if spy else "MINISTER VEX", 34,
		UIStyle.TEAL_DEEP if spy else UIStyle.CORAL, true))
	v.add_child(UIStyle.wrapped("Find clues, link them, reach The Daily Tide." if spy
		else "Plant fakes, jam signals, lock doors, flood the feed.", 22, UIStyle.INK, 440))
	card.add_child(v)
	return card


func _spacer() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 10)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	return c


func _on_status(text: String) -> void:
	_status.text = text


func _on_code_changed(text: String) -> void:
	var up := text.to_upper()
	if up != text:
		var caret := _code_field.caret_column
		_code_field.text = up
		_code_field.caret_column = caret


func _on_host() -> void:
	# Debug builds: type LOCAL in the code box, then Host, for an ENet room.
	Net.host(_code_field != null and _code_field.text == Net.LOCAL_CODE)


func _on_join() -> void:
	if _code_field:
		Net.join(_code_field.text)


func _on_back() -> void:
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if visible and key and key.pressed and key.keycode == KEY_ESCAPE and not Net.in_room and not Net.busy:
		get_viewport().set_input_as_handled()
		_on_back()
