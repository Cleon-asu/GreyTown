class_name MagnifierView
extends Camera3D
## The magnifier's close-up. While the spy searches, the camera swoops from the
## isometric view down into the spy's eyes, and back out when the magnifier is
## put away. The swoop is a dolly zoom: it starts as a perspective camera so far
## away and so narrow that it looks like the orthographic view, then closes in
## while the field of view widens.
## Looking around: point near a screen edge, or A/D/W/S or the arrow keys.
## The mouse wheel zooms in.

## Height of the spy's eyes above the feet.
@export var eye_height := 1.6
@export var fov_wide := 64.0
@export var fov_zoomed := 30.0
## Seconds for the swoop, in or out.
@export var duration := 0.75
## Clues farther than this, or behind a building, do not show in the lens.
@export var sight_range := 25.0
## Degrees per second when pointing at the very edge of the screen.
@export var edge_turn_speed := 110.0
@export var key_turn_speed := 90.0

const LAYER_BUILDING := 1 << 1
## A perspective camera this narrow (degrees) looks orthographic.
const START_FOV := 1.2
## The close-up looks at a point this far ahead of the eyes.
const LOOK_AHEAD := 4.0
const PITCH_MIN := -70.0
const PITCH_MAX := 30.0
const PITCH_REST := -12.0
## Pointing beyond this fraction of the half screen turns the head.
const EDGE := 0.6
## The spy's body is hidden once the swoop is this far in.
const HIDE_AT := 0.8
const ZOOM_STEP := 0.25

## The player wants the close-up (the magnifier is out).
var active := false
## Where the swoop is, eased: 0 is the isometric view, 1 the spy's eyes.
var amount := 0.0
var yaw := 0.0
var pitch := PITCH_REST

var _t := 0.0
var _zoom := 0.0
var _zoom_to := 0.0
var _mouse := Vector2(-1, -1)
var _rig: CameraRig
var _spy: Spy
var _sun: DirectionalLight3D
var _sun_shadow := 100.0


func _ready() -> void:
	projection = PROJECTION_PERSPECTIVE
	set_process(false)


func setup(rig: CameraRig, spy: Spy, sun: DirectionalLight3D) -> void:
	_rig = rig
	_spy = spy
	_sun = sun
	if sun:
		_sun_shadow = sun.directional_shadow_max_distance
	cull_mask = rig.camera.cull_mask


## Swoops into the spy's eyes. face: the point the player is pointing at, and
## at: where it is on screen; the close-up keeps it there, under the lens.
## Without a point it looks the way the isometric camera looks.
func open(face := Vector3.INF, at := Vector2(-1, -1)) -> void:
	if _rig == null:
		return
	if _t <= 0.0:
		_aim(face, at)
		_zoom = 0.0
		_zoom_to = 0.0
	active = true
	set_process(true)


## Swoops back out. instant: cut straight back (going through a door, the board).
func close(instant := false) -> void:
	active = false
	if instant and _t > 0.0:
		_t = 0.0
		_finish()


## True while the close-up is on and p is out of the spy's sight (too far, or
## behind a building). The isometric view hides nothing.
func hides(p: Vector3) -> bool:
	if amount < 0.5:
		return false
	var eye := _eye()
	if eye.distance_to(p) > sight_range:
		return true
	var query := PhysicsRayQueryParameters3D.create(eye, p, LAYER_BUILDING)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and (hit["position"] as Vector3).distance_to(p) > 0.5


func _input(event: InputEvent) -> void:
	var pointer := event as InputEventMouse
	if pointer:
		_mouse = pointer.position
	if not active or _t <= 0.0:
		return
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var step := ZOOM_STEP if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -ZOOM_STEP
		_zoom_to = clampf(_zoom_to + step, 0.0, 1.0)
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_mouse = Vector2(-1, -1)


func _process(delta: float) -> void:
	_t = move_toward(_t, 1.0 if active else 0.0, delta / duration)
	if _t <= 0.0:
		_finish()
		return
	if active and _t >= 1.0:
		_look(delta)
	_zoom = lerpf(_zoom, _zoom_to, 1.0 - exp(-10.0 * delta))
	amount = smoothstep(0.0, 1.0, _t)
	if not current:
		make_current()
	_place()
	_spy.visual.visible = amount < HIDE_AT
	if not _spy.walking:
		_spy.visual.rotation.y = yaw + PI


func _finish() -> void:
	amount = 0.0
	set_process(false)
	if _sun:
		_sun.directional_shadow_max_distance = _sun_shadow
	if _rig:
		_rig.camera.make_current()
	if _spy:
		_spy.visual.visible = true


