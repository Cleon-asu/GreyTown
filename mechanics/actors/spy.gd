class_name Spy
extends Node3D
## The player. Walks along navigation paths. The detective model (CharacterModel)
## plays idle / walk / run from the walking speed; its eyes blink and glance on their own.

signal arrived

const LAYER_GROUND := 1 << 0
## A point this close (m, seen from above) to the walkable area counts as on it.
const WALKABLE_TOLERANCE := 0.03

@export var speed := 3.4
@export var turn_sharpness := 14.0

var walking := false
## True while actively moving on the ground (drives footstep audio).
var is_moving := false
## The facing the body turns to (one of four, see CharacterModel.four_way_yaw).
var facing := 0.0

@onready var agent: NavigationAgent3D = $NavigationAgent3D
@onready var visual: Node3D = $Visual
@onready var model: CharacterModel = $Visual/Model


func _ready() -> void:
	facing = CharacterModel.snap_yaw(visual.rotation.y)
	visual.rotation.y = facing


func get_navigation_map() -> RID:
	return agent.get_navigation_map()


func walk_to(target: Vector3) -> void:
	agent.target_position = target
	walking = true


func stop() -> void:
	walking = false
	agent.target_position = global_position
	_set_moving(false)


## Moves instantly (entering or leaving a building).
func teleport(p: Vector3) -> void:
	global_position = p
	walking = false
	agent.target_position = p
	visual.position.y = 0.0
	_set_moving(false)
	_snap_to_ground()


func _exit_tree() -> void:
	_set_moving(false)


## True when already standing (almost) on p.
func is_at(p: Vector3, tolerance := 0.35) -> bool:
	return _flat_distance(p) < tolerance


## Keyboard steering (WASD): a flat world direction set every frame by the
## player, or ZERO. Cancels any click-walk while held.
var drive := Vector3.ZERO


## Runs every rendered frame, not on the 60 Hz physics tick: the camera and the
## crowd move per frame, so a physics-tick spy would stand still on most frames of
## a 120/144 Hz screen and judder. It uses no physics bodies, only nav queries.
func _process(delta: float) -> void:
	# Keeps turning after a stop, so the body never rests between two facings.
	visual.rotation.y = wrapf(lerp_angle(visual.rotation.y, facing, 1.0 - exp(-turn_sharpness * delta)), -PI, PI)
	if drive != Vector3.ZERO:
		_drive_step(delta)
		return
	if not walking:
		model.set_motion(0.0)
		_set_moving(false)
		return
	if agent.is_navigation_finished() or _flat_distance(agent.target_position) < 0.12:
		walking = false
		model.set_motion(0.0)
		_set_moving(false)
		arrived.emit()
		return
	var next := agent.get_next_path_position()
	var to := next - global_position
	to.y = 0.0
	var step := speed * delta
	if to.length() <= step:
		global_position.x = next.x
		global_position.z = next.z
	else:
		global_position += to.normalized() * step
	_snap_to_ground()
	if to.length_squared() > 0.0001:
		facing = CharacterModel.four_way_yaw(to, facing)
	model.set_motion(speed)
	_set_moving(true)


## One step along `drive`, kept on the walkable area. Slides along walls by
## trying each axis alone when the full step is blocked.
func _drive_step(delta: float) -> void:
	if walking:
		stop()
	var dir := drive.normalized()
	var step := speed * delta
	var moved := false
	# Off the walkable area (a door step or a spawn just beside it): any step that
	# comes closer is allowed, so the spy is never frozen in place.
	var off := off_walkable(global_position)
	for d in [dir, Vector3(dir.x, 0, 0), Vector3(0, 0, dir.z)]:
		if (d as Vector3).length() < 0.01:
			continue
		var want: Vector3 = global_position + (d as Vector3).normalized() * step * (d as Vector3).length()
		var gap := off_walkable(want)
		if gap < WALKABLE_TOLERANCE or gap < off - 0.001:
			global_position.x = want.x
			global_position.z = want.z
			moved = true
			break
	if not moved:
		model.set_motion(0.0)
		_set_moving(false)
		return
	_snap_to_ground()
	facing = CharacterModel.four_way_yaw(dir, facing)
	model.set_motion(speed)
	_set_moving(true)


## True when the walkable area lies under (or over) this point.
func is_walkable(p: Vector3) -> bool:
	return off_walkable(p) < WALKABLE_TOLERANCE


## How far this point is from the walkable area, seen from above (0 when on it).
## Asked along an upright line, not for the closest point: the baked area floats
## up to half a metre above the ground and its polygons tilt a little, so the
## closest point to a point on the ground can land on the next polygon over. That
## left thin invisible walls along the seams (from building corners to the
## island's edge, one right beside the lamp on the promenade) and froze the spy
## on some door steps (the Computer centre's).
func off_walkable(p: Vector3) -> float:
	var got := NavigationServer3D.map_get_closest_point_to_segment(get_navigation_map(),
			p + Vector3.UP * 2.0, p + Vector3.DOWN * 2.0)
	return Vector2(got.x - p.x, got.z - p.z).length()


func _set_moving(on: bool) -> void:
	if is_moving == on:
		return
	is_moving = on
	if not Net.is_vex():
		Audio.set_walking(on)


func _flat_distance(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


## Keeps the feet on the ground (the navigation mesh floats a little above it).
func _snap_to_ground() -> void:
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 3.0, global_position + Vector3.DOWN * 3.0, LAYER_GROUND)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position.y = hit.position.y
