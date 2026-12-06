class_name Island
extends Node3D
## The island: bakes the walkable area at start, runs the siren, the crowd and
## the lead marker. Player input lives in main.gd.

const PAVING_TILE := preload("res://art/materials/m_paving_tile.tres")
const STONE := preload("res://art/materials/m_stone.tres")
const SOIL := preload("res://art/materials/m_soil.tres")
const PLANT := preload("res://art/materials/m_plant.tres")
const BLOOM := preload("res://art/materials/m_bloom.tres")
## The sea and its foam go grey while the spy is indoors, like the town around the
## room (the colourful toon sea would be the only colour outside).
const SEA_MATERIALS: Array[ShaderMaterial] = [
	preload("res://art/materials/m_sea.tres"),
	preload("res://art/materials/m_sea_foam.tres"),
]
## The paving covers x and z from -14.6 to 14.6; the promenade is the front strip.
const PAVED_HALF := 14.4
## Least distance between the centres of two paving tiles, so they never overlap.
const PAVER_SPACING := 0.85
const PROMENADE_Z := Vector2(11.5, 14.4)
## How close (m) the spy's centre comes to a street lamp's post.
const LAMP_BLOCK_RADIUS := 0.55
## Inside a room. The camera looks from +X +Z, so a box shows its +Z face on the
## left of the screen and its +X face on the right.
## Sun direction (degrees): from high up on the +Z side, so the left faces are lit
## and the right faces fall in the toon shadow band, and furniture drops a short
## shadow toward the back wall, where the camera can see it. Outside, the sun keeps
## its own direction from island.tscn.
## First number: height (-90 straight down, shorter shadows; -55 longer).
## Second: 0 lights the left faces; turn it toward 90 to light the right ones
## instead (both lit, same color, around 45).
const INDOOR_SUN_ROTATION := Vector3(-65, 10, 0)
## Sun strength inside. Lit faces get ambient + sun, shadowed ones ambient only.
const INDOOR_SUN_ENERGY := 0.8
## How bright the shadows are inside (the ambient light). Lower = darker shadows.
const INDOOR_AMBIENT_ENERGY := 0.3
## The rooms share the grey town's cool night look so they do not stand apart
## from the street outside: a blue-grey sun and shadow, the same filmic tonemap,
## and a firmer contrast. Saturation stays a little higher than outdoors so the
## clues still read.
const INDOOR_SUN_COLOR := Color(0.84, 0.89, 1.0)
const INDOOR_AMBIENT_COLOR := Color(0.66, 0.73, 0.9)
const INDOOR_EXPOSURE := 1.05
const INDOOR_CONTRAST := 1.25
const INDOOR_SATURATION := 0.8
## Outside, the sun in island.tscn is the colourful town's sun. While the town is
## grey (from the alert's drain until every colour is back) it turns to this
## direction (degrees), as the colour wave runs.
const GREY_SUN_ROTATION := Vector3(-67.9, 152.6, -167.9)

## The sky: the flat background colour, seen above the forest where the sea ends.
## The Sea plane's far edge sits just behind the forest, so it reads as the
## horizon. The sky turns with the sun when the town turns colourful.
## The tonemap and glow brighten the background, so these are set darker than
## they show: #0066ff shows as about #0d8cf3 (the art's sky is #008af4).
@export var sky_grey := Color(0.17, 0.23, 0.33)
@export var sky_bright := Color("#0066ff")

## The peaceful (colourful) town is lighter than the grey one: the environment
## turns to these as the town turns colourful, and back to the scene's own values
## (WorldEnvironment in island.tscn) when it goes grey. Exposure lifts the whole
## frame (sky included); ambient lifts the shadows; saturation is the colour strength;
## contrast above 1 deepens the darks (the grey town has more, for firm blacks).
@export var bright_exposure := 1.55
@export var bright_ambient_energy := 0.5
@export var bright_saturation := 1.0
@export var bright_contrast := 1.0

