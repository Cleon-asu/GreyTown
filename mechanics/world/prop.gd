@tool
class_name Prop
extends Node3D
## A grey-box object standing on the node's origin: a box, cylinder or sphere, or
## a table that is open underneath (TABLE: a top on two end panels, like a
## sideways U; ROUND_TABLE: a round top on one stem), or a CHAIR: a seat with a
## low backrest on the `back_side` edge, or a ROUNDED_BOX: a box whose long edges
## (along x) are rounded, the front-top one (+Z, toward the camera) by its own,
## usually bigger, radius. Good for sofas and cushions. ROUNDED_SLAB: a flat
## piece whose corners are rounded seen from above (corner_radius), for rugs.
## With blocks_path it is cut out of the walkable area (when it sits inside a
## NavigationRegion3D). Replace with a real model later by hiding this node.

enum Shape { BOX, CYLINDER, SPHERE, TABLE, ROUND_TABLE, CHAIR, ROUNDED_BOX, ROUNDED_SLAB }
## Which edge a chair's backrest stands on. The camera looks from +X +Z, so a
## back on MINUS_Z or MINUS_X never hides the seat.
enum BackSide { MINUS_Z, PLUS_Z, MINUS_X, PLUS_X }

## Thickness of a table's top and end panels, in metres.
const TABLE_THICKNESS := 0.06
## A chair's seat is never higher than this; `size.y` above it is ignored.
const SEAT_HEIGHT := 0.48
## How far the backrest rises above the seat, and how thick it is.
const BACK_HEIGHT := 0.32
const BACK_THICKNESS := 0.08
## A curved backrest leans out this far (metres) at its top, bending more and
## more as it rises, like a bent-plywood chair.
const BACK_FLARE := 0.12
const CURVED_BACK_THICKNESS := 0.05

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
## Chairs only: the edge the backrest stands on.
@export var back_side := BackSide.MINUS_Z:
	set(v):
		back_side = v
		_queue_rebuild()
## Chairs only: a thin backrest that bends outward as it rises, instead of a
## straight block.
@export var curved_back := false:
	set(v):
		curved_back = v
		_queue_rebuild()
## Rounded boxes and slabs: the radius of the rounded edges, in metres.
@export_range(0.0, 0.5, 0.01) var corner_radius := 0.05:
	set(v):
		corner_radius = v
		_queue_rebuild()
## Rounded boxes only: the radius of the front-top edge (+Z side, the edge between
## a seat and its front). 0 = same as corner_radius.
@export_range(0.0, 1.0, 0.01) var front_radius := 0.0:
	set(v):
		front_radius = v
		_queue_rebuild()
