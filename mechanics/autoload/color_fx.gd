extends Node
## Grey to color. Every material in res://art/materials uses greyable.gdshader with a
## color_group; this autoload sets each one's `restore` (0 grey, 1 full color).
## Neutral surfaces (white walls, paving) follow the average of the four colors.

enum Group { NEUTRAL, BLUE, YELLOW, GREEN, RED, ALWAYS }

## Emitted whenever the colors change (lights that follow a group listen to it).
signal changed

const MATERIAL_DIR := "res://art/materials/"
## How neutral surfaces follow the four colors: 1 = the plain average (one color
## back = a quarter of the way), 2 = they stay greyish until most colors are back.
## Matters most indoors, where the wood is brown, not near-grey like the walls outside.
const NEUTRAL_CURVE := 2.0

var _materials: Array[ShaderMaterial] = []
var _restore := {Group.BLUE: 0.0, Group.YELLOW: 0.0, Group.GREEN: 0.0, Group.RED: 0.0}


func _ready() -> void:
	_load_dir(MATERIAL_DIR)
	_apply()


## Adds a material created outside res://art/materials (for example by a model import).
func register(mat: ShaderMaterial) -> void:
	if mat and not _materials.has(mat):
		_materials.append(mat)
		_apply_one(mat)


## Fades one color group in (or out) over `duration` seconds.
func set_restored(group: Group, on: bool, duration := 1.5) -> void:
	var to := 1.0 if on else 0.0
	if duration <= 0.0:
		_set_value(to, group)
		return
	create_tween().tween_method(_set_value.bind(group), float(_restore[group]), to, duration)


## Lightens the grey: every color group comes back by `amount` (0..1).
func lift(amount: float, duration := 1.5) -> void:
	for g in _restore.keys():
		var to := minf(1.0, float(_restore[g]) + amount)
		create_tween().tween_method(_set_value.bind(g), float(_restore[g]), to, duration)


## Every color group at once, instantly (a new game starts grey).
func set_all(on: bool) -> void:
	for g in _restore.keys():
		_restore[g] = 1.0 if on else 0.0
	_apply()


## How restored a color group is: 0 grey, 1 full color.
func get_restore(group: Group) -> float:
	return _value_for(group)


func is_restored(group: Group) -> bool:
	return _restore.get(group, 0.0) >= 1.0


func _set_value(value: float, group: Group) -> void:
	_restore[group] = value
	_apply()


func _value_for(group: int) -> float:
	match group:
		Group.ALWAYS:
			return 1.0
		Group.NEUTRAL:
			var sum := 0.0
			for v in _restore.values():
				sum += v
			return pow(sum / _restore.size(), NEUTRAL_CURVE)
		_:
			return _restore.get(group, 0.0)


func _apply() -> void:
	for m in _materials:
		_apply_one(m)
	changed.emit()


func _apply_one(m: ShaderMaterial) -> void:
	var group = m.get_shader_parameter("color_group")
	m.set_shader_parameter("restore", _value_for(group if group != null else Group.NEUTRAL))


func _load_dir(dir: String) -> void:
	for entry in ResourceLoader.list_directory(dir):
		if entry.ends_with("/"):
			_load_dir(dir + entry)
			continue
		var res := load(dir + entry)
		if res is ShaderMaterial:
			_materials.append(res)


# Debug only: keys 1-4 toggle blue, yellow, green, red; 0 toggles all.
func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1: set_restored(Group.BLUE, not is_restored(Group.BLUE))
		KEY_2: set_restored(Group.YELLOW, not is_restored(Group.YELLOW))
		KEY_3: set_restored(Group.GREEN, not is_restored(Group.GREEN))
		KEY_4: set_restored(Group.RED, not is_restored(Group.RED))
		KEY_0:
			var on := not is_restored(Group.BLUE)
			for g in [Group.BLUE, Group.YELLOW, Group.GREEN, Group.RED]:
				set_restored(g, on)
