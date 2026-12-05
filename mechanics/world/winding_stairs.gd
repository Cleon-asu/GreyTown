@tool
class_name WindingStairs
extends Node3D
## The island's wavy front edge and the stairs that wind down it to a sand cove,
## all built from one curve: the child Path3D "Edge".
##
## The Edge points run along the outer (sea-side) edge, from the island's
## front-right corner toward the cove. Only the points' x and z are used; the
## line through them is smoothed, so there is no need to drag handles.
##
## - Before `stair_start` the curve is the edge of the quay: stone floor at
##   `top_y` out to the curve, and a wall down to the sea.
## - From `stair_start` on, the stairs run along the curve, `stair_width` wide,
##   stepping down to `bottom_y`. The quay floor now stops at the stairs' inner
##   edge, so on the island side of the stairs is a wall whose top is the floor.
## - The last point is the foot of the stairs, where the cove's sand starts.
##
## Collision is built too (ground layer), so the walkable area bakes onto it.
## Keep this node under the NavigationRegion3D.

const LAYER_GROUND := 1 << 0
## Points per curve segment when smoothing.
const SAMPLES_PER_SEGMENT := 24
## Longest distance between two cross-sections of the mesh, in metres.
const MAX_STEP := 0.25

## Where the island's front edge is (z), and how far it reaches either side (x).
## The quay floor fills from this line out to the curve.
@export var island_front_z := 15.0:
	set(v):
		island_front_z = v
		_queue_rebuild()
@export var island_half_width := 15.0:
	set(v):
		island_half_width = v
		_queue_rebuild()
## Height of the quay floor (the island's stone rim is at -0.05).
@export var top_y := -0.05:
	set(v):
		top_y = v
		_queue_rebuild()
## Height of the last step, where the cove's sand is.
@export var bottom_y := -0.84:
	set(v):
		bottom_y = v
		_queue_rebuild()
## How deep the walls go (under the sea, out of sight).
@export var wall_bottom_y := -1.25:
	set(v):
		wall_bottom_y = v
		_queue_rebuild()
## Where the stairs begin, as a position along the Edge points
## (3.0 = at the fourth point, 3.5 = halfway to the fifth).
@export var stair_start := 3.0:
	set(v):
		stair_start = v
		_queue_rebuild()
## Keep it at 1.6 or more: the walkable area keeps 0.5 m off the wall and the
## drop, so narrower stairs leave the spy no room to walk down them.
@export_range(0.6, 4.0, 0.05) var stair_width := 1.8:
	set(v):
		stair_width = v
		_queue_rebuild()
## Height of one step; the drop is split into equal steps of about this height.
@export_range(0.02, 0.3, 0.005) var step_rise := 0.06:
	set(v):
		step_rise = v
		_queue_rebuild()
## Radius of the round sand cove at the foot of the stairs (0 = none).
@export_range(0.0, 10.0, 0.1) var cove_radius := 3.6:
	set(v):
		cove_radius = v
		_queue_rebuild()

@export_group("Materials")
@export var quay_material: Material = preload("res://art/materials/m_stone.tres"):
	set(v):
		quay_material = v
		_queue_rebuild()
@export var wall_material: Material = preload("res://art/materials/m_stone.tres"):
	set(v):
		wall_material = v
		_queue_rebuild()
@export var tread_material: Material = preload("res://art/materials/m_paving_tile.tres"):
	set(v):
		tread_material = v
		_queue_rebuild()
@export var sand_material: Material = preload("res://art/materials/m_sand.tres"):
	set(v):
		sand_material = v
		_queue_rebuild()

var _built: Node3D
var _curve: Curve3D
var _rebuild_queued := false

# Dense samples of the smoothed curve: position (x, z), inward normal, arc length.
var _pos: PackedVector2Array
var _nrm: PackedVector2Array
var _len: PackedFloat32Array


func _ready() -> void:
	_watch_curve()
	_rebuild()


func _watch_curve() -> void:
	var path := get_node_or_null("Edge") as Path3D
	var c: Curve3D = path.curve if path else null
	if c == _curve:
		return
	if _curve and _curve.changed.is_connected(_queue_rebuild):
		_curve.changed.disconnect(_queue_rebuild)
	_curve = c
	if _curve:
		_curve.changed.connect(_queue_rebuild)


