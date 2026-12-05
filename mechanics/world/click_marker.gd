class_name ClickMarker
extends MeshInstance3D
## Used to be a ring where the spy walks to; kept hidden.

var _t := 0.0


func _ready() -> void:
	visible = false


## The ring on the ground is gone: clicking to walk shows nothing.
func show_at(_p: Vector3) -> void:
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	var s := 1.0 + 0.15 * sin(_t * 6.0)
	scale = Vector3(s, 1.0, s)
