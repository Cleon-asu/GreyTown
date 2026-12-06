class_name ArmFlail
extends SkeletonModifier3D
## Throws a character's arms up. The run and walk clips never move the arms, so this runs after
## the animation (as a skeleton modifier) and turns the two arm bones in model space: it does not
## matter which way each model's bones point at rest.
##
## Styles: "panic" (arms overhead, flapping out of step with each other, for the running
## crowd) and "chant" (arms straight up, pumping together, for the protest). The model faces +Z;
## its left arm (arm.L) is on +X.

const PANIC_RAISE := deg_to_rad(-135.0)
const PANIC_SWING := deg_to_rad(35.0)
const PANIC_RATE := 9.0
const PANIC_SPLAY := deg_to_rad(38.0)
## How far the splay flaps in and out (the part the camera sees best).
const PANIC_FLAP := deg_to_rad(22.0)
const CHANT_RAISE := deg_to_rad(-165.0)
const CHANT_SWING := deg_to_rad(20.0)
const CHANT_SPLAY := deg_to_rad(14.0)
## How fast the arms go up and down (1 / s).
const RISE_SPEED := 4.0

## The character's model root: its axes are the ones the arms are turned in (+Y up, +Z forward).
## The skeleton can sit turned inside it (the rigs come from Blender, which has Z up).
var model_root: Node3D
var style := &"panic"
## Radians per second of the protest hop; the chant pump follows it.
var chant_rate := 7.0
var amount := 0.0
var _target := 0.0
var _t := randf() * TAU
var _phase := randf() * TAU
var _arm_l := -1
var _arm_r := -1


func _ready() -> void:
	var skeleton := get_skeleton()
	if skeleton:
		_arm_l = skeleton.find_bone("arm.L")
		_arm_r = skeleton.find_bone("arm.R")
	active = false


## Arms up in `new_style` (on) or down (off).
func set_arms(new_style: StringName, on: bool) -> void:
	if on:
		style = new_style
	_target = 1.0 if on else 0.0
	if on:
		active = true


func _process(delta: float) -> void:
	_t += delta
	amount = move_toward(amount, _target, RISE_SPEED * delta)
	if amount <= 0.0 and _target <= 0.0:
		active = false


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or _arm_l < 0 or _arm_r < 0 or amount <= 0.0:
		return
	# The turns below are in the model's axes; the skeleton's own axes may differ.
	var frame := Basis.IDENTITY
	if model_root and model_root.is_inside_tree():
		frame = (model_root.global_transform.affine_inverse() * skeleton.global_transform).basis.orthonormalized()
	for side in 2:
		var bone := _arm_l if side == 0 else _arm_r
		var left := side == 0
		var raise: float
		var splay: float
		if style == &"chant":
			raise = CHANT_RAISE + sin(_t * chant_rate * 0.5 + _phase) * CHANT_SWING
			splay = CHANT_SPLAY
		else:
			var opposite := 0.0 if left else PI
			raise = PANIC_RAISE + sin(_t * PANIC_RATE + _phase + opposite) * PANIC_SWING
			splay = PANIC_SPLAY + sin(_t * PANIC_RATE + _phase + opposite + PI * 0.5) * PANIC_FLAP
		# Left is +X: outward is + about Z for it and - for the right arm.
		var turn := Basis(Vector3.BACK, splay if left else -splay) * Basis(Vector3.RIGHT, raise)
		turn = frame.inverse() * turn * frame
		var parent := skeleton.get_bone_parent(bone)
		var parent_basis := skeleton.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
		var wanted := parent_basis.inverse() * turn * skeleton.get_bone_global_rest(bone).basis
		var q := wanted.orthonormalized().get_rotation_quaternion()
		var current := skeleton.get_bone_pose_rotation(bone)
		skeleton.set_bone_pose_rotation(bone, current.slerp(q, amount))
