class_name MuteButton
extends Control
## Tiny circular sound on/off button in the top-right corner, available on the
## title screen and throughout play. Pressing M also toggles mute.

const SIZE := 48.0

var _button: Button
var _icon: Control


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_build()
	Audio.muted_changed.connect(_on_muted_changed)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_M:
		Audio.toggle_mute()
		get_viewport().set_input_as_handled()


func _build() -> void:
	_button = UIStyle.button("", Color(UIStyle.INK, 0.88), UIStyle.PAPER, 18)
	_button.set_anchors_preset(PRESET_TOP_RIGHT)
	_button.offset_left = -28.0 - SIZE
	_button.offset_right = -28.0
	_button.offset_top = 28.0
	_button.offset_bottom = 28.0 + SIZE
	_button.custom_minimum_size = Vector2(SIZE, SIZE)
	_button.pressed.connect(Audio.toggle_mute)
	add_child(_button)

	_icon = Control.new()
	_icon.set_anchors_preset(PRESET_FULL_RECT)
	_icon.mouse_filter = MOUSE_FILTER_IGNORE
	_icon.draw.connect(_draw_icon)
	_button.add_child(_icon)


func _on_muted_changed(_muted: bool) -> void:
	_refresh()


func _refresh() -> void:
	var bg := UIStyle.CORAL if Audio.muted else Color(UIStyle.INK, 0.88)
	var hover := UIStyle.CORAL.lightened(0.12) if Audio.muted else UIStyle.TEAL_DEEP
	var pressed := UIStyle.CORAL.darkened(0.15)
	_button.add_theme_stylebox_override("normal", UIStyle.box(bg, int(SIZE / 2.0), 0))
	_button.add_theme_stylebox_override("hover", UIStyle.box(hover, int(SIZE / 2.0), 0))
	_button.add_theme_stylebox_override("pressed", UIStyle.box(pressed, int(SIZE / 2.0), 0))
	_button.add_theme_stylebox_override("hover_pressed", UIStyle.box(pressed, int(SIZE / 2.0), 0))
	_button.tooltip_text = "Unmute sound (M)" if Audio.muted else "Mute sound (M)"
	_icon.queue_redraw()


func _draw_icon() -> void:
	var c := _icon.size / 2.0
	var fg := UIStyle.PAPER
	# Speaker body + cone.
	_icon.draw_rect(Rect2(c + Vector2(-11, -4.5), Vector2(5, 9)), fg)
	_icon.draw_colored_polygon(PackedVector2Array([
		c + Vector2(-7, -4.5),
		c + Vector2(1, -10),
		c + Vector2(1, 10),
		c + Vector2(-7, 4.5),
	]), fg)
	if Audio.muted:
		# Crisp X next to the muted speaker.
		_icon.draw_line(c + Vector2(5, -5), c + Vector2(12, 5), fg, 2.6, true)
		_icon.draw_line(c + Vector2(12, -5), c + Vector2(5, 5), fg, 2.6, true)
	else:
		# Two curved sound waves.
		_icon.draw_arc(c + Vector2(2, 0), 6.5, -0.75, 0.75, 14, fg, 2.4, true)
		_icon.draw_arc(c + Vector2(2, 0), 11.0, -0.82, 0.82, 16, fg, 2.4, true)