@onready var nav_region: NavigationRegion3D = $NavRegion
@onready var buildings: Node3D = $NavRegion/Buildings
@onready var spy: Spy = $Spy
@onready var rig: CameraRig = $CameraRig
@onready var marker: ClickMarker = $ClickMarker
@onready var lead_marker: LeadMarker = $LeadMarker
@onready var crowd: Node3D = $Crowd
@onready var siren: Node3D = $Siren
@onready var siren_light: OmniLight3D = $Siren/Light
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun: DirectionalLight3D = $Sun

var alert := false
## What the crowd is doing now (people who arrive later start in it).
var crowd_mode := Npc.Mode.CALM
var _t := 0.0
var _night_env: Environment
var _indoor_env: Environment
var _night_sun_color: Color
var _night_sun_energy: float
var _night_sun_rotation: Vector3
## Outdoor sun turns (quaternions): the colourful one from the scene, the one it
## is at now, and the tween between them.
var _bright_sun: Quaternion
var _outdoor_sun: Quaternion
var _sun_tween: Tween
var _sky_tween: Tween
var _look_tween: Tween
## The grey town's exposure, ambient energy, saturation and contrast (from island.tscn).
var _grey_look: Array[float] = []
var _indoor := false
var _paver_mm: MultiMesh
var _paver_xf: Array[Transform3D] = []
## Street details hidden while the spy is inside a room.
var _hidden_props: Array[Node3D] = []
## The town nodes set_town_visible(false) hid.
var _hidden_town: Array[Node3D] = []


func _ready() -> void:
	# Baked at runtime so the grey box can change freely. Buildings cut their
	# footprint out through their NavigationObstacle3D.
	_block_lamps()
	nav_region.bake_navigation_mesh(false)
	spy.arrived.connect(marker.hide)
	set_alert(false)
	_night_env = world_env.environment
	_night_sun_color = sun.light_color
	_night_sun_energy = sun.light_energy
	_bright_sun = sun.quaternion
	_outdoor_sun = _bright_sun if ColorFX.colourful else _grey_sun()
	_put_outdoor_sun()
	_night_env.background_color = sky_bright if ColorFX.colourful else sky_grey
	_grey_look = [_night_env.tonemap_exposure, _night_env.ambient_light_energy,
			_night_env.adjustment_saturation, _night_env.adjustment_contrast]
	_turn_look(ColorFX.colourful, 0.0)
	ColorFX.colourful_changed.connect(_on_colourful)
	_indoor_env = make_indoor_env()
	_build_pavers()
	_build_planters()


func _process(delta: float) -> void:
	if not alert:
		return
	_t += delta
	var k := 0.5 + 0.5 * sin(_t * 7.0)
	siren.scale = Vector3.ONE * (1.0 + 0.4 * k)
	siren_light.light_energy = 0.5 + 3.5 * k


## The dollhouse interiors keep a bright, readable daytime-style light; the
## island itself is the night look. main.gd swaps at the black of the fade.
func set_indoor(on: bool) -> void:
	_indoor = on
	world_env.environment = _indoor_env if on else _night_env
	for m in SEA_MATERIALS:
		m.set_shader_parameter("force_grey", 1.0 if on else 0.0)
	sun.light_color = INDOOR_SUN_COLOR if on else _night_sun_color
	sun.light_energy = INDOOR_SUN_ENERGY if on else _night_sun_energy
	if on:
		sun.rotation_degrees = INDOOR_SUN_ROTATION
	else:
		_put_outdoor_sun()


func _grey_sun() -> Quaternion:
	return Basis.from_euler(GREY_SUN_ROTATION * (PI / 180.0)).get_rotation_quaternion()


## Turns the outdoor sun to `to` over `duration` seconds, the shortest way round.
func _turn_sun(to: Quaternion, duration: float) -> void:
	if _sun_tween and _sun_tween.is_valid():
		_sun_tween.kill()
	if duration <= 0.0:
		_outdoor_sun = to
		_put_outdoor_sun()
		return
	_sun_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_sun_tween.tween_method(_sun_step.bind(_outdoor_sun, to), 0.0, 1.0, duration)


