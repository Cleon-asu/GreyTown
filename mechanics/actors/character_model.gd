@tool
class_name CharacterModel
extends Node3D
## Shows a rigged character exported from Blender (res://models/characters/*.glb)
## and drives it: idle / walk / run blend by speed. Adds a still 3D eye on the face.
##
## The .glb holds one skeleton (root, hips, spine, head, thighs, shins) and three
## looping clips: "idle", "walk", "run". Arms and the upper body never animate.
## Every imported material is swapped for a greyable toon material so the character
## greys and regains color with the town. The eye plate from Blender is painted skin
## and replaced by one 3D eye (see the Eyes group), which takes light and shadow.

const GREYABLE := preload("res://art/shaders/greyable.gdshader")
const CHARACTER_TOON := preload("res://art/shaders/character_toon.gdshader")
const BLOB_SHADER := preload("res://art/shaders/blob_shadow.gdshader")

## Colors painted in Blender, by material name (sRGB).
const COLORS := {
	"MW_det_coat": Color(0.337, 0.369, 0.420),
	"MW_det_hat": Color(0.110, 0.114, 0.133),
	"MW_det_skin": Color(0.949, 0.769, 0.706),
	"MW_black": Color(0.094, 0.098, 0.114),
	"MW_shirt": Color(0.965, 0.953, 0.926),
	"MW_det_suit": Color(0.141, 0.149, 0.177),
	"MW_det_eye_white": Color(0.97, 0.96, 0.93),
	"MW_det_eye_ink": Color(0.06, 0.06, 0.07),
	"MW_det_hair": Color(0.188, 0.149, 0.133),
	"MW_lady_tights": Color(0.228, 0.228, 0.267),
	"MW_lady_dress": Color(0.698, 0.310, 0.839),
	"MW_lady_belt": Color(0.369, 0.141, 0.439),
	"MW_lady_bag": Color(0.118, 0.526, 0.902),
	"MW_lady_bagdark": Color(0.082, 0.373, 0.659),
	"MW_lady_hair": Color(0.788, 0.698, 0.494),
	"MW_pants": Color(0.290, 0.318, 0.377),
	"MW_loafer": Color(0.290, 0.200, 0.141),
	"MW_bomber": Color(0.741, 0.702, 0.604),
	"MW_bomber_rib": Color(0.549, 0.518, 0.439),
	"MW_accent_blue": Color8(0, 117, 200),
}
## Materials that follow `neutral_group` (skin, shirts, shoes, trousers).
const NEUTRAL := ["MW_det_skin", "MW_black", "MW_shirt", "MW_det_hat", "MW_det_suit",
		"MW_lady_tights", "MW_pants", "MW_loafer"]
const NEUTRAL_HINTS := ["skin", "hair", "black", "white", "charcoal", "grey", "gray",
		"shirt", "pants", "trouser", "shoe", "sneaker", "sock", "stocking", "tights"]
## Materials whose colour group the hue rule (see _group_for) gets wrong: name -> group.
const GROUP_OVERRIDES := {}
const EYE_MATERIAL := "MW_det_eye"
const EYE_WHITE := Color(0.97, 0.96, 0.93)
const EYE_INK := Color(0.06, 0.06, 0.07)

## Ground speed (Blender metres per second) at which each clip looks natural.
const WALK_SPEED := 0.62
const RUN_SPEED := 1.5

@export var model: PackedScene
## The models are about 1 m tall in Blender; the island is built for ~2 m people.
@export var model_scale := 1.9
## ColorFX group for the outfit (0 neutral, 1 blue, 2 yellow, 3 green, 4 red, 5 always).
@export var color_group := 0
@export var neutral_group := 0
## The new cast uses the shared blue-shadow character shader. The detective keeps
## the established Grey Town material until its own art pass is requested.
@export var use_character_toon := true

@export_group("Shadow")
## Characters cast no real shadow; a soft round one is drawn on the ground under
## their feet instead, always straight down whatever the light does.
@export var blob_shadow := true:
	set(v):
		blob_shadow = v
		_update_blob()
