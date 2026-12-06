@tool
class_name Building
extends Node3D
## A grey-box building generated from a few numbers: walls, windows, door, roof,
## collision and a navigation obstacle.
##
## When the real 3D model arrives, add it as a child named "Model" holding nodes
## named "BackWalls", "FrontWalls" and "Roof": the grey box is then skipped and
## the cutaway fades the model's "Roof" and "FrontWalls". Collision, the
## navigation obstacle and the door still come from `size` and `door_side`.
##
## The camera looks from +X +Z, so the +X and +Z walls are the front walls
## (the ones the cutaway fades).

enum RoofType { HIP, GABLE_X, GABLE_Z, FLAT, SPIRE }
enum DoorSide { PLUS_X, PLUS_Z }

const WALL := 0.2
const LAYER_BUILDING := 1 << 1
const LAYER_INTERACT := 1 << 3
const MODEL_NODE := "Model"
const DOOR_DISABLED := preload("res://art/materials/m_door_disabled.tres")
const FADE_SHADER := preload("res://art/shaders/greyable_fade.gdshader")
const WATERCOLOR_SHADER := preload("res://art/shaders/watercolor_building.gdshader")
const WATERCOLOR_FADE_SHADER := preload("res://art/shaders/watercolor_building_fade.gdshader")
const LIT_WINDOW := preload("res://art/materials/m_window_lit.tres")
## How wide the glow round a lit window is (metres).
const HALO_SIZE := 1.8
const PLINTH := preload("res://art/materials/m_wall_plinth.tres")
const CORNICE := preload("res://art/materials/m_wall_cornice.tres")
const DOOR_WIDTH := 1.1
const WINDOW_WIDTH := 0.55
## Clear wall kept between the door and the nearest window. The door stands out
## of the wall, so from the camera's high angle a tighter window looks as if it
## overlaps it.
const DOOR_WINDOW_GAP := 0.4
## Strips per roof slope, from the eave up to the ridge.
const ROOF_STEPS := 12
## How far the roof lifts while the building opens.
const ROOF_LIFT := 1.5

@export var building_id := ""
@export var display_name := ""
@export var enterable := false
## Phase that unlocks this building's door (0 = never needed).
@export var unlock_phase := 0
## The dollhouse room shown when the spy goes in.
@export var interior_scene: PackedScene
## Said when a decorative building's door is clicked.
@export var closed_line := "Nobody answers. Nothing to see here."
## What the door says while the building is not unlocked yet (empty: "... is locked. Follow
## the lead first."). The Town Hall uses it to point at the notice by the door in case 1.
@export var locked_line := ""

@export_group("Shape")
@export var size := Vector3(6, 4, 6):
	set(v):
		size = v
		_queue_rebuild()
@export var roof := RoofType.HIP:
	set(v):
		roof = v
		_queue_rebuild()
@export var roof_height := 2.0:
	set(v):
		roof_height = v
		_queue_rebuild()
## How much the roof slopes sag inward: 0 is straight, 1 is a deep curve
## (steeper under the ridge, gentler toward the eaves).
@export_range(0.0, 1.0, 0.05) var roof_curve := 0.45:
	set(v):
		roof_curve = v
		_queue_rebuild()
## How strongly the slopes flick up toward the eaves, for a playful, tent-like
## roof (world units of curve). The eave edge itself stays at the top of the wall,
## so the roof has no thickness there. 0 keeps the slopes plain.
@export_range(0.0, 1.0, 0.05) var eave_lift := 0.35:
	set(v):
		eave_lift = v
		_queue_rebuild()
## The band under the roof on all four walls. Off, the walls run straight up
## into the roof (with overhang 0, roof and walls read as one piece).
@export var cornice := true:
	set(v):
		cornice = v
		_queue_rebuild()
@export var overhang := 0.3:
	set(v):
		overhang = v
		_queue_rebuild()
@export var door_side := DoorSide.PLUS_Z:
	set(v):
		door_side = v
		_queue_rebuild()
## Door position along its wall, from the wall's center.
@export var door_offset := 0.0:
	set(v):
		door_offset = v
		_queue_rebuild()
@export var windows := true:
	set(v):
		windows = v
		_queue_rebuild()
## Windows per floor on each side (0 = as many as fit).
@export_range(0, 12) var window_columns := 0:
	set(v):
		window_columns = v
		_queue_rebuild()
