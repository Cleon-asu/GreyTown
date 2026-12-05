extends Node3D
## Standalone room lab: every interior in res://world/interiors/, seen through the
## game's camera, with the indoor light and the colors of a chosen level.
## Open interior_preview.tscn and press F6. Nothing here is referenced by the game.
##
## Left / Right: previous / next room
## 0-5: level (0 opening, 1-4 cases, 5 finale). A level shows the colors the
##      earlier cases brought back, and that level's clue spots.
## C: show / hide the clue spots     R: reload the room from disk (after saving it)
## Wheel: zoom     Up / Down: tilt

const INTERIOR_DIR := "res://world/interiors/"
const DEFAULT_PITCH := 27.8
const TAG := "_PreviewTag"

var _paths: Array[String] = []
var _index := 0
var _level := 1
var _show_spots := true
var _room: Interior
var _rig: Node3D
var _pitch: Node3D
var _camera: Camera3D
var _info: Label


func _ready() -> void:
	for entry in ResourceLoader.list_directory(INTERIOR_DIR):
		if entry.ends_with(".tscn"):
			_paths.append(INTERIOR_DIR + entry)
	_paths.sort()
	_build_world()
	_set_level(_level)
	_load_room()


func _build_world() -> void:
	# The same light as island.gd's indoor look.
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.36, 0.6, 0.85)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = Island.INDOOR_AMBIENT_ENERGY
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Island.INDOOR_SUN_ROTATION
	sun.light_color = Color(1.0, 0.96, 0.9)
	sun.light_energy = Island.INDOOR_SUN_ENERGY
	sun.shadow_enabled = true
	sun.shadow_blur = 0.0
	add_child(sun)

	# The same camera as the island's CameraRig.
	_rig = Node3D.new()
	_rig.rotation_degrees.y = 45.0
	add_child(_rig)
	_pitch = Node3D.new()
	_pitch.rotation_degrees.x = -DEFAULT_PITCH
	_rig.add_child(_pitch)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.position.z = 60.0
	_camera.near = 0.5
	_camera.far = 200.0
	_camera.current = true
	_pitch.add_child(_camera)

	var layer := CanvasLayer.new()
	add_child(layer)
	_info = Label.new()
	_info.position = Vector2(16, 12)
	_info.add_theme_font_size_override("font_size", 18)
	_info.add_theme_color_override("font_outline_color", Color.BLACK)
	_info.add_theme_constant_override("outline_size", 6)
	layer.add_child(_info)


func _load_room(from_disk := false) -> void:
	if _paths.is_empty():
		_info.text = "No rooms in " + INTERIOR_DIR
		return
	if _room:
		remove_child(_room)
		_room.queue_free()
	var mode := ResourceLoader.CACHE_MODE_REPLACE if from_disk else ResourceLoader.CACHE_MODE_REUSE
	var scene := ResourceLoader.load(_paths[_index], "", mode) as PackedScene
	_room = scene.instantiate() as Interior
	add_child(_room)
	_rig.global_position = _room.get_view_center()
	_camera.size = _room.get_camera_zoom()
	_mark_spots()
	_update_info()


## Level n: the cases before it are solved, so their colors are back.
func _set_level(n: int) -> void:
	_level = n
	GameState.phase = n
	for p in GameState.PHASE_COLORS:
		ColorFX.set_restored(GameState.PHASE_COLORS[p]["group"], p < n, 0.0)
	_mark_spots()
	_update_info()


func _mark_spots() -> void:
	if _room == null:
		return
	for node in _room.find_children("*", "", true, false):
		var spot := node as HiddenSpot
		if spot == null:
			continue
		var tag := spot.get_node_or_null(TAG) as Label3D
		if tag == null:
			tag = Label3D.new()
			tag.name = TAG
			tag.text = "● " + spot.scrap_id
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.no_depth_test = true
			tag.pixel_size = 0.006
			tag.font_size = 28
			tag.outline_size = 8
			tag.modulate = Color(1.0, 0.85, 0.2)
			spot.add_child(tag)
		tag.visible = _show_spots and spot.phase == _level


func _update_info() -> void:
	if _room == null:
		return
	var back: Array[String] = []
	for p in GameState.PHASE_COLORS:
		if p < _level:
			back.append(GameState.PHASE_COLORS[p]["name"])
	var spots := 0
	for node in _room.find_children("*", "", true, false):
		if node is HiddenSpot and (node as HiddenSpot).phase == _level:
			spots += 1
	_info.text = "\n".join([
		"Room: %s  (%d/%d)   Left / Right" % [_paths[_index].get_file().get_basename(), _index + 1, _paths.size()],
		"Level %d   colors back: %s   0-5" % [_level, ", ".join(back) if not back.is_empty() else "none"],
		"Clue spots this level: %d   C: %s" % [spots, "shown" if _show_spots else "hidden"],
		"R: reload room after saving   Wheel: zoom   Up / Down: tilt",
	])


func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed:
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_camera.size = maxf(4.0, _camera.size - 1.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_camera.size = minf(40.0, _camera.size + 1.0)
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	# Handled here, so ColorFX's own debug keys (1-4, 0) do not toggle as well.
	if key.keycode >= KEY_0 and key.keycode <= KEY_5:
		_set_level(key.keycode - KEY_0)
	else:
		match key.keycode:
			KEY_LEFT:
				_index = posmod(_index - 1, _paths.size())
				_load_room()
			KEY_RIGHT:
				_index = posmod(_index + 1, _paths.size())
				_load_room()
			KEY_C:
				_show_spots = not _show_spots
				_mark_spots()
				_update_info()
			KEY_R:
				_load_room(true)
			KEY_UP:
				_pitch.rotation_degrees.x = clampf(_pitch.rotation_degrees.x - 2.5, -60.0, -10.0)
			KEY_DOWN:
				_pitch.rotation_degrees.x = clampf(_pitch.rotation_degrees.x + 2.5, -60.0, -10.0)
			_:
				return
	get_viewport().set_input_as_handled()