## Rounded slabs only: the shape of the corner curve. 2 is a plain circle arc;
## higher eases out of the straight edges like an app icon's corner (about 5).
## A smooth corner looks smaller than a circle of the same radius, so give it
## a bigger corner_radius.
@export_range(2.0, 10.0, 0.1) var corner_smoothness := 2.0:
	set(v):
		corner_smoothness = v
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
	match shape:
		Shape.BOX:
			_add_box(size, Vector3(0, size.y / 2.0, 0))
		Shape.CYLINDER:
			_add_cylinder(size.x / 2.0, size.y, size.z / maxf(size.x, 0.001), Vector3(0, size.y / 2.0, 0))
		Shape.SPHERE:
			var sph := SphereMesh.new()
			sph.radius = size.x / 2.0
			sph.height = size.y
			sph.radial_segments = 16
			sph.rings = 8
			sph.material = material
			var mi := MeshInstance3D.new()
			mi.mesh = sph
			mi.position.y = size.y / 2.0
			_gen.add_child(mi)
		Shape.TABLE:
			var t := minf(TABLE_THICKNESS, size.y)
			var leg := size.y - t
			_add_box(Vector3(size.x, t, size.z), Vector3(0, size.y - t / 2.0, 0))
			# The end panels stand at the two short ends, so the long side shows the U.
			for side in [-1.0, 1.0]:
				if size.x >= size.z:
					_add_box(Vector3(t, leg, size.z), Vector3(side * (size.x - t) / 2.0, leg / 2.0, 0))
				else:
					_add_box(Vector3(size.x, leg, t), Vector3(0, leg / 2.0, side * (size.z - t) / 2.0))
		Shape.ROUND_TABLE:
			var t := minf(TABLE_THICKNESS, size.y)
			var leg := size.y - t
			var squash := size.z / maxf(size.x, 0.001)
			_add_cylinder(size.x / 2.0, t, squash, Vector3(0, size.y - t / 2.0, 0))
			_add_cylinder(0.06, leg, 1.0, Vector3(0, leg / 2.0, 0))
			_add_cylinder(size.x * 0.22, 0.03, squash, Vector3(0, 0.015, 0))
		Shape.CHAIR:
			var seat := minf(size.y, SEAT_HEIGHT)
			_add_box(Vector3(size.x, seat, size.z), Vector3(0, seat / 2.0, 0))
			if curved_back:
				_add_curved_back(seat)
			else:
				_add_straight_back(seat)
		Shape.ROUNDED_BOX:
			var mi := MeshInstance3D.new()
			mi.mesh = _rounded_box_mesh()
			_gen.add_child(mi)
		Shape.ROUNDED_SLAB:
			var mi := MeshInstance3D.new()
			mi.mesh = _rounded_slab_mesh()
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


func _add_box(box_size: Vector3, pos: Vector3) -> void:
	var box := BoxMesh.new()
	box.size = box_size
	box.material = material
	var mi := MeshInstance3D.new()
	mi.mesh = box
	mi.position = pos
	_gen.add_child(mi)


## An upright cylinder; `squash` stretches it along z (an oval).
func _add_cylinder(radius: float, height: float, squash: float, pos: Vector3) -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 20
	cyl.material = material
	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.position = pos
	mi.scale.z = squash
	_gen.add_child(mi)


## The side outline (z across, y up) with four rounded corners, pushed along x.
## Arc order runs counter-clockwise seen from +X: bottom-front, top-front,
## top-back, bottom-back.
func _rounded_box_mesh() -> ArrayMesh:
	var w := size.x
	var h := size.y
	var d := size.z
	var limit := minf(h, d) * 0.5
	var rc := clampf(corner_radius, 0.001, limit)
	var rf := clampf(front_radius if front_radius > 0.0 else corner_radius, 0.001, minf(h, d) - rc)
	var arcs := [  # [center z, center y, radius, start angle in degrees]
		[d / 2.0 - rc, rc, rc, -90.0],
		[d / 2.0 - rf, h - rf, rf, 0.0],
		[-d / 2.0 + rc, h - rc, rc, 90.0],
		[-d / 2.0 + rc, rc, rc, 180.0],
	]
	var pts: Array[Vector2] = []   # (z, y)
	var nrm: Array[Vector2] = []
	var steps := 8
	for a in arcs:
		for i in steps + 1:
			var ang := deg_to_rad(float(a[3]) + 90.0 * i / steps)
			var n := Vector2(cos(ang), sin(ang))
			pts.append(Vector2(a[0], a[1]) + n * float(a[2]))
			nrm.append(n)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := pts.size()
	for i in count:
		var j := (i + 1) % count
		var a0 := Vector3(-w / 2.0, pts[i].y, pts[i].x)
		var a1 := Vector3(w / 2.0, pts[i].y, pts[i].x)
		var b0 := Vector3(-w / 2.0, pts[j].y, pts[j].x)
		var b1 := Vector3(w / 2.0, pts[j].y, pts[j].x)
		var na := Vector3(0, nrm[i].y, nrm[i].x)
		var nb := Vector3(0, nrm[j].y, nrm[j].x)
		_tri(st, [a0, a1, b1], [na, na, nb])
		_tri(st, [a0, b1, b0], [na, nb, nb])
	var center := Vector2(0, h / 2.0)
	for side in [-1.0, 1.0]:
		var n := Vector3(side, 0, 0)
		var x: float = side * w / 2.0
		var c := Vector3(x, center.y, center.x)
		for i in count:
			var j := (i + 1) % count
			_tri(st, [c, Vector3(x, pts[i].y, pts[i].x), Vector3(x, pts[j].y, pts[j].x)], [n, n, n])
	var mesh := st.commit()
	mesh.surface_set_material(0, material)
	return mesh


