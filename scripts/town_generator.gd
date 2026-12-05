@tool
extends Node3D
## LEGACY builder. This script generated the first version of the night-time town
## from code. The town is now baked into real assets (scenes/diorama/town.tscn,
## buildings/, props/, island/ and materials/diorama/) and nothing attaches this
## script any more: edit the scenes directly and move the instances in the editor.
## To rebuild the town from code, attach this script to a fresh Node3D and toggle
## `regenerate`; `bake` turns the result back into scene assets.

@export var seed_value: int = 7
@export var regenerate: bool = false:
	set(v):
		regenerate = false
		if v and is_inside_tree():
			build()
## Rebuild with the layout written in code (forget buildings moved by hand).
@export var reset_layout: bool = false:
	set(v):
		reset_layout = false
		if v and is_inside_tree():
			_ignore_saved = true
			build()
			_ignore_saved = false
## One-shot: turn the generated nodes into real, separate scene assets (see bake_to_scenes).
@export var bake: bool = false:
	set(v):
		bake = false
		if v and is_inside_tree() and Engine.is_editor_hint():
			bake_to_scenes()
@export var cam_size: float = 36.0
@export var cam_target: Vector3 = Vector3(1.4, 1.0, 2.0)

const GROUND := 0.4
const ISLAND_C := Vector2(1.2, 1.5)
const ISLAND_R := 10.5

const WALL := Color("66798e")
const ROOF := Color("2b3a4d")
const DARK := Color("0d1520")
const STONE := Color("55687d")
const PAVE := Color("5f7389")
const LIT := Color("d2f2ff")

var rng := RandomNumberGenerator.new()
var gen: Node3D
var mats := {}
var dome_cache := {}
var _ignore_saved := false
## Parents of the building blocks. Their children are named and can be moved by hand.
const BLOCK_PARENTS := ["Town", "Tower"]


func _ready() -> void:
	if not Engine.is_editor_hint() and get_node_or_null("Generated") == null:
		build()


# ───────────────────────────── build ─────────────────────────────
func build() -> void:
	var old := get_node_or_null("Generated")
	var moved := {} # building name -> [position, rotation, scale] set by hand
	if old:
		if not _ignore_saved:
			moved = _snapshot_blocks(old)
		remove_child(old)
		old.queue_free()
	rng.seed = seed_value
	mats.clear()
	dome_cache.clear()
	gen = Node3D.new()
	gen.name = "Generated"
	add_child(gen)

	build_island()
	build_water()
	build_town()
	_restore_blocks(moved)
	build_props()
	build_environment()
	build_camera()

	var o: Node = owner if owner else self
	gen.owner = o
	_own(gen, o)


## Remembers where every building block stands, so regenerate keeps hand-made moves.
func _snapshot_blocks(root: Node) -> Dictionary:
	var out := {}
	for parent_name in BLOCK_PARENTS:
		var parent := root.get_node_or_null(parent_name)
		if parent == null:
			continue
		for c in parent.get_children():
			if c is Node3D:
				out[c.name] = [c.position, c.rotation_degrees, c.scale]
	return out


func _restore_blocks(moved: Dictionary) -> void:
	if moved.is_empty():
		return
	for parent_name in BLOCK_PARENTS:
		var parent := gen.get_node_or_null(parent_name)
		if parent == null:
			continue
		for c in parent.get_children():
			if c is Node3D and moved.has(c.name):
				c.position = moved[c.name][0]
				c.rotation_degrees = moved[c.name][1]
				c.scale = moved[c.name][2]


func _own(n: Node, o: Node) -> void:
	for c in n.get_children():
		c.owner = o
		_own(c, o)


# ───────────────────────────── helpers ─────────────────────────────
func mat(c: Color, rough := 0.9, emit := false, energy := 2.0, metal := 0.0) -> StandardMaterial3D:
	var key := "%s_%s_%s_%s_%s" % [c.to_html(), rough, emit, energy, metal]
	if mats.has(key):
		return mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emit:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = energy
	mats[key] = m
	return m


