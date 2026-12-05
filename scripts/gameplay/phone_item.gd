class_name PhoneItem
extends Collectible
## The fake-alert phone. It starts hidden; when the runner drops it, it flies from her
## hand to where it is placed in the scene (its resting spot), bounces, glows, and only
## then can be picked up.


func _ready() -> void:
	super._ready()
	if not picked and not available:
		visible = false


## `from` is the runner's hand in world space; the phone lands where it is placed.
func drop_from(from: Vector3) -> void:
	var rest := global_position
	global_position = from
	visible = true
	var tw := create_tween()
	tw.tween_method(_arc.bind(from, rest), 0.0, 1.0, 0.5)
	tw.tween_property(self, "global_position:y", rest.y + 0.16, 0.1).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "global_position:y", rest.y, 0.1).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): available = true)


func _arc(t: float, from: Vector3, rest: Vector3) -> void:
	var p := from.lerp(rest, t)
	p.y += sin(t * PI) * 0.8
	global_position = p
	rotation.y = t * 7.0
