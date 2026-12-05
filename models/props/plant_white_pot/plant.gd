@tool
extends Node3D
## A potted plant for the rooms ("Plant - White Pot" by Jakers_H, see README.md).
## Swaps the model's own colors for the game's greyable materials, so it greys out
## and comes back with the town: the leaves with the green case, pot and soil neutral.
## Standing on the node's origin; cut out of the walkable area like a Prop.

const LEAVES := preload("res://art/materials/m_plant.tres")
const POT := preload("res://art/materials/m_wall_white.tres")
const SOIL := preload("res://art/materials/m_dark.tres")

@onready var mesh: MeshInstance3D = $Mesh


func _ready() -> void:
	if mesh.mesh == null:
		return
	for i in mesh.mesh.get_surface_count():
		var c := Color.WHITE
		var m := mesh.mesh.surface_get_material(i) as StandardMaterial3D
		if m:
			c = m.albedo_color
		var mat: Material = SOIL
		if c.g > c.r * 1.3 and c.g > c.b:
			mat = LEAVES
		elif c.get_luminance() > 0.7:
			mat = POT
		mesh.set_surface_override_material(i, mat)
