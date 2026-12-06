class_name Hedge
extends Node3D
## A short hedge of round bushes that closes a gap between buildings, in the same
## green as every other bush (m_bush, darker than the planters' plants). It cuts
## its footprint out of the navigation mesh at bake time (like a Building does),
## so neither a click nor WASD can walk into the gap it closes.
##
## It stands along its own X axis, centred on its position; turn it with Y rotation.

const BUSH_MATERIAL := preload("res://art/materials/m_bush.tres")
const BUSH_RADIUS := 0.6
## How far apart the bushes stand along the hedge (m).
const SPACING := 0.8
## The blocked strip is this much longer than the hedge, and this deep (m).
const OBSTACLE_EXTRA := 0.6
const OBSTACLE_DEPTH := 1.0
const OBSTACLE_HEIGHT := 2.0

## Length of the hedge (m).
@export_range(0.5, 20.0, 0.1) var length := 2.0


func _ready() -> void:
	_build_bushes()
	_build_obstacle()


func _build_bushes() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = BUSH_RADIUS
	mesh.height = BUSH_RADIUS * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	mesh.material = BUSH_MATERIAL
	# The same bushes every run (seeded by the position), so the hedge does not change on reload.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2(position.x, position.z))
	var count := maxi(1, int(ceil(length / SPACING)))
	var step := length / float(count)
	for i in count:
		var bush := MeshInstance3D.new()
		bush.name = "Bush%d" % i
		bush.mesh = mesh
		var s := rng.randf_range(0.9, 1.2)
		bush.scale = Vector3(s, s * rng.randf_range(0.9, 1.15), s)
		bush.position = Vector3(-length / 2.0 + step * (i + 0.5), 0.3 + bush.scale.y * 0.1,
				rng.randf_range(-0.12, 0.12))
		add_child(bush)


## Cuts the hedge's strip out of the island's navigation mesh at bake time.
func _build_obstacle() -> void:
	var obstacle := NavigationObstacle3D.new()
	obstacle.name = "NavObstacle"
	obstacle.avoidance_enabled = false
	obstacle.affect_navigation_mesh = true
	obstacle.position.y = -0.5
	obstacle.height = OBSTACLE_HEIGHT
	var hx := length / 2.0 + OBSTACLE_EXTRA / 2.0
	var hz := OBSTACLE_DEPTH / 2.0
	obstacle.vertices = PackedVector3Array([
		Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz)])
	add_child(obstacle)
