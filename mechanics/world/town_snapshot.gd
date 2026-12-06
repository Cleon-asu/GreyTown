class_name TownSnapshot
extends CanvasLayer
## The town round a room, as a still picture behind it (main.gd, while the spy
## is inside a room on the island).
##
## Drawing the whole town see-through and grey every frame was slow, and its
## see-through materials took a long time to compile the first time (a long
## freeze on the web, which has no shader cache). Instead, at the black of the
## fade in, the town is drawn twice from the room's fixed camera with its usual
## materials, turned grey: once with the buildings and once without. The two
## are mixed, which looks just like the buildings drawn see-through
## (`building_alpha`) over the ground. Then the 3D town is hidden, and this
## layer sits under the 3D view as the environment's canvas background.

## Canvas layer of the picture; the indoor environment draws canvas layers up to
## this one as its background (Environment.BG_CANVAS).
const LAYER := -10
const SHADER := preload("res://art/shaders/town_snapshot.gdshader")

var _views: Array[SubViewport] = []
var _rect: ColorRect


func _init() -> void:
	layer = LAYER
	visible = false


## Takes the two pictures with a copy of `camera` (as it is now): first as the
## town stands, then after `between` has run (it hides the buildings).
func capture(camera: Camera3D, between: Callable, building_alpha: float) -> void:
	clear()
	var a := await _render(camera)
	between.call()
	var b := await _render(camera)
	_rect = ColorRect.new()
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("with_buildings", a.get_texture())
	mat.set_shader_parameter("without_buildings", b.get_texture())
	mat.set_shader_parameter("building_alpha", building_alpha)
	_rect.material = mat
	add_child(_rect)
	visible = true


## Drops the pictures (on the way out of the room).
func clear() -> void:
	visible = false
	if _rect:
		_rect.queue_free()
		_rect = null
	for v in _views:
		v.queue_free()
	_views.clear()


## One frame of the shared 3D world from a copy of `camera`, kept as a still.
func _render(camera: Camera3D) -> SubViewport:
	var view := SubViewport.new()
	view.size = get_tree().root.size
	view.msaa_3d = get_viewport().msaa_3d
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var cam := Camera3D.new()
	cam.projection = camera.projection
	cam.size = camera.size
	cam.fov = camera.fov
	cam.near = camera.near
	cam.far = camera.far
	cam.keep_aspect = camera.keep_aspect
	cam.cull_mask = camera.cull_mask
	view.add_child(cam)
	add_child(view)
	cam.global_transform = camera.global_transform
	cam.current = true
	_views.append(view)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	return view