func _eye() -> Vector3:
	return _spy.global_position + Vector3.UP * eye_height


## Aims the close-up so the ray under the pointer (at) runs through face.
## Pitch first, to match the point's height, then yaw, to match its heading.
## No point, or one at the spy's feet: the way the isometric camera looks.
func _aim(face: Vector3, at: Vector2) -> void:
	var fwd := -_rig.camera.global_basis.z
	yaw = atan2(-fwd.x, -fwd.z)
	pitch = PITCH_REST
	if face == Vector3.INF:
		return
	var v := face - _eye()
	if Vector2(v.x, v.z).length() < 0.8:
		return
	v = v.normalized()
	# The direction under the pointer, in the close-up camera's own frame.
	var d := Vector3(0, 0, -1)
	if at.x >= 0.0:
		var size := get_viewport().get_visible_rect().size
		var ndc := Vector2(at.x / size.x * 2.0 - 1.0, 1.0 - at.y / size.y * 2.0)
		var tan_v := tan(deg_to_rad(fov_wide) / 2.0)
		d = Vector3(ndc.x * tan_v * size.x / size.y, ndc.y * tan_v, -1.0)
	var p := asin(clampf(v.y * d.length() / sqrt(1.0 + d.y * d.y), -1.0, 1.0)) - atan2(d.y, 1.0)
	var z := d.y * sin(p) - cos(p)
	yaw = wrapf(atan2(-v.x, -v.z) - atan2(-d.x, -z), -PI, PI)
	pitch = clampf(rad_to_deg(p), PITCH_MIN, PITCH_MAX)


func _look(delta: float) -> void:
	var turn := Vector2.ZERO
	if _mouse.x >= 0.0:
		var n := _mouse / get_viewport().get_visible_rect().size * 2.0 - Vector2.ONE
		turn.x = -signf(n.x) * smoothstep(EDGE, 1.0, absf(n.x)) * edge_turn_speed
		turn.y = -signf(n.y) * smoothstep(EDGE, 1.0, absf(n.y)) * edge_turn_speed * 0.6
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		turn.x += key_turn_speed
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		turn.x -= key_turn_speed
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		turn.y += key_turn_speed * 0.6
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		turn.y -= key_turn_speed * 0.6
	# the touch stick turns the head
	for stick in get_tree().get_nodes_in_group("virtual_joystick"):
		if "output" in stick:
			var out: Vector2 = stick.output
			turn.x -= out.x * key_turn_speed
			turn.y -= out.y * key_turn_speed * 0.6
	yaw = wrapf(yaw + deg_to_rad(turn.x) * delta, -PI, PI)
	pitch = clampf(pitch + turn.y * delta, PITCH_MIN, PITCH_MAX)


## Places the camera between the isometric view (amount 0) and the eyes (1).
## Distance and frame height both move on a log scale, so the swoop keeps an
## even pace from far above down to the face.
func _place() -> void:
	var iso := _rig.camera
	var iso_basis := iso.global_basis.orthonormalized()
	var iso_fwd := -iso_basis.z
	# The point the isometric camera is centered on.
	var focus := iso.global_position + iso_fwd * (_rig.global_position - iso.global_position).dot(iso_fwd)
	var h0 := iso.size
	var d0 := h0 / (2.0 * tan(deg_to_rad(START_FOV) / 2.0))
	var end_basis := Basis.from_euler(Vector3(deg_to_rad(pitch), yaw, 0.0))
	var h1 := 2.0 * LOOK_AHEAD * tan(deg_to_rad(lerpf(fov_wide, fov_zoomed, _zoom)) / 2.0)
	var e := amount
	var dist := exp(lerpf(log(d0), log(LOOK_AHEAD), e))
	var h := exp(lerpf(log(h0), log(h1), e))
	var target := focus.lerp(_eye() + end_basis * Vector3.FORWARD * LOOK_AHEAD, e)
	var b := Basis(iso_basis.get_rotation_quaternion().slerp(end_basis.get_rotation_quaternion(), e))
	fov = clampf(rad_to_deg(2.0 * atan(h / (2.0 * dist))), 1.0, 170.0)
	near = maxf(0.05, dist - 200.0)
	far = dist + 400.0
	global_transform = Transform3D(b, target - b * Vector3.FORWARD * dist)
	# Directional shadows only reach so far from the camera; while it is far
	# away at the start of the swoop, let them reach the island.
	if _sun:
		_sun.directional_shadow_max_distance = maxf(_sun_shadow, dist + 150.0)
