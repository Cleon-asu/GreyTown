@tool
class_name WindingStairs
extends Node3D
## The island's wavy stone rim, all the way round, and the stairs that wind down
## its east side to the beach, all built from one closed curve: the child Path3D
## "Edge".
##
## The Edge points run round the outer (sea-side) edge of the rim with the island
## on their left as seen from above: down the east side (back to front), along the
## front (east to west), up the west side, and along the back. Only the points' x
## and z are used; the loop through them is smoothed, so there is no need to drag
## handles. Keep every point outside the island's paved square.
##
## - The stone floor fills the whole loop at `top_y` (the paving sits on top of it
##   in the middle) and a wall runs down to the sea all round.
## - Between `stair_start` and `stair_end` the stairs run along the loop,
##   `stair_width` wide, down to `bottom_y`: short flights of steps with flat
##   landings between them. There the floor stops at the stairs' inner edge, so on
##   the island side of the stairs is a wall whose top is the floor.
##
## The beach is built from a second closed curve, the child Path3D "Beach": its
## points go round the sand (x and z only, smoothed the same way). It may run into
## the island; the part inside the rim is cut away. The sand lies flat at `beach_y`
## with a low edge down into the sea, and the foam goes round it with the rim.
##
## Collision is built too (ground layer), so the walkable area bakes onto it.
## Keep this node under the NavigationRegion3D.

const LAYER_GROUND := 1 << 0
## Points per curve segment when smoothing.
const SAMPLES_PER_SEGMENT := 24
## Longest distance between two cross-sections of the mesh, in metres.
const MAX_STEP := 0.25

## Height of the rim's floor (just under the paving, whose top is at 0).
@export var top_y := -0.05:
	set(v):
		top_y = v
		_queue_rebuild()
## Height of the last step, where the beach's sand is.
@export var bottom_y := -0.84:
	set(v):
		bottom_y = v
		_queue_rebuild()
## How deep the walls go (under the sea, out of sight).
@export var wall_bottom_y := -1.25:
	set(v):
		wall_bottom_y = v
		_queue_rebuild()

@export_group("Stairs")
## Where the stairs begin and end, as positions along the Edge points
## (3.0 = at the fourth point, 3.5 = halfway to the fifth).
@export var stair_start := 3.0:
	set(v):
		stair_start = v
		_queue_rebuild()
@export var stair_end := 9.0:
	set(v):
		stair_end = v
		_queue_rebuild()
## Keep it at 1.6 or more: the walkable area keeps 0.5 m off the wall and the
## drop, so narrower stairs leave the spy no room to walk down them.
@export_range(0.6, 4.0, 0.05) var stair_width := 1.8:
	set(v):
		stair_width = v
		_queue_rebuild()
## How many flights of steps. Flat landings lie between them, with a shorter one
## at the top and at the bottom.
@export_range(1, 8) var flights := 3:
	set(v):
		flights = v
		_queue_rebuild()
## Height of one step; the drop is split into equal steps of about this height.
## Keep it under 0.25, the most the spy can step up.
@export_range(0.02, 0.24, 0.005) var step_rise := 0.1:
	set(v):
		step_rise = v
		_queue_rebuild()
## Depth of one step in a flight. The landings get whatever length is left.
@export_range(0.15, 1.5, 0.01) var step_depth := 0.4:
	set(v):
		step_depth = v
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

@export_group("Beach")
## Height of the sand (just above the sea, a step below the stairs' foot).
@export var beach_y := -0.86:
	set(v):
		beach_y = v
		_queue_rebuild()
@export var beach_material: Material = preload("res://art/materials/m_sand.tres"):
	set(v):
		beach_material = v
		_queue_rebuild()
## Only this part of the beach (a rect in x, z) can be walked on, so the spy does
## not wander off under the forest. Empty = all of it.
@export var beach_walk_area := Rect2():
	set(v):
		beach_walk_area = v
		_queue_rebuild()

