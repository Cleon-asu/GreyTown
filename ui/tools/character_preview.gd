extends Node3D
## Standalone character lab. Open character_preview.tscn and press F6.
## Nothing here is referenced by the main game.

const PRESETS := {
	"detective": {
		"label": "Detective",
		"path": "res://models/characters/detective.glb",
	},
	"lady": {
		"label": "Lady",
		"path": "res://models/characters/lady.glb",
		"eyes": false,
	},
	"bomber": {
		"label": "Bomber",
		"path": "res://models/characters/bomber.glb",
		"eyes": false,
	},
	# Not in the game yet. Taller than the others: its head is 0.17 higher.
	"boss": {
		"label": "Boss",
		"path": "res://models/characters/boss.glb",
		"eye_top": 1.04,
	},
}

const TALK_LINES := {
	"detective": "I should take a closer look.",
	"lady": "Did you hear about the alert?",
	"bomber": "Something strange is happening in town.",
	"boss": "You will never find out who sent it.",
}

var _holder: Node3D
var _model: CharacterModel
var _camera: Camera3D
var _post_fx: CanvasLayer
var _status: Label
var _speech: Label
var _character := "detective"
var _motion := "idle"
var _motion_speed := 0.0
var _view := "iso"
var _zoom := 1.0
## Iso camera pitch in degrees (the game default 27.8; 35.264 = true isometric).
## Up/Down arrows change it, Home resets it.
const DEFAULT_PITCH := 27.8
## The detective's eye comes from here; saving it updates the preview live.
const SPY_SCENE := "res://mechanics/actors/spy.tscn"
var _pitch := DEFAULT_PITCH
var _speech_left := 0.0
var _spy_saved_at := 0
var _watch_wait := 0.0


func _ready() -> void:
	_build_world()
	_build_post_effect()
	_build_ui()
	_load_character("detective")
	_set_view("iso")


func _process(delta: float) -> void:
	_watch_spy_scene(delta)
	if _speech_left > 0.0:
		_speech_left -= delta
		if _speech_left <= 0.0:
			_speech.text = ""


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = maxf(0.65, _zoom - 0.08)
			_set_view(_view)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = minf(1.7, _zoom + 0.08)
			_set_view(_view)
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1: _load_character("detective")
		KEY_2: _load_character("lady")
		KEY_3: _load_character("bomber")
		KEY_4: _load_character("boss")
		KEY_I: _set_motion("idle", 0.0)
		KEY_W: _set_motion("walk", 1.2)
		KEY_R: _set_motion("run", 3.4)
		KEY_T: _talk()
		KEY_F: _set_view("full")
		KEY_V: _set_view("face")
		KEY_X: _set_view("side")
		KEY_A: _set_view("iso")
		KEY_UP: _set_pitch(_pitch + 2.5)
		KEY_DOWN: _set_pitch(_pitch - 2.5)
		KEY_HOME: _set_pitch(DEFAULT_PITCH)
		KEY_P: _toggle_post_fx()


func _build_world() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#182235")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.52, 0.82)
	env.ambient_light_energy = 0.18
	world_env.environment = env
	add_child(world_env)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	key_light.light_color = Color(0.85, 0.9, 1.0)
	key_light.light_energy = 0.75
	key_light.shadow_enabled = true
	key_light.shadow_blur = 0.0
	add_child(key_light)

	var floor := MeshInstance3D.new()
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(12.0, 12.0)
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = load("res://art/shaders/greyable.gdshader")
	floor_mat.set_shader_parameter("albedo", Color("#c9cdd3"))
	floor_mat.set_shader_parameter("color_group", 5)
	floor_mesh.material = floor_mat
	floor.mesh = floor_mesh
	add_child(floor)

	_holder = Node3D.new()
	_holder.name = "Character"
	# In the island's isometric camera, world +X travels from screen upper-left
	# to lower-right. The model faces local +Z, so +90° shows its left side while
	# previewing that movement direction.
	_holder.rotation_degrees.y = 90.0
	add_child(_holder)

	_camera = Camera3D.new()
	_camera.current = true
	add_child(_camera)


