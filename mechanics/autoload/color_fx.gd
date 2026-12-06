extends Node
## Grey to color. Every material in res://art/materials uses a greyable shader with a
## color_group; this autoload tells each one how much of every color group is back
## (0 grey, 1 full color). Neutral surfaces (white walls, paving) follow the average
## of the four colors.
##
## A color can also come back (or go away) as a wave: a sphere that spreads over the
## surfaces from a point, leaving color behind it (reveal), or closes in on a point,
## taking the color with it (drain). The shaders work out, per pixel, whether the pixel
## is inside the wave, so buildings, floors, props and people all change as it reaches
## them. When a wave ends, the groups hold their final value.

enum Group { NEUTRAL, BLUE, YELLOW, GREEN, RED, ALWAYS }

## Emitted whenever the colors change (lights that follow a group listen to it).
signal changed
## A reveal or drain wave has reached the end of the island.
signal wave_finished
## The town turns fully colourful (every group back) or loses that, over `duration`
## seconds (the length of the wave or fade that does it; 0 = at once). The island's
## sun turns with it.
signal colourful_changed(on: bool, duration: float)

const MATERIAL_DIR := "res://art/materials/"
## How neutral surfaces follow the four colors: 1 = the plain average (one color
## back = a quarter of the way), 2 = they stay greyish until most colors are back.
## Matters most indoors, where the wood is brown, not near-grey like the walls outside.
const NEUTRAL_CURVE := 2.0
const GROUPS := [Group.BLUE, Group.YELLOW, Group.GREEN, Group.RED]
## The island is about 30 m across (plus the beach) and the painted forest behind it reaches
## about 50 m from the middle: a wave is run far enough past its origin's distance from the
## middle to cover all of it, forest included.
const ISLAND_CENTER := Vector3(0.0, 0.0, 1.0)
const ISLAND_REACH := 54.0
const NO_WAVE := Vector4(0.0, 0.0, 0.0, -1000.0)

## Width (m) of a wave's soft edge.
var wave_edge := 3.0
## How much the leading rim of a wave glows (0 = no glow).
var wave_rim := 0.3
## How uneven the wave's edge is, like spilled paint (0 = a clean circle).
var wave_roughness := 0.6

var _materials: Array[ShaderMaterial] = []
var _restore := {Group.BLUE: 0.0, Group.YELLOW: 0.0, Group.GREEN: 0.0, Group.RED: 0.0}
## Running wave: group -> {origin: Vector3, radius: float, final: float}
var _wave := {}
var _wave_tween: Tween
## Every group is (or is on its way to being) fully back; see colourful_changed.
var colourful := false


func _ready() -> void:
	_load_dir(MATERIAL_DIR)
	_apply()


## Adds a material created outside res://art/materials (for example by a model import).
func register(mat: ShaderMaterial) -> void:
	if mat and not _materials.has(mat):
		_materials.append(mat)
		_apply_one(mat)


## Fades one color group in (or out) over `duration` seconds, everywhere at once.
func set_restored(group: Group, on: bool, duration := 1.5) -> void:
	_finish_wave()
	var to := 1.0 if on else 0.0
	var others := GROUPS.filter(func(g): return g != group).all(func(g): return float(_restore[g]) >= 1.0)
	_set_colourful(on and others, duration)
	if duration <= 0.0:
		_set_value(to, group)
		return
	create_tween().tween_method(_set_value.bind(group), float(_restore[group]), to, duration)


## Lightens the grey: the given color groups (all four by default) come back by
## `amount` (0..1). The others stay as they are.
func lift(amount: float, duration := 1.5, groups: Array = GROUPS) -> void:
	_finish_wave()
	_set_colourful(GROUPS.all(func(g): return float(_restore[g]) + (amount if g in groups else 0.0) >= 1.0), duration)
	for g in groups:
		var to := minf(1.0, float(_restore[g]) + amount)
		create_tween().tween_method(_set_value.bind(g), float(_restore[g]), to, duration)


## Every color group at once, instantly (a new game starts grey).
func set_all(on: bool) -> void:
	_clear_wave()
	for g in _restore.keys():
		_restore[g] = 1.0 if on else 0.0
	_set_colourful(on, 0.0)
	_apply()


## Every material grey at once, whatever colour is back (on) or as it was (off).
## A uniform, so no shader is recompiled. Used for the still town round a room
## (TownSnapshot): on for the picture, off again before the room is shown.
func set_force_grey(on: bool) -> void:
	for m in _materials:
		m.set_shader_parameter("force_grey", 1.0 if on else 0.0)


## A color group spreads from `origin` over all surfaces, like a wave (about `duration` s).
func reveal(group: Group, origin: Vector3, duration := 4.0) -> void:
	reveal_groups([group], origin, duration)


## All four colors spread from `origin` together (the finale).
func reveal_all(origin: Vector3, duration := 5.0) -> void:
	reveal_groups(GROUPS, origin, duration)


func reveal_groups(groups: Array, origin: Vector3, duration := 4.0) -> void:
	_finish_wave()
	_set_colourful(GROUPS.all(func(g): return g in groups or float(_restore[g]) >= 1.0), duration)
	for g in groups:
		_wave[g] = {"origin": origin, "radius": 0.0, "final": 1.0}
	_run_wave(0.0, _reach(origin), duration)


