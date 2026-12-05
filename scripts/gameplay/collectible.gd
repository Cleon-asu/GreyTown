class_name Collectible
extends Area3D
## A source of information the player can pick up: walk close, then click or tap it.
## It sits on the "interact" physics layer (bit 4) so the event loop can ray-cast it.

signal collected(item: Collectible)

const INTERACT_LAYER := 8

@export var item_id := ""
@export var title := ""
@export_multiline var body := ""
## Which HUD slot (1-4) it fills and which icon the slot and card show.
@export_range(1, 4) var slot := 1
@export var icon_kind := "phone"
## How close (flat distance in meters) the player must be to pick it up.
@export var reach := 2.2
## Items can start unavailable (the phone only becomes pickable once it has landed).
@export var available := true:
	set(v):
		available = v
		_refresh()

var picked := false

var _ring: Node3D
var _t := 0.0


func _ready() -> void:
	monitoring = false
	collision_mask = 0
	_ring = get_node_or_null("Ring") as Node3D
	_refresh()


func _process(delta: float) -> void:
	if _ring == null:
		return
	_t += delta
	var near := available and not picked and _player_near()
	_ring.visible = near
	if near:
		var s := 1.0 + 0.1 * sin(_t * 5.0)
		_ring.scale = Vector3(s, 1.0, s)


func flat_distance_to(pos: Vector3) -> float:
	return Vector2(pos.x - global_position.x, pos.z - global_position.z).length()


func in_reach(pos: Vector3) -> bool:
	return flat_distance_to(pos) <= reach


func collect() -> void:
	if picked or not available:
		return
	picked = true
	available = false
	visible = false
	collected.emit(self)


func _player_near() -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	return p != null and in_reach(p.global_position)


## Only available, uncollected items answer the click ray.
func _refresh() -> void:
	collision_layer = INTERACT_LAYER if (available and not picked) else 0
