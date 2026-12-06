class_name Npc
extends Node3D
## A townsperson. Calm: strolls. Phones: stops to stare at the alert.
## Panic: runs (or keeps filming). Click one for a one-line remark.
## Two ways of moving about, both along the island's navigation mesh so nobody
## walks through a building:
## - wander (`wander_radius` > 0): strolls to random spots near home, with a rest between;
## - route (`follow`): walks a list of points once and says so when it gets there. The
##   crowd director sends the people who arrive behind a building and escape this way.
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
const PAPER := preload("res://art/materials/m_paper.tres")
const WOOD := preload("res://art/materials/m_wood.tres")

@export var coat_material: Material = preload("res://art/materials/m_npc_red.tres")
## How far from where they stand this person strolls (m). 0: stays put.
@export_range(0.0, 12.0, 0.5) var wander_radius := 0.0
## Stands and films instead of running.
@export var films := false
## Holds the phone in the left hand (when the right one is busy in the model's pose).
@export var phone_in_left_hand := false
@export var calm_speed := 0.8
@export var panic_speed := 4.5
## Multiplies the walking and running speed (the crowd director lowers it as the cases are solved).
var speed_scale := 1.0
@export var barks: Array[String] = []
## Rigged character to show. Empty: the grey-box person.
@export var model: PackedScene
## Only the detective and the boss have eyes; townsfolk don't.
@export var eyes := false
## Height of the eye's flat top on the model (see CharacterModel.eye_top), when
## `eyes` is on.
@export_range(0.75, 1.1, 0.001) var eye_top := 0.87

## The walk (route) is over: the person is at its last point.
signal route_finished

const ARRIVE := 0.25

var mode := Mode.CALM
## False: no strolling about at random (the crowd director sends them somewhere instead).
var wander_enabled := true
## Sailed away on a boat for a while: out of the world until it comes back.
var away := false
## Where a wanderer lives (world).
var _home := Vector3.ZERO
var home: Vector3:
	get:
		return _home
## The points still to walk (world), and whether they came from `follow` (not a wander).
var _route := PackedVector3Array()
var _route_i := 0
var _on_route := false
## Rest before the next walk (s) and, on a route in phones mode, walking time until the next stop.
var _rest := 0.0
var _stop_in := 0.0
## This person's own pace (0.85 to 1.15 of the usual).
var _pace := 1.0
## Protesting at the tower: faces it, hops to a chant and holds up a placard.
var _protesting := false
var _chant_rate := 7.0
var _chant_phase := 0.0
var _sign: Node3D
var _t := 0.0
var _bark := 0
var _visual: Node3D
var _phone: MeshInstance3D
## The model's right hand, where the phone is held (null for the grey box).
var _hand: Node3D
var _surge_to := Vector3.ZERO
var _surge_left := 0.0
var _model: CharacterModel
## The facing the body turns to (one of four, see CharacterModel.four_way_yaw).
var _facing := 0.0


func _ready() -> void:
	_home = global_position
	_pace = randf_range(0.85, 1.15)
	_rest = randf_range(0.0, 3.0)
	_t = randf() * TAU
	_build()
	set_mode(Mode.CALM)


func set_mode(m: Mode) -> void:
	mode = m
	_phone.visible = m != Mode.CALM or films or _protesting
	if _hand:
		# In the hand: tipped up to read while staring or filming, upright while running.
		_phone.rotation_degrees = Vector3(-60, 0, 0) if films or _protesting or m == Mode.PHONES else Vector3.ZERO
	elif films or _protesting or m == Mode.PHONES:
		_phone.position = Vector3(0.12, 1.55, 0.32)
	else:
		_phone.position = Vector3(0.3, 1.0, 0.15)


## Walks these points (world) in order, once, then emits route_finished.
func follow(points: PackedVector3Array) -> void:
	_route = points
	_route_i = 0
	_on_route = true
	_rest = 0.0
	_stop_in = randf_range(2.5, 5.0)


## Joins the protest: stops where they are, turns to `face` (a direction), chants and holds up
## a placard until stop_protest().
func protest(face: Vector3) -> void:
	_on_route = false
	_route = PackedVector3Array()
	_route_i = 0
	_surge_left = 0.0
	_protesting = true
	_chant_rate = randf_range(5.5, 8.0)
	_chant_phase = randf() * TAU
	_facing = CharacterModel.four_way_yaw(face, _facing)
	if _sign == null:
		_sign = _make_sign()
		_visual.add_child(_sign)
	_sign.visible = true
	set_mode(mode)


func stop_protest() -> void:
	_protesting = false
	if _model:
		_model.set_arms(&"chant", false)
	if _sign:
		_sign.visible = false
	_rest = randf_range(0.5, 2.0)
	set_mode(mode)


func is_protesting() -> bool:
	return _protesting


## A stick with a paper board, held over the head.
func _make_sign() -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(0.0, 1.9, 0.12)
	var stick := MeshInstance3D.new()
	var stick_mesh := BoxMesh.new()
	stick_mesh.size = Vector3(0.04, 0.9, 0.04)
	stick_mesh.material = WOOD
	stick.mesh = stick_mesh
	stick.position.y = 0.2
	root.add_child(stick)
	var board := MeshInstance3D.new()
	var board_mesh := BoxMesh.new()
	board_mesh.size = Vector3(0.75, 0.5, 0.035)
	board_mesh.material = PAPER
	board.mesh = board_mesh
	board.position.y = 0.78
	root.add_child(board)
	return root