## All the color closes in on `origin` and is gone there last (the alert).
func drain(origin: Vector3, duration := 4.0) -> void:
	_finish_wave()
	_set_colourful(false, duration)
	var reach := _reach(origin)
	for g in GROUPS:
		_restore[g] = 0.0
		_wave[g] = {"origin": origin, "radius": reach, "final": 0.0}
	_run_wave(reach, 0.0, duration)


func is_waving() -> bool:
	return not _wave.is_empty()


func _set_colourful(on: bool, duration: float) -> void:
	if on == colourful:
		return
	colourful = on
	colourful_changed.emit(on, duration)


## How restored a color group is: 0 grey, 1 full color (waves not counted until they end).
func get_restore(group: Group) -> float:
	return _value_for(group)


## How restored a color group is at a world position, counting a running wave (for
## things like lamps that should warm when the wave reaches them).
func restore_at(group: int, pos: Vector3) -> float:
	match group:
		Group.ALWAYS:
			return 1.0
		Group.NEUTRAL:
			var sum := 0.0
			for g in GROUPS:
				sum += _group_at(g, pos)
			return pow(sum / GROUPS.size(), NEUTRAL_CURVE)
		_:
			return _group_at(group, pos)


func is_restored(group: Group) -> bool:
	return _restore.get(group, 0.0) >= 1.0


func _group_at(group: int, pos: Vector3) -> float:
	var v := float(_restore.get(group, 0.0))
	if _wave.has(group):
		var w: Dictionary = _wave[group]
		var d := pos.distance_to(w["origin"])
		v = maxf(v, 1.0 - smoothstep(float(w["radius"]) - wave_edge, float(w["radius"]), d))
	return v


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


# --- waves --------------------------------------------------------------------

func _reach(origin: Vector3) -> float:
	var from_middle := Vector2(origin.x - ISLAND_CENTER.x, origin.z - ISLAND_CENTER.z).length()
	return from_middle + ISLAND_REACH


func _run_wave(from_radius: float, to_radius: float, duration: float) -> void:
	if duration <= 0.0:
		_finish_wave()
		return
	_set_radius(from_radius)
	_wave_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_wave_tween.tween_method(_set_radius, from_radius, to_radius, duration)
	_wave_tween.tween_callback(_finish_wave)


func _set_radius(radius: float) -> void:
	for g in _wave:
		_wave[g]["radius"] = radius
	_apply()


## The wave is over (or cut short): every group it moved takes its final value.
func _finish_wave() -> void:
	if _wave.is_empty():
		return
	if _wave_tween and _wave_tween.is_valid():
		_wave_tween.kill()
	for g in _wave:
		_restore[g] = float(_wave[g]["final"])
	_wave.clear()
	_apply()
	wave_finished.emit()


## Drops a running wave without applying its final values (the caller sets them).
func _clear_wave() -> void:
	if _wave_tween and _wave_tween.is_valid():
		_wave_tween.kill()
	_wave.clear()


# --- pushing to the shaders -----------------------------------------------------

func _apply() -> void:
	for m in _materials:
		_apply_one(m)
	changed.emit()


func _wave_vector(group: int) -> Vector4:
	if not _wave.has(group):
		return NO_WAVE
	var w: Dictionary = _wave[group]
	var o: Vector3 = w["origin"]
	return Vector4(o.x, o.y, o.z, float(w["radius"]))


func _apply_one(m: ShaderMaterial) -> void:
	m.set_shader_parameter("group_restore", Vector4(
		_restore[Group.BLUE], _restore[Group.YELLOW], _restore[Group.GREEN], _restore[Group.RED]))
	m.set_shader_parameter("neutral_curve", NEUTRAL_CURVE)
	m.set_shader_parameter("wave_blue", _wave_vector(Group.BLUE))
	m.set_shader_parameter("wave_yellow", _wave_vector(Group.YELLOW))
	m.set_shader_parameter("wave_green", _wave_vector(Group.GREEN))
	m.set_shader_parameter("wave_red", _wave_vector(Group.RED))
	m.set_shader_parameter("wave_params", Vector4(wave_edge, wave_rim, wave_roughness, 0.0))


func _load_dir(dir: String) -> void:
	for entry in ResourceLoader.list_directory(dir):
		if entry.ends_with("/"):
			_load_dir(dir + entry)
			continue
		var res := load(dir + entry)
		if res is ShaderMaterial:
			_materials.append(res)


# Debug only: keys 1-4 bring blue, yellow, green, red back as a wave from the middle of
# the island (or fade it out again); 0 does all four (a wave in, a drain out).
func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1: _debug_toggle(Group.BLUE)
		KEY_2: _debug_toggle(Group.YELLOW)
		KEY_3: _debug_toggle(Group.GREEN)
		KEY_4: _debug_toggle(Group.RED)
		KEY_0:
			if is_restored(Group.BLUE):
				drain(ISLAND_CENTER)
			else:
				reveal_all(ISLAND_CENTER)


func _debug_toggle(group: Group) -> void:
	if is_restored(group):
		set_restored(group, false)
	else:
		reveal(group, ISLAND_CENTER)