func _queue_rebuild() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	_watch_curve()
	if _built:
		_built.free()
		_built = null
	if _curve == null or _curve.point_count < 2:
		return
	_built = Node3D.new()
	_built.name = "Built"
	add_child(_built)   # not owned, so it is never saved into the scene
	_sample_curve()

	var quay := _new_surface()
	var walls := _new_surface()
	var treads := _new_surface()
	var col := PackedVector3Array()

	var s_top := _length_at(clampf(stair_start, 0.0, _curve.point_count - 1.0))
	var s_end: float = _len[_len.size() - 1]
	_build_quay(s_top, quay, walls, col)
	if s_end - s_top > 0.1:
		_build_stairs(s_top, s_end, treads, walls, col)

	_add_mesh("Quay", quay, quay_material)
	_add_mesh("Walls", walls, wall_material)
	_add_mesh("Treads", treads, tread_material)

	var body := StaticBody3D.new()
	body.name = "Collision"
	body.collision_layer = LAYER_GROUND
	body.collision_mask = 0
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(col)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	_built.add_child(body)

	if cove_radius > 0.0 and s_end - s_top > 0.1:
		_build_cove(s_end, body)


# --- curve -------------------------------------------------------------------

## Catmull-Rom through the Edge points (x and z only).
func _sample_curve() -> void:
	var pts: Array[Vector2] = []
	for i in _curve.point_count:
		var p := _curve.get_point_position(i)
		pts.append(Vector2(p.x, p.z))
	_pos = PackedVector2Array()
	_len = PackedFloat32Array()
	var n := pts.size()
	for seg in n - 1:
		var p0 := pts[maxi(seg - 1, 0)]
		var p1 := pts[seg]
		var p2 := pts[seg + 1]
		var p3 := pts[mini(seg + 2, n - 1)]
		var last := 1 if seg == n - 2 else 0
		for k in SAMPLES_PER_SEGMENT + last:
			var t := float(k) / SAMPLES_PER_SEGMENT
			_pos.append(_catmull(p0, p1, p2, p3, t))
	var total := 0.0
	for i in _pos.size():
		if i > 0:
			total += _pos[i].distance_to(_pos[i - 1])
		_len.append(total)
	_nrm = PackedVector2Array()
	for i in _pos.size():
		var a := _pos[maxi(i - 1, 0)]
		var b := _pos[mini(i + 1, _pos.size() - 1)]
		var t := (b - a).normalized()
		# Inward (toward the island): the curve runs right to left along the front.
		_nrm.append(Vector2(-t.y, t.x))


func _catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (3.0 * p1 - p0 - 3.0 * p2 + p3) * t3)


## Arc length at a position given in points (2.5 = halfway from point 2 to 3).
func _length_at(u: float) -> float:
	var i := clampi(int(round(u * SAMPLES_PER_SEGMENT)), 0, _len.size() - 1)
	return _len[i]


## Position and inward normal at arc length s.
func _at(s: float) -> Array:
	var i := _len.bsearch(s)
	if i <= 0:
		return [_pos[0], _nrm[0]]
	if i >= _len.size():
		return [_pos[_pos.size() - 1], _nrm[_nrm.size() - 1]]
	var span := _len[i] - _len[i - 1]
	var k := 0.0 if span <= 0.0 else (s - _len[i - 1]) / span
	return [_pos[i - 1].lerp(_pos[i], k), _nrm[i - 1].lerp(_nrm[i], k).normalized()]