func _sun_step(t: float, from: Quaternion, to: Quaternion) -> void:
	_outdoor_sun = from.slerp(to, t)
	_put_outdoor_sun()


## Inside, the room keeps its own sun; the outdoor one waits for the way out.
func _put_outdoor_sun() -> void:
	if not _indoor:
		sun.quaternion = _outdoor_sun


func _on_colourful(on: bool, duration: float) -> void:
	_turn_sun(_bright_sun if on else _grey_sun(), duration)
	_turn_sky(sky_bright if on else sky_grey, duration)
	_turn_look(on, duration)


## The outdoor sky only; the rooms keep their own environment.
func _turn_sky(to: Color, duration: float) -> void:
	if _sky_tween and _sky_tween.is_valid():
		_sky_tween.kill()
	if duration <= 0.0:
		_night_env.background_color = to
		return
	_sky_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_sky_tween.tween_property(_night_env, "background_color", to, duration)


## The outdoor exposure, ambient, saturation and contrast: lighter while the town is colourful.
func _turn_look(on: bool, duration: float) -> void:
	if _look_tween and _look_tween.is_valid():
		_look_tween.kill()
	var to: Array[float] = _grey_look
	if on:
		to = [bright_exposure, bright_ambient_energy, bright_saturation, bright_contrast]
	if duration <= 0.0:
		_night_env.tonemap_exposure = to[0]
		_night_env.ambient_light_energy = to[1]
		_night_env.adjustment_saturation = to[2]
		_night_env.adjustment_contrast = to[3]
		return
	_look_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_look_tween.tween_property(_night_env, "tonemap_exposure", to[0], duration)
	_look_tween.tween_property(_night_env, "ambient_light_energy", to[1], duration)
	_look_tween.tween_property(_night_env, "adjustment_saturation", to[2], duration)
	_look_tween.tween_property(_night_env, "adjustment_contrast", to[3], duration)


## The rooms' environment (also used by the interior preview tool).
static func make_indoor_env() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.36, 0.6, 0.85)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = INDOOR_AMBIENT_COLOR
	env.ambient_light_energy = INDOOR_AMBIENT_ENERGY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = INDOOR_EXPOSURE
	env.adjustment_enabled = true
	env.adjustment_contrast = INDOOR_CONTRAST
	env.adjustment_saturation = INDOOR_SATURATION
	# Fog and glow on as outdoors (the fog with no density, so it does nothing):
	# in the Compatibility renderer they pick the variant every material is
	# compiled in, so an environment without them recompiled the whole scene on
	# the way into a room (a second or two, longer on the web).
	env.fog_enabled = true
	env.fog_density = 0.0
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 1.0
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 0.7
	return env


## Hides the town itself (ground, buildings, forest, sea, crowd, props) or
## shows it again; the spy, the camera, the markers, the sun and the clues stay.
## While the spy is inside a room the town is a still picture (TownSnapshot).
func set_town_visible(on: bool) -> void:
	if on:
		for n in _hidden_town:
			if is_instance_valid(n):
				n.visible = true
		_hidden_town.clear()
		return
	var keep := [spy, rig, marker, lead_marker, sun, get_node_or_null("Clues")]
	for n in get_children():
		var node := n as Node3D
		if node and node.visible and not keep.has(node):
			node.visible = false
			_hidden_town.append(node)


func set_alert(on: bool) -> void:
	alert = on
	siren.visible = on


func set_crowd_mode(mode: Npc.Mode) -> void:
	crowd_mode = mode
	for n in crowd.get_children():
		if n is Npc:
			n.set_mode(mode)


## True when a person standing at `pos` (feet) cannot be seen by the player: outside the
## camera's view by at least `margin` metres, or hidden behind a building. The crowd uses
## it to bring people in and to remove them without anyone noticing.
func is_unseen(pos: Vector3, margin := 1.5) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return true
	var mid := pos + Vector3.UP * 1.0
	var right := cam.global_basis.x * margin
	var up := cam.global_basis.y * margin
	var on_screen := false
	for p in [mid, mid + right + up, mid + right - up, mid - right + up, mid - right - up]:
		if cam.is_position_in_frustum(p):
			on_screen = true
			break
	if not on_screen:
		return true
	return is_behind_building(pos)


