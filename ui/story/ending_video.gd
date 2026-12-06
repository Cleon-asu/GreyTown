class_name EndingVideo
extends Control
## The ending video, full screen over the game. It starts when the player goes through the tower
## door in the finale. Esc, Space, Enter or a click skips it, but only after SKIP_AFTER seconds
## (a "Skip (Esc)" hint fades in then). Godot only plays Ogg Theora, so the file is an .ogv
## (see content/README.md for how to replace it).

## The video ended (or was skipped).
signal finished

const PATH := "res://content/video/ending.ogv"
const SKIP_AFTER := 3.0

var _player: VideoStreamPlayer
var _hint: Control
var _time := 0.0
var _hint_shown := false
var _done := false


## Starts playing. Without the file, `finished` comes on the next frame.
func open() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	black.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(black)
	if not ResourceLoader.exists(PATH):
		push_warning("Ending video missing: %s" % PATH)
		_end.call_deferred()
		return
	var ratio := AspectRatioContainer.new()
	ratio.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	ratio.ratio = 16.0 / 9.0
	ratio.stretch_mode = AspectRatioContainer.STRETCH_FIT
	ratio.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(ratio)
	_player = VideoStreamPlayer.new()
	_player.stream = load(PATH)
	_player.expand = true
	_player.mouse_filter = MOUSE_FILTER_IGNORE
	_player.finished.connect(_end)
	ratio.add_child(_player)
	_player.play()

	var pill := UIStyle.panel(Color(UIStyle.PAPER, 0.92), 22, 8)
	pill.add_child(UIStyle.label("Skip  (Esc)", 20, UIStyle.INK, true))
	pill.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	pill.grow_horizontal = GROW_DIRECTION_BEGIN
	pill.grow_vertical = GROW_DIRECTION_BEGIN
	pill.offset_right = -40.0
	pill.offset_bottom = -34.0
	pill.modulate.a = 0.0
	add_child(pill)
	_hint = pill


func _process(delta: float) -> void:
	_time += delta
	if not _hint_shown and _time >= SKIP_AFTER:
		_hint_shown = true
		create_tween().tween_property(_hint, "modulate:a", 1.0, 0.4)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var click := event as InputEventMouseButton
	var pressed := (key != null and key.pressed and not key.echo) or (click != null and click.pressed)
	if not pressed:
		return
	# Nothing else in the game hears the keys and clicks meanwhile.
	get_viewport().set_input_as_handled()
	if _time < SKIP_AFTER:
		return
	if click != null and click.button_index != MOUSE_BUTTON_LEFT:
		return
	if key != null and not (key.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]):
		return
	_end()


func _end() -> void:
	if _done:
		return
	_done = true
	if _player != null:
		_player.stop()
	finished.emit()
