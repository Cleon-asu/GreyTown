extends Control
## Floating on-screen joystick for touch devices. Touch the left part of the
## screen and drag; `output` is a Vector2 (length <= 1) read by player.gd.

@export var force_visible := false ## show on desktop too (for testing)
@export var radius := 90.0
@export var dead_zone := 0.12
@export_range(0.2, 1.0) var touch_area := 0.6 ## fraction of screen width that starts a stick

var output := Vector2.ZERO

var _enabled := false
var _finger := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO

const RING := Color(0.62, 0.76, 0.92)


func _enter_tree() -> void:
	add_to_group("virtual_joystick")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enabled = force_visible or DisplayServer.is_touchscreen_available() \
		or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	set_process_input(_enabled)
	visible = _enabled
	_reset()
	resized.connect(_reset)


## True while a finger is on the stick.
func is_active() -> bool:
	return _finger != -1


## True while the finger has actually moved the stick (a plain tap does not count).
func is_steering() -> bool:
	return _finger != -1 and output != Vector2.ZERO


## Lets go of the stick (for example after the game was paused with a finger down).
func cancel() -> void:
	_reset()


func _reset() -> void:
	_finger = -1
	output = Vector2.ZERO
	_origin = Vector2(radius + 50.0, size.y - radius - 70.0)
	_knob = _origin
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1 and event.position.x < size.x * touch_area:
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
	if not _enabled:
		return
	var a := 0.55 if _finger != -1 else 0.22
	draw_circle(_origin, radius, Color(RING, a * 0.25))
	draw_arc(_origin, radius, 0.0, TAU, 48, Color(RING, a), 3.0, true)
	draw_circle(_knob, radius * 0.38, Color(RING, a * 1.3))
