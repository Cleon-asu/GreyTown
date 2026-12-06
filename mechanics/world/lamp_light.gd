extends OmniLight3D
## Street lamp light: cool white while the town is grey, warmer as the yellow
## group (lamp light) is restored (or as the yellow wave reaches the lamp).

@export var cool := Color(0.8, 0.93, 1.0)
@export var warm := Color(1.0, 0.82, 0.5)
## Once the yellow is back the lamp shines this many times as bright, and this
## many times as far (its glass glows brighter too: m_lamp_glow's emission_restored).
@export var warm_energy_scale := 2.4
@export var warm_range_scale := 1.4

var _base_energy := 0.0
var _base_range := 0.0


func _ready() -> void:
	_base_energy = light_energy
	_base_range = omni_range
	ColorFX.changed.connect(_update)
	_update()


func _update() -> void:
	# Counts a running color wave, so each lamp warms when the wave reaches it.
	var t := ColorFX.restore_at(ColorFX.Group.YELLOW, global_position) if is_inside_tree() \
			else ColorFX.get_restore(ColorFX.Group.YELLOW)
	light_color = cool.lerp(warm, t)
	if _base_range > 0.0:
		light_energy = _base_energy * lerpf(1.0, warm_energy_scale, t)
		omni_range = _base_range * lerpf(1.0, warm_range_scale, t)
