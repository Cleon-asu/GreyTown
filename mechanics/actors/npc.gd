class_name Npc
extends Node3D
## A grey-box townsperson. Calm: strolls. Phones: stops to stare at the alert.
## Panic: runs back and forth (or keeps filming). Click one for a one-line remark.
## Each coat belongs to a color group, so people regain color with the town.
## With `model` set (a .glb from res://models/characters), the person is that rigged
## character instead of grey-box shapes: it walks and runs with real leg animation,
## and its 3D eyes take light and shadow like the rest of it.

enum Mode { CALM, PHONES, PANIC }

const LAYER_INTERACT := 1 << 3
const SKIN := preload("res://art/materials/m_npc_skin.tres")
const LEGS := preload("res://art/materials/m_npc_legs.tres")
const HAIR := preload("res://art/materials/m_npc_hair.tres")
const PHONE := preload("res://art/materials/m_phone.tres")

@export var coat_material: Material = preload("res://art/materials/m_npc_red.tres")
## The far end of this person's walk, relative to where they stand.
@export var walk_offset := Vector3(6, 0, 0)
## Stands and films instead of running.
@export var films := false
## Holds the phone in the left hand (when the right one is busy in the model's pose).
@export var phone_in_left_hand := false
@export var calm_speed := 0.8
@export var panic_speed := 4.5
@export var barks: Array[String] = []
## Rigged character to show. Empty: the grey-box person.
@export var model: PackedScene
## Only the detective and the boss have eyes; townsfolk don't.
@export var eyes := false
## Height of the eye's flat top on the model (see CharacterModel.eye_top), when
## `eyes` is on.
@export_range(0.75, 1.1, 0.001) var eye_top := 0.87

var mode := Mode.CALM
var _start := Vector3.ZERO
var _k := 0.0
var _dir := 1.0
var _t := 0.0
var _bark := 0
var _visual: Node3D
var _phone: MeshInstance3D
## The model's right hand, where the phone is held (null for the grey box).
var _hand: Node3D
var _surge_to := Vector3.ZERO
var _surge_left := 0.0
var _returning := false
var _model: CharacterModel
## The facing the body turns to (one of four, see CharacterModel.four_way_yaw).
var _facing := 0.0


func _ready() -> void:
	_start = position
	_k = randf()
	_t = randf() * TAU
	_build()
	set_mode(Mode.CALM)


func set_mode(m: Mode) -> void:
	mode = m
	_phone.visible = m != Mode.CALM or films
	if _hand:
		# In the hand: tipped up to read while staring or filming, upright while running.
		_phone.rotation_degrees = Vector3(-60, 0, 0) if films or m == Mode.PHONES else Vector3.ZERO
	elif films or m == Mode.PHONES:
		_phone.position = Vector3(0.12, 1.55, 0.32)
	else:
		_phone.position = Vector3(0.3, 1.0, 0.15)


## Multiplayer (Minister Vex's Crowd Surge): run to a point for a few seconds,
## then walk back.
func surge(point: Vector3, seconds: float) -> void:
	_surge_to = point
	_surge_left = seconds


## New remarks for this part of the story, from the first.
func set_barks(lines: Array) -> void:
	barks.assign(lines)
	_bark = 0


## The next remark, in order.
func bark() -> String:
	if barks.is_empty():
		return ""
	var line := barks[_bark % barks.size()]
	_bark += 1
	return line


func _process(delta: float) -> void:
	_t += delta
	_visual.rotation.y = wrapf(lerp_angle(_visual.rotation.y, _facing, 1.0 - exp(-10.0 * delta)), -PI, PI)
	if _surge_left > 0.0 or _returning:
		_step_surge(delta)
		return
	var moving := (mode == Mode.CALM or mode == Mode.PANIC) and not films
	if moving and walk_offset.length() > 0.1:
		var speed := panic_speed if mode == Mode.PANIC else calm_speed
		_k += _dir * speed * delta / walk_offset.length()
		if _k > 1.0 or _k < 0.0:
			_k = clampf(_k, 0.0, 1.0)
			_dir = -_dir
		position = _start + walk_offset * _k
		_facing = CharacterModel.four_way_yaw(walk_offset * _dir, _facing)
		if _model:
			_model.set_motion(speed)
			_visual.rotation.x = 0.08 if mode == Mode.PANIC else 0.0
		else:
			var rate := 14.0 if mode == Mode.PANIC else 6.0
			_visual.position.y = absf(sin(_t * rate)) * (0.14 if mode == Mode.PANIC else 0.05)
			_visual.rotation.x = 0.18 if mode == Mode.PANIC else 0.0
	else:
		_visual.position.y = 0.0
		_visual.rotation.x = 0.0
		if _model:
			_model.set_motion(0.0)
		else:
			_visual.rotation.z = sin(_t * 1.5) * 0.04


func _step_surge(delta: float) -> void:
	var target := _start + walk_offset * _k
	var stop := 0.05
	if _surge_left > 0.0:
		_surge_left -= delta
		var parent := get_parent() as Node3D
		target = parent.to_local(_surge_to) if parent else _surge_to
		stop = 1.2
		_returning = _surge_left <= 0.0
	var to := target - position
	to.y = 0.0
	if to.length() > stop:
		position += to.normalized() * minf(panic_speed * delta, to.length() - stop)
		_facing = CharacterModel.four_way_yaw(to, _facing)
		_visual.position.y = absf(sin(_t * 14.0)) * 0.14
		_visual.rotation.x = 0.18
	elif _surge_left <= 0.0:
		_returning = false


func _build() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	if model:
		_model = CharacterModel.new()
		_model.model = model
		_model.eyes = eyes
		_model.eye_top = eye_top
		var group = coat_material.get_shader_parameter("color_group") if coat_material is ShaderMaterial else 0
		_model.color_group = group if group != null else 0
		_visual.add_child(_model)
	else:
		for x in [-0.12, 0.12]:
			_part(_capsule(0.11, 0.8, LEGS), Vector3(x, 0.4, 0))
		_part(_capsule(0.29, 1.0, coat_material), Vector3(0, 1.05, 0))
		_part(_sphere(0.21, SKIN), Vector3(0, 1.66, 0))
		_part(_sphere(0.22, HAIR), Vector3(0, 1.74, -0.04)).scale = Vector3(1, 0.6, 1)
	var phone_mesh := BoxMesh.new()
	phone_mesh.size = Vector3(0.12, 0.22, 0.03)
	phone_mesh.material = PHONE
	_hand = _model.make_hand_socket(phone_in_left_hand) if _model else null
	if _hand:
		_phone = MeshInstance3D.new()
		_phone.mesh = phone_mesh
		_hand.add_child(_phone)
	else:
		_phone = _part(phone_mesh, Vector3.ZERO)
	var area := Area3D.new()
	area.collision_layer = LAYER_INTERACT
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta("npc", self)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45
	capsule.height = 2.0
	shape.shape = capsule
	shape.position.y = 1.0
	area.add_child(shape)
	add_child(area)


func _part(mesh: Mesh, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	_visual.add_child(mi)
	return mi


func _capsule(radius: float, height: float, mat: Material) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	m.material = mat
	return m


func _sphere(radius: float, mat: Material) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.material = mat
	return m
