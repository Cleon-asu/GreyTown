class_name Interior
extends Node3D
## A building's inside, shown far from the island while the spy is in it.
## The Room child builds the shell and bakes the walkable area.

## Orthographic camera size while inside.
@export var camera_zoom := 13.0
## One line said when the spy comes in.
@export var welcome := ""
## The whole room (furniture included) is drawn this much bigger than real, so
## things read well next to the people. Not meant to match the outside.
@export var size_scale := 1.15

@onready var room: Room = $Room


func _ready() -> void:
	# After the room has baked its walkable area, which then scales with it.
	scale = Vector3.ONE * size_scale


## The camera's zoom for this room, with the size scale applied.
func get_camera_zoom() -> float:
	return camera_zoom * size_scale


func get_entrance_point() -> Vector3:
	return room.get_entrance_point()


func get_exit_point() -> Vector3:
	return room.get_exit_point()


func get_view_center() -> Vector3:
	return room.get_view_center()
