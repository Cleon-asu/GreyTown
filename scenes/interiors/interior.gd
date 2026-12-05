class_name Interior
extends Node3D
## A building's inside, shown far from the island while the spy is in it.
## The Room child builds the shell and bakes the walkable area.

## Orthographic camera size while inside.
@export var camera_zoom := 13.0
## One line said when the spy comes in.
@export var welcome := ""

@onready var room: Room = $Room


func get_entrance_point() -> Vector3:
	return room.get_entrance_point()


func get_exit_point() -> Vector3:
	return room.get_exit_point()


func get_view_center() -> Vector3:
	return room.get_view_center()