## Share of the windows that glow (picked from the building position, so it is stable).
## Not used when lit_window_list has any entries.
@export_range(0.0, 1.0) var lit_windows := 0.15:
	set(v):
		lit_windows = v
		_queue_rebuild()
## Exactly which windows glow, by number. Windows are numbered from 0: first the +Z
## wall (the one facing the sea front), ground floor up, left to right; then the +X
## wall the same way. Windows left out beside the door get no number.
@export var lit_window_list: PackedInt32Array = PackedInt32Array():
	set(v):
		lit_window_list = v
		_queue_rebuild()
## Windows left out (a blank wall instead), by the same numbers. They keep their
## number, so the others do not move.
@export var skipped_window_list: PackedInt32Array = PackedInt32Array():
	set(v):
		skipped_window_list = v
		_queue_rebuild()
## Curved baroque gable on the +Z wall (the chapel): a parapet that rises above
## the roof in S-curves to a round top, with a trim along its edge and a window.
@export var scalloped_front := false:
	set(v):
		scalloped_front = v
		_queue_rebuild()

@export_group("Materials")
@export var wall_material: Material = preload("res://art/materials/m_bld_wall.tres"):
	set(v):
		wall_material = v
		_queue_rebuild()
@export var roof_material: Material = preload("res://art/materials/m_bld_roof_terracotta.tres"):
	set(v):
		roof_material = v
		_queue_rebuild()
@export var window_material: Material = preload("res://art/materials/m_window_night.tres"):
	set(v):
		window_material = v
		_queue_rebuild()
@export var door_material: Material = preload("res://art/materials/m_bld_door.tres"):
	set(v):
		door_material = v
		_queue_rebuild()

var back_walls: Node3D
var front_walls: Node3D
var roof_node: Node3D
var door_area: Area3D

var _gen: Node3D
var _pending := false
var _rng := RandomNumberGenerator.new()
# Number of the next window made (see lit_window_list).
var _window_index := 0
# The glows in front of the lit windows (LightHalo).
var _halos: Array[LightHalo] = []
var _fade_materials := {}
## The door's meshes, so the door can be greyed out while it is not the lead.
var _door_meshes: Array[MeshInstance3D] = []
var _door_enabled := true
var _roof_base_y := 0.0


func _ready() -> void:
	_rebuild()


## Where the spy stands to use the door, in global space.
func get_door_point() -> Vector3:
	return to_global(_door_local() + _door_normal() * 1.2)


## Just above the door, in global space (where the lead indicator floats).
func get_door_top() -> Vector3:
	return to_global(_door_local() + Vector3(0, 3.0, 0) + _door_normal() * 0.4)


## A door that is not the next lead looks grey and switched off.
func set_door_enabled(on: bool) -> void:
	_door_enabled = on
	var mat: Material = door_material if on else DOOR_DISABLED
	for mi in _door_meshes:
		if is_instance_valid(mi) and mi.mesh is ArrayMesh:
			(mi.mesh as ArrayMesh).surface_set_material(0, mat)


func _door_normal() -> Vector3:
	return Vector3.RIGHT if door_side == DoorSide.PLUS_X else Vector3.BACK


func _door_local() -> Vector3:
	if door_side == DoorSide.PLUS_X:
		return Vector3(size.x / 2.0, 0.0, door_offset)
	return Vector3(door_offset, 0.0, size.z / 2.0)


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
	# Generated nodes get no owner, so they are never saved into the scene file.
	_door_meshes.clear()
	_halos.clear()
	_gen = Node3D.new()
	_gen.name = "_Generated"
	add_child(_gen)
	var model := get_node_or_null(MODEL_NODE)
	if model:
		back_walls = model.get_node_or_null("BackWalls")
		front_walls = model.get_node_or_null("FrontWalls")
		roof_node = model.get_node_or_null("Roof")
	else:
		_build_greybox()
	_roof_base_y = roof_node.position.y if roof_node else 0.0
	_tag_meshes()
	set_door_enabled(_door_enabled)
	_build_collision()
	# Every building has a clickable door: decorative ones answer with closed_line.
	door_area = _build_door_area()


## The point the camera looks at while the building opens.
func get_focus_point() -> Vector3:
	return to_global(Vector3(0, size.y * 0.4, 0))


## How far to zoom in so the building fills the screen.
func get_focus_zoom() -> float:
	return maxf(size.x, size.z) * 1.5 + 2.0


