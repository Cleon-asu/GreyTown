@tool
class_name Room
extends NavigationRegion3D
## A dollhouse room: floor, the two back walls (the camera looks from +X +Z, so
## the front stays open; plain, no windows), a doormat that is the way out, and
## a dark backdrop. The front walls, the door and the ceiling are one-sided and
## face in: the dollhouse camera outside sees through them, the magnifier's
## close-up (inside, at eye height) sees a closed room. Furniture (Prop nodes) placed as children is cut out of the
## walkable area, which is baked when the game runs.

const LAYER_GROUND := 1 << 0
const LAYER_INTERACT := 1 << 3
const WALL := 0.25
## The doormat's size on the floor (m).
const DOORMAT := Vector2(1.6, 0.9)
## How far the doormat's yellow glow reaches past its edge (m).
const DOORMAT_GLOW := 0.18
const DOORMAT_OUTLINE := preload("res://art/shaders/doormat_outline.gdshader")

@export var size := Vector3(12, 3.6, 9):
	set(v):
		size = v
		_queue_rebuild()
## Doormat position along the open front edge (+Z), from the center.
@export var exit_offset := 3.5:
	set(v):
		exit_offset = v
		_queue_rebuild()
@export var floor_material: Material = preload("res://art/materials/m_floor_wood.tres"):
	set(v):
		floor_material = v
		_queue_rebuild()
@export var wall_material: Material = preload("res://art/materials/m_wall_plaster.tres"):
	set(v):
		wall_material = v
		_queue_rebuild()
## The dark floor around the room. Off when the room stands on the island itself
## (main.gd places it where its building is, with the town around it).
@export var backdrop := true:
	set(v):
		backdrop = v
		_queue_rebuild()

var _gen: Node3D
var _pending := false


func _ready() -> void:
	_rebuild()
	if not Engine.is_editor_hint():
		bake_navigation_mesh(false)


func get_entrance_point() -> Vector3:
	return to_global(Vector3(exit_offset, 0, size.z / 2.0 - 1.6))


func get_exit_point() -> Vector3:
	return to_global(Vector3(exit_offset, 0, size.z / 2.0 - 0.7))


func get_view_center() -> Vector3:
	return to_global(Vector3(0, size.y * 0.25, 0))


func _queue_rebuild() -> void:
	if not is_inside_tree() or _pending:
		return
	_pending = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_pending = false
	if _gen:
		remove_child(_gen)
		_gen.queue_free()
	_gen = Node3D.new()
	_gen.name = "_Generated"
	add_child(_gen)
	var w := size.x
	var h := size.y
	var d := size.z

	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = LAYER_GROUND
	floor_body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(w, 0.3, d)
	shape.shape = box_shape
	shape.position.y = -0.15
	floor_body.add_child(shape)
	_gen.add_child(floor_body)
	_box(Vector3(w, 0.3, d), Vector3(0, -0.15, 0), floor_material)

	_box(Vector3(WALL, h, d + WALL), Vector3(-w / 2.0 - WALL / 2.0, h / 2.0, -WALL / 2.0), wall_material)
	_box(Vector3(w, h, WALL), Vector3(0, h / 2.0, -d / 2.0 - WALL / 2.0), wall_material)

	# Seen only from inside (see the class notes).
	_inner(Vector2(d, h), Vector3(w / 2.0, h / 2.0, 0), Vector3(0, -90, 0), wall_material)
	_inner(Vector2(w, h), Vector3(0, h / 2.0, d / 2.0), Vector3(0, 180, 0), wall_material)
	_inner(Vector2(w, d), Vector3(0, h, 0), Vector3(90, 0, 0), wall_material)
	_inner(Vector2(1.3, 2.3), Vector3(exit_offset, 1.15, d / 2.0 - 0.02), Vector3(0, 180, 0),
		preload("res://art/materials/m_door.tres"))

	# The way out: a grey doormat with a glowing yellow edge on the open front
	# edge, clickable.
	var mat_pos := Vector3(exit_offset, 0.015, d / 2.0 - 0.55)
	_box(Vector3(DOORMAT.x, 0.03, DOORMAT.y), mat_pos, preload("res://art/materials/m_doormat.tres"))
	_doormat_outline(mat_pos + Vector3.UP * 0.017)
	var exit := Area3D.new()
	exit.name = "Exit"
	exit.collision_layer = LAYER_INTERACT
	exit.collision_mask = 0
	exit.monitoring = false
	exit.set_meta("exit", true)
	var exit_shape := CollisionShape3D.new()
	var exit_box := BoxShape3D.new()
	exit_box.size = Vector3(1.8, 0.6, 1.2)
	exit_shape.shape = exit_box
	exit.add_child(exit_shape)
	exit.position = Vector3(exit_offset, 0.3, d / 2.0 - 0.55)
	_gen.add_child(exit)

	if backdrop:
		var under := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(300, 300)
		plane.material = preload("res://art/materials/m_backdrop.tres")
		under.mesh = plane
		under.position.y = -0.8
		_gen.add_child(under)


## The glowing line round the doormat, on a flat plane just above it (see
## doormat_outline.gdshader); casts no shadow.
func _doormat_outline(pos: Vector3) -> void:
	var outline := ShaderMaterial.new()
	outline.shader = DOORMAT_OUTLINE
	outline.set_shader_parameter("mat_size", DOORMAT)
	outline.set_shader_parameter("glow_width", DOORMAT_GLOW)
	var plane := PlaneMesh.new()
	plane.size = DOORMAT + Vector2.ONE * DOORMAT_GLOW * 2.0
	plane.material = outline
	var mi := MeshInstance3D.new()
	mi.name = "DoormatOutline"
	mi.mesh = plane
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gen.add_child(mi)


func _box(box_size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box_size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	_gen.add_child(mi)


## A one-sided panel facing along rot (degrees) applied to +Z; casts no shadow.
func _inner(quad_size: Vector2, pos: Vector3, rot: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = quad_size
	quad.material = mat
	mi.mesh = quad
	mi.position = pos
	mi.rotation_degrees = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gen.add_child(mi)
