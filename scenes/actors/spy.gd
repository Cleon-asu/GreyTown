class_name Spy
extends Node3D
## The player. Walks along navigation paths. The detective model (CharacterModel)
## plays idle / walk / run from the walking speed; its eyes blink and glance on their own.

signal arrived

const LAYER_GROUND := 1 << 0

@export var speed := 3.4
@export var turn_sharpness := 14.0

var walking := false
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


func _physics_process(delta: float) -> void:
	# Keeps turning after a stop, so the body never rests between two facings.
	visual.rotation.y = lerp_angle(visual.rotation.y, facing, 1.0 - exp(-turn_sharpness * delta))
	if not walking:
		model.set_motion(0.0)
		return
	if agent.is_navigation_finished() or _flat_distance(agent.target_position) < 0.12:
		walking = false
		model.set_motion(0.0)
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


func _flat_distance(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


## Keeps the feet on the ground (the navigation mesh floats a little above it).
func _snap_to_ground() -> void:
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 3.0, global_position + Vector3.DOWN * 3.0, LAYER_GROUND)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position.y = hit.position.y