@export_group("Foam")
## A strip along the shore, just above the sea, that the foam is drawn on
## (sea_foam.gdshader). It follows the rim's outside, joined with the rects below.
@export var foam_material: Material = preload("res://art/materials/m_sea_foam.tres"):
	set(v):
		foam_material = v
		_queue_rebuild()
## Height of the strip: just above the Sea plane.
@export var foam_y := -0.89:
	set(v):
		foam_y = v
		_queue_rebuild()
## How far out from the shore the strip reaches (m). Keep it past the foam ring.
@export var foam_reach := 2.4:
	set(v):
		foam_reach = v
		_queue_rebuild()
## Other land the foam goes round too (besides the rim and the beach), as rects
## in (x, z).
@export var foam_rects: Array[Rect2] = []:
	set(v):
		foam_rects = v
		_queue_rebuild()

var _built: Node3D
var _curve: Curve3D
var _beach_curve: Curve3D
var _rebuild_queued := false

# Dense samples of the smoothed loop: position (x, z), inward normal, arc length.
# The first sample is repeated at the end, so the arc length runs 0 .. the loop's
# full length.
var _pos: PackedVector2Array
var _nrm: PackedVector2Array
var _len: PackedFloat32Array


func _ready() -> void:
	_watch_curve()
	_rebuild()


func _watch_curve() -> void:
	_curve = _watch(_curve, "Edge")
	_beach_curve = _watch(_beach_curve, "Beach")


## Follows the curve of the child Path3D `path_name`, rebuilding when it changes.
func _watch(old: Curve3D, path_name: String) -> Curve3D:
	var path := get_node_or_null(path_name) as Path3D
	var c: Curve3D = path.curve if path else null
	if c == old:
		return old
	if old and old.changed.is_connected(_queue_rebuild):
		old.changed.disconnect(_queue_rebuild)
	if c:
		c.changed.connect(_queue_rebuild)
	return c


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
	if _curve == null or _curve.point_count < 3:
		return
	_built = Node3D.new()
	_built.name = "Built"
	add_child(_built)   # not owned, so it is never saved into the scene
	_sample_curve()

	var quay := _new_surface()
	var walls := _new_surface()
	var treads := _new_surface()
	var col := PackedVector3Array()

	var n := float(_curve.point_count)
	var s_top := _length_at(clampf(stair_start, 0.0, n))
	var s_end := _length_at(clampf(stair_end, 0.0, n))
	if s_end - s_top < 0.1:
		s_end = s_top
	_build_rim(s_top, s_end, quay, walls, col)
	if s_end > s_top:
		_build_stairs(s_top, s_end, treads, walls, col)
	var beach := _beach_outline()
	var sand := _new_surface()
	if beach.size() >= 3:
		_build_beach(beach, sand, col)

	_add_mesh("Quay", quay, quay_material)
	_add_mesh("Walls", walls, wall_material)
	_add_mesh("Treads", treads, tread_material)
	_add_mesh("Sand", sand, beach_material)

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

	if foam_material and foam_reach > 0.0:
		_build_foam(beach)


# --- curve -------------------------------------------------------------------

## Closed Catmull-Rom through the Edge points (x and z only).
func _sample_curve() -> void:
	_pos = _smooth_loop(_curve)
	_pos.append(_pos[0])
	_len = PackedFloat32Array()
	var total := 0.0
	for i in _pos.size():
		if i > 0:
			total += _pos[i].distance_to(_pos[i - 1])
		_len.append(total)
	_nrm = PackedVector2Array()
	var m := _pos.size() - 1   # distinct samples (the last repeats the first)
	for i in _pos.size():
		var a := _pos[(i - 1 + m) % m]
		var b := _pos[(i + 1) % m]
		var t := (b - a).normalized()
		# Inward (toward the island), which is on the loop's left.
		_nrm.append(Vector2(-t.y, t.x))


