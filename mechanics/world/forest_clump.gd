@tool
class_name ForestClump
extends MeshInstance3D
## One clump of the painted forest behind the island, drawn like a cloud: a few round
## puffs that stay crisp, distinct bulges, joined into one mass by a thin rounded crease.
##
## The puffs are this node's MeshInstance3D children (unit spheres, scaled and turned
## by their transform, so they may be squashed). They only give the shape and stay
## hidden; turn one on to see it while moving it around.
## The mass is built from them: the puffs are joined with a smooth union (`blend`)
## and the result is turned into a mesh on a grid of `cell` metres.
## Building takes a moment, so it is done in the editor and saved to `bake_path`:
## press "Rebuild" after moving, adding or removing a puff. If the saved mesh is
## missing the game builds it at start instead.

## How far apart (metres) two puffs start to melt together. Keep it small so each puff
## reads as its own bulge; above about 1 the clump melts into a soft metaball look.
## 0 gives the hard crease of plain overlapping spheres.
@export_range(0.0, 8.0, 0.1) var blend := 0.5
## Grid size of the built mesh (metres). Smaller is smoother but heavier.
@export_range(0.2, 2.0, 0.05) var cell := 0.5
## After building, triangles are merged as long as the surface moves no more than this
## (metres). The shader's wobble moves it about 0.35 m anyway, so 0.15 does not show.
## 0 keeps every triangle.
@export_range(0.0, 0.5, 0.01) var max_error := 0.15
## The clump is cut flat at this height (local y), under the sea and the ground.
@export var floor_y := -1.5
## Where the built mesh is saved.
@export_file("*.res") var bake_path := ""
@export_tool_button("Rebuild", "Reload") var rebuild_button := rebuild

# Per puff: centre, inverse rotation, radii.
var _centres: Array[Vector3] = []
var _turns: Array[Basis] = []
var _radii: Array[Vector3] = []


func _ready() -> void:
	if mesh == null and not Engine.is_editor_hint():
		mesh = build_mesh()


## Builds the mesh again and, in the editor, saves it to `bake_path`.
func rebuild() -> void:
	mesh = build_mesh()
	if bake_path != "" and mesh != null:
		mesh.resource_path = bake_path
		var err := ResourceSaver.save(mesh, bake_path, ResourceSaver.FLAG_COMPRESS)
		if err != OK:
			push_error("ForestClump: could not save %s (%s)" % [bake_path, error_string(err)])


func build_mesh() -> ArrayMesh:
	_read_puffs()
	if _centres.is_empty():
		return null
	# The grid covers every puff, plus room for the blend to swell the joins.
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for i in _centres.size():
		var r := maxf(_radii[i].x, maxf(_radii[i].y, _radii[i].z)) + blend * 0.5 + cell * 2.0
		lo = lo.min(_centres[i] - Vector3.ONE * r)
		hi = hi.max(_centres[i] + Vector3.ONE * r)
	lo.y = maxf(lo.y, floor_y - cell * 2.0)
	var n := Vector3i(((hi - lo) / cell).ceil()) + Vector3i.ONE
	var nx := n.x
	var nxy := n.x * n.y

	# The distance to the surface at every grid point (negative inside).
	var field := PackedFloat32Array()
	field.resize(n.x * n.y * n.z)
	for z in n.z:
		for y in n.y:
			for x in n.x:
				field[x + y * nx + z * nxy] = distance_at(lo + Vector3(x, y, z) * cell)

	# Surface nets: one vertex in every cell the surface passes through, at the mean of
	# the points where it cuts the cell's edges, then pulled onto the surface.
	var corners: Array[Vector3i] = [
		Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(1, 1, 0),
		Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(0, 1, 1), Vector3i(1, 1, 1),
	]
	var edges := [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7],
			[0, 4], [1, 5], [2, 6], [3, 7]]
	var cell_vertex := PackedInt32Array()
	cell_vertex.resize(field.size())
	cell_vertex.fill(-1)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var d := PackedFloat32Array()
	d.resize(8)
	for z in n.z - 1:
		for y in n.y - 1:
			for x in n.x - 1:
				var inside := 0
				for c in 8:
					var k := corners[c]
					d[c] = field[(x + k.x) + (y + k.y) * nx + (z + k.z) * nxy]
					if d[c] < 0.0:
						inside += 1
				if inside == 0 or inside == 8:
					continue
				var sum := Vector3.ZERO
				var cuts := 0
				for e in edges:
					var a: int = e[0]
					var b: int = e[1]
					if (d[a] < 0.0) == (d[b] < 0.0):
						continue
					var t := d[a] / (d[a] - d[b])
					sum += Vector3(corners[a]).lerp(Vector3(corners[b]), t)
					cuts += 1
				var p := lo + (Vector3(x, y, z) + sum / cuts) * cell
				var g := gradient_at(p)
				p -= g * distance_at(p)
				cell_vertex[x + y * nx + z * nxy] = verts.size()
				verts.append(p)
				normals.append(gradient_at(p))
				uvs.append(Vector2(p.x + p.z, p.y) * 0.1)

	# One quad for every grid edge the surface cuts, joining the four cells around it.
	var indices := PackedInt32Array()
	for z in range(1, n.z - 1):
		for y in range(1, n.y - 1):
			for x in range(1, n.x - 1):
				var i := x + y * nx + z * nxy
				var here_inside := field[i] < 0.0
				# Along x: the cells around it differ in y and z.
				if (field[i + 1] < 0.0) != here_inside:
					_quad(indices, verts, normals, cell_vertex,
							i - nx - nxy, i - nxy, i, i - nx)
				# Along y: they differ in x and z.
				if (field[i + nx] < 0.0) != here_inside:
					_quad(indices, verts, normals, cell_vertex,
							i - 1 - nxy, i - 1, i, i - nxy)
				# Along z: they differ in x and y.
				if (field[i + nxy] < 0.0) != here_inside:
					_quad(indices, verts, normals, cell_vertex,
							i - 1 - nx, i - nx, i, i - 1)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _simplified(arrays))
	return out


