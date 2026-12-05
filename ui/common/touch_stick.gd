class_name TouchStick
extends Control
## Floating on-screen joystick for touch devices. Touch the bottom-left part of
## the screen and drag; `output` is a Vector2 (length <= 1) read by main.gd.
## Taps anywhere else still open doors, talk to people and press the HUD buttons.

@export var force_visible := false ## show on desktop too (for testing)
@export var radius := 110.0
@export var dead_zone := 0.12
## The stick can start in this part of the screen (fractions of width / height).
@export_range(0.1, 1.0) var zone_width := 0.4
@export_range(0.0, 0.9) var zone_top := 0.45

var output := Vector2.ZERO

var _available := false ## touch device (or force_visible)
var _enabled := true ## turned off by main.gd outside of play
var _finger := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO


static func touch_device() -> bool:
	return DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") \
		or OS.has_feature("web_android") or OS.has_feature("web_ios")


func _enter_tree() -> void:
	add_to_group("virtual_joystick")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_available = force_visible or touch_device()
	resized.connect(_reset)
	_reset()
	_apply()


## main.gd turns the stick off during the title, cutscenes, the board and transitions.
func set_enabled(on: bool) -> void:
	if on == _enabled:
		return
	_enabled = on
	if not on:
		_reset()
	_apply()


## True when `p` (viewport coordinates) is where the stick starts, so a click
## emulated from that touch must not also walk the spy.
func owns_point(p: Vector2) -> bool:
	return _available and _enabled and p.x < size.x * zone_width and p.y > size.y * zone_top


func _apply() -> void:
	var live := _available and _enabled
	set_process_input(live)
	visible = live
	queue_redraw()


func _reset() -> void:
	_finger = -1
	output = Vector2.ZERO
	_origin = Vector2(radius + 70.0, size.y - radius - 160.0)
	_knob = _origin
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1 and owns_point(event.position):
			_finger = event.index
			_origin = event.position
			_update(event.position)
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _finger:
			_reset()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _finger:
		_update(event.position)
		get_viewport().set_input_as_handled()


func _update(pos: Vector2) -> void:
	var off := (pos - _origin).limit_length(radius)
	_knob = _origin + off
	var v := off / radius
	output = Vector2.ZERO if v.length() < dead_zone else v
	queue_redraw()


func _draw() -> void:
	if not (_available and _enabled):
		return
	var a := 0.6 if _finger != -1 else 0.25
	draw_circle(_origin, radius, Color(UIStyle.INK, a * 0.3))
	draw_arc(_origin, radius, 0.0, TAU, 48, Color(UIStyle.PAPER, a), 3.0, true)
	draw_circle(_knob, radius * 0.4, Color(UIStyle.PAPER, a * 1.2))
	draw_arc(_knob, radius * 0.4, 0.0, TAU, 32, Color(UIStyle.TEAL, a * 1.4), 3.0, true)
