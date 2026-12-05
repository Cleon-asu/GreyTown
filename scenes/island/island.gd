extends Node3D
## The island: bakes the walkable area at start and turns left clicks into walk
## targets. Clicking a building walks the spy to the ground beside it.

const LAYER_GROUND := 1 << 0
const LAYER_BUILDING := 1 << 1
const RAY_LENGTH := 500.0

@onready var nav_region: NavigationRegion3D = $NavRegion
@onready var spy: Spy = $Spy
@onready var marker: MeshInstance3D = $ClickMarker


func _ready() -> void:
	# Baked at runtime so the grey box can change freely. Buildings cut their
	# footprint out through their NavigationObstacle3D.
	nav_region.bake_navigation_mesh(false)
	spy.arrived.connect(marker.hide)


func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	var hit := _pick(click.position, LAYER_GROUND | LAYER_BUILDING)
	if hit.is_empty():
		return
	var p: Vector3 = hit.position
	var collider := hit.collider as CollisionObject3D
	if collider and collider.collision_layer & LAYER_BUILDING:
		p.y = 0.0
	var target := NavigationServer3D.map_get_closest_point(spy.get_navigation_map(), p)
	spy.walk_to(target)
	marker.call("show_at", target)
	get_viewport().set_input_as_handled()


func _pick(screen_pos: Vector2, mask: int) -> Dictionary:
	var cam := get_viewport().get_camera_3d()
	var from := cam.project_ray_origin(screen_pos)
	var to := from + cam.project_ray_normal(screen_pos) * RAY_LENGTH
	var query := PhysicsRayQueryParameters3D.create(from, to, mask)
	return get_world_3d().direct_space_state.intersect_ray(query)
