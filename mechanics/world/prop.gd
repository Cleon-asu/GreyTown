@tool
class_name Prop
extends Node3D
## A grey-box object: one box, cylinder or sphere standing on the node's origin.
## With blocks_path it is cut out of the walkable area (when it sits inside a
## NavigationRegion3D). Replace with a real model later by hiding this node.

enum Shape { BOX, CYLINDER, SPHERE }

@export var size := Vector3.ONE:
	set(v):
		size = v
		_queue_rebuild()
@export var shape := Shape.BOX:
	set(v):
		shape = v
		_queue_rebuild()
@export var material: Material = preload("res://art/materials/m_wood.tres"):
	set(v):
		material = v
		_queue_rebuild()
@export var blocks_path := true:
	set(v):
		blocks_path = v
		_queue_rebuild()

var _gen: Node3D
var _pending := false


func _ready() -> void:
	_rebuild()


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
	var mi := MeshInstance3D.new()
	match shape:
		Shape.BOX:
			var box := BoxMesh.new()
			box.size = size
			box.material = material
			mi.mesh = box
		Shape.CYLINDER:
			var cyl := CylinderMesh.new()
			cyl.top_radius = size.x / 2.0
			cyl.bottom_radius = size.x / 2.0
			cyl.height = size.y
			cyl.radial_segments = 20
			cyl.material = material
			mi.mesh = cyl
			mi.scale.z = size.z / maxf(size.x, 0.001)
		Shape.SPHERE:
			var sph := SphereMesh.new()
			sph.radius = size.x / 2.0
			sph.height = size.y
			sph.radial_segments = 16
			sph.rings = 8
			sph.material = material
			mi.mesh = sph
	mi.position.y = size.y / 2.0
	_gen.add_child(mi)
	if blocks_path:
		var obstacle := NavigationObstacle3D.new()
		obstacle.avoidance_enabled = false
		obstacle.affect_navigation_mesh = true
		obstacle.position.y = -0.5
		obstacle.height = size.y + 1.0
		var hx := size.x / 2.0
		var hz := size.z / 2.0
		obstacle.vertices = PackedVector3Array([
			Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz)])
		_gen.add_child(obstacle)