## The cutaway: 1 is solid, 0 is roof and front walls gone. While fading, those
## meshes use a see-through copy of their material; at 1 the originals return.
func set_cutaway(amount: float) -> void:
	var opaque := amount >= 0.999
	for part in [roof_node, front_walls]:
		if part == null:
			continue
		for mi in part.find_children("*", "MeshInstance3D", true, false):
			_fade_mesh(mi, amount, opaque)
	if roof_node:
		roof_node.position.y = _roof_base_y + (1.0 - amount) * ROOF_LIFT
	_show_halos(opaque)


## Fades the whole building, for when it stands between the camera and the
## building being entered. At 0 it is hidden (shadow included).
func set_ghost(amount: float) -> void:
	var opaque := amount >= 0.999
	for part in [back_walls, front_walls, roof_node]:
		if part == null:
			continue
		part.visible = amount > 0.01
		for mi in part.find_children("*", "MeshInstance3D", true, false):
			_fade_mesh(mi, amount, opaque)
	_show_halos(opaque)


## Greys the whole building out and makes it see-through, for while the spy is
## inside another building: the town stays in place around the room.
## `alpha` is how solid it stays (0 gone, 1 solid). Off puts the real look back.
func set_greyout(on: bool, alpha := 0.35) -> void:
	for mi in find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or m is LightHalo:
			continue
		for i in m.mesh.get_surface_count():
			if not on:
				m.set_surface_override_material(i, null)
				continue
			var grey := _fade_material(m.mesh.surface_get_material(i))
			grey.set_shader_parameter("fade", alpha)
			grey.set_shader_parameter("force_grey", 1.0)
			m.set_surface_override_material(i, grey)


## Off while the spy is inside a room standing on the island: the buildings
## around it (and this one, if it is the one entered) must not catch clicks or
## block the magnifier's line of sight to the room's clues. On puts it back.
func set_solid(on: bool) -> void:
	for node in find_children("*", "CollisionObject3D", true, false):
		var co := node as CollisionObject3D
		if not co.has_meta("solid_layer"):
			co.set_meta("solid_layer", co.collision_layer)
		co.collision_layer = co.get_meta("solid_layer") if on else 0


## How far the footprint reaches across the screen, from the center.
func get_screen_half_width() -> float:
	return (size.x + size.z) / 2.0 * 0.7072


func _fade_mesh(mi: MeshInstance3D, amount: float, opaque: bool) -> void:
	if mi.mesh == null:
		return
	for i in mi.mesh.get_surface_count():
		if opaque:
			mi.set_surface_override_material(i, null)
			continue
		var fade := _fade_material(mi.mesh.surface_get_material(i))
		fade.set_shader_parameter("fade", amount)
		mi.set_surface_override_material(i, fade)


func _fade_material(base: Material) -> ShaderMaterial:
	var fade: ShaderMaterial = _fade_materials.get(base)
	if fade == null:
		fade = ShaderMaterial.new()
		var watercolor: bool = base is ShaderMaterial and base.shader == WATERCOLOR_SHADER
		fade.shader = WATERCOLOR_FADE_SHADER if watercolor else FADE_SHADER
		_fade_materials[base] = fade
	# The surrounding-town view turns this on after the base settings are copied.
	fade.set_shader_parameter("force_grey", 0.0)
	if base is ShaderMaterial and base.shader:
		# Copy every setting (colour state, grime, wobble) so the fade matches.
		for u in base.shader.get_shader_uniform_list():
			var v = base.get_shader_parameter(u.name)
			if v != null:
				fade.set_shader_parameter(u.name, v)
	elif base is StandardMaterial3D:
		fade.set_shader_parameter("albedo", base.albedo_color)
	return fade


## Tells the watercolor shaders about each mesh (instance uniforms, so the
## materials stay shared): its local bounding box for the edge grime and the
## outline, and the ground height for the floor dirt. Works for the grey box and
## for an imported "Model" alike.
## Budget: every mesh whose material has instance uniforms takes 16 slots of a
## 4096-slot buffer (GL Compatibility), so at most ~250 such meshes can exist at
## once. Keep the watercolor shader on the big pieces (walls, roofs, doors);
## small, many-times-repeated parts (windows, trim) use plain greyable materials.
func _tag_meshes() -> void:
	var ground := global_position.y if is_inside_tree() else position.y
	for mi in find_children("*", "MeshInstance3D", true, false):
		# Only meshes painted with the watercolor shader: setting these on any
		# other mesh would still use up instance slots.
		if not _uses_watercolor(mi):
			continue
		var box: AABB = mi.get_aabb()
		mi.set_instance_shader_parameter("edge_box_center", box.get_center())
		mi.set_instance_shader_parameter("edge_box_half", box.size * 0.5)
		mi.set_instance_shader_parameter("ground_y", ground)