## Radius on the ground, in metres.
@export_range(0.1, 1.5, 0.01) var blob_radius := 0.42:
	set(v):
		blob_radius = v
		_update_blob()
## How much it darkens the ground (0.2 = the ground keeps 80% of its light).
@export_range(0.0, 1.0, 0.01) var blob_opacity := 0.2:
	set(v):
		blob_opacity = v
		_update_blob()
## Soft rim, as a fraction of the radius (0 = hard edge).
@export_range(0.0, 1.0, 0.01) var blob_softness := 0.12:
	set(v):
		blob_softness = v
		_update_blob()

@export_group("Eyes")
## Two eyes, mirrored left/right: each is a white half-disc (flat side up) with a
## black half-disc pupil hanging from its top edge. It is wrapped around the
## character's vertical centre line, so `eye_angle` swings it around the head and
## `eye_distance` sets how far out from the centre it sits. The other eye is the
## mirror image (at -eye_angle). Lit like the rest of the head; it never moves.
## Sizes are in Blender metres (the model is about 1 m tall before scaling).
## This script runs in the editor: open spy.tscn, select Visual/Model and change
## these values; the eye updates in the viewport.
## Off: no eyes at all (only the detective and the boss have them).
@export var eyes := true:
	set(v):
		eyes = v
		_rebuild_eyes()
## Turns the eye around the character's centre (0 = straight ahead, + = to its left).
## The mirrored eye turns the other way.
@export_range(-180.0, 180.0, 0.5, "degrees") var eye_angle := 0.0:
	set(v):
		eye_angle = v
		_rebuild_eyes()
## Adds the mirror-image eye on the other side of the face.
@export var eye_mirror := true:
	set(v):
		eye_mirror = v
		_rebuild_eyes()
## Height of the eye's flat top.
@export_range(0.7, 1.1, 0.001) var eye_top := 0.842:
	set(v):
		eye_top = v
		_rebuild_eyes()
## Distance from the centre line to the front of the white.
@export_range(0.03, 0.3, 0.001) var eye_distance := 0.125:
	set(v):
		eye_distance = v
		_rebuild_eyes()
## How deep the white is (it reaches back this far towards the centre).
@export_range(0.001, 0.1, 0.001) var eye_thickness := 0.04:
	set(v):
		eye_thickness = v
		_rebuild_eyes()
## Half the width of the white, measured along its curve.
@export_range(0.01, 0.1, 0.001) var eye_width := 0.048:
	set(v):
		eye_width = v
		_rebuild_eyes()
## Height of the white relative to its half-width (1 = a true half-disc).
@export_range(0.3, 2.0, 0.01) var eye_squash := 1.15:
	set(v):
		eye_squash = v
		_rebuild_eyes()
## Pupil width as a fraction of the white's width.
@export_range(0.1, 0.9, 0.01) var pupil_size := 0.38:
	set(v):
		pupil_size = v
		_rebuild_eyes()
## Tilts the eye in its own plane (+ raises its left end, as seen by the viewer).
@export_range(-90.0, 90.0, 0.5, "degrees") var eye_roll := 0.0:
	set(v):
		eye_roll = v
		_rebuild_eyes()
## Leans the eye back to face upwards (+) or forwards to face downwards (-).
## Facing up helps the eye show from the game's high camera.
@export_range(-60.0, 60.0, 0.5, "degrees") var eye_lean := 0.0:
	set(v):
		eye_lean = v
		_rebuild_eyes()
## How far the pupil stands off the white.
@export_range(0.0, 0.01, 0.0005) var pupil_depth := 0.002:
	set(v):
		pupil_depth = v
		_rebuild_eyes()
## In the game, an eye is hidden once it points this far away from the camera
## (degrees, on the ground plane), so it never pokes out past the back of the
## head when the character faces away. Always shown in the editor.
@export_range(45.0, 180.0, 1.0, "degrees") var eye_hide_angle := 80.0

## Where the right hand is (the left is mirrored), in model units at rest: below the arm bone's root for
## models with arms (their arms are about this long), or this point on the spine.
const HAND_BELOW_ARM := Vector3(-0.03, -0.33, 0.04)
const HAND_ON_SPINE := Vector3(-0.115, 0.40, 0.02)