## Stands still for good (aboard a boat): idles and stops thinking.
func settle() -> void:
	_surge_left = 0.0
	_on_route = false
	_route = PackedVector3Array()
	if _model:
		_model.set_motion(0.0)
		_model.set_arms(&"panic", false)
	_visual.position.y = 0.0
	_visual.rotation.x = 0.0
	set_process(false)


## Sails off: hidden, out of reach of clicks, and not thinking, until return_to().
func go_away() -> void:
	settle()
	away = true
	visible = false
	global_position = Vector3(0.0, -60.0, 0.0)


## Back from the boats at `pos` (world).
func return_to(pos: Vector3) -> void:
	away = false
	global_position = pos
	visible = true
	scale = Vector3.ONE
	_visual.position.y = 0.0
	_rest = 0.0
	set_process(true)


## Gives up the route being walked (the person was going somewhere that no longer applies).
func cancel_route() -> void:
	_on_route = false
	_route = PackedVector3Array()
	_route_i = 0
	_rest = randf_range(0.2, 1.0)


## True while a route is being walked.
func is_on_route() -> bool:
	return _on_route


## Multiplayer (Minister Vex's Crowd Surge): run to a point for a few seconds,
## then go back to what they were doing.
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
	if _protesting:
		_visual.position.y = maxf(0.0, sin(_t * _chant_rate + _chant_phase)) * 0.16
		_visual.rotation.x = 0.0
		if _sign:
			_sign.rotation.z = sin(_t * _chant_rate * 0.5 + _chant_phase) * 0.14
		if _model:
			_model.set_motion(0.0)
			_model.set_arms(&"chant", true, _chant_rate)
		return
	if _surge_left > 0.0:
		_step_surge(delta)
		if _model:
			_model.set_arms(&"panic", true)
		return
	var speed := 0.0
	if not films or _on_route:
		speed = _step_walk(delta)
	if _model:
		# Running in panic: arms thrown up and flapping. Anything else: arms down.
		_model.set_arms(&"panic", speed > 0.0 and mode == Mode.PANIC)
	if speed > 0.0:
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


## Walks one frame along the route (or a wander). Returns the speed walked, 0 if standing.
func _step_walk(delta: float) -> float:
	if _rest > 0.0:
		_rest -= delta
		return 0.0
	# Strollers stand and stare in phones mode; a route goes on (with stops).
	if mode == Mode.PHONES and not _on_route:
		return 0.0
	if _route_i >= _route.size():
		if _on_route:
			_on_route = false
			route_finished.emit()
			return 0.0
		if wander_radius > 0.5 and wander_enabled and not _pick_wander():
			_rest = 0.5   # nowhere to go yet (or boxed in): try again shortly
		return 0.0
	var speed := (panic_speed if mode == Mode.PANIC else calm_speed) * _pace * speed_scale
	if mode == Mode.PHONES and _on_route:
		_stop_in -= delta
		if _stop_in <= 0.0:
			_stop_in = randf_range(3.0, 6.0)
			_rest = randf_range(1.5, 3.0)
			return 0.0
	var target := _route[_route_i]
	var to := target - global_position
	to.y = 0.0
	var step := speed * delta
	if to.length() <= maxf(step, ARRIVE):
		global_position = target
		_route_i += 1
		if _route_i >= _route.size() and not _on_route:
			_rest = randf_range(1.0, 4.0)   # arrived: a rest before the next stroll
		return speed
	global_position += to.normalized() * step
	global_position.y = lerpf(global_position.y, target.y, minf(1.0, 8.0 * delta))
	_facing = CharacterModel.four_way_yaw(to, _facing)
	return speed


## Chooses a random reachable spot near home and the way to it.
func _pick_wander() -> bool:
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return false   # the navigation mesh is not baked yet
	for i in 8:
		var angle := randf() * TAU
		var want := _home + Vector3(cos(angle), 0.0, sin(angle)) * wander_radius * sqrt(randf())
		var goal := NavigationServer3D.map_get_closest_point(map, want)
		if goal.distance_to(want) > 0.8:
			continue   # inside a building or a hedge
		var path := NavigationServer3D.map_get_path(map, global_position, goal, true)
		if path.size() >= 2 and path[path.size() - 1].distance_to(goal) < 0.5:
			_route = path
			_route_i = 1
			return true
	return false


func _step_surge(delta: float) -> void:
	_surge_left -= delta
	var to := _surge_to - global_position
	to.y = 0.0
	if to.length() > 1.2:
		global_position += to.normalized() * minf(panic_speed * delta, to.length() - 1.2)
		_facing = CharacterModel.four_way_yaw(to, _facing)
		_visual.position.y = absf(sin(_t * 14.0)) * 0.14
		_visual.rotation.x = 0.18
	if _surge_left <= 0.0 and not _on_route:
		# Back to strolling from wherever the surge left them.
		_route = PackedVector3Array()
		_route_i = 0
		_rest = randf_range(0.5, 2.0)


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
	# Like the character, the phone casts no shadow (a lone floating phone shadow looks wrong).
	_phone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
