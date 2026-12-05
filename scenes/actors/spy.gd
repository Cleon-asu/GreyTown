class_name Spy
extends Node3D
## The player. Walks along navigation paths, and the body bobs while walking.

signal arrived

const LAYER_GROUND := 1 << 0

@export var speed := 4.5
@export var turn_sharpness := 14.0

var walking := false
var _bob := 0.0
## drive() moved the spy this physics frame, so the idle easing must be skipped.
var _driven := false

@onready var agent: NavigationAgent3D = $NavigationAgent3D
@onready var visual: Node3D = $Visual


func get_navigation_map() -> RID:
	return agent.get_navigation_map()


func walk_to(target: Vector3) -> void:
	agent.target_position = target
	walking = true


func stop() -> void:
	walking = false
	agent.target_position = global_position


## Moves instantly (entering or leaving a building).
func teleport(p: Vector3) -> void:
	global_position = p
	walking = false
	agent.target_position = p
	visual.position.y = 0.0
	_snap_to_ground()


## True when already standing (almost) on p.
func is_at(p: Vector3, tolerance := 0.35) -> bool:
	return _flat_distance(p) < tolerance


## Walks directly (keyboard, gamepad or the on-screen joystick) in the ground
## direction `dir` (length <= 1), overriding any click path. The step is kept on
## the navigation mesh, so the spy stops at buildings, furniture and the island
## edge and slides along them, on the island and inside interiors alike.
func drive(dir: Vector3, delta: float) -> void:
	var map := get_navigation_map()
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return # nothing baked yet: closest-point would return the origin
	if walking:
		stop()
	var wanted := global_position + Vector3(dir.x, 0.0, dir.z) * speed * delta
	var p := NavigationServer3D.map_get_closest_point(map, wanted)
	global_position.x = p.x
	global_position.z = p.z
	_snap_to_ground()
	_animate(dir, delta)
	_driven = true


func _physics_process(delta: float) -> void:
	if _driven:
		_driven = false
		return
	if not walking:
		visual.position.y = lerpf(visual.position.y, 0.0, 1.0 - exp(-12.0 * delta))
		return
	if agent.is_navigation_finished() or _flat_distance(agent.target_position) < 0.12:
		walking = false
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
	_animate(to, delta)


## Faces the way of travel and bobs the body while moving.
func _animate(to: Vector3, delta: float) -> void:
	if to.length_squared() > 0.0001:
		var yaw := atan2(to.x, to.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, yaw, 1.0 - exp(-turn_sharpness * delta))
	_bob += delta * speed * 2.6
	visual.position.y = absf(sin(_bob)) * 0.12


func _flat_distance(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


## Keeps the feet on the ground (the navigation mesh floats a little above it).
func _snap_to_ground() -> void:
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 3.0, global_position + Vector3.DOWN * 3.0, LAYER_GROUND)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position.y = hit.position.y