func add_mi(parent: Node, mesh: Mesh, m: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if m:
		mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


func box(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b


func cyl(rt: float, rb: float, h: float, seg := 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


func node3(parent: Node, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


## Static collider (physics layer 1 = "world"). Returns the body so more shapes can be added.
func solid_body(parent: Node, pos := Vector3.ZERO, rot := Vector3.ZERO, node_name := "Collision") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	body.rotation_degrees = rot
	parent.add_child(body)
	return body


func add_solid(parent: Node, shape: Shape3D, pos := Vector3.ZERO, rot := Vector3.ZERO, node_name := "Collision") -> StaticBody3D:
	var body := solid_body(parent, pos, rot, node_name)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	return body


func box_shape(sz: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = sz
	return b


func cyl_shape(r: float, h: float) -> CylinderShape3D:
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = h
	return c


## Add a triangle whose front face (clockwise in Godot) points along `hint`.
func tri_out(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, hint: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-10:
		return
	if n.dot(hint) < 0.0:
		var t := b
		b = c
		c = t
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, hint: Vector3) -> void:
	tri_out(st, a, b, c, hint)
	tri_out(st, a, c, d, hint)


## Four-sided frustum, flat shaded. Top half-extents (0,0) gives a pyramid.
func frustum_mesh(bx: float, bz: float, tx: float, tz: float, h: float, cap := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var b := [Vector3(-bx, 0, -bz), Vector3(bx, 0, -bz), Vector3(bx, 0, bz), Vector3(-bx, 0, bz)]
	var t := [Vector3(-tx, h, -tz), Vector3(tx, h, -tz), Vector3(tx, h, tz), Vector3(-tx, h, tz)]
	for i in 4:
		var j := (i + 1) % 4
		var mid: Vector3 = (b[i] + b[j]) * 0.5
		quad(st, b[i], b[j], t[j], t[i], Vector3(mid.x, 0.0, mid.z))
	if cap:
		quad(st, t[0], t[1], t[2], t[3], Vector3.UP)
	st.generate_normals()
	return st.commit()


## Gable roof with two surfaces: 0 = slopes, 1 = gable triangles. Ridge runs along local Z.
func gable_mesh(hp: float, hl: float, rh: float, ov: float, roof_m: Material, wall_m: Material) -> ArrayMesh:
	var k := rh / hp
	var ex := hp + ov
	var ey := -ov * k
	var ez := hl + ov
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for sgn in [-1.0, 1.0]:
		var a := Vector3(sgn * ex, ey, ez)
		var b := Vector3(sgn * ex, ey, -ez)
		var c := Vector3(0, rh, -ez)
		var d := Vector3(0, rh, ez)
		quad(st, a, b, c, d, Vector3(sgn, 1.0, 0.0))
	st.generate_normals()
	var mesh := st.commit()
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	st2.set_smooth_group(-1)
	for sgn in [-1.0, 1.0]:
		tri_out(st2, Vector3(-hp, 0, sgn * hl), Vector3(hp, 0, sgn * hl), Vector3(0, rh, sgn * hl), Vector3(0, 0, sgn))
	st2.generate_normals()
	st2.commit(mesh)
	mesh.surface_set_material(0, roof_m)
	mesh.surface_set_material(1, wall_m)
	return mesh


## Low-poly jittered dome (upper hemisphere, radius 1), flat shaded, cached by size.
func dome_mesh(segs := 9, rings := 5) -> ArrayMesh:
	var key := "%d_%d" % [segs, rings]
	if dome_cache.has(key):
		return dome_cache[key]
	var pts := []
	for r in rings + 1:
		var row := []
		var phi := float(r) / rings * PI * 0.5
		for s in segs:
			var th := float(s) / segs * TAU
			var p := Vector3(cos(phi) * cos(th), sin(phi), cos(phi) * sin(th))
			if r > 0 and r < rings:
				p *= 1.0 + rng.randf_range(-0.06, 0.06)
			row.append(p)
		pts.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for r in rings:
		for s in segs:
			var s2 := (s + 1) % segs
			var p00: Vector3 = pts[r][s]
			var p01: Vector3 = pts[r][s2]
			var p10: Vector3 = pts[r + 1][s]
			var p11: Vector3 = pts[r + 1][s2]
			var cen := (p00 + p01 + p10 + p11) * 0.25
			quad(st, p00, p01, p11, p10, cen)
	st.generate_normals()
	var mesh := st.commit()
	dome_cache[key] = mesh
	return mesh


## Slab from an (x,z) outline: surface 0 = flat top, surface 1 = smooth sides.
func slab_mesh(pts: PackedVector2Array, y0: float, y1: float, center: Vector2) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var idx := Geometry2D.triangulate_polygon(pts)
	for i in range(0, idx.size(), 3):
		var a := pts[idx[i]]
		var b := pts[idx[i + 1]]
		var c := pts[idx[i + 2]]
		tri_out(st, Vector3(a.x, y1, a.y), Vector3(b.x, y1, b.y), Vector3(c.x, y1, c.y), Vector3.UP)
	st.generate_normals()
	var mesh := st.commit()
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := pts.size()
	for i in n:
		var a := pts[i]
		var b := pts[(i + 1) % n]
		var mid := (a + b) * 0.5 - center
		quad(st2, Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y), Vector3(mid.x, 0.0, mid.y))
	st2.generate_normals()
	st2.commit(mesh)
	return mesh


func island_points(c: Vector2, r_base: float, grow := 0.0, n_pts := 96) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n_pts:
		var th := TAU * i / n_pts
		var ct := absf(cos(th))
		var sn := absf(sin(th))
		var r := (r_base + grow) / pow(pow(ct, 3.0) + pow(sn, 3.0), 1.0 / 3.0)
		r *= 1.0 + 0.05 * sin(th * 3.0 + 1.3) + 0.04 * sin(th * 5.0 + 0.4) + 0.03 * sin(th * 7.0)
		pts.append(c + Vector2(cos(th), sin(th)) * r)
	return pts


# ───────────────────────────── island & water ─────────────────────────────
func build_island() -> void:
	var isl := node3(gen, Vector3.ZERO)
	isl.name = "Island"
	# outer curb ring (slightly larger, slightly lower)
	var outer := island_points(ISLAND_C, ISLAND_R, 0.35)
	var m_out := slab_mesh(outer, -1.4, GROUND - 0.12, ISLAND_C)
	m_out.surface_set_material(0, mat(STONE.lightened(0.05), 0.85))
	m_out.surface_set_material(1, mat(STONE.darkened(0.25), 0.95))
	add_mi(isl, m_out, null)
	# paved top
	var inner := island_points(ISLAND_C, ISLAND_R)
	var m_in := slab_mesh(inner, -1.0, GROUND, ISLAND_C)
	m_in.surface_set_material(0, mat(PAVE, 0.8))
	m_in.surface_set_material(1, mat(STONE, 0.9))
	add_mi(isl, m_in, null)

	# walkable ground + invisible wall around the quay edge
	add_solid(isl, m_in.create_trimesh_shape())
	var edge := island_points(ISLAND_C, ISLAND_R, -0.2)
	var wall := solid_body(isl)
	wall.name = "EdgeWall"
	for i in edge.size():
		var a := edge[i]
		var b := edge[(i + 1) % edge.size()]
		var seg := b - a
		var cs := CollisionShape3D.new()
		cs.shape = box_shape(Vector3(seg.length() + 0.1, 3.0, 0.3))
		cs.position = Vector3((a.x + b.x) * 0.5, GROUND + 1.5, (a.y + b.y) * 0.5)
		cs.rotation_degrees.y = -rad_to_deg(atan2(seg.y, seg.x))
		wall.add_child(cs)

	# hex paving tiles scattered along the quay edge
	var ring_out := island_points(ISLAND_C, ISLAND_R, -0.5)
	var ring_in := island_points(ISLAND_C, ISLAND_R, -2.4)
	var hexm := cyl(0.3, 0.3, 0.02, 6)
	var tile_m := mat(PAVE.lightened(0.12), 0.7)
	var placed := 0
	var tries := 0
	while placed < 70 and tries < 2000:
		tries += 1
		var p := ISLAND_C + Vector2(rng.randf_range(-ISLAND_R, ISLAND_R), rng.randf_range(-ISLAND_R, ISLAND_R)) * 1.15
		if Geometry2D.is_point_in_polygon(p, ring_out) and not Geometry2D.is_point_in_polygon(p, ring_in):
			add_mi(isl, hexm, tile_m, Vector3(p.x, GROUND + 0.012, p.y), Vector3(0, rng.randf_range(0, 60), 0))
			placed += 1

	# pale beach lobe, front-right
	var bc := Vector2(12.6, 7.4)
	var bpts := PackedVector2Array()
	for i in 48:
		var th := TAU * i / 48.0
		var r := 1.0 + 0.1 * sin(th * 3.0) + 0.06 * sin(th * 5.0 + 1.0)
		var v := Vector2(cos(th) * 5.5, sin(th) * 3.2) * r
		v = v.rotated(deg_to_rad(-35.0))
		bpts.append(bc + v)
	var bm := slab_mesh(bpts, -1.0, 0.0, bc)
	bm.surface_set_material(0, mat(PAVE.lightened(0.0), 0.95))
	bm.surface_set_material(1, mat(STONE.lightened(0.05), 0.95))
	add_mi(isl, bm, null)


func build_water() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([Color(0.025, 0.05, 0.085), Color(0.05, 0.1, 0.16), Color(0.24, 0.35, 0.48)])
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.color_ramp = grad
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = Color(0.75, 0.85, 1.0)
	m.roughness = 0.18
	m.metallic = 0.35
	m.uv1_scale = Vector3(24, 3, 1)
	m.emission_enabled = true
	m.emission_texture = tex
	m.emission = Color(0.5, 0.65, 0.8)
	m.emission_energy_multiplier = 0.1
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	var w := add_mi(gen, pm, m, Vector3(0, -0.45, 0), Vector3(0, 45, 0))
	w.name = "Water"


# ───────────────────────────── buildings ─────────────────────────────
func hip_roof(parent: Node, hx: float, hz: float, y_top: float, slope: float, ov: float, m: Material) -> void:
	var run := minf(hx, hz)
	var rx := hx - run
	var rz := hz - run
	var rise := run * slope
	var extra := ov * slope
	add_mi(parent, frustum_mesh(hx + ov, hz + ov, rx, rz, rise + extra), m, Vector3(0, y_top - extra, 0))


func gable_roof(parent: Node, hx: float, hz: float, y_top: float, rise: float, ov: float, along_x: bool, wall_m: Material) -> void:
	var rm := mat(ROOF, 0.85)
	if along_x:
		add_mi(parent, gable_mesh(hz, hx, rise, ov, rm, wall_m), null, Vector3(0, y_top, 0), Vector3(0, 90, 0))
	else:
		add_mi(parent, gable_mesh(hx, hz, rise, ov, rm, wall_m), null, Vector3(0, y_top, 0))


## Arched window / door. `pos` is bottom-centre on the wall plane. axis: "z" (+Z face) or "x" (+X face).
func window(parent: Node, pos: Vector3, axis: String, w: float, h: float, lit: bool) -> void:
	var m := mat(LIT, 0.5, true, 2.6) if lit else mat(DARK, 1.0)
	var hr := h - w * 0.5
	var cm := cyl(w * 0.5, w * 0.5, 0.07, 10)
	if axis == "z":
		add_mi(parent, box(Vector3(w, hr, 0.07)), m, pos + Vector3(0, hr * 0.5, 0.02))
		add_mi(parent, cm, m, pos + Vector3(0, hr, 0.02), Vector3(90, 0, 0))
	else:
		add_mi(parent, box(Vector3(0.07, hr, w)), m, pos + Vector3(0.02, hr * 0.5, 0))
		add_mi(parent, cm, m, pos + Vector3(0.02, hr, 0), Vector3(0, 0, 90))


func windows(parent: Node, hx: float, hz: float, wh: float, floors: int, lit: float, y_frac := 0.28, door_col := -1) -> void:
	for face in 2:
		var width := 2.0 * hx if face == 0 else 2.0 * hz
		var cols := maxi(1, int(width / 1.7))
		for f in floors:
			var slot := wh / floors
			var y := f * slot + slot * y_frac
			if floors == 1:
				y = wh * y_frac
			for c in cols:
				var u := -width * 0.5 + width * (c + 0.5) / cols
				var pos := Vector3(u, y, hz) if face == 0 else Vector3(hx, y, u)
				var ax := "z" if face == 0 else "x"
				if face == 0 and f == 0 and c == door_col:
					window(parent, Vector3(u, 0.35, hz), "z", 0.95, 2.0, false)
					continue
				window(parent, pos, ax, 0.55, minf(slot * 0.46, 1.25), rng.randf() < lit)


## A building block: one named root at the base centre (move this node to move
## the whole building) with Body, Roof, Windows and Collision children.
func block(parent: Node, node_name: String, pos: Vector3) -> Node3D:
	var n := node3(parent, pos)
	n.name = node_name
	n.add_to_group("building", true)
	return n


func part(parent: Node, node_name: String) -> Node3D:
	var n := node3(parent, Vector3.ZERO)
	n.name = node_name
	return n


func house(p: Vector3, hx: float, hz: float, wh: float, roof: String, o := {}) -> Node3D:
	var n := block(gen, o.get("name", "House"), p)
	var tint: float = o.get("tint", 0.0)
	var wc := WALL.lightened(tint) if tint >= 0.0 else WALL.darkened(-tint)
	var wm := mat(wc, 0.95)
	var body := part(n, "Body")
	add_mi(body, box(Vector3(hx * 2, wh, hz * 2)), wm, Vector3(0, wh * 0.5, 0))
	add_mi(body, box(Vector3(hx * 2 + 0.16, 0.35, hz * 2 + 0.16)), mat(wc.darkened(0.15), 0.95), Vector3(0, 0.17, 0))
	add_mi(body, box(Vector3(hx * 2 + 0.3, 0.18, hz * 2 + 0.3)), mat(wc.lightened(0.08), 0.9), Vector3(0, wh - 0.09, 0))
	var roof_n := part(n, "Roof")
	match roof:
		"hip":
			hip_roof(roof_n, hx, hz, wh, o.get("slope", 0.55), 0.35, mat(ROOF, 0.85))
		"gable_z":
			gable_roof(roof_n, hx, hz, wh, o.get("rise", hx * 0.9), 0.3, false, wm)
		"gable_x":
			gable_roof(roof_n, hx, hz, wh, o.get("rise", hz * 0.9), 0.3, true, wm)
		"flat":
			add_mi(roof_n, box(Vector3(hx * 2 + 0.3, 0.25, hz * 2 + 0.3)), mat(ROOF, 0.85), Vector3(0, wh + 0.1, 0))
	var win := part(n, "Windows")
	windows(win, hx, hz, wh, o.get("floors", 2), o.get("lit", 0.12), o.get("yf", 0.28), o.get("door", -1))
	add_solid(n, box_shape(Vector3(hx * 2 + 0.16, wh, hz * 2 + 0.16)), Vector3(0, wh * 0.5, 0))
	n.position.y = GROUND
	return n


func bell_tower(p: Vector3) -> void:
	var n := block(gen, "BellTower", p + Vector3(0, GROUND, 0))
	var body := part(n, "Body")
	var win := part(n, "Windows")
	var roof := part(n, "Roof")
	var wm := mat(WALL.lightened(0.02), 0.95)
	var sh := 8.2
	add_mi(body, frustum_mesh(1.35, 1.35, 1.0, 1.0, sh, true), wm)
	add_mi(body, box(Vector3(2.9, 0.4, 2.9)), mat(WALL.darkened(0.15), 0.95), Vector3(0, 0.2, 0))
	for y in [2.7, 4.7, 6.5]:
		var half := lerpf(1.35, 1.0, y / sh)
		window(win, Vector3(0, y, half), "z", 0.5, 1.2, false)
		window(win, Vector3(half, y, 0), "x", 0.5, 1.2, false)
	window(win, Vector3(0, 0.35, 1.35), "z", 0.95, 2.1, false)
	# belfry with open arches
	add_mi(body, box(Vector3(2.2, 0.3, 2.2)), mat(WALL.lightened(0.1), 0.9), Vector3(0, sh + 0.1, 0))
	add_mi(body, box(Vector3(1.9, 1.9, 1.9)), wm, Vector3(0, sh + 1.2, 0))
	for k in 3:
		var u := -0.55 + 0.55 * k
		window(win, Vector3(u, sh + 0.55, 0.95), "z", 0.38, 1.3, false)
		window(win, Vector3(0.95, sh + 0.55, u), "x", 0.38, 1.3, false)
	add_mi(body, box(Vector3(2.3, 0.22, 2.3)), mat(WALL.lightened(0.12), 0.9), Vector3(0, sh + 2.15, 0))
	hip_roof(roof, 1.0, 1.0, sh + 2.2, 3.1, 0.3, mat(ROOF.lightened(0.05), 0.8))
	add_mi(roof, cyl(0.02, 0.07, 0.6, 6), mat(DARK), Vector3(0, sh + 2.2 + 3.1 + 0.45, 0))
	add_solid(n, box_shape(Vector3(2.9, sh, 2.9)), Vector3(0, sh * 0.5, 0))


func baroque_facade(p: Vector3) -> void:
	var n := block(gen, "BaroqueFacade", p + Vector3(0, GROUND, 0))
	var body := part(n, "Body")
	var win := part(n, "Windows")
	var low_wall := part(n, "LowWall")
	var wm := mat(WALL.lightened(0.05), 0.92)
	add_mi(body, box(Vector3(4.2, 3.2, 1.0)), wm, Vector3(0, 1.6, 0))
	add_mi(body, box(Vector3(4.4, 0.35, 1.2)), mat(WALL.darkened(0.12), 0.95), Vector3(0, 0.17, 0))
	var humps := [Vector3(0, 3.2, 1.05), Vector3(-1.45, 3.15, 0.65), Vector3(1.45, 3.15, 0.65), Vector3(-1.95, 3.1, 0.42), Vector3(1.95, 3.1, 0.42)]
	for h in humps:
		add_mi(body, cyl(h.z, h.z, 1.0, 14), wm, Vector3(h.x, h.y, 0), Vector3(90, 0, 0))
	add_mi(body, cyl(0.9, 0.9, 0.08, 14), mat(WALL.lightened(0.14), 0.9), Vector3(0, 2.65, 0.5), Vector3(90, 0, 0))
	window(win, Vector3(0, 1.2, 0.5), "z", 1.1, 2.0, false)
	# low wall running from facade toward the quay
	add_mi(low_wall, box(Vector3(4.2, 1.1, 0.5)), wm, Vector3(0, 0.55, 1.4))
	add_mi(low_wall, box(Vector3(4.4, 0.12, 0.7)), mat(WALL.lightened(0.14), 0.9), Vector3(0, 1.16, 1.4))
	add_solid(n, box_shape(Vector3(4.4, 3.2, 1.2)), Vector3(0, 1.6, 0))
	add_solid(n, box_shape(Vector3(4.4, 1.2, 0.7)), Vector3(0, 0.6, 1.4), Vector3.ZERO, "WallCollision")


func build_town() -> void:
	var town := node3(gen, Vector3.ZERO)
	town.name = "Town"
	var prev := gen
	gen = town
	# tall central block (hip roof)
	house(Vector3(-3.6, 0, -3.8), 2.5, 2.5, 8.2, "hip", {"name": "CentralBlock", "floors": 1, "yf": 0.66, "lit": 0.4, "slope": 0.5, "tint": 0.01})
	# stepped row of gabled houses on the left
	house(Vector3(-8.0, 0, 1.4), 1.6, 2.7, 4.4, "gable_z", {"name": "RowHouseWest", "rise": 1.7, "lit": 0.0, "tint": 0.0, "door": 0})
	house(Vector3(-5.2, 0, 0.0), 1.6, 2.9, 5.6, "gable_z", {"name": "RowHouseMid", "rise": 1.8, "lit": 0.0, "tint": 0.03})
	house(Vector3(-2.4, 0, -1.4), 1.6, 3.0, 6.0, "gable_z", {"name": "RowHouseEast", "rise": 1.8, "lit": 0.0, "tint": -0.02})
	# church nave on the right, plus annex
	house(Vector3(3.6, 0, -3.4), 3.8, 2.4, 4.0, "hip", {"name": "ChurchNave", "floors": 1, "yf": 0.5, "slope": 0.5, "lit": 0.0})
	house(Vector3(3.2, 0, 0.2), 2.2, 1.9, 2.8, "hip", {"name": "ChurchAnnex", "floors": 1, "yf": 0.5, "slope": 0.5, "lit": 0.0, "tint": -0.03})
	# small house far left
	house(Vector3(-6.2, 0, 7.6), 2.2, 2.2, 3.4, "hip", {"name": "SmallHouse", "floors": 1, "yf": 0.4, "slope": 0.55, "lit": 0.5})
	# front hip-roofed house, narrow tower-annex and the block behind it
	house(Vector3(4.2, 0, 6.2), 2.7, 2.7, 4.8, "hip", {"name": "FrontHouse", "floors": 2, "slope": 0.55, "lit": 0.12, "door": 1})
	house(Vector3(-0.4, 0, 5.2), 1.1, 1.1, 6.4, "hip", {"name": "AnnexTower", "floors": 1, "yf": 0.62, "slope": 1.0, "lit": 0.0, "tint": 0.02})
	house(Vector3(0.6, 0, 3.0), 1.5, 3.0, 4.0, "gable_x", {"name": "MiddleHouse", "floors": 1, "yf": 0.55, "lit": 0.0, "tint": -0.04})
	gen = prev
	var t := Node3D.new()
	t.name = "Tower"
	gen.add_child(t)
	var pg := gen
	gen = t
	bell_tower(Vector3(7.6, 0, -0.4))
	baroque_facade(Vector3(8.8, 0, -4.2))
	gen = pg


# ───────────────────────────── props ─────────────────────────────
func lamp(p: Vector3, energy := 2.4) -> Node3D:
	var n := node3(gen, p + Vector3(0, GROUND, 0))
	var dm := mat(DARK.lightened(0.05), 0.6, false, 1.0, 0.3)
	add_mi(n, cyl(0.26, 0.34, 0.55, 8), dm, Vector3(0, 0.27, 0))
	add_mi(n, cyl(0.07, 0.1, 3.3, 8), dm, Vector3(0, 1.9, 0))
	add_mi(n, box(Vector3(0.4, 0.6, 0.4)), mat(LIT, 0.4, true, 3.2), Vector3(0, 3.75, 0))
	add_mi(n, frustum_mesh(0.36, 0.36, 0.04, 0.04, 0.3), dm, Vector3(0, 4.05, 0))
	add_solid(n, cyl_shape(0.32, 3.0), Vector3(0, 1.5, 0))
	var l := OmniLight3D.new()
	l.light_color = Color(0.8, 0.93, 1.0)
	l.light_energy = energy
	l.omni_range = 10.0
	l.omni_attenuation = 1.3
	l.shadow_enabled = true
	l.position = Vector3(0, 3.7, 0)
	n.add_child(l)
	return n


func planter(p: Vector3, n_blooms := 7) -> Node3D:
	var n := node3(gen, p + Vector3(0, GROUND, 0))
	add_mi(n, cyl(0.62, 0.5, 0.55, 10), mat(STONE.lightened(0.08), 0.9), Vector3(0, 0.27, 0))
	add_mi(n, dome_mesh(8, 4), mat(Color("1e2d3a"), 0.95), Vector3(0, 0.5, 0), Vector3.ZERO, Vector3(0.6, 0.45, 0.6))
	add_solid(n, cyl_shape(0.62, 1.0), Vector3(0, 0.5, 0))
	var sm := SphereMesh.new()
	sm.radius = 0.17
	sm.height = 0.34
	sm.radial_segments = 6
	sm.rings = 3
	var bm := mat(Color("a9c3da"), 0.7, true, 0.25)
	for i in n_blooms:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.0, 0.42)
		add_mi(n, sm, bm, Vector3(cos(a) * d, rng.randf_range(0.7, 1.0), sin(a) * d))
	return n


func character(p: Vector3) -> void:
	var n := CharacterBody3D.new()
	n.name = "Player"
	n.position = p + Vector3(0, GROUND + 0.05, 0)
	n.set_script(load("res://scripts/player.gd"))
	gen.add_child(n)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.25
	cap.height = 1.5
	cs.shape = cap
	cs.position = Vector3(0, 0.75, 0)
	n.add_child(cs)
	# visual rig: rotated / animated by player.gd; the character faces local +Z
	var v := node3(n, Vector3.ZERO)
	v.name = "Visual"
	v.scale = Vector3.ONE * 1.25
	v.rotation_degrees.y = 200.0
	var body := CapsuleMesh.new()
	body.radius = 0.17
	body.height = 0.78
	add_mi(v, body, mat(Color("2b3646"), 0.9), Vector3(0, 0.62, 0)).name = "Body"
	for i in 2:
		var sgn := -1.0 if i == 0 else 1.0
		var leg := node3(v, Vector3(sgn * 0.08, 0.38, 0))
		leg.name = "Leg%d" % i
		add_mi(leg, cyl(0.06, 0.06, 0.38, 6), mat(Color("1b2330"), 0.9), Vector3(0, -0.19, 0))
	var head := SphereMesh.new()
	head.radius = 0.16
	head.height = 0.32
	head.radial_segments = 10
	head.rings = 6
	var hd := node3(v, Vector3.ZERO)
	hd.name = "Head"
	add_mi(hd, head, mat(Color("a9b4bf"), 0.8), Vector3(0, 1.15, 0))
	add_mi(hd, dome_mesh(8, 4), mat(Color("141a22"), 0.9), Vector3(0, 1.17, -0.01), Vector3.ZERO, Vector3(0.18, 0.16, 0.18))
	add_mi(v, box(Vector3(0.26, 0.38, 0.14)), mat(Color("3a4a5c"), 0.9), Vector3(0, 0.7, -0.19)).name = "Backpack"


## Ivy patch on a building's wall; `local_pos` is relative to the building block.
func ivy(parent: Node, local_pos: Vector3, count := 16) -> void:
	var n := node3(parent, local_pos)
	n.name = "Ivy"
	var dm := dome_mesh(6, 3)
	for i in count:
		var s := rng.randf_range(0.14, 0.28)
		var p := Vector3(0.04, rng.randf_range(0.0, 3.0), rng.randf_range(-0.9, 0.9))
		p.x += rng.randf_range(0.0, 0.08)
		add_mi(n, dm, mat(Color("2a3b3c").lightened(rng.randf_range(0.0, 0.12)), 0.95), p, Vector3(0, 0, -90), Vector3(s, s, s))


func build_props() -> void:
	var props := node3(gen, Vector3.ZERO)
	props.name = "Props"
	var prev := gen
	gen = props
	lamp(Vector3(7.9, 0, 9.3), 3.0).name = "Lamp1"
	lamp(Vector3(11.0, 0, 0.4), 2.2).name = "Lamp2"
	planter(Vector3(2.0, 0, 9.4)).name = "Planter1"
	planter(Vector3(8.8, 0, 8.0), 8).name = "Planter2"
	planter(Vector3(10.6, 0, 3.2), 8).name = "Planter3"
	planter(Vector3(-1.9, 0, 8.3), 6).name = "Planter4"
	planter(Vector3(-8.6, 0, 8.4), 7).name = "Planter5"
	planter(Vector3(-5.6, 0, 10.2), 6).name = "Planter6"
	planter(Vector3(-9.3, 0, 4.2), 7).name = "Planter7"
	planter(Vector3(-0.6, 0, 7.2), 6).name = "Planter8"
	character(Vector3(4.6, 0, 10.4))
	ivy(prev.get_node("Town/FrontHouse"), Vector3(2.7, 1.0, 0.2))
	gen = prev


# ───────────────────────────── environment / light / camera ─────────────────────────────
func build_environment() -> void:
	var env := Environment.new()
	var sky_m := ProceduralSkyMaterial.new()
	sky_m.sky_top_color = Color(0.04, 0.07, 0.12)
	sky_m.sky_horizon_color = Color(0.14, 0.2, 0.28)
	sky_m.ground_horizon_color = Color(0.1, 0.15, 0.22)
	sky_m.ground_bottom_color = Color(0.03, 0.05, 0.08)
	var sky := Sky.new()
	sky.sky_material = sky_m
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.34, 0.44, 0.58)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 1.2
	env.glow_strength = 1.1
	env.glow_bloom = 0.15
	env.glow_hdr_threshold = 0.7
	env.fog_enabled = true
	env.fog_light_color = Color(0.13, 0.19, 0.27)
	env.fog_density = 0.0015
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.65
	env.adjustment_contrast = 1.06
	# forward+ only; harmless on other renderers
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.003
	env.volumetric_fog_albedo = Color(0.3, 0.4, 0.55)
	env.ssao_enabled = true
	env.ssao_radius = 1.5
	env.ssao_intensity = 2.0
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	gen.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "Moonlight"
	sun.light_color = Color(0.62, 0.76, 1.0)
	sun.light_energy = 0.85
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 140.0
	sun.rotation_degrees = Vector3(-48, -22, 0)
	gen.add_child(sun)

	# vignette overlay
	var layer := CanvasLayer.new()
	layer.name = "Vignette"
	var rect := ColorRect.new()
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nvoid fragment() {\n\tvec2 uv = UV - 0.5;\n\tfloat v = smoothstep(0.3, 0.85, length(uv * vec2(1.0, 0.8)));\n\tCOLOR = vec4(0.015, 0.03, 0.055, v * 0.55);\n}\n"
	var sm := ShaderMaterial.new()
	sm.shader = sh
	rect.material = sm
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)
	gen.add_child(layer)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# on-screen joystick (touch devices only)
	var jl := CanvasLayer.new()
	jl.name = "JoystickLayer"
	jl.layer = 5
	var joy := Control.new()
	joy.name = "VirtualJoystick"
	joy.set_script(load("res://scripts/virtual_joystick.gd"))
	jl.add_child(joy)
	gen.add_child(jl)
	joy.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func build_camera() -> void:
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = cam_size
	cam.near = 0.1
	cam.far = 300.0
	cam.rotation_degrees = Vector3(-35.264, 45.0, 0.0)
	cam.position = cam_target + cam.transform.basis.z * 60.0
	cam.current = true
	gen.add_child(cam)


# ───────────────────────────── bake into real assets ─────────────────────────────
const BAKE_DIR := "res://scenes/diorama"
const BAKE_MAT_DIR := "res://materials/diorama"


## Converts the generated nodes into normal, separate assets so they can be moved
## and edited in the editor without a regenerate ever wiping the changes:
## shared materials in materials/diorama/, one scene per building, one for the
## island, lamp, planter and player, and a flat town scene made of instances.
## Run it once (editor only). Afterwards detach this script from the root.
func bake_to_scenes() -> void:
	var g := get_node_or_null("Generated")
	if g == null:
		push_error("Nothing to bake: there is no Generated node.")
		return
	for d in [BAKE_DIR + "/buildings", BAKE_DIR + "/props", BAKE_DIR + "/island", BAKE_MAT_DIR]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(d))
	var root: Node = self
	_share_materials(g)
	_rename_unnamed(g)

	# every building block becomes buildings/<Name>.tscn, instanced under Buildings
	var buildings := Node3D.new()
	buildings.name = "Buildings"
	root.add_child(buildings)
	buildings.owner = root
	for parent_name in BLOCK_PARENTS:
		var holder := g.get_node_or_null(parent_name)
		if holder == null:
			continue
		for c in holder.get_children():
			if c is Node3D:
				_bake_node(c, "%s/buildings/%s.tscn" % [BAKE_DIR, c.name], buildings, root)

	# the island (floor, curb, pavers, beach, edge wall)
	var island := g.get_node("Island")
	_bake_node(island, BAKE_DIR + "/island/Island.tscn", root, root)

	# props: one lamp, one planter, the player
	var props := g.get_node("Props")
	var lamp_scene: PackedScene
	var planter_scene: PackedScene
	var planter_i := 0
	for c in props.get_children():
		if c is not Node3D:
			continue
		var n := String(c.name)
		var energy := 0.0
		for l in c.find_children("*", "OmniLight3D", true, false):
			energy = l.light_energy
		var inst: Node3D
		if n.begins_with("Lamp"):
			if lamp_scene == null:
				inst = _bake_node(c, BAKE_DIR + "/props/Lamp.tscn", props, root)
				lamp_scene = load(BAKE_DIR + "/props/Lamp.tscn")
			else:
				inst = _bake_node(c, "", props, root, lamp_scene)
			for l in inst.find_children("*", "OmniLight3D", true, false):
				l.light_energy = energy
		elif n.begins_with("Planter"):
			if planter_scene == null:
				inst = _bake_node(c, BAKE_DIR + "/props/Planter.tscn", props, root)
				planter_scene = load(BAKE_DIR + "/props/Planter.tscn")
			else:
				inst = _bake_node(c, "", props, root, planter_scene)
				inst.rotation_degrees.y = fmod(planter_i * 47.0, 360.0)
			planter_i += 1
		elif n == "Player":
			_bake_node(c, BAKE_DIR + "/props/Player.tscn", props, root)

	# flatten: Props and everything else leaves Generated, which is then deleted
	for c in g.get_children():
		if c.name == "Town" or c.name == "Tower" or c.name == "Island":
			continue
		g.remove_child(c)
		root.add_child(c)
		c.owner = root
		if String(c.scene_file_path) == "":
			_own_instances(c, root)
		else:
			_set_owner_deep(c, c)
	remove_child(g)
	g.queue_free()
	print("Baked the town into ", BAKE_DIR, " (",
		buildings.get_child_count(), " buildings). Detach the generator script from the root next.")


## Plain nodes belong to the scene root; every instance owns its own children.
func _own_instances(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		if String(c.scene_file_path) != "":
			_set_owner_deep(c, c)
		else:
			_own_instances(c, root)


func _set_owner_deep(n: Node, o: Node) -> void:
	for c in n.get_children():
		c.owner = o
		_set_owner_deep(c, o)


## Saves `node` as a scene (or reuses `packed`) and swaps it for an instance.
func _bake_node(node: Node3D, path: String, new_parent: Node, root: Node, packed: PackedScene = null) -> Node3D:
	if packed == null:
		_set_owner_deep(node, node)
		var ps := PackedScene.new()
		if ps.pack(node) != OK:
			push_error("Could not pack " + String(node.name))
			return null
		ResourceSaver.save(ps, path)
		packed = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
	var inst := packed.instantiate() as Node3D
	inst.name = node.name
	inst.transform = node.transform
	node.get_parent().remove_child(node)
	node.queue_free()
	new_parent.add_child(inst)
	inst.owner = root
	return inst


## Readable names instead of @MeshInstance3D@1234.
func _rename_unnamed(n: Node) -> void:
	var counts := {}
	for c in n.get_children():
		if String(c.name).begins_with("@"):
			var cls := c.get_class()
			counts[cls] = int(counts.get(cls, 0)) + 1
			c.name = "%s_%d" % [cls, counts[cls]]
		_rename_unnamed(c)


## Saves every distinct material once to materials/diorama/ and shares the file.
func _share_materials(g: Node) -> void:
	var done := {}
	var used := {}
	for mi in g.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = _shared_material(mi.material_override, done, used)
		var mesh: Mesh = mi.mesh
		if mesh is ArrayMesh:
			for s in mesh.get_surface_count():
				mesh.surface_set_material(s, _shared_material(mesh.surface_get_material(s), done, used))
		elif mesh is PrimitiveMesh:
			mesh.material = _shared_material(mesh.material, done, used)


func _shared_material(m: Material, done: Dictionary, used: Dictionary) -> Material:
	if m == null or m is not BaseMaterial3D:
		return m
	if done.has(m):
		return done[m]
	var bm := m as BaseMaterial3D
	if bm.resource_path != "" and not bm.resource_path.contains("::"):
		done[m] = m
		return m
	var base := "mat_water" if (m as StandardMaterial3D).albedo_texture != null \
		else "mat_%s%s" % [bm.albedo_color.to_html(false), "_emit" if bm.emission_enabled else ""]
	var count := int(used.get(base, 0))
	used[base] = count + 1
	var file := base if count == 0 else "%s_%d" % [base, count + 1]
	var path := "%s/%s.tres" % [BAKE_MAT_DIR, file]
	m.take_over_path(path)
	ResourceSaver.save(m, path)
	done[m] = m
	return m