## Materials are shared by every character built from the same model colours: the wave
## is worked out per pixel from the world position, so one material serves all of them,
## and people who come and go do not pile up in ColorFX.
static var _material_cache := {}

var animation_player: AnimationPlayer

var _instance: Node3D
var _clip := ""
var _eyes: Node3D
var _eye_nodes: Array[Node3D] = []
var _blob: MeshInstance3D
## Throws the arms up (null for a rig without arm bones, or in the editor).
var _arms: ArmFlail


func _ready() -> void:
	if model == null:
		return
	_instance = model.instantiate() as Node3D
	_instance.scale = Vector3.ONE * model_scale
	add_child(_instance)
	animation_player = _find_animation_player(_instance)
	if animation_player:
		for clip in ["idle", "walk", "run"]:
			if animation_player.has_animation(clip):
				animation_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_swap_materials(_instance)
	_add_eyes()
	_add_arm_flail()
	_no_cast_shadows(_instance)
	_update_blob()
	if Engine.is_editor_hint():
		return   # only shown for adjusting the eye; nothing animates in the editor
	set_motion(0.0)


func _process(_delta: float) -> void:
	if _eye_nodes.is_empty() or Engine.is_editor_hint():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var limit := cos(deg_to_rad(eye_hide_angle))
	var a := deg_to_rad(eye_angle)
	for eye in _eye_nodes:
		# The direction the eye looks (the middle of its front), in the world.
		var look := eye.global_basis * Vector3(sin(a), 0.0, cos(a))
		var to_cam := cam.global_basis.z   # orthographic: every view ray is parallel
		if cam.projection == Camera3D.PROJECTION_PERSPECTIVE:
			to_cam = cam.global_position - eye.global_position
		look.y = 0.0
		to_cam.y = 0.0
		if look.length_squared() < 1e-8 or to_cam.length_squared() < 1e-8:
			continue
		eye.visible = look.normalized().dot(to_cam.normalized()) > limit


## Arms up in `style` ("panic" or "chant") or down. Does nothing for a rig without arm bones.
func set_arms(style: StringName, on: bool, chant_rate := 7.0) -> void:
	if _arms == null:
		return
	_arms.chant_rate = chant_rate
	_arms.set_arms(style, on)


func _add_arm_flail() -> void:
	if Engine.is_editor_hint():
		return
	var skeleton := _find_skeleton(_instance)
	if skeleton == null or skeleton.find_bone("arm.L") < 0 or skeleton.find_bone("arm.R") < 0:
		return
	_arms = ArmFlail.new()
	_arms.name = "ArmFlail"
	_arms.model_root = _instance
	skeleton.add_child(_arms)


## Picks idle, walk or run for this ground speed (metres per second) and
## plays it at a rate that keeps the feet from sliding.
func set_motion(speed: float) -> void:
	if animation_player == null:
		return
	var walk_v := WALK_SPEED * model_scale
	var run_v := RUN_SPEED * model_scale
	var clip := "idle"
	var rate := 1.0
	if speed > 0.05:
		if speed < (walk_v + run_v) * 0.6:
			clip = "walk"
			rate = clampf(speed / walk_v, 0.5, 2.2)
		else:
			clip = "run"
			rate = clampf(speed / run_v, 0.6, 2.0)
	if clip != _clip and animation_player.has_animation(clip):
		animation_player.play(clip, 0.2)
		_clip = clip
	animation_player.speed_scale = rate


func _swap_materials(root: Node) -> void:
	var cache := {}
	for mi in _mesh_instances(root):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var mat_name := src.resource_name if src else ""
			if not cache.has(mat_name):
				# The old eye plate is painted skin: the 3D eyes sit on top of it.
				cache[mat_name] = _greyable("MW_det_skin", src) if mat_name == EYE_MATERIAL else _greyable(mat_name, src)
			mi.set_surface_override_material(i, cache[mat_name])


