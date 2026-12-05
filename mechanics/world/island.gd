class_name Island
extends Node3D
## The island: bakes the walkable area at start, runs the siren, the crowd and
## the lead marker. Player input lives in main.gd.

@onready var nav_region: NavigationRegion3D = $NavRegion
@onready var buildings: Node3D = $NavRegion/Buildings
@onready var spy: Spy = $Spy
@onready var rig: CameraRig = $CameraRig
@onready var marker: ClickMarker = $ClickMarker
@onready var lead_marker: LeadMarker = $LeadMarker
@onready var crowd: Node3D = $Crowd
@onready var siren: Node3D = $Siren
@onready var siren_light: OmniLight3D = $Siren/Light

var alert := false
var _t := 0.0


func _ready() -> void:
	# Baked at runtime so the grey box can change freely. Buildings cut their
	# footprint out through their NavigationObstacle3D.
	nav_region.bake_navigation_mesh(false)
	spy.arrived.connect(marker.hide)
	set_alert(false)


func _process(delta: float) -> void:
	if not alert:
		return
	_t += delta
	var k := 0.5 + 0.5 * sin(_t * 7.0)
	siren.scale = Vector3.ONE * (1.0 + 0.4 * k)
	siren_light.light_energy = 0.5 + 3.5 * k


func set_alert(on: bool) -> void:
	alert = on
	siren.visible = on


func set_crowd_mode(mode: Npc.Mode) -> void:
	for n in crowd.get_children():
		if n is Npc:
			n.set_mode(mode)


func get_building(id: String) -> Building:
	for b in buildings.get_children():
		if b is Building and b.building_id == id:
			return b
	return null


func show_lead(building_id: String) -> void:
	var b := get_building(building_id)
	if b:
		lead_marker.show_for(b)
	else:
		lead_marker.hide_marker()


func hide_lead() -> void:
	lead_marker.hide_marker()
