@tool
class_name CharacterModel
extends Node3D
## Shows a rigged character exported from Blender (res://assets/characters/*.glb)
## and drives it: idle / walk / run blend by speed. Adds a still 3D eye on the face.
##
## The .glb holds one skeleton (root, hips, spine, head, thighs, shins) and three
## looping clips: "idle", "walk", "run". Arms and the upper body never animate.
## Every imported material is swapped for a greyable one so the character greys
## and regains color with the town. The eye plate from Blender is painted skin and
## replaced by one 3D eye (see the Eyes group), which takes light and shadow.

const GREYABLE := preload("res://art/shaders/greyable.gdshader")

## Colors painted in Blender, by material name (sRGB).
const COLORS := {
	"MW_det_coat": Color(0.337, 0.369, 0.420),
	"MW_det_hat": Color(0.110, 0.114, 0.133),
	"MW_det_skin": Color(0.949, 0.769, 0.706),
	"MW_black": Color(0.094, 0.098, 0.114),
	"MW_shirt": Color(0.965, 0.953, 0.926),
	"MW_det_suit": Color(0.141, 0.149, 0.177),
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
}
## Materials that follow `neutral_group` (skin, shirts, shoes, trousers).
const NEUTRAL := ["MW_det_skin", "MW_black", "MW_shirt", "MW_det_hat", "MW_det_suit",
		"MW_lady_tights", "MW_pants", "MW_loafer"]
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

@export_group("Eyes")
## One wide eye: a white half-disc (flat side up) with a black half-disc pupil
## hanging from its top edge. It is wrapped around the character's vertical centre
## line, so `eye_angle` swings it around the head and `eye_distance` sets how far
## out from the centre it sits. Lit like the rest of the head; it never moves.
## Sizes are in Blender metres (the model is about 1 m tall before scaling).
## This script runs in the editor: open spy.tscn, select Visual/Model and change
## these values; the eye updates in the viewport.
## Turns the eye around the character's centre (0 = straight ahead, + = to its left).
@export_range(-180.0, 180.0, 0.5, "degrees") var eye_angle := 0.0:
	set(v):
		eye_angle = v
		_rebuild_eyes()
## Height of the eye's flat top.
@export_range(0.7, 1.0, 0.001) var eye_top := 0.842:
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

var animation_player: AnimationPlayer

var _instance: Node3D
var _clip := ""
var _eyes: Node3D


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
	if Engine.is_editor_hint():
		return   # only shown for adjusting the eye; nothing animates in the editor
	set_motion(0.0)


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
	var m := ShaderMaterial.new()
	m.shader = GREYABLE
	var color: Color = COLORS.get(mat_name, Color(0.8, 0.8, 0.8))
	if not COLORS.has(mat_name) and src is BaseMaterial3D:
		color = (src as BaseMaterial3D).albedo_color
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("color_group", neutral_group if mat_name in NEUTRAL else color_group)
	_register(m)
	return m


func _rebuild_eyes() -> void:
	if _instance == null:
		return   # not built yet; _ready adds the eye
	if _eyes:
		_eyes.free()
		_eyes = null
	_add_eyes()


func _add_eyes() -> void:
	var skeleton := _find_skeleton(_instance)
	if skeleton == null or skeleton.find_bone("head") < 0:
		return
	var attach := BoneAttachment3D.new()
	_eyes = attach
	attach.name = "Eyes"
	attach.bone_name = "head"
	skeleton.add_child(attach)
	var eye := Node3D.new()
	eye.name = "Eye"
	# Built in model space at rest, then expressed in the head bone's space.
	eye.transform = skeleton.get_bone_global_rest(skeleton.find_bone("head")).affine_inverse()
	attach.add_child(eye)
	var rx := eye_width
	var r := eye_distance
	_eye_part(eye, _half_disc(rx, rx * eye_squash, r - eye_thickness, r), _flat(EYE_WHITE))
	var pr := rx * pupil_size
	_eye_part(eye, _half_disc(pr, pr * eye_squash, r - 0.001, r + pupil_depth), _flat(EYE_INK))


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


func _flat(color: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GREYABLE
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("color_group", neutral_group)
	_register(m)
	return m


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
