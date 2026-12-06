class_name CameraRig
extends Node3D
## Isometric camera rig: follows a target, and the mouse wheel zooms.
## The rig turns 45 degrees, its Pitch child tilts down, the orthographic Camera3D
## sits back along the view direction. Tween `global_position` and `zoom` for
## camera moves after `set_target(null)`.
##
## While it follows the target outdoors (`zoom_enabled`) it frames the shot like a
## film camera, always from the same fixed angle:
##  - the default zoom is close (`play_zoom`, wider on touch screens and narrow windows);
##  - the zoom breathes: out a little while walking, slowly in when standing still;
##  - it looks ahead of the walking direction, with a small dead zone so tiny steps
##    do not move the frame, and the framed point stays on walkable ground;
##  - the camera tilts a little lower when pushed in.
## Everything else (cutscene tweens, interiors, the board) is exactly as before: the
## effects ease back to neutral. `zoom` stays the player's own zoom (the wheel); the
## effects are multiplied on top, so they never fight it or the tweens.

@export var target_path: NodePath
@export var follow_sharpness := 10.0
## The player's zoom: the orthographic size (world units from top to bottom).
@export var zoom := 12.0
@export var zoom_min := 7.0
@export var zoom_max := 22.0
@export var zoom_step := 2.0
## The player may zoom with the wheel (off during cutscenes and inside buildings).
@export var zoom_enabled := true
## How far the camera looks down, in degrees. 35.264 would be true isometric;
## the default is a little lower so faces (and eyes under hat brims) show.
@export_range(10.0, 60.0, 0.1) var pitch_degrees := 27.8:
	set(value):
		pitch_degrees = clampf(value, 10.0, 60.0)
		var pitch := get_node_or_null("Pitch") as Node3D
		if pitch:
			pitch.rotation_degrees.x = -pitch_degrees
## Debug builds: [ and ] tilt the camera by this many degrees per press.
@export var pitch_step := 2.5

@export_group("Cinematic follow")
## Master switch for the framing effects below.
@export var effects := true
## Default play zoom (orthographic size) on desktop and on touch screens (wider).
@export var zoom_play_desktop := 12.0
@export var zoom_play_touch := 15.0
## Zoom multiplier while walking (out) and after standing still (in).
@export var breath_moving := 1.12
@export var breath_idle := 0.90
## Seconds of standing still before the camera starts to push in.
@export var idle_delay := 1.2
## Look-ahead: seconds of travel to look ahead, and the most it may lead (world units).
@export var lead_seconds := 0.4
@export var lead_max := 2.6
## The camera ignores the target while it is closer than this (world units) to the frame.
@export var dead_zone := 0.3
## Degrees the camera tilts lower when fully pushed in (0 turns it off).
@export var close_pitch_drop := 2.8

## Set while the magnifier close-up is out: holds the effects (no update, no decay)
## so its dolly zoom starts from exactly the view on screen. Following goes on.
var freeze_effects := false

## The zoom a play shot should have: close, wider on touch devices, and wider again
## on screens narrower than 16:9 (the size is vertical, so they would see less width).
var play_zoom: float:
	get:
		var base := zoom_play_touch if TouchStick.touch_device() else zoom_play_desktop
		var view := get_viewport().get_visible_rect().size
		var aspect := view.x / maxf(view.y, 1.0)
		return base * clampf((16.0 / 9.0) / aspect, 1.0, 1.6)

var _target: Node3D
var _base_pitch := 27.8
var _breath := 1.0
var _lead := Vector3.ZERO
var _vel := Vector3.ZERO
var _prev_pos := Vector3.ZERO
var _has_prev := false
var _still := 0.0

@onready var camera: Camera3D = $Pitch/Camera3D


func _ready() -> void:
	_target = get_node_or_null(target_path) as Node3D
	if _target:
		global_position = _target.global_position
	camera.size = zoom
	_base_pitch = pitch_degrees
	pitch_degrees = pitch_degrees


func set_target(target: Node3D) -> void:
	_target = target
	_has_prev = false


## True while the rig follows a target (false during a camera tween or a fixed shot).
func is_following() -> bool:
	return _target != null


## Jumps straight to a position and zoom, without smoothing. `rest_pitch` also
## puts the pitch straight back to its resting angle (for a fixed shot that must
## not drift, like the room view over the still town).
func snap_to(pos: Vector3, new_zoom: float, rest_pitch := false) -> void:
	if rest_pitch:
		pitch_degrees = _base_pitch
	global_position = pos
	zoom = new_zoom
	camera.size = new_zoom
	_breath = 1.0
	_lead = Vector3.ZERO
	_vel = Vector3.ZERO
	_has_prev = false
	_still = 0.0