## Points along the closed Catmull-Rom through a curve's points (x and z only),
## without repeating the first at the end.
func _smooth_loop(c: Curve3D) -> PackedVector2Array:
	var pts: Array[Vector2] = []
	for i in c.point_count:
		var p := c.get_point_position(i)
		pts.append(Vector2(p.x, p.z))
	var n := pts.size()
	var out := PackedVector2Array()
	for seg in n:
		var p0 := pts[(seg - 1 + n) % n]
		var p1 := pts[seg]
		var p2 := pts[(seg + 1) % n]
		var p3 := pts[(seg + 2) % n]
		for k in SAMPLES_PER_SEGMENT:
			out.append(_catmull(p0, p1, p2, p3, float(k) / SAMPLES_PER_SEGMENT))
	return out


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


# --- rim -----------------------------------------------------------------------

## The stone floor inside the loop (stopping at the stairs' inner edge along the
## stairs) and the wall all round its outside.
func _build_rim(s_top: float, s_end: float, quay: SurfaceTool, walls: SurfaceTool, col: PackedVector3Array) -> void:
	var outline := PackedVector2Array()
	var total: float = _len[_len.size() - 1]
	if s_end > s_top:
		# The stairs' inner edge, then the rest of the loop round to the stairs' top.
		for s in _stations(s_top, s_end):
			var a: Array = _at(s)
			outline.append(a[0] + a[1] * stair_width)
		var rest := _stations(s_end, s_top + total)
		for k in range(1, rest.size() - 1):
			outline.append(_at(fposmod(rest[k], total))[0])
	else:
		var all := _stations(0.0, total)
		for k in all.size() - 1:
			outline.append(_at(all[k])[0])
	if Geometry2D.is_polygon_clockwise(outline):
		outline.reverse()   # counter-clockwise in (x, z)
	var tris := Geometry2D.triangulate_polygon(outline)
	if tris.is_empty():
		push_warning("WindingStairs: the rim outline crosses itself; move the Edge points apart.")
	for t in range(0, tris.size(), 3):
		var a := _v3(outline[tris[t]], top_y)
		var b := _v3(outline[tris[t + 1]], top_y)
		var c := _v3(outline[tris[t + 2]], top_y)
		_tri(quay, a, b, c, Vector3.UP, col)
	var flip := _outward_sign(outline)
	for i in outline.size():
		var p := outline[i]
		var q := outline[(i + 1) % outline.size()]
		var d := q - p
		if d.length() < 0.001:
			continue
		# The walls face out to the sea (they are one-sided).
		var o := _right(d) * flip
		var out := Vector3(o.x, 0.0, o.y)
		_quad(walls, _v3(p, top_y), _v3(q, top_y), _v3(q, wall_bottom_y), _v3(p, wall_bottom_y), out, col)


# --- stairs --------------------------------------------------------------------

## Flights of `step_depth`-deep steps with flat landings between them, laid along
## the loop from s_top to s_end.
func _build_stairs(s_top: float, s_end: float, treads: SurfaceTool, walls: SurfaceTool, col: PackedVector3Array) -> void:
	for lv in _stair_levels(s_top, s_end):
		var a: float = lv[0]
		var b: float = lv[1]
		var y: float = lv[2]
		var low: float = lv[3]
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
		if low >= y:
			continue
		# The riser down to the next level (after the last, down to the sea floor).
		var e: Array = _at(b)
		var ob: Vector2 = e[0]
		var ib: Vector2 = ob + e[1] * stair_width
		var fwd: Vector2 = (_at(b + 0.05)[0] - _at(b - 0.05)[0]).normalized()
		_quad(walls, _v3(ob, y), _v3(ib, y), _v3(ib, low), _v3(ob, low), Vector3(fwd.x, 0.0, fwd.y), col)