## True when a building stands between the camera and both the body and the head of a
## person at `pos` (feet), whatever the camera shows.
func is_behind_building(pos: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var space := get_world_3d().direct_space_state
	for h: float in [1.0, 1.9]:
		var from: Vector3 = pos + Vector3.UP * h
		var to_cam: Vector3 = cam.global_basis.z if cam.projection != Camera3D.PROJECTION_PERSPECTIVE \
				else (cam.global_position - from).normalized()
		var query := PhysicsRayQueryParameters3D.create(from, from + to_cam * 60.0, Building.LAYER_BUILDING)
		if space.intersect_ray(query).is_empty():
			return false
	return true


func get_building(id: String) -> Building:
	for b in buildings.get_children():
		if b is Building and b.building_id == id:
			return b
	return null


func show_lead(building_id: String) -> void:
	var b := get_building(building_id)
	# The flower sits on a door only when the spy can really go in. A lead that is
	# only a place to look at (the Town Hall notice) has no door indicator.
	# While a witness has not said where to go, the door shows nothing yet.
	var waiting := GameState.lead_pending()
	# Only a building that is already unlocked counts: the Town Hall has a room (from case 4)
	# but in case 1 its lead is just the notice by the door.
	var enterable := b != null and b.enterable and b.interior_scene != null and not waiting \
			and b.unlock_phase <= GameState.phase
	# The finale door (The Daily Tide) has no room: it opens the front page.
	if b != null and GameState.phase == GameState.FINALE and b.building_id == GameState.FINALE_BUILDING:
		enterable = not waiting
	if enterable:
		lead_marker.show_for(b)
	else:
		lead_marker.hide_marker()
	# Only a usable lead door looks open; every other door is grey.
	# Before the witness has spoken, the doors look as they always did.
	_set_doors(null if waiting else b, enterable)


func hide_lead() -> void:
	lead_marker.hide_marker()
	_set_doors(null)


## lead: the one door that stays normal (null: all doors normal). If the lead
## cannot be entered, every door is grey.
func _set_doors(lead: Building, usable := true) -> void:
	for n in buildings.get_children():
		var b := n as Building
		if b:
			b.set_door_enabled(lead == null or (usable and b == lead))


# --- street details ---------------------------------------------------------

## Hex paving tiles on the promenade and between the buildings (one MultiMesh).
func _build_pavers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var hex := CylinderMesh.new()
	hex.top_radius = 0.38
	hex.bottom_radius = 0.38
	hex.height = 0.02
	hex.radial_segments = 6
	hex.rings = 1
	hex.material = PAVING_TILE
	var spots: Array[Transform3D] = []
	var guard := 0
	while spots.size() < 170 and guard < 20000:
		guard += 1
		var p := Vector3(rng.randf_range(-PAVED_HALF, PAVED_HALF), 0.02, 0.0)
		if spots.size() < 80:
			p.z = rng.randf_range(PROMENADE_Z.x, PROMENADE_Z.y)
		else:
			p.z = rng.randf_range(-PAVED_HALF, PAVED_HALF)
			if _under_building(p):
				continue
		if _near_paver(p, spots):
			continue
		spots.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, PI / 3.0)), p))
	_paver_xf = spots
	var mm := MultiMesh.new()
	_paver_mm = mm
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = hex
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Pavers"
	mmi.multimesh = mm
	add_child(mmi)


## A room stands on the island while the spy is inside. Everything small that would poke up
## through its floor (paving tiles, planters, bushes, lamps) is hidden inside `rect` (world
## x and z) until show_street().
func hide_street_in(rect: Rect2) -> void:
	show_street()
	var local := Rect2(Vector2(to_local(Vector3(rect.position.x, 0.0, rect.position.y)).x,
			to_local(Vector3(rect.position.x, 0.0, rect.position.y)).z), rect.size)
	if _paver_mm:
		for i in _paver_xf.size():
			var p := _paver_xf[i].origin
			if local.has_point(Vector2(p.x, p.z)):
				_paver_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), p))
	for holder in [get_node_or_null("Props"), get_node_or_null("Planters"),
			get_node_or_null("NavRegion/Hedges")]:
		if holder == null:
			continue
		for n in holder.get_children():
			var node := n as Node3D
			if node and node.visible and local.has_point(Vector2(node.position.x, node.position.z)):
				node.visible = false
				_hidden_props.append(node)


