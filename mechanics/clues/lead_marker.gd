class_name LeadMarker
extends Node3D
## The next lead: a coral pin floating over a building and a ring at its door.

const MAT := preload("res://art/materials/m_marker.tres")

var _pin: Node3D
var _ring: MeshInstance3D
var _pin_base := Vector3.ZERO
var _t := 0.0


func _ready() -> void:
	_pin = Node3D.new()
	add_child(_pin)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.55
	cone.bottom_radius = 0.0
	cone.height = 1.3
	cone.radial_segments = 16
	cone.material = MAT
	var cone_mi := MeshInstance3D.new()
	cone_mi.mesh = cone
	_pin.add_child(cone_mi)
	var ball := SphereMesh.new()
	ball.radius = 0.45
	ball.height = 0.9
	ball.material = MAT
	var ball_mi := MeshInstance3D.new()
	ball_mi.mesh = ball
	ball_mi.position.y = 0.8
	_pin.add_child(ball_mi)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.75
	torus.outer_radius = 0.95
	torus.material = MAT
	_ring = MeshInstance3D.new()
	_ring.mesh = torus
	add_child(_ring)
	hide_marker()


func show_for(b: Building) -> void:
	_pin_base = b.global_position + Vector3(0, b.size.y + b.roof_height + 2.2, 0)
	_ring.global_position = b.get_door_point() + Vector3(0, 0.05, 0)
	visible = true


func hide_marker() -> void:
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_pin.global_position = _pin_base + Vector3(0, sin(_t * 3.0) * 0.35, 0)
	_pin.rotation.y += delta * 1.5
	var s := 1.0 + 0.12 * sin(_t * 5.0)
	_ring.scale = Vector3(s, 1.0, s)