func _uses_watercolor(mi: MeshInstance3D) -> bool:
	var mats: Array[Material] = [mi.material_override]
	if mi.mesh:
		for i in mi.mesh.get_surface_count():
			mats.append(mi.get_surface_override_material(i))
			mats.append(mi.mesh.surface_get_material(i))
	for m in mats:
		if m is ShaderMaterial and (m.shader == WATERCOLOR_SHADER or m.shader == WATERCOLOR_FADE_SHADER):
			return true
	return false


# --- grey box ---------------------------------------------------------------

func _build_greybox() -> void:
	var w := size.x
	var h := size.y
	var d := size.z
	back_walls = _group("BackWalls")
	front_walls = _group("FrontWalls")
	roof_node = _group("Roof")
	_box(back_walls, Vector3(w, 0.1, d), Vector3(0, 0.05, 0), wall_material)
	_box(back_walls, Vector3(WALL, h, d), Vector3(-w / 2 + WALL / 2, h / 2, 0), wall_material)
	_box(back_walls, Vector3(w, h, WALL), Vector3(0, h / 2, -d / 2 + WALL / 2), wall_material)
	_box(front_walls, Vector3(WALL, h, d), Vector3(w / 2 - WALL / 2, h / 2, 0), wall_material)
	_box(front_walls, Vector3(w, h, WALL), Vector3(0, h / 2, d / 2 - WALL / 2), wall_material)
	_add_trim()
	_rng.seed = hash(Vector2(position.x, position.z))
	_window_index = 0
	if windows:
		_add_windows(DoorSide.PLUS_Z)
		_add_windows(DoorSide.PLUS_X)
	# Arched door; deep enough to stand proud of the plinth band.
	_add_arched(DoorSide.PLUS_Z if door_side == DoorSide.PLUS_Z else DoorSide.PLUS_X,
		door_offset, 1.0, DOOR_WIDTH, 2.0, 0.3, door_material)
	if scalloped_front:
		_add_scallops()
	_add_roof()


func _add_windows(side: DoorSide) -> void:
	var along := size.x if side == DoorSide.PLUS_Z else size.z
	var floors := maxi(1, int(size.y / 2.6))
	var count := window_columns if window_columns > 0 else maxi(1, int((along - 0.8) / 1.6))
	var spacing := along / float(count + 1)
	# Ground-floor windows closer than this (centre to centre) to the door are left out.
	var door_clear := (DOOR_WIDTH + WINDOW_WIDTH) / 2.0 + DOOR_WINDOW_GAP
	for f in floors:
		var y := 1.6 + f * 2.6
		if y + 0.45 > size.y - 0.2:
			continue
		for i in count:
			var t := -along / 2.0 + spacing * (i + 1)
			if f == 0 and side == door_side and absf(t - door_offset) < door_clear:
				continue
			var lit := _rng.randf() < lit_windows
			if not lit_window_list.is_empty():
				lit = _window_index in lit_window_list
			var skipped := _window_index in skipped_window_list
			_window_index += 1
			if skipped:
				continue
			_add_arched(side, t, y, WINDOW_WIDTH, 0.85, 0.06, LIT_WINDOW if lit else window_material)
			if lit:
				_add_halo(_face_pos(side, t, y), _face_normal(side))


## A plinth band at the base and a cornice band under the roof, on all four sides.
## The back sides go with BackWalls and the front sides with FrontWalls, so the
## cutaway still fades the right ones.
func _add_trim() -> void:
	var w := size.x
	var d := size.z
	var h := size.y
	var pl := 0.16 # how far the plinth stands out
	var co := 0.24
	_box(back_walls, Vector3(w + pl, 0.35, pl), Vector3(0, 0.175, -d / 2 - pl / 4), PLINTH)
	_box(back_walls, Vector3(pl, 0.35, d + pl), Vector3(-w / 2 - pl / 4, 0.175, 0), PLINTH)
	_box(front_walls, Vector3(pl, 0.35, d + pl), Vector3(w / 2 + pl / 4, 0.175, 0), PLINTH)
	_box(front_walls, Vector3(w + pl, 0.35, pl), Vector3(0, 0.175, d / 2 + pl / 4), PLINTH)
	if not cornice:
		return
	_box(back_walls, Vector3(w + co, 0.22, co), Vector3(0, h - 0.11, -d / 2 - co / 4), CORNICE)
	_box(back_walls, Vector3(co, 0.22, d + co), Vector3(-w / 2 - co / 4, h - 0.11, 0), CORNICE)
	_box(front_walls, Vector3(co, 0.22, d + co), Vector3(w / 2 + co / 4, h - 0.11, 0), CORNICE)
	_box(front_walls, Vector3(w + co, 0.22, co), Vector3(0, h - 0.11, d / 2 + co / 4), CORNICE)


