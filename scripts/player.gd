extends CharacterBody3D
## Walks on the ground plane of the 2.5D diorama. Input is camera-relative, so
## "up" always means up the screen, whatever the isometric camera yaw is.
## PC: WASD / arrows / gamepad stick. Mobile: the on-screen VirtualJoystick.

@export var speed := 4.5
@export var acceleration := 26.0
@export var turn_speed := 14.0
@export var gravity := 24.0

var _visual: Node3D
var _legs: Array[Node3D] = []
var _body: Node3D
var _phase := 0.0
var _joystick: Node


func _ready() -> void:
	add_to_group("player") # the event scripts look the player up by this group
	collision_layer = 2 # player
	collision_mask = 1 # world
	floor_snap_length = 0.3
	floor_stop_on_slope = true
	_visual = get_node_or_null("Visual")
	if _visual:
		_body = _visual.get_node_or_null("Body")
		for i in 2:
			var leg := _visual.get_node_or_null("Leg%d" % i) as Node3D
			if leg:
				_legs.append(leg)


func _input_vector() -> Vector2:
	var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	# looked up lazily: the joystick node may be created after the player is ready
	if _joystick == null or not is_instance_valid(_joystick):
		_joystick = get_tree().get_first_node_in_group("virtual_joystick")
	if _joystick and "output" in _joystick:
		var j: Vector2 = _joystick.output
		if j.length_squared() > v.length_squared():
			v = j
	return v


func _ground_direction(input: Vector2) -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector3(input.x, 0.0, input.y)
	var right := cam.global_basis.x
	right.y = 0.0
	right = right.normalized()
	var fwd := -cam.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	return right * input.x + fwd * -input.y


func _physics_process(delta: float) -> void:
	var input := _input_vector()
	var dir := _ground_direction(input)
	var target := dir * speed
	velocity.x = move_toward(velocity.x, target.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target.z, acceleration * delta)
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= gravity * delta
	move_and_slide()
	_animate(dir, delta)


func _animate(dir: Vector3, delta: float) -> void:
	if _visual == null:
		return
	var planar := Vector2(velocity.x, velocity.z)
	var moving := clampf(planar.length() / speed, 0.0, 1.0)
	if dir.length_squared() > 0.0001:
		var yaw := atan2(dir.x, dir.z) # character faces local +Z
		_visual.rotation.y = lerp_angle(_visual.rotation.y, yaw, clampf(turn_speed * delta, 0.0, 1.0))
	_phase += planar.length() * delta * 2.6
	var swing := sin(_phase) * 0.7 * moving
	if _legs.size() == 2:
		_legs[0].rotation.x = swing
		_legs[1].rotation.x = -swing
	if _body:
		_body.position.y = 0.62 + absf(sin(_phase)) * 0.04 * moving