func show_street() -> void:
	if _paver_mm:
		for i in _paver_xf.size():
			_paver_mm.set_instance_transform(i, _paver_xf[i])
	for n in _hidden_props:
		if is_instance_valid(n):
			n.visible = true
	_hidden_props.clear()


## True if a tile at p would touch one already laid (they are 0.76 m across).
func _near_paver(p: Vector3, spots: Array[Transform3D]) -> bool:
	for t in spots:
		if Vector2(t.origin.x - p.x, t.origin.z - p.z).length() < PAVER_SPACING:
			return true
	return false


func _under_building(p: Vector3) -> bool:
	for b in buildings.get_children():
		if b is Building:
			var d: Vector3 = p - to_local(b.global_position)
			if absf(d.x) < b.size.x / 2.0 + 0.7 and absf(d.z) < b.size.z / 2.0 + 0.7:
				return true
	return false


## A street lamp (a Props child holding a StreetLamp model) blocks only its post:
## a small ring cut out of the walkable area, so the spy walks round it, close by.
## Carved at its own size: a plain obstacle would grow by the agent radius (0.5 m).
func _block_lamps() -> void:
	for lamp in $Props.get_children():
		if not (lamp is Node3D and lamp.has_node("StreetLamp")):
			continue
		var obstacle := NavigationObstacle3D.new()
		obstacle.name = "LampPost_%s" % lamp.name
		obstacle.avoidance_enabled = false
		obstacle.affect_navigation_mesh = true
		obstacle.carve_navigation_mesh = true
		obstacle.height = 3.0
		var ring := PackedVector3Array()
		for i in 8:
			var a := TAU * i / 8.0
			ring.append(Vector3(cos(a), 0.0, sin(a)) * LAMP_BLOCK_RADIUS)
		obstacle.vertices = ring
		nav_region.add_child(obstacle)
		obstacle.global_position = (lamp as Node3D).global_position + Vector3.DOWN * 0.5


## Flower planters along the sea edge of the promenade (decoration only).
func _build_planters() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var pot := CylinderMesh.new()
	pot.top_radius = 0.62
	pot.bottom_radius = 0.5
	pot.height = 0.55
	pot.radial_segments = 10
	pot.rings = 1
	pot.material = STONE
	var soil := SphereMesh.new()
	soil.radius = 0.55
	soil.height = 0.5
	soil.radial_segments = 8
	soil.rings = 4
	soil.material = SOIL
	var leaves := SphereMesh.new()
	leaves.radius = 0.5
	leaves.height = 0.7
	leaves.radial_segments = 8
	leaves.rings = 4
	leaves.material = PLANT
	var bloom := SphereMesh.new()
	bloom.radius = 0.15
	bloom.height = 0.3
	bloom.radial_segments = 6
	bloom.rings = 3
	bloom.material = BLOOM
	var holder := Node3D.new()
	holder.name = "Planters"
	add_child(holder)
	for x in [-12.2, -6.0, 0.5, 6.8, 12.4]:
		var n := Node3D.new()
		n.name = "Planter"
		n.position = Vector3(x, 0.0, 14.0)
		n.scale = Vector3.ONE * 1.2
		holder.add_child(n)
		_part(n, pot, Vector3(0, 0.275, 0))
		_part(n, soil, Vector3(0, 0.55, 0))
		_part(n, leaves, Vector3(0, 0.78, 0))
		for i in 7:
			var a := rng.randf() * TAU
			var r := rng.randf_range(0.0, 0.4)
			_part(n, bloom, Vector3(cos(a) * r, rng.randf_range(0.95, 1.2), sin(a) * r))


func _part(parent: Node3D, mesh: Mesh, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
