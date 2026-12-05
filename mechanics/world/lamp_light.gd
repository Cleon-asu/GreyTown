extends OmniLight3D
## Street lamp light: cool white while the town is grey, warmer as the yellow
## group (lamp light) is restored.

@export var cool := Color(0.8, 0.93, 1.0)
@export var warm := Color(1.0, 0.82, 0.5)


func _ready() -> void:
	ColorFX.changed.connect(_update)
	_update()


func _update() -> void:
	light_color = cool.lerp(warm, ColorFX.get_restore(ColorFX.Group.YELLOW))