## An arched opening (rectangle plus half-round top) centred at height `y`.
## An arched door or window: one flat slab, a rectangle with a half circle on top,
## standing `depth` out of the wall. One mesh, so the front is a single flat face
## (two overlapping pieces fought over the same plane and read as bumpy).
func _add_arched(side: DoorSide, t: float, y: float, w: float, h: float, depth: float, mat: Material) -> void:
	var r := w / 2.0
	var bottom := y - h / 2.0
	var spring := bottom + h - r # where the arch starts
	var outline := PackedVector2Array([Vector2(-r, bottom), Vector2(r, bottom), Vector2(r, spring)])
	const ARCH_STEPS := 16
	for i in range(1, ARCH_STEPS):
		var a := PI * float(i) / ARCH_STEPS
		outline.append(Vector2(cos(a) * r, spring + sin(a) * r))
	outline.append(Vector2(-r, spring))
	var mi := _extrude(outline, -depth / 2.0, depth / 2.0, mat, "Arched", front_walls)
	mi.position = _face_pos(side, t, 0.0)
	if side == DoorSide.PLUS_X:
		mi.rotation_degrees = Vector3(0, 90, 0)
	if mat == door_material:
		_door_meshes.append(mi)


## The chapel's curved gable on the +Z wall: from the shoulders at the wall's
## corners an S-curve runs in to a narrower step, a second S-curve runs in again,
## and a round top, nearly a full circle, crowns it. It stands in front of the
## roof's gable end and is taller than the roof, so the roof hides behind it.
## Sizes are in metres above the wall (x from the middle).
func _add_scallops() -> void:
	var half := size.x / 2.0
	# The ridge meets the gable at the middle of the round top.
	var height := roof_height + 0.6
	var r := 0.6
	var centre := Vector2(0.0, height - r)
	# The circle runs on past its widest point to 30 degrees below it, so it
	# narrows into a neck where the second S-curve joins.
	var join_angle := deg_to_rad(-30.0)
	var join := centre + Vector2(cos(join_angle), sin(join_angle)) * r
	var tangent := Vector2(-sin(join_angle), cos(join_angle))
	var shoulder := Vector2(half, 0.5)
	var step_x := half * 0.62
	var step_low := Vector2(step_x, 1.4)
	var step_high := Vector2(step_x, 1.65)
	var unit: Array[Vector2] = [Vector2(half, 0.0), shoulder]
	unit.append_array(_bezier(shoulder, shoulder + Vector2(0.0, 0.6), step_low - Vector2(0.0, 0.5), step_low, 12))
	unit.append(step_high)
	unit.append_array(_bezier(step_high, step_high + Vector2(0.0, 0.45), join - tangent * 0.35, join, 12))
	for i in range(1, 21):
		var a := lerpf(join_angle, PI / 2.0, float(i) / 20.0)
		unit.append(centre + Vector2(cos(a), sin(a)) * r)
	# Right half from the bottom corner to the top, then the left half mirrored back down.
	var right := PackedVector2Array()
	for u in unit:
		right.append(Vector2(u.x, size.y + u.y))
	var outline := right.duplicate()
	for i in range(right.size() - 2, -1, -1):
		outline.append(Vector2(-right[i].x, right[i].y))
	# Both gable ends get one, in front of the roof's end (the roof reaches 0.1
	# past the wall); the trim along the top edge stands a little proud.
	var band := Geometry2D.offset_polyline(outline, 0.07, Geometry2D.JOIN_ROUND, Geometry2D.END_BUTT)
	var front := size.z / 2.0 + 0.15
	_extrude(outline, front - 0.4, front, wall_material, "Gable", front_walls)
	_extrude(outline, -front, -front + 0.4, wall_material, "GableBack", back_walls)
	for poly in band:
		_extrude(poly, front - 0.3, front + 0.06, CORNICE, "GableTrim", front_walls)
		_extrude(poly, -front - 0.06, -front + 0.3, CORNICE, "GableTrimBack", back_walls)
	# One window like the others, on the front, in the lower part of the gable.
	var before := front_walls.get_child_count()
	# It has no number: with lit_window_list set, only the listed windows glow.
	var lit := _rng.randf() < lit_windows and lit_window_list.is_empty()
	var m: Material = LIT_WINDOW if lit else window_material
	_add_arched(DoorSide.PLUS_Z, 0.0, size.y + 1.3, 0.55, 0.85, 0.06, m)
	for i in range(before, front_walls.get_child_count()):
		(front_walls.get_child(i) as Node3D).position.z = front
	if lit:
		_add_halo(Vector3(0.0, size.y + 1.3, front), Vector3.BACK)


