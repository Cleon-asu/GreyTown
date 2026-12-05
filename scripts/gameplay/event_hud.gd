class_name EventHud
extends CanvasLayer
## The collecting HUD: a strip of evidence slots (one per clue of the phase) at the top, a hint line at the bottom,
## and the info card shown when something is picked up (the game pauses while it is open).

signal card_closed

@onready var slots_box: Control = %Slots
@onready var count_label: Label = %Count
@onready var hint: Label = %Hint
@onready var card_layer: Control = %CardLayer
@onready var dim: ColorRect = %Dim
@onready var card_icon: SlotIcon = %CardIcon
@onready var card_title: Label = %CardTitle
@onready var card_body: Label = %CardBody
@onready var continue_button: Button = %Continue

var slots: Array[SlotIcon] = []
var _filled := 0
var _hint_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # stays alive while the game is paused
	# one slot per clue of the phase: whatever SlotIcon children the strip has
	for c in slots_box.get_children():
		if c is SlotIcon:
			slots.append(c)
	card_layer.hide()
	hint.modulate.a = 0.0
	continue_button.pressed.connect(close_card)
	dim.gui_input.connect(_on_dim_input)
	_update_count()


## Fills slot `n` (1 = first) with an icon.
func fill_slot(n: int, kind: String) -> void:
	if n < 1 or n > slots.size():
		return
	slots[n - 1].kind = kind
	_filled += 1
	_update_count()


func show_hint(text: String) -> void:
	hint.text = text
	if _hint_tween:
		_hint_tween.kill()
	_hint_tween = create_tween()
	hint.modulate.a = 1.0
	_hint_tween.tween_interval(1.4)
	_hint_tween.tween_property(hint, "modulate:a", 0.0, 0.5)


func show_card(title: String, body: String, kind: String) -> void:
	card_title.text = title
	card_body.text = body
	card_icon.kind = kind
	card_layer.show()
	get_tree().paused = true
	continue_button.grab_focus()


func close_card() -> void:
	if not card_layer.visible:
		return
	card_layer.hide()
	get_tree().paused = false
	card_closed.emit()


func _on_dim_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		close_card()


func _update_count() -> void:
	count_label.text = "%d / %d" % [_filled, slots.size()]
