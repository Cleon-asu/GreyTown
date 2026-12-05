class_name EventLoop
extends Node
## Directs the first part of the event: the runner bolts shortly after the game starts and
## drops her phone, and the player collects information sources by walking close and
## clicking (or tapping) them. Collecting shows an info card and fills a HUD slot.

signal item_collected(item_id: String)
signal all_collected

const INTERACT_MASK := 8
## A click is a press and release this close together (pixels / seconds), so drags
## (steering with the touch stick) never count as clicks.
const CLICK_MAX_MOVE := 10.0
const CLICK_MAX_TIME := 0.4

@export var hud_path: NodePath
@export var runner_path: NodePath
@export var phone_path: NodePath
@export var items: Array[NodePath] = []
## How many clues this phase has (the HUD strip shows the same number of slots).
@export var total_items := 2
@export var start_delay := 1.5

var collected_ids: Array[String] = []

var _hud: EventHud
var _runner: RunnerNpc
var _phone: PhoneItem
var _press_pos := Vector2.ZERO
var _press_ms := 0
var _pressing := false


func _ready() -> void:
	_hud = get_node_or_null(hud_path) as EventHud
	_runner = get_node_or_null(runner_path) as RunnerNpc
	_phone = get_node_or_null(phone_path) as PhoneItem
	for p in items:
		var c := get_node_or_null(p) as Collectible
		if c:
			c.collected.connect(_on_collected)
	if _hud:
		_hud.card_closed.connect(_on_card_closed)
	if _runner:
		_runner.dropped.connect(_on_runner_dropped)
		get_tree().create_timer(start_delay).timeout.connect(_runner.start)


func _unhandled_input(event: InputEvent) -> void:
	# moving away during the press turns it into a drag, even if the pointer comes back
	var motion := event as InputEventMouseMotion
	if motion and _pressing and motion.position.distance_to(_press_pos) > CLICK_MAX_MOVE:
		_pressing = false
		return
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed:
		_pressing = true
		_press_pos = mb.position
		_press_ms = Time.get_ticks_msec()
		return
	if not _pressing:
		return
	_pressing = false
	var quick := (Time.get_ticks_msec() - _press_ms) / 1000.0 <= CLICK_MAX_TIME
	if quick and mb.position.distance_to(_press_pos) <= CLICK_MAX_MOVE and not _stick_active():
		_pick(mb.position)


func _stick_active() -> bool:
	for n in get_tree().get_nodes_in_group("virtual_joystick"):
		if n.has_method("is_steering") and n.is_steering():
			return true
	return false


func _pick(screen_pos: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var from := cam.project_ray_origin(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(
		from, from + cam.project_ray_normal(screen_pos) * 300.0, INTERACT_MASK)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(query)
	var item := hit.get("collider") as Collectible if not hit.is_empty() else null
	if item == null:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player and item.in_reach(player.global_position):
		item.collect()
	elif _hud:
		_hud.show_hint("Get closer to pick this up")


func _on_collected(item: Collectible) -> void:
	collected_ids.append(item.item_id)
	if _hud:
		_hud.fill_slot(item.slot, item.icon_kind)
		_hud.show_card(item.title, item.body, item.icon_kind)
	item_collected.emit(item.item_id)
	if collected_ids.size() >= total_items:
		all_collected.emit()


func _on_runner_dropped(hand_position: Vector3) -> void:
	if _phone:
		_phone.drop_from(hand_position)


## Paused while the card was open: a finger that lifted meanwhile must not leave the stick stuck.
func _on_card_closed() -> void:
	_pressing = false
	for n in get_tree().get_nodes_in_group("virtual_joystick"):
		if n.has_method("cancel"):
			n.cancel()
