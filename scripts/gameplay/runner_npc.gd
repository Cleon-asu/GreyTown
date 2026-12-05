class_name RunnerNpc
extends Node3D
## The woman who panics at the fake alert. She stands in the square looking at her phone,
## then bolts along `waypoints` toward the sea. Part-way she drops the phone (`dropped`),
## and she ends at the quay edge, frozen with fear. Visual only: no collision.

signal dropped(hand_position: Vector3)
signal arrived

enum State { WAITING, RUNNING, AT_EDGE }

## World positions: the first is where she stands, the last is the water's edge.
@export var waypoints: Array[Vector3] = []
@export var run_speed := 5.0
## Distance along the path at which the phone slips from her hand.
@export var drop_distance := 4.2

var state := State.WAITING

var _next := 1
var _travelled := 0.0
var _dropped := false
var _t := 0.0

@onready var visual: Node3D = $Visual
@onready var leg_l: Node3D = $Visual/LegL
@onready var leg_r: Node3D = $Visual/LegR
@onready var arm_l: Node3D = $Visual/ArmL
@onready var arm_r: Node3D = $Visual/ArmR
@onready var hand_phone: Node3D = $Visual/ArmR/HandPhone


func _ready() -> void:
	if waypoints.size() > 0:
		global_position = waypoints[0]
	hand_phone.visible = true
	_face(Vector3(0.0, 0.0, 1.0), 1.0)


func start() -> void:
	if state != State.WAITING or waypoints.size() < 2:
		return
	global_position = waypoints[0]
	_next = 1
	state = State.RUNNING


func _process(delta: float) -> void:
	_t += delta
	match state:
		State.WAITING:
			_stare_at_phone()
		State.RUNNING:
			_run(delta)
		State.AT_EDGE:
			_shake()


func _run(delta: float) -> void:
	var target := waypoints[_next]
	var to := target - global_position
	to.y = 0.0
	var step := run_speed * delta
	if to.length() <= step:
		_travelled += to.length()
		global_position.x = target.x
		global_position.z = target.z
		_next += 1
		if _next >= waypoints.size():
			state = State.AT_EDGE
			_face(Vector3(0.4, 0.0, 1.0), 1.0)
			arrived.emit()
			return
	else:
		global_position += to.normalized() * step
		_travelled += step
		_face(to, 1.0 - exp(-14.0 * delta))
	if not _dropped and _travelled >= drop_distance:
		_dropped = true
		hand_phone.visible = false
		dropped.emit(hand_phone.global_position)
	var swing := sin(_t * 19.0)
	leg_l.rotation.x = swing * 0.95
	leg_r.rotation.x = -swing * 0.95
	# arms thrown up in panic; the right one still clutches the phone until it drops
	arm_l.rotation.x = -2.3 + sin(_t * 19.0 + 1.0) * 0.35
	arm_r.rotation.x = (-1.5 if not _dropped else -2.3) + sin(_t * 19.0 + 2.5) * 0.35
	visual.rotation.x = 0.2
	visual.position.y = absf(swing) * 0.1


func _stare_at_phone() -> void:
	leg_l.rotation.x = 0.0
	leg_r.rotation.x = 0.0
	arm_l.rotation.x = 0.0
	arm_r.rotation.x = -1.3
	visual.rotation.x = 0.0
	visual.position.y = 0.0
	visual.rotation.z = sin(_t * 18.0) * 0.015  # trembling


func _shake() -> void:
	leg_l.rotation.x = 0.0
	leg_r.rotation.x = 0.0
	arm_l.rotation.x = -2.5 + sin(_t * 9.0) * 0.2
	arm_r.rotation.x = -2.5 + sin(_t * 9.0 + 1.5) * 0.2
	visual.rotation.x = 0.0
	visual.position.y = 0.0
	visual.rotation.z = sin(_t * 24.0) * 0.05


func _face(dir: Vector3, k: float) -> void:
	if dir.length_squared() < 0.0001:
		return
	visual.rotation.y = lerp_angle(visual.rotation.y, atan2(dir.x, dir.z), k)
