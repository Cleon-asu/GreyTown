class_name Meter
extends Control
## A labeled bar on a dark pill (multiplayer: Town Panic, Vex's Spin).

var title := ""
var color := UIStyle.CORAL
var value := 0.0
var note := ""
## Flashes the bar (e.g. Spin frozen, Panic near the top).
var warn := false

var _t := 0.0


func _init(meter_title := "", meter_color := UIStyle.CORAL, width := 440.0) -> void:
	title = meter_title
	color = meter_color
	custom_minimum_size = Vector2(width, 76)
	size = custom_minimum_size
	mouse_filter = MOUSE_FILTER_IGNORE


func set_value(fraction: float, text := "", warning := false) -> void:
	value = clampf(fraction, 0.0, 1.0)
	note = text
	warn = warning
	queue_redraw()


func _process(delta: float) -> void:
	if warn:
		_t += delta
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_style_box(UIStyle.box(Color(UIStyle.INK, 0.92), 26), r)
	var font := UIStyle.bold_font()
	draw_string(font, Vector2(22, 32), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UIStyle.PAPER)
	var w := font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, Vector2(size.x - 22 - w, 32), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UIStyle.PAPER)
	var track := Rect2(22, 44, size.x - 44, 16)
	draw_style_box(UIStyle.box(Color(UIStyle.PAPER, 0.16), 8), track)
	if value > 0.0:
		var fill := Rect2(track.position, Vector2(maxf(track.size.x * value, 16.0), track.size.y))
		var c := color
		if warn:
			c = c.lerp(UIStyle.PAPER, 0.35 + 0.35 * sin(_t * 9.0))
		draw_style_box(UIStyle.box(c, 8), fill)
