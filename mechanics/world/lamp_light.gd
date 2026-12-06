extends OmniLight3D
## Street lamp light: cool white while the town is grey, warmer as the yellow
## group (lamp light) is restored (or as the yellow wave reaches the lamp).

@export var cool := Color(0.8, 0.93, 1.0)
@export var warm := Color(1.0, 0.82, 0.5)


## How wide the glow round the lamp is (metres).
@export var halo_size := 2.4


func _ready() -> void:
	add_child(LightHalo.make(halo_size))
	ColorFX.changed.connect(_update)
	_update()


func _update() -> void:
	# Counts a running color wave, so each lamp warms when the wave reaches it.
	var t := ColorFX.restore_at(ColorFX.Group.YELLOW, global_position) if is_inside_tree() \
			else ColorFX.get_restore(ColorFX.Group.YELLOW)
	light_color = cool.lerp(warm, t)