## The stairs as flat pieces, top to bottom: [from, to, height, height after].
## A short landing at the top, then each flight's steps, each flight followed by a
## landing (shorter at the bottom). Landings share whatever length the flights
## leave; if the flights do not fit, the steps get shallower and there are none.
func _stair_levels(s_top: float, s_end: float) -> Array:
	var length := s_end - s_top
	var drop := top_y - bottom_y
	var f := maxi(1, flights)
	var steps := maxi(f, int(round(drop / step_rise)))
	var rise := drop / steps
	var depth := step_depth
	var flat := length - steps * depth
	if flat < 0.0:
		depth = length / steps
		flat = 0.0
	# Top and bottom landings weigh half an inner one: f landings' worth in all.
	var landing := flat / f
	var pieces := []   # [length, height]
	var y := top_y
	pieces.append([landing * 0.5, y])
	for i in f:
		var in_flight := steps / f + (1 if i < steps % f else 0)
		for k in in_flight:
			y -= rise
			pieces.append([depth, y])
		pieces.append([landing * (0.5 if i == f - 1 else 1.0), y])
	# Lay them end to end; same-height neighbours (a flight's last step and the
	# landing after it) become one piece, with no riser between them.
	var out := []
	var s := s_top
	for p in pieces:
		var len_p: float = p[0]
		var h: float = p[1]
		if len_p <= 0.0001:
			continue
		if not out.is_empty() and is_equal_approx(out[-1][2], h):
			out[-1][1] = s + len_p
		else:
			out.append([s, s + len_p, h, wall_bottom_y])
		s += len_p
	for i in out.size() - 1:
		out[i][3] = out[i + 1][2]
	return out


# --- beach ---------------------------------------------------------------------

## The smoothed Beach loop, counter-clockwise in (x, z); empty if there is none.
func _beach_outline() -> PackedVector2Array:
	if _beach_curve == null or _beach_curve.point_count < 3:
		return PackedVector2Array()
	var loop := _smooth_loop(_beach_curve)
	if _area(loop) < 0.0:
		loop.reverse()
	return loop


## The rim's outer edge as a polygon (the whole loop, stairs included).
func _rim_shore() -> PackedVector2Array:
	var total: float = _len[_len.size() - 1]
	var shore := PackedVector2Array()
	var st := _stations(0.0, total)
	for k in st.size() - 1:
		shore.append(_at(st[k])[0])
	return shore


## The sand: the Beach loop less the island, flat at beach_y, with an edge down
## into the sea. Only the part in beach_walk_area goes into the collision.
func _build_beach(beach: PackedVector2Array, sand: SurfaceTool, col: PackedVector3Array) -> void:
	var unused := PackedVector3Array()
	var pieces: Array[PackedVector2Array] = []
	for poly in Geometry2D.clip_polygons(beach, _rim_shore()):
		pieces.append(poly)
	for poly in pieces:
		_fill(sand, poly, beach_y, unused)
	# The edge, where the sand meets the sea (not along the island's wall).
	var flip := _outward_sign(beach)
	for i in beach.size():
		var p := beach[i]
		var q := beach[(i + 1) % beach.size()]
		var d := q - p
		if d.length() < 0.001 or _inside_rim((p + q) * 0.5):
			continue
		var o := _right(d) * flip
		_quad(sand, _v3(p, beach_y), _v3(q, beach_y), _v3(q, wall_bottom_y), _v3(p, wall_bottom_y),
				Vector3(o.x, 0.0, o.y), unused)
	var walk := pieces
	if beach_walk_area.has_area():
		var r := beach_walk_area
		var rect := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y),
				r.end, Vector2(r.position.x, r.end.y)])
		walk = []
		for poly in pieces:
			walk.append_array(Geometry2D.intersect_polygons(poly, rect))
	for poly in walk:
		_fill(null, poly, beach_y, col)


