class_name HiddenSpot
extends Marker3D
## A place where a scrap can be found. It only shows (in the HUD) while the
## magnifier is held, during its phase, until it is collected. An obvious one
## (the phone dropped in the panic) shows without the magnifier.

@export var scrap_id := ""
@export var phase := 1
@export var obvious := false


func _ready() -> void:
	add_to_group("hidden_spots")


func is_active() -> bool:
	return phase == GameState.phase and not GameState.is_collected(scrap_id) and is_visible_in_tree()