## The grid gives the same small triangles everywhere, even on the broad round sides
## of a puff. This merges triangles wherever the surface moves less than `max_error`,
## so the creases and the outline keep their detail. It needs the editor's mesh
## optimizer; without it (the game building a missing mesh) the arrays come back as
## they are.
func _simplified(arrays: Array) -> Array:
	if max_error <= 0.0:
		return arrays
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# Normals are smooth everywhere, so allow merging across any angle.
	im.generate_lods(180.0, 180.0, [])
	var best := -1
	for l in im.get_surface_lod_count(0):
		if im.get_surface_lod_size(0, l) <= max_error:
			best = l
	if best < 0:
		return arrays
	var src := im.get_surface_arrays(0)
	var lod_indices := im.get_surface_lod_indices(0, best)
	# Keep only the vertices the coarser triangles still use.
	var old_verts: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var old_normals: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var old_uvs: PackedVector2Array = src[Mesh.ARRAY_TEX_UV]
	var remap := PackedInt32Array()
	remap.resize(old_verts.size())
	remap.fill(-1)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	indices.resize(lod_indices.size())
	for k in lod_indices.size():
		var v := lod_indices[k]
		if remap[v] < 0:
			remap[v] = verts.size()
			verts.append(old_verts[v])
			normals.append(old_normals[v])
			uvs.append(old_uvs[v])
		indices[k] = remap[v]
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_TEX_UV] = uvs
	out[Mesh.ARRAY_INDEX] = indices
	return out


## Distance from a local point to the clump's surface (negative inside).
func distance_at(p: Vector3) -> float:
	var dist := INF
	for i in _centres.size():
		dist = _smooth_min(dist, _ellipsoid(_turns[i] * (p - _centres[i]), _radii[i]))
	# Cut flat at the bottom.
	return maxf(dist, floor_y - p.y)


## The surface's outward direction at a local point (unit length).
func gradient_at(p: Vector3) -> Vector3:
	var h := cell * 0.25
	var g := Vector3(
			distance_at(p + Vector3(h, 0, 0)) - distance_at(p - Vector3(h, 0, 0)),
			distance_at(p + Vector3(0, h, 0)) - distance_at(p - Vector3(0, h, 0)),
			distance_at(p + Vector3(0, 0, h)) - distance_at(p - Vector3(0, 0, h)))
	return g.normalized() if g.length_squared() > 0.0 else Vector3.UP


func _read_puffs() -> void:
	_centres.clear()
	_turns.clear()
	_radii.clear()
	for child in get_children():
		var puff := child as MeshInstance3D
		if puff == null:
			continue
		var b := puff.transform.basis
		_centres.append(puff.transform.origin)
		_turns.append(b.orthonormalized().inverse())
		# A unit sphere mesh has radius 0.5.
		_radii.append(b.get_scale().abs() * 0.5)


## Adds the quad through four cells, facing out of the clump. Godot draws faces whose
## corners run clockwise as seen from the front.
func _quad(indices: PackedInt32Array, verts: PackedVector3Array, normals: PackedVector3Array,
		cell_vertex: PackedInt32Array, c0: int, c1: int, c2: int, c3: int) -> void:
	var a := cell_vertex[c0]
	var b := cell_vertex[c1]
	var c := cell_vertex[c2]
	var e := cell_vertex[c3]
	if a < 0 or b < 0 or c < 0 or e < 0:
		return
	var out := normals[a] + normals[b] + normals[c] + normals[e]
	var face := (verts[c] - verts[a]).cross(verts[e] - verts[b])
	if face.dot(out) < 0.0:
		indices.append_array([a, b, c, a, c, e])
	else:
		indices.append_array([a, e, c, a, c, b])


## Approximate distance to an ellipsoid with radii r around the origin.
static func _ellipsoid(q: Vector3, r: Vector3) -> float:
	var k0 := (q / r).length()
	var k1 := (q / (r * r)).length()
	if k1 == 0.0:
		return -minf(r.x, minf(r.y, r.z))
	return k0 * (k0 - 1.0) / k1


## Smooth minimum: like min(a, b), but rounds the join over `blend` metres.
func _smooth_min(a: float, b: float) -> float:
	if blend <= 0.0:
		return minf(a, b)
	var h := maxf(blend - absf(a - b), 0.0) / blend
	return minf(a, b) - h * h * blend * 0.25