func _add_straight_back(seat: float) -> void:
	var bt := BACK_THICKNESS
	var by := seat + BACK_HEIGHT / 2.0
	match back_side:
		BackSide.MINUS_Z:
			_add_box(Vector3(size.x, BACK_HEIGHT, bt), Vector3(0, by, (bt - size.z) / 2.0))
		BackSide.PLUS_Z:
			_add_box(Vector3(size.x, BACK_HEIGHT, bt), Vector3(0, by, (size.z - bt) / 2.0))
		BackSide.MINUS_X:
			_add_box(Vector3(bt, BACK_HEIGHT, size.z), Vector3((bt - size.x) / 2.0, by, 0))
		BackSide.PLUS_X:
			_add_box(Vector3(bt, BACK_HEIGHT, size.z), Vector3((size.x - bt) / 2.0, by, 0))


func _add_curved_back(seat: float) -> void:
	var along_x := back_side == BackSide.MINUS_Z or back_side == BackSide.PLUS_Z
	var back := MeshInstance3D.new()
	back.mesh = _curved_back_mesh(size.x if along_x else size.z, size.z if along_x else size.x)
	back.position.y = seat
	match back_side:
		BackSide.PLUS_Z:
			back.rotation_degrees.y = 180.0
		BackSide.MINUS_X:
			back.rotation_degrees.y = 90.0
		BackSide.PLUS_X:
			back.rotation_degrees.y = -90.0
	_gen.add_child(back)


## A curved backrest standing on the seat's -Z edge (the chair node turns it to
## its back_side): `across` wide, rising BACK_HEIGHT and bending out by
## BACK_FLARE, more toward the top (offset = flare * t^2).
func _curved_back_mesh(across: float, depth: float) -> ArrayMesh:
	var t_th := CURVED_BACK_THICKNESS
	var steps := 10
	var inner: Array[Vector2] = []   # (z, y), the face toward the seat
	var outer: Array[Vector2] = []
	var n_in: Array[Vector2] = []
	for i in steps + 1:
		var t := float(i) / steps
		var z := -depth / 2.0 + t_th - BACK_FLARE * t * t
		var y := BACK_HEIGHT * t
		inner.append(Vector2(z, y))
		outer.append(Vector2(z - t_th, y))
		# Perpendicular to the curve's tangent (-2 flare t, height), toward the seat.
		n_in.append(Vector2(BACK_HEIGHT, 2.0 * BACK_FLARE * t).normalized())
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := across / 2.0
	for i in steps:
		var j := i + 1
		for face in [[inner, 1.0], [outer, -1.0]]:
			var line: Array[Vector2] = face[0]
			var sgn: float = face[1]
			var na := Vector3(0, n_in[i].y, n_in[i].x) * sgn
			var nb := Vector3(0, n_in[j].y, n_in[j].x) * sgn
			var a0 := Vector3(-hw, line[i].y, line[i].x)
			var a1 := Vector3(hw, line[i].y, line[i].x)
			var b0 := Vector3(-hw, line[j].y, line[j].x)
			var b1 := Vector3(hw, line[j].y, line[j].x)
			_tri(st, [a0, a1, b1], [na, na, nb])
			_tri(st, [a0, b1, b0], [na, nb, nb])
		for side in [-1.0, 1.0]:
			var n := Vector3(side, 0, 0)
			var x: float = side * hw
			var p := [Vector3(x, inner[i].y, inner[i].x), Vector3(x, inner[j].y, inner[j].x),
				Vector3(x, outer[j].y, outer[j].x), Vector3(x, outer[i].y, outer[i].x)]
			_tri(st, [p[0], p[1], p[2]], [n, n, n])
			_tri(st, [p[0], p[2], p[3]], [n, n, n])
	# The top edge.
	var top_n := Vector3(0, 1, 0)
	var ti := inner[steps]
	var to := outer[steps]
	_tri(st, [Vector3(-hw, ti.y, ti.x), Vector3(hw, ti.y, ti.x), Vector3(hw, to.y, to.x)], [top_n, top_n, top_n])
	_tri(st, [Vector3(-hw, ti.y, ti.x), Vector3(hw, to.y, to.x), Vector3(-hw, to.y, to.x)], [top_n, top_n, top_n])
	var mesh := st.commit()
	mesh.surface_set_material(0, material)
	return mesh


