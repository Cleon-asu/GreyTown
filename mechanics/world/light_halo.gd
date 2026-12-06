class_name LightHalo
extends MeshInstance3D
## A soft glow round a light (a lit window, a street lamp): a camera-facing quad
## drawn additively with light_halo.gdshader, like a 2D light.
##
## Halos are on their own render layer, so the magnifier's close-up leaves them
## out (MagnifierView), and in a group, so the island hides them all while the
## spy is indoors (Island.set_indoor). Buildings leave them out of their fades.

const LAYER := 1 << 18
const GROUP := &"light_halo"
const MATERIAL := preload("res://art/materials/m_light_halo.tres")


## A halo `diameter` metres across. `facing` is the way the light faces (a window's
## wall normal, local to the parent): the halo fades out when that side turns away
## from the camera, so windows on the far walls do not glow round the building.
## The default, straight up, is always seen from the camera (for lamps).
static func make(diameter: float, facing := Vector3.UP) -> LightHalo:
	var halo := LightHalo.new()
	halo.name = "Halo"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * diameter
	halo.mesh = quad
	# The shader reads the facing from the basis's Z axis; it draws the quad
	# facing the camera whatever the basis is.
	halo.basis = Basis.looking_at(-facing, Vector3.FORWARD if absf(facing.y) > 0.99 else Vector3.UP)
	halo.material_override = MATERIAL
	halo.layers = LAYER
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.add_to_group(GROUP)
	return halo
