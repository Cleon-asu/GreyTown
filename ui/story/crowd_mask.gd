class_name CrowdMask
extends SubViewport
## Draws only the townsfolk, from the main camera's view, on a transparent
## background. The title lens shows a picture of the grey town taken without them
## (title_lens.gdshader); where this mask is solid it shows the live screen instead,
## so the people keep walking under the lens.
##
## The townsfolk are put on render layer 20 as well (they stay on their own layers
## too, so every other camera still sees them). Half the screen's size is enough.

const LAYER := 1 << 19

var _cam := Camera3D.new()


## Starts drawing `crowd` (the island's Crowd node).
func setup(crowd: Node3D) -> void:
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for node in crowd.find_children("*", "VisualInstance3D", true, false):
		(node as VisualInstance3D).layers |= LAYER
	_cam.cull_mask = LAYER
	add_child(_cam)
	_cam.current = true
	_follow()


func _process(_delta: float) -> void:
	_follow()


## Matches the main camera and the screen's shape.
func _follow() -> void:
	var screen := get_parent().get_viewport()
	if screen == null:
		return
	size = Vector2i((screen.get_visible_rect().size / 2.0).max(Vector2.ONE))
	var src := screen.get_camera_3d()
	if src == null:
		return
	_cam.global_transform = src.global_transform
	_cam.projection = src.projection
	_cam.keep_aspect = src.keep_aspect
	_cam.size = src.size
	_cam.fov = src.fov
	_cam.near = src.near
	_cam.far = src.far
	_cam.h_offset = src.h_offset
	_cam.v_offset = src.v_offset
