class_name ClickMarker
extends MeshInstance3D
## The pulsing ring that shows where the spy is walking to.

var _t := 0.0


func _ready() -> void:
	visible = false


func show_at(p: Vector3) -> void:
	global_position = p + Vector3.UP * 0.05
	_t = 0.0
	visible = true


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	var s := 1.0 + 0.15 * sin(_t * 6.0)
	scale = Vector3(s, 1.0, s)