func _bezier(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, steps: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in range(1, steps + 1):
		var t := float(i) / steps
		var u := 1.0 - t
		out.append(u * u * u * p0 + 3.0 * u * u * t * p1 + 3.0 * u * t * t * p2 + t * t * t * p3)
	return out


## A flat shape in x, y (building space) made solid from z0 to z1, into `parent`.
func _extrude(poly: PackedVector2Array, z0: float, z1: float, mat: Material, mesh_name: String, parent: Node3D) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := Geometry2D.triangulate_polygon(poly)
	for t in range(0, tris.size(), 3):
		for z in [z1, z0]:
			var n := Vector3(0, 0, 1.0 if z == z1 else -1.0)
			_add_tri(st, _xyz(poly[tris[t]], z), _xyz(poly[tris[t + 1]], z), _xyz(poly[tris[t + 2]], z), n)
	var ccw := not Geometry2D.is_polygon_clockwise(poly)
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var d := b - a
		if d.length() < 0.0001:
			continue
		# Outward is to the right of a counter-clockwise outline.
		var n2 := Vector2(d.y, -d.x).normalized() * (1.0 if ccw else -1.0)
		var n := Vector3(n2.x, n2.y, 0.0)
		_add_tri(st, _xyz(a, z1), _xyz(b, z1), _xyz(b, z0), n)
		_add_tri(st, _xyz(a, z1), _xyz(b, z0), _xyz(a, z0), n)
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = mesh
	parent.add_child(mi)
	return mi


func _xyz(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x, p.y, z)


## One flat-shaded triangle facing `n` (Godot draws clockwise faces as the front).
func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
	for v: Vector3 in [a, b, c]:
		st.set_normal(n)
		st.set_uv(Vector2(v.x + v.z, -v.y) * 0.25)
		st.add_vertex(v)


## A glow in front of a lit window centred at `at` (local), on a wall facing
## `normal`. It hangs under the generated node, outside the walls and roof, so
## their fades leave it alone.
func _add_halo(at: Vector3, normal: Vector3) -> void:
	var halo := LightHalo.make(HALO_SIZE, normal)
	halo.position = at
	_gen.add_child(halo)
	_halos.append(halo)


## The window glows go while the building fades (cutaway, ghost) and come back with it.
func _show_halos(on: bool) -> void:
	for halo in _halos:
		if is_instance_valid(halo):
			halo.visible = on


func _face_normal(side: DoorSide) -> Vector3:
	return Vector3.BACK if side == DoorSide.PLUS_Z else Vector3.RIGHT


func _face_pos(side: DoorSide, t: float, y: float) -> Vector3:
	return Vector3(t, y, size.z / 2.0) if side == DoorSide.PLUS_Z else Vector3(size.x / 2.0, y, t)


func _add_roof() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "RoofMesh"
	mi.position.y = size.y
	roof_node.add_child(mi)
	var o := overhang
	match roof:
		RoofType.FLAT:
			var bm := BoxMesh.new()
			bm.size = Vector3(size.x + 2 * o, 0.25, size.z + 2 * o)
			bm.material = roof_material
			mi.mesh = bm
			mi.position.y += 0.125
		RoofType.HIP, RoofType.SPIRE:
			mi.mesh = _roof_mesh(size.x + 2 * o, size.z + 2 * o, roof_height, false, false)
		RoofType.GABLE_X:
			mi.mesh = _roof_mesh(size.x + 0.2, size.z + 2 * o, roof_height, true, true)
		RoofType.GABLE_Z:
			mi.mesh = _roof_mesh(size.x + 2 * o, size.z + 0.2, roof_height, true, false)


## A hip roof (ridge shorter than the long side, or a pyramid when square), or a
## gable roof (ridge the full length, triangular ends painted like the walls).
## The slopes sag by `roof_curve` and flick up at the eaves by `eave_lift`.
func _roof_mesh(W: float, D: float, H: float, gable: bool, ridge_x: bool) -> ArrayMesh:
	var hx := W / 2.0
	var hz := D / 2.0
	var a := Vector3(-hx, 0, -hz)
	var b := Vector3(hx, 0, -hz)
	var c := Vector3(hx, 0, hz)
	var e := Vector3(-hx, 0, hz)
	var along_x := ridge_x if gable else W >= D
	var p1: Vector3
	var p2: Vector3
	if along_x:
		var r := hx if gable else (W - D) / 2.0
		p1 = Vector3(-r, H, 0)
		p2 = Vector3(r, H, 0)
	else:
		var q := hz if gable else (D - W) / 2.0
		p1 = Vector3(0, H, -q)
		p2 = Vector3(0, H, q)

	var slopes := SurfaceTool.new()
	slopes.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ends := SurfaceTool.new()
	ends.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Each slope runs from its eave edge up to the ridge; a hip end's ridge is a
	# single point. Shared hip edges use the same profile, so the slopes meet.
	if along_x:
		_curved_slope(slopes, e, c, p1, p2, Vector3.BACK)
		_curved_slope(slopes, b, a, p2, p1, Vector3.FORWARD)
		if gable:
			_curved_gable(ends, c, b, p2, Vector3.RIGHT)
			_curved_gable(ends, a, e, p1, Vector3.LEFT)
		else:
			_curved_slope(slopes, c, b, p2, p2, Vector3.RIGHT)
			_curved_slope(slopes, a, e, p1, p1, Vector3.LEFT)
	else:
		_curved_slope(slopes, c, b, p2, p1, Vector3.RIGHT)
		_curved_slope(slopes, a, e, p1, p2, Vector3.LEFT)
		if gable:
			_curved_gable(ends, e, c, p2, Vector3.BACK)
			_curved_gable(ends, b, a, p1, Vector3.FORWARD)
		else:
			_curved_slope(slopes, e, c, p2, p2, Vector3.BACK)
			_curved_slope(slopes, b, a, p1, p1, Vector3.FORWARD)
	_poly(slopes, [a, b, c, e], Vector3.DOWN)

	var mesh := slopes.commit()
	mesh.surface_set_material(0, roof_material)
	if gable:
		ends.commit(mesh)
		mesh.surface_set_material(1, wall_material)
	return mesh


## Height of the roof at `s` (0 at the eave, 1 at the ridge) for a ridge `h`
## above the eave: a gentle inward sag, plus a curve that makes the slope flick up
## toward the eave. Both ends stay put (0 at the eave, `h` at the ridge), so the
## eave edge is thin, with no band under it.
func _roof_height(s: float, h: float) -> float:
	var t := 1.0 - s
	return maxf(0.0, h * (s - roof_curve * s * t) + eave_lift * (pow(t, 4.0) - t))


## The point `s` of the way from eave point `eave` up to ridge point `top`.
func _roof_point(eave: Vector3, top: Vector3, s: float) -> Vector3:
	var p := eave.lerp(top, s)
	p.y = eave.y + _roof_height(s, top.y - eave.y)
	return p


## One curved slope from its eave edge (e0 to e1) up to its ridge (t0 to t1,
## the same point for a hip end), cut into ROOF_STEPS strips. Each strip is a
## flat trapezoid; the normals are blended across strips so the slope shades as
## one smooth curve, while the hip edges between slopes stay sharp.
func _curved_slope(st: SurfaceTool, e0: Vector3, e1: Vector3, t0: Vector3, t1: Vector3, outward: Vector3) -> void:
	var left: Array[Vector3] = []
	var right: Array[Vector3] = []
	for i in ROOF_STEPS + 1:
		var s := float(i) / ROOF_STEPS
		left.append(_roof_point(e0, t0, s))
		right.append(_roof_point(e1, t1, s))
	var strip_n: Array[Vector3] = []
	for i in ROOF_STEPS:
		var across := right[i] - left[i]
		var up := (left[i + 1] + right[i + 1] - left[i] - right[i]) * 0.5
		var n := across.cross(up).normalized()
		if n.dot(outward) < 0.0:
			n = -n
		strip_n.append(n)
	var row_n: Array[Vector3] = []
	for i in ROOF_STEPS + 1:
		var below := strip_n[maxi(i - 1, 0)]
		var above := strip_n[mini(i, ROOF_STEPS - 1)]
		row_n.append((below + above).normalized())
	for i in ROOF_STEPS:
		var n := strip_n[i]
		_tri(st, [left[i], right[i], right[i + 1]], [row_n[i], row_n[i], row_n[i + 1]], n)
		_tri(st, [left[i], right[i + 1], left[i + 1]], [row_n[i], row_n[i + 1], row_n[i + 1]], n)


## A gable end whose two top edges follow the curved slopes: a fan from the
## middle of its base (the shape is star-shaped from there). The base corners
## come first and last, so the lifted eave tips stay closed underneath.
func _curved_gable(st: SurfaceTool, e0: Vector3, e1: Vector3, top: Vector3, outward: Vector3) -> void:
	var mid := (e0 + e1) * 0.5
	var edge: Array[Vector3] = [e0]
	for i in ROOF_STEPS + 1:
		edge.append(_roof_point(e0, top, float(i) / ROOF_STEPS))
	for i in range(ROOF_STEPS - 1, -1, -1):
		edge.append(_roof_point(e1, top, float(i) / ROOF_STEPS))
	edge.append(e1)
	for i in edge.size() - 1:
		_tri(st, [mid, edge[i], edge[i + 1]], [outward, outward, outward], outward)


## One triangle with per-vertex normals, wound clockwise as seen from the side
## `facing` points to (Godot's front face). Degenerate triangles are skipped.
static func _tri(st: SurfaceTool, v: Array[Vector3], n: Array[Vector3], facing: Vector3) -> void:
	var cr := (v[1] - v[0]).cross(v[2] - v[0])
	if cr.length_squared() < 1e-10:
		return
	var order := [0, 2, 1] if cr.dot(facing) > 0.0 else [0, 1, 2]
	for k in order:
		st.set_normal(n[k])
		st.add_vertex(v[k])


## Fan-triangulates a convex polygon with one flat normal facing `outward`.
## Godot draws clockwise triangles as front faces, so each triangle is ordered
## clockwise as seen from outside.
static func _poly(st: SurfaceTool, pts: Array, outward: Vector3) -> void:
	var p0: Vector3 = pts[0]
	var n := Vector3.ZERO
	for i in range(1, pts.size() - 1):
		n = (pts[i] - p0).cross(pts[i + 1] - p0)
		if n.length_squared() > 1e-8:
			break
	n = n.normalized()
	if n.dot(outward) < 0.0:
		n = -n
	for i in range(1, pts.size() - 1):
		var v1: Vector3 = pts[i]
		var v2: Vector3 = pts[i + 1]
		var cr := (v1 - p0).cross(v2 - p0)
		if cr.length_squared() < 1e-8:
			continue
		if cr.dot(n) > 0.0:
			var t := v1
			v1 = v2
			v2 = t
		for v in [p0, v1, v2]:
			st.set_normal(n)
			st.add_vertex(v)


# --- collision, navigation, door -------------------------------------------

func _build_collision() -> void:
	var total_h := size.y + (roof_height if roof != RoofType.FLAT else 0.25)
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = LAYER_BUILDING
	body.collision_mask = 0
	body.set_meta("building", self)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x, total_h, size.z)
	cs.shape = shape
	cs.position.y = total_h / 2.0
	body.add_child(cs)
	_gen.add_child(body)

	# Cuts the building's footprint out of the island's navigation mesh at bake time.
	var obstacle := NavigationObstacle3D.new()
	obstacle.name = "NavObstacle"
	obstacle.avoidance_enabled = false
	obstacle.affect_navigation_mesh = true
	obstacle.position.y = -0.5
	obstacle.height = total_h + 1.0
	var hx := size.x / 2.0
	var hz := size.z / 2.0
	obstacle.vertices = PackedVector3Array([
		Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz)])
	_gen.add_child(obstacle)


func _build_door_area() -> Area3D:
	var area := Area3D.new()
	area.name = "Door"
	area.collision_layer = LAYER_INTERACT
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta("building", self)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.6, 2.4, 1.6)
	cs.shape = shape
	area.add_child(cs)
	area.position = _door_local() + Vector3(0, 1.2, 0) + _door_normal() * 0.3
	_gen.add_child(area)
	return area


# --- helpers ----------------------------------------------------------------

func _group(group_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = group_name
	_gen.add_child(n)
	return n


func _box(parent: Node3D, box_size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box_size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	return mi