func _build_post_effect() -> void:
	_post_fx = load("res://ui/common/paper_post_fx.tscn").instantiate()
	add_child(_post_fx)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(20.0, 20.0)
	panel.size = Vector2(455.0, 0.0)
	layer.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	var title := Label.new()
	title.text = "CHARACTER LAB"
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)

	_status = Label.new()
	_status.text = ""
	box.add_child(_status)

	_add_button_row(box, [
		["Detective [1]", _load_character.bind("detective")],
		["Lady [2]", _load_character.bind("lady")],
		["Bomber [3]", _load_character.bind("bomber")],
		["Boss [4]", _load_character.bind("boss")],
	])
	_add_button_row(box, [
		["Idle [I]", _set_motion.bind("idle", 0.0)],
		["Walk [W]", _set_motion.bind("walk", 1.2)],
		["Run [R]", _set_motion.bind("run", 3.4)],
	])
	_add_button_row(box, [
		["Talk [T]", _talk],
		["Post FX [P]", _toggle_post_fx],
	])
	_add_button_row(box, [
		["Iso [A]", _set_view.bind("iso")],
		["Full [F]", _set_view.bind("full")],
		["Face [V]", _set_view.bind("face")],
		["Side [X]", _set_view.bind("side")],
	])
	_add_button_row(box, [
		["Lower angle [Down]", func(): _set_pitch(_pitch - 2.5)],
		["Higher angle [Up]", func(): _set_pitch(_pitch + 2.5)],
		["Default angle [Home]", func(): _set_pitch(DEFAULT_PITCH)],
	])

	var help := Label.new()
	help.text = "Mouse wheel: camera zoom\nF6: run only this scene    F8: stop"
	help.modulate = Color(0.82, 0.86, 0.88)
	box.add_child(help)

	var speech_panel := PanelContainer.new()
	speech_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	speech_panel.position = Vector2(-330.0, -105.0)
	speech_panel.size = Vector2(660.0, 62.0)
	layer.add_child(speech_panel)
	_speech = Label.new()
	_speech.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speech.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_speech.add_theme_font_size_override("font_size", 22)
	speech_panel.add_child(_speech)


func _add_button_row(parent: VBoxContainer, specs: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	for spec in specs:
		var button := Button.new()
		button.text = spec[0]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(spec[1])
		row.add_child(button)


func _load_character(id: String) -> void:
	_character = id
	if _model:
		_holder.remove_child(_model)
		_model.queue_free()
	var preset: Dictionary = PRESETS[id]
	_model = CharacterModel.new()
	_model.name = preset.label
	_model.model = load(preset.path)
	_model.color_group = 5
	_model.neutral_group = 5
	_copy_eye_settings(id)
	_holder.add_child(_model)
	_set_motion(_motion, _motion_speed)
	_update_status()


## Same eyes as in the game: the detective's from spy.tscn (Visual/Model). The
## boss copies them at its own eye height; the lady and bomber have none.
func _copy_eye_settings(id: String) -> void:
	_model.eyes = PRESETS[id].get("eyes", true)
	if not _model.eyes:
		return
	_spy_saved_at = FileAccess.get_modified_time(SPY_SCENE)
	# Read the file fresh each time, so values saved in the editor show up.
	var packed := ResourceLoader.load(SPY_SCENE, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	var spy := packed.instantiate()
	var source := spy.get_node_or_null("Visual/Model")
	if source:
		for prop in source.get_property_list():
			var prop_name: String = prop.name
			if prop_name.begins_with("eye_") or prop_name.begins_with("pupil_"):
				_model.set(prop_name, source.get(prop_name))
	spy.free()
	if PRESETS[id].has("eye_top"):
		_model.eye_top = PRESETS[id].eye_top


## Twice a second: if spy.tscn was saved, rebuild the character with its new eye.
func _watch_spy_scene(delta: float) -> void:
	_watch_wait -= delta
	if _watch_wait > 0.0:
		return
	_watch_wait = 0.5
	var saved_at := FileAccess.get_modified_time(SPY_SCENE)
	if _spy_saved_at != 0 and saved_at != _spy_saved_at:
		_spy_saved_at = saved_at
		_load_character(_character)


func _set_motion(clip: String, speed: float) -> void:
	_motion = clip
	_motion_speed = speed
	if _model:
		_model.set_motion(speed)
	_update_status()


func _talk() -> void:
	if _model == null:
		return
	_speech.text = TALK_LINES[_character]
	_speech_left = 2.5


func _toggle_post_fx() -> void:
	if _post_fx:
		_post_fx.visible = not _post_fx.visible


func _set_view(view_name: String) -> void:
	_view = view_name
	if _camera == null:
		return
	match view_name:
		"iso":
			# Same projection and 45° yaw as the island camera, at the pitch set
			# with the arrow keys, framed tightly enough to inspect one character.
			_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
			_camera.size = 3.0 * _zoom
			var p := deg_to_rad(_pitch)
			var aim := Vector3(0.0, 0.9, 0.0)
			_camera.position = aim + Vector3(cos(p) * sin(PI / 4.0), sin(p), cos(p) * cos(PI / 4.0)) * 8.66
			_camera.look_at(aim)
		"full":
			_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
			_camera.fov = 27.0
			_camera.position = Vector3(0.25, 1.05, 4.3) * _zoom
			_camera.look_at(Vector3(0.0, 0.92, 0.0))
		"side":
			_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
			_camera.fov = 25.0
			_camera.position = Vector3(3.2, 1.22, 0.0) * _zoom
			_camera.look_at(Vector3(0.0, 1.05, 0.0))
		_:
			_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
			_camera.fov = 24.0
			_camera.position = Vector3(0.22, 1.58, 2.15) * _zoom
			_camera.look_at(Vector3(0.0, 1.52, 0.0))
	_update_status()


func _set_pitch(degrees: float) -> void:
	_pitch = clampf(degrees, 5.0, 60.0)
	_set_view("iso")


func _update_status() -> void:
	if _status:
		var label: String = PRESETS[_character].label
		_status.text = "%s  •  %s  •  %s camera  •  angle %.1f°" % [label, _motion, _view, _pitch]