func _greyable(mat_name: String, src: Material) -> ShaderMaterial:
	var color := Color(0.8, 0.8, 0.8)
	if src is BaseMaterial3D:
		color = (src as BaseMaterial3D).albedo_color
	# Preserve the detective's established overrides. The delivered cast reads its
	# base colours from glTF, with the shared accent pinned to the requested RGB.
	if not use_character_toon and COLORS.has(mat_name):
		color = COLORS[mat_name]
	elif use_character_toon and mat_name == "MW_accent_blue":
		color = Color8(0, 117, 200)
	# The old detective keeps its colour-group setup. The delivered cast keeps its
	# Blender colours, but each colour comes back with the matching colour of the town.
	var group := _group_for(color, mat_name) if use_character_toon \
			else (neutral_group if _is_neutral(mat_name) else color_group)
	return _shared_material(color, group)


## One material per (shader, colour, group), made the first time it is asked for.
func _shared_material(color: Color, group: int) -> ShaderMaterial:
	var key := "%s|%s|%d" % [use_character_toon, color.to_html(false), group]
	if _material_cache.has(key):
		return _material_cache[key]
	var m := ShaderMaterial.new()
	m.shader = CHARACTER_TOON if use_character_toon else GREYABLE
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("color_group", group)
	_register(m)
	_material_cache[key] = m
	return m


## Which colour of the town a painted colour belongs to (0 neutral, 1 blue, 2 yellow,
## 3 green, 4 red). Pale, grey and dark colours (skin, shirts, trousers, black hair) are
## neutral: they come back as the town fills with colour. The rest go by hue, and
## pink and orange count with the nearest of the four.
func _group_for(color: Color, mat_name: String) -> int:
	if GROUP_OVERRIDES.has(mat_name):
		return GROUP_OVERRIDES[mat_name]
	if color.s < 0.3 or color.v < 0.3:
		return 0
	var hue := color.h * 360.0
	if hue >= 330.0 or hue < 30.0:
		return 4
	if hue < 70.0:
		return 2
	if hue < 170.0:
		return 3
	if hue < 300.0:
		return 1
	return 4


func _is_neutral(mat_name: String) -> bool:
	if mat_name in NEUTRAL:
		return true
	var lower := mat_name.to_lower()
	for hint in NEUTRAL_HINTS:
		if lower.contains(hint):
			return true
	return false


## The body never casts a real shadow (the blob stands in for it). It still
## receives shadows, so it darkens when it walks under a building's shadow.
func _no_cast_shadows(root: Node) -> void:
	for mi in _mesh_instances(root):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Builds or updates the round ground shadow under the feet.
func _update_blob() -> void:
	if not is_inside_tree():
		return
	if not blob_shadow:
		if _blob:
			_blob.queue_free()
			_blob = null
		return
	if _blob == null:
		_blob = MeshInstance3D.new()
		_blob.name = "BlobShadow"
		_blob.mesh = PlaneMesh.new()
		_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = BLOB_SHADER
		_blob.material_override = mat
		# Just above the ground, so it never flickers against it.
		_blob.position.y = 0.02
		add_child(_blob)
	(_blob.mesh as PlaneMesh).size = Vector2.ONE * blob_radius * 2.0
	var m := _blob.material_override as ShaderMaterial
	m.set_shader_parameter("opacity", blob_opacity)
	m.set_shader_parameter("softness", blob_softness)


func _rebuild_eyes() -> void:
	if _instance == null:
		return   # not built yet; _ready adds the eye
	if _eyes:
		_eyes.free()
		_eyes = null
	_eye_nodes.clear()
	_add_eyes()