func _process(delta: float) -> void:
	var active := effects and _target != null and zoom_enabled
	_track_motion(delta)
	if not freeze_effects:
		_update_effects(delta, active)
	_follow(delta, active)
	var wanted := maxf(zoom * _breath, 3.0)
	camera.size = lerpf(camera.size, wanted, 1.0 - exp(-10.0 * delta))
	if not freeze_effects:
		_update_pitch(delta, active)


## Smoothed ground velocity of the target, from its own movement (a teleport, like
## entering a building, is ignored).
func _track_motion(delta: float) -> void:
	if _target == null:
		_has_prev = false
		_vel = _vel.lerp(Vector3.ZERO, 1.0 - exp(-10.0 * delta))
		return
	var pos := _target.global_position
	var raw := Vector3.ZERO
	if _has_prev and delta > 0.0:
		raw = (pos - _prev_pos) / delta
		raw.y = 0.0
		if raw.length() > 10.0:
			raw = Vector3.ZERO
	_prev_pos = pos
	_has_prev = true
	_vel = _vel.lerp(raw, 1.0 - exp(-10.0 * delta))
	if _vel.length() > 0.5:
		_still = 0.0
	else:
		_still += delta


func _update_effects(delta: float, active: bool) -> void:
	var breath_to := 1.0
	var lead_to := Vector3.ZERO
	var sharp := 8.0
	if active:
		if _vel.length() > 0.5:
			breath_to = breath_moving
			lead_to = (_vel * lead_seconds).limit_length(lead_max)
		elif _still > idle_delay:
			breath_to = breath_idle
		sharp = 3.0 if breath_to > _breath else 1.5
	_breath = lerpf(_breath, breath_to, 1.0 - exp(-sharp * delta))
	_lead = _lead.lerp(lead_to, 1.0 - exp(-(3.0 if active else 8.0) * delta))


func _follow(delta: float, active: bool) -> void:
	if _target == null:
		return
	if not active:
		global_position = global_position.lerp(
			_target.global_position, 1.0 - exp(-follow_sharpness * delta))
		return
	var want := _on_ground(_target.global_position + _lead)
	var off := want - global_position
	off.y = 0.0
	# Dead zone: only the part of the offset beyond it is chased, and it closes
	# once the target has stood still for a moment so the frame recenters.
	var zone := dead_zone if _still < idle_delay else 0.0
	if off.length() > zone:
		off -= off.normalized() * zone
	else:
		off = Vector3.ZERO
	var step := off * (1.0 - exp(-follow_sharpness * delta))
	global_position += step
	global_position.y = lerpf(global_position.y, want.y, 1.0 - exp(-follow_sharpness * delta))


## Keeps the framed point on walkable ground, so look-ahead never drifts over the water.
func _on_ground(p: Vector3) -> Vector3:
	if not _target.has_method("get_navigation_map"):
		return p
	var map: RID = _target.get_navigation_map()
	if not map.is_valid() or NavigationServer3D.map_get_iteration_id(map) == 0:
		return p
	var q := NavigationServer3D.map_get_closest_point(map, p)
	return Vector3(q.x, p.y, q.z)


## The closer the camera is, the lower it looks (zoom 16 or wider: normal pitch).
func _update_pitch(delta: float, active: bool) -> void:
	var goal := _base_pitch
	if active:
		goal -= close_pitch_drop * clampf((16.0 - camera.size) / 6.0, 0.0, 1.0)
	if absf(goal - pitch_degrees) > 0.001:
		pitch_degrees = lerpf(pitch_degrees, goal, 1.0 - exp(-4.0 * delta))


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and OS.is_debug_build():
		if key.keycode == KEY_BRACKETLEFT:
			_base_pitch = clampf(_base_pitch - pitch_step, 10.0, 60.0)
			print("camera pitch: %.1f" % _base_pitch)
		elif key.keycode == KEY_BRACKETRIGHT:
			_base_pitch = clampf(_base_pitch + pitch_step, 10.0, 60.0)
			print("camera pitch: %.1f" % _base_pitch)
		return
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or not zoom_enabled:
		return
	if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
		zoom = maxf(zoom_min, zoom - zoom_step)
	elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		zoom = minf(zoom_max, zoom + zoom_step)