func _inside_rim(p: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(p, _pos)


## A flat polygon at height y, facing up, into st (if any) and col.
func _fill(st: SurfaceTool, poly: PackedVector2Array, y: float, col: PackedVector3Array) -> void:
	var tris := Geometry2D.triangulate_polygon(poly)
	for t in range(0, tris.size(), 3):
		var a := _v3(poly[tris[t]], y)
		var b := _v3(poly[tris[t + 1]], y)
		var c := _v3(poly[tris[t + 2]], y)
		if st:
			_tri(st, a, b, c, Vector3.UP, col)
		else:
			col.append_array([a, c, b] if (b - a).cross(c - a).y > 0.0 else [a, b, c])


# --- foam ----------------------------------------------------------------------

## A flat strip from the shore out to foam_reach, round the rim's outside joined
## with the beach and foam_rects. UV.x is the distance along the shore, UV.y the
## metres out.
func _build_foam(beach: PackedVector2Array) -> void:
	var shore := _rim_shore()
	var others: Array[PackedVector2Array] = []
	if beach.size() >= 3:
		others.append(beach)
	for r in foam_rects:
		others.append(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y),
				r.end, Vector2(r.position.x, r.end.y)]))
	for other in others:
		var best := PackedVector2Array()
		for poly in Geometry2D.merge_polygons(shore, other):
			if absf(_area(poly)) > absf(_area(best)):
				best = poly
		if not best.is_empty():
			shore = best
	if _area(shore) < 0.0:
		shore.reverse()   # counter-clockwise in (x, z): outward is to the right
	var n := shore.size()
	var outs := PackedVector2Array()
	for i in n:
		var a := shore[(i - 1 + n) % n]
		var p := shore[i]
		var b := shore[(i + 1) % n]
		var n0 := _right(p - a)
		var n1 := _right(b - p)
		var o := (n0 + n1).normalized()
		# Mitre, so the strip keeps its width round corners (capped at sharp ones).
		outs.append(o / maxf(o.dot(n1), 0.35))
	var flip := _outward_sign(shore)
	for i in n:
		outs[i] *= flip
	var foam := _new_surface()
	var unused := PackedVector3Array()
	var along := 0.0
	for i in n:
		var j := (i + 1) % n
		var a := shore[i]
		var b := shore[j]
		var seg := a.distance_to(b)
		var verts := [
			[_v3(a, foam_y), Vector2(along, 0.0)],
			[_v3(b, foam_y), Vector2(along + seg, 0.0)],
			[_v3(b + outs[j] * foam_reach, foam_y), Vector2(along + seg, foam_reach)],
			[_v3(a + outs[i] * foam_reach, foam_y), Vector2(along, foam_reach)],
		]
		for tri in [[0, 1, 2], [0, 2, 3]]:
			for k in tri:
				foam.set_normal(Vector3.UP)
				foam.set_uv(verts[k][1])
				foam.add_vertex(verts[k][0])
		along += seg
	var mesh := foam.commit()
	if mesh.get_surface_count() == 0:
		return
	mesh.surface_set_material(0, foam_material)
	var mi := MeshInstance3D.new()
	mi.name = "Foam"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_built.add_child(mi)


## Signed area in (x, z): positive when counter-clockwise as the rim uses it.
func _area(poly: PackedVector2Array) -> float:
	var a := 0.0
	for i in poly.size():
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		a += p.x * q.y - q.x * p.y
	return a * 0.5


## The normal to the right of an edge (or the left; see _outward_sign).
func _right(d: Vector2) -> Vector2:
	return Vector2(-d.y, d.x).normalized()


## 1 if _right() points out of the polygon, -1 if in: tested just beside its
## longest edge, so it does not depend on which way round the points go.
func _outward_sign(poly: PackedVector2Array) -> float:
	var n := poly.size()
	var longest := 0
	for i in n:
		if poly[i].distance_to(poly[(i + 1) % n]) > poly[longest].distance_to(poly[(longest + 1) % n]):
			longest = i
	var a := poly[longest]
	var b := poly[(longest + 1) % n]
	return -1.0 if Geometry2D.is_point_in_polygon((a + b) * 0.5 + _right(b - a) * 0.05, poly) else 1.0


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