func _add_eyes() -> void:
	if not eyes:
		return
	var skeleton := _find_skeleton(_instance)
	if skeleton == null or skeleton.find_bone("head") < 0:
		return
	var attach := BoneAttachment3D.new()
	_eyes = attach
	attach.name = "Eyes"
	attach.bone_name = "head"
	skeleton.add_child(attach)
	# Built in model space at rest, then expressed in the head bone's space.
	var to_head := skeleton.get_bone_global_rest(skeleton.find_bone("head")).affine_inverse()
	var rx := eye_width
	var r := eye_distance
	var pr := rx * pupil_size
	var white := _half_disc(rx, rx * eye_squash, r - eye_thickness, r)
	var pupil := _half_disc(pr, pr * eye_squash, r - 0.001, r + pupil_depth)
	var white_mat := _flat(EYE_WHITE)
	var ink_mat := _flat(EYE_INK)
	# At angle 0 the mirror would sit exactly on the first eye, so it is skipped.
	var mirror := eye_mirror and absf(eye_angle) > 0.01
	for side in ([1.0, -1.0] if mirror else [1.0]):
		var eye := Node3D.new()
		eye.name = "Eye" if side > 0.0 else "EyeMirror"
		# The mirror eye is the same mesh flipped across the centre plane (x = 0).
		eye.transform = to_head * Transform3D(Basis.from_scale(Vector3(side, 1.0, 1.0)), Vector3.ZERO)
		attach.add_child(eye)
		_eye_nodes.append(eye)
		_eye_part(eye, white, white_mat)
		_eye_part(eye, pupil, ink_mat)


