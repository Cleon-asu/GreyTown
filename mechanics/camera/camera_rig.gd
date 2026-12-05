class_name CameraRig
extends Node3D
## Isometric camera rig: follows a target with smoothing, and the mouse wheel zooms.
## The rig turns 45 degrees, its Pitch child tilts down, the orthographic Camera3D
## sits back along the view direction. Tween `global_position` and `zoom` for
## camera moves after `set_target(null)`.

@export var target_path: NodePath
@export var follow_sharpness := 6.0
@export var zoom := 20.0
@export var zoom_min := 10.0
@export var zoom_max := 34.0
@export var zoom_step := 2.0
## The player may zoom with the wheel (off during cutscenes and inside buildings).
@export var zoom_enabled := true

var _target: Node3D

@onready var camera: Camera3D = $Pitch/Camera3D


func _ready() -> void:
	_target = get_node_or_null(target_path) as Node3D
	if _target:
		global_position = _target.global_position
	camera.size = zoom


func set_target(target: Node3D) -> void:
	_target = target


## Jumps straight to a position and zoom, without smoothing.
func snap_to(pos: Vector3, new_zoom: float) -> void:
	global_position = pos
	zoom = new_zoom
	camera.size = new_zoom


func _process(delta: float) -> void:
	if _target:
		global_position = global_position.lerp(
			_target.global_position, 1.0 - exp(-follow_sharpness * delta))
	camera.size = lerpf(camera.size, zoom, 1.0 - exp(-10.0 * delta))


func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or not zoom_enabled:
		return
	if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
		zoom = maxf(zoom_min, zoom - zoom_step)
	elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		zoom = minf(zoom_max, zoom + zoom_step)