## Arc lengths from a to b, at most MAX_STEP apart, both ends included.
func _stations(a: float, b: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var count := maxi(1, ceili((b - a) / MAX_STEP))
	for k in count + 1:
		out.append(lerpf(a, b, float(k) / count))
	return out


# --- quay ----------------------------------------------------------------------

## The stone floor between the island's straight front and the curve (or the
## stairs' inner edge, once they start), and the wall around its outside.
func _build_quay(s_top: float, quay: SurfaceTool, walls: SurfaceTool, col: PackedVector3Array) -> void:
	var outline := PackedVector2Array()
	for s in _stations(0.0, s_top):
		outline.append(_at(s)[0])
	var s_end: float = _len[_len.size() - 1]
	if s_end - s_top > 0.1:
		for s in _stations(s_top, s_end):
			var a: Array = _at(s)
			outline.append(a[0] + a[1] * stair_width)
	outline.append(Vector2(-island_half_width, island_front_z))
	outline.append(Vector2(island_half_width, island_front_z))
	if Geometry2D.is_polygon_clockwise(outline):
		outline.reverse()   # counter-clockwise in (x, z)
	var tris := Geometry2D.triangulate_polygon(outline)
	for t in range(0, tris.size(), 3):
		var a := _v3(outline[tris[t]], top_y)
		var b := _v3(outline[tris[t + 1]], top_y)
		var c := _v3(outline[tris[t + 2]], top_y)
		_tri(quay, a, b, c, Vector3.UP, col)
	# Walls along every edge but the one against the island.
	for i in outline.size():
		var p := outline[i]
		var q := outline[(i + 1) % outline.size()]
		if is_equal_approx(p.y, island_front_z) and is_equal_approx(q.y, island_front_z):
			continue
		var d := q - p
		if d.length() < 0.001:
			continue
		# Counter-clockwise in (x, z): outward is to the right of the edge.
		var out := Vector3(-d.y, 0.0, d.x).normalized()
		_quad(walls, _v3(p, top_y), _v3(q, top_y), _v3(q, wall_bottom_y), _v3(p, wall_bottom_y), out, col)


# --- stairs --------------------------------------------------------------------

func _build_stairs(s_top: float, s_end: float, treads: SurfaceTool, walls: SurfaceTool, col: PackedVector3Array) -> void:
	var drop := top_y - bottom_y
	var count := maxi(1, int(round(drop / step_rise)))
	var rise := drop / count
	var run := (s_end - s_top) / count
	for i in count:
		var y := top_y - rise * (i + 1)
		var a := s_top + run * i
		var b := s_top + run * (i + 1)
		var st := _stations(a, b)
		for k in st.size() - 1:
			var e0: Array = _at(st[k])
			var e1: Array = _at(st[k + 1])
			var o0: Vector2 = e0[0]
			var o1: Vector2 = e1[0]
			var i0: Vector2 = o0 + e0[1] * stair_width
			var i1: Vector2 = o1 + e1[1] * stair_width
			_quad(treads, _v3(o0, y), _v3(o1, y), _v3(i1, y), _v3(i0, y), Vector3.UP, col)
			# Sea side of the step, down into the water.
			var out := -Vector3(e0[1].x, 0.0, e0[1].y)
			_quad(walls, _v3(o0, y), _v3(o1, y), _v3(o1, wall_bottom_y), _v3(o0, wall_bottom_y), out, col)
		# The riser down to the next step (or, after the last, down to the sea floor).
		var e: Array = _at(b)
		var ob: Vector2 = e[0]
		var ib: Vector2 = ob + e[1] * stair_width
		var low := top_y - rise * (i + 2) if i < count - 1 else wall_bottom_y
		var fwd: Vector2 = (_at(b + 0.05)[0] - _at(b - 0.05)[0]).normalized()
		_quad(walls, _v3(ob, y), _v3(ib, y), _v3(ib, low), _v3(ob, low), Vector3(fwd.x, 0.0, fwd.y), col)


# --- cove ----------------------------------------------------------------------

## A round patch of sand at the foot of the stairs, its top level with the last step.
func _build_cove(s_end: float, body: StaticBody3D) -> void:
	var e: Array = _at(s_end)
	var mid: Vector2 = e[0] + e[1] * (stair_width / 2.0)
	var fwd: Vector2 = (_at(s_end)[0] - _at(s_end - 0.2)[0]).normalized()
	var centre := mid + fwd * cove_radius * 0.8
	var h := bottom_y - wall_bottom_y
	var mesh := CylinderMesh.new()
	mesh.top_radius = cove_radius
	mesh.bottom_radius = cove_radius
	mesh.height = h
	mesh.radial_segments = 48
	mesh.rings = 1
	mesh.material = sand_material
	var mi := MeshInstance3D.new()
	mi.name = "Cove"
	mi.mesh = mesh
	mi.position = Vector3(centre.x, wall_bottom_y + h / 2.0, centre.y)
	_built.add_child(mi)
	var shape := CylinderShape3D.new()
	shape.radius = cove_radius
	shape.height = h
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = mi.position
	body.add_child(cs)


# --- mesh helpers ----------------------------------------------------------------

func _new_surface() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _add_mesh(mesh_name: String, st: SurfaceTool, mat: Material) -> void:
	var mesh := st.commit()
	if mesh.get_surface_count() == 0:
		return
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = mesh
	_built.add_child(mi)


func _v3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


## A triangle facing `n` (Godot draws clockwise faces as the front).
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: PackedVector3Array) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
	for v in [a, b, c]:
		st.set_normal(n)
		st.set_uv(_uv(v, n))
		st.add_vertex(v)
		col.append(v)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: PackedVector3Array) -> void:
	_tri(st, a, b, c, n, col)
	_tri(st, a, c, d, n, col)


## World-space UVs, so the paper grain is the same size everywhere.
func _uv(v: Vector3, n: Vector3) -> Vector2:
	if absf(n.y) > 0.5:
		return Vector2(v.x, v.z) * 0.25
	return Vector2(v.x + v.z, v.y) * 0.25