func _eye_part(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	# Too thin to cast a useful shadow (it would only add acne); still receives one.
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## A lower half-ellipse (flat side up, top edge at `eye_top`) wrapped around the
## vertical centre line: its front lies `front` from the line, its walls reach
## back to `back`, and it is centred on `eye_angle`. `rx` is measured along the
## front curve, so the width stays the same at any distance. `eye_roll` and
## `eye_lean` turn it about the middle of the white, so the pupil turns with it.
func _half_disc(rx: float, ry: float, back: float, front: float) -> ArrayMesh:
	var segments := 32
	var rings := 6
	var heading := deg_to_rad(eye_angle)
	var roll := deg_to_rad(eye_roll)
	var lean := tan(deg_to_rad(eye_lean))
	# Pivot: the middle of the white (the same for the white and the pupil).
	var pivot_y := eye_top - eye_width * eye_squash * 0.5
	var top := eye_top - pivot_y   # the flat top, relative to the pivot
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# (s, y): position on the eye (s along its width, y up from the pivot), then
	# rolled, leaned and wrapped around the centre line at `radius`.
	var place := func(s: float, y: float, radius: float) -> Vector3:
		var rs := s * cos(roll) + y * sin(roll)
		var ry2 := -s * sin(roll) + y * cos(roll)
		var r := radius - ry2 * lean
		var t := heading + rs / front
		return Vector3(sin(t) * r, pivot_y + ry2, cos(t) * r)
	var pt := func(u: float, a: float, radius: float) -> Vector3:
		return place.call(cos(a) * rx * u, top + sin(a) * ry * u, radius)
	# Front: rings of a fan from the middle of the flat top (angles PI..TAU), smooth.
	st.set_smooth_group(0)
	for ring in rings:
		var u0 := float(ring) / rings
		var u1 := float(ring + 1) / rings
		for i in segments:
			var a0 := PI + PI * i / segments
			var a1 := PI + PI * (i + 1) / segments
			var p00: Vector3 = pt.call(u0, a0, front)
			var p01: Vector3 = pt.call(u0, a1, front)
			var p10: Vector3 = pt.call(u1, a0, front)
			var p11: Vector3 = pt.call(u1, a1, front)
			for v in [p00, p11, p10, p00, p01, p11]:
				st.add_vertex(v)
	# Walls: flat-shaded.
	st.set_smooth_group(-1)
	for i in segments:
		var a0 := PI + PI * i / segments
		var a1 := PI + PI * (i + 1) / segments
		var f0: Vector3 = pt.call(1.0, a0, front)
		var f1: Vector3 = pt.call(1.0, a1, front)
		var b0: Vector3 = pt.call(1.0, a0, back)
		var b1: Vector3 = pt.call(1.0, a1, back)
		for v in [f0, b1, f1, f0, b0, b1]:
			st.add_vertex(v)
	for i in segments:
		var s0 := lerpf(-rx, rx, float(i) / segments)
		var s1 := lerpf(-rx, rx, float(i + 1) / segments)
		var f0: Vector3 = place.call(s0, top, front)
		var f1: Vector3 = place.call(s1, top, front)
		var b0: Vector3 = place.call(s0, top, back)
		var b1: Vector3 = place.call(s1, top, back)
		for v in [f0, b1, b0, f0, f1, b1]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## Walking characters face only four directions, the screen's diagonals, so the
## body is always seen three-quarter on: yaw 0 is lower left, 90 lower right, 180
## upper right and -90 upper left (the camera looks from +X +Z, so straight down
## the screen, towards the camera, is yaw 45 degrees). The eyes are only ever seen
## from these four angles.
const FACING_OFFSET := 0.0

## Returns the yaw (radians) to face for moving along `dir`. `current` is the
## facing returned last time: near a boundary between two facings it is kept, so
## a path along that boundary doesn't flicker between them.
static func four_way_yaw(dir: Vector3, current: float, hysteresis_degrees := 12.0) -> float:
	var quarter := PI * 0.5
	var want := atan2(dir.x, dir.z)
	if absf(angle_difference(current, want)) < quarter * 0.5 + deg_to_rad(hysteresis_degrees):
		return snap_yaw(current)
	# Straight along a boundary (one WASD key, e.g. W after facing lower left):
	# of the two facings either side, take the one the body turns to the least.
	if absf(fposmod(want - FACING_OFFSET, quarter) - quarter * 0.5) < deg_to_rad(1.0):
		var before := floorf((want - FACING_OFFSET) / quarter) * quarter + FACING_OFFSET
		var after := before + quarter
		var nearer := before if absf(angle_difference(current, before)) <= absf(angle_difference(current, after)) else after
		return snap_yaw(nearer)
	return snap_yaw(want)


## The nearest of the four facings to `yaw` (radians).
static func snap_yaw(yaw: float) -> float:
	var quarter := PI * 0.5
	return wrapf(roundf((yaw - FACING_OFFSET) / quarter) * quarter + FACING_OFFSET, -PI, PI)


func _flat(color: Color) -> ShaderMaterial:
	return _shared_material(color, 0 if use_character_toon else neutral_group)


## A point in the right (or left) hand that follows the animation, for something
## held (the crowd's phones). Unscaled (world sized) and facing the way the body
## faces. Null without a skeleton (the editor, or a model that failed to load).
func make_hand_socket(left := false) -> Node3D:
	if _instance == null:
		return null
	var skeleton := _find_skeleton(_instance)
	if skeleton == null:
		return null
	# Models with an arm bone (the newer cast) hold it at the arm's tip; the
	# armless ones (lady, boss, detective) have their hands fixed to the spine.
	# The right hand is on -X; the left one is its mirror image.
	var side := Vector3(-1.0 if left else 1.0, 1.0, 1.0)
	var bone := "arm.L" if left else "arm.R"
	var hand := HAND_BELOW_ARM * side
	var arm := skeleton.find_bone(bone)
	if arm >= 0:
		hand += skeleton.get_bone_global_rest(arm).origin
	else:
		bone = "spine"
		hand = HAND_ON_SPINE * side
	var index := skeleton.find_bone(bone)
	if index < 0:
		return null
	var attach := BoneAttachment3D.new()
	attach.name = "Hand"
	attach.bone_name = bone
	skeleton.add_child(attach)
	var socket := Node3D.new()
	# Placed in model space at rest, then expressed in the bone's space; the model's
	# own scale is undone so what hangs here keeps its size.
	socket.transform = skeleton.get_bone_global_rest(index).affine_inverse() \
		* Transform3D(Basis.from_scale(Vector3.ONE / model_scale), hand)
	attach.add_child(socket)
	return socket


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found:
			return found
	return null


func _register(m: ShaderMaterial) -> void:
	var fx := get_node_or_null("/root/ColorFX")
	if fx and fx.has_method("register"):
		fx.register(m)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found:
			return found
	return null


func _mesh_instances(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		out.append(node)
	for child in node.get_children():
		out.append_array(_mesh_instances(child))
	return out