## The footprint (x across, z down the screen) with four rounded corners,
## pushed up by size.y.
func _rounded_slab_mesh() -> ArrayMesh:
	var w := size.x
	var h := size.y
	var d := size.z
	var r := clampf(corner_radius, 0.001, minf(w, d) * 0.5)
	var centers := [Vector2(w / 2.0 - r, d / 2.0 - r), Vector2(-w / 2.0 + r, d / 2.0 - r),
		Vector2(-w / 2.0 + r, -d / 2.0 + r), Vector2(w / 2.0 - r, -d / 2.0 + r)]
	var pts: Array[Vector2] = []   # (x, z)
	var nrm: Array[Vector2] = []
	# A superellipse corner |x|^e + |z|^e = 1: e = 2 is a circle; above 2 the
	# curvature starts at zero where it leaves the straight edge.
	var e := corner_smoothness
	var steps := 16
	for k in 4:
		for i in steps + 1:
			var ang := deg_to_rad(90.0 * k + 90.0 * i / steps)
			var c := cos(ang)
			var sn := sin(ang)
			var pt := Vector2(signf(c) * pow(absf(c), 2.0 / e), signf(sn) * pow(absf(sn), 2.0 / e))
			var n := Vector2(signf(c) * pow(absf(c), 2.0 - 2.0 / e), signf(sn) * pow(absf(sn), 2.0 - 2.0 / e))
			pts.append((centers[k] as Vector2) + pt * r)
			nrm.append(n.normalized())
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := pts.size()
	for i in count:
		var j := (i + 1) % count
		var a0 := Vector3(pts[i].x, 0, pts[i].y)
		var a1 := Vector3(pts[i].x, h, pts[i].y)
		var b0 := Vector3(pts[j].x, 0, pts[j].y)
		var b1 := Vector3(pts[j].x, h, pts[j].y)
		var na := Vector3(nrm[i].x, 0, nrm[i].y)
		var nb := Vector3(nrm[j].x, 0, nrm[j].y)
		_tri(st, [a0, a1, b1], [na, na, nb])
		_tri(st, [a0, b1, b0], [na, nb, nb])
	for y in [0.0, h]:
		var n := Vector3.UP if y > 0.0 else Vector3.DOWN
		var c := Vector3(0, y, 0)
		for i in count:
			var j := (i + 1) % count
			_tri(st, [c, Vector3(pts[i].x, y, pts[i].y), Vector3(pts[j].x, y, pts[j].y)], [n, n, n])
	var mesh := st.commit()
	mesh.surface_set_material(0, material)
	return mesh


## One triangle, wound so its front faces along the given normals (Godot draws
## clockwise triangles as front faces).
func _tri(st: SurfaceTool, v: Array, n: Array) -> void:
	var face := ((v[1] as Vector3) - (v[0] as Vector3)).cross((v[2] as Vector3) - (v[0] as Vector3))
	var out: Vector3 = (n[0] as Vector3) + (n[1] as Vector3) + (n[2] as Vector3)
	var order := [0, 1, 2] if face.dot(out) < 0.0 else [0, 2, 1]
	for k in order:
		st.set_normal(n[k])
		st.set_uv(Vector2((v[k] as Vector3).x, (v[k] as Vector3).y))
		st.add_vertex(v[k])
