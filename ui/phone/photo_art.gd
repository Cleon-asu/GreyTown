class_name PhotoArt
extends Control
## A photo on the spy's phone. Shows res://content/photos/<art>.png when that file
## exists; until then it draws a placeholder of the marina ("marina_real", or
## "shark_fake" with the AI shark and its tells). With inspect on, a magnifier
## lens follows the pointer and odd details (spots) light up inside it;
## clicking one emits spot_picked.

signal spot_picked(index: int)

const LENS_SHADER := preload("res://art/shaders/magnifier_lens.gdshader")
## Lens radius, as a fraction of the photo's height.
const LENS_RADIUS := 0.2

var art := ""
## [{"at": [x, y] (0 to 1 across the photo), "label": String, "clue": String}]
var spots: Array = []
var inspect := false
## The coral circle that glows around an odd detail when the lens passes over it. Off: the
## player finds the detail on their own (a click still picks it).
var show_hint_ring := true
## Spots already picked (shown with a check).
var picked := {}

var _tex: Texture2D
var _lens: ColorRect
var _t := 0.0


func setup(art_id: String, spot_list := [], can_inspect := false) -> void:
	art = art_id
	spots = spot_list
	inspect = can_inspect
	var path := "res://content/photos/%s.png" % art
	_tex = load(path) as Texture2D if ResourceLoader.exists(path) else null
	mouse_filter = MOUSE_FILTER_STOP if inspect else MOUSE_FILTER_IGNORE
	if inspect:
		mouse_default_cursor_shape = CURSOR_CROSS
		_lens = ColorRect.new()
		_lens.set_anchors_preset(PRESET_FULL_RECT)
		_lens.mouse_filter = MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = LENS_SHADER
		mat.set_shader_parameter("radius", LENS_RADIUS)
		_lens.material = mat
		_lens.visible = false
		add_child(_lens)
	clip_contents = true
	queue_redraw()


func _process(delta: float) -> void:
	if not inspect:
		return
	_t += delta
	var m := get_local_mouse_position()
	var inside := Rect2(Vector2.ZERO, size).has_point(m)
	_lens.visible = inside
	if inside:
		var mat := _lens.material as ShaderMaterial
		mat.set_shader_parameter("lens_uv", m / size)
		mat.set_shader_parameter("aspect", size.x / size.y)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if not inspect or mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var best := -1
	var best_d := INF
	for i in spots.size():
		var d := _spot_pos(i).distance_to(mb.position)
		if d < _lens_px() and d < best_d:
			best = i
			best_d = d
	if best >= 0:
		spot_picked.emit(best)
		accept_event()


func _lens_px() -> float:
	return LENS_RADIUS * size.y


func _spot_pos(i: int) -> Vector2:
	var at: Array = spots[i].get("at", [0.5, 0.5])
	var r := _picture_rect()
	return r.position + Vector2(at[0], at[1]) * r.size


## Where the picture lies: a drawn picture fills the box; a picture file
## keeps its shape and covers the box (cut at the sides), so the spots stay
## on what they point at.
func _picture_rect() -> Rect2:
	if _tex == null:
		return Rect2(Vector2.ZERO, size)
	var t := _tex.get_size()
	var k := maxf(size.x / t.x, size.y / t.y)
	return Rect2((size - t * k) / 2.0, t * k)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if _tex:
		draw_texture_rect(_tex, _picture_rect(), false)
	else:
		_draw_marina(art == "shark_fake")
	draw_rect(r, UIStyle.INK, false, 3.0)
	if not inspect or not _lens.visible:
		return
	var m := get_local_mouse_position()
	var k := 0.5 + 0.5 * sin(_t * 5.0)
	for i in spots.size():
		var p := _spot_pos(i)
		if p.distance_to(m) > _lens_px():
			continue
		if picked.has(i):
			draw_arc(p, 20.0, 0.0, TAU, 32, UIStyle.TEAL, 5.0, true)
		elif show_hint_ring:
			draw_circle(p, 22.0, Color(UIStyle.CORAL, 0.2 + 0.15 * k))
			draw_arc(p, 16.0 + 6.0 * k, 0.0, TAU, 32, UIStyle.CORAL, 4.0, true)


# --- placeholder art ----------------------------------------------------

func _draw_marina(shark: bool) -> void:
	var w := size.x
	var h := size.y
	# Evening sky.
	var top := Color(0.55, 0.72, 0.88)
	var low := Color(0.98, 0.78, 0.55)
	for i in 10:
		draw_rect(Rect2(0, h * 0.5 * i / 10.0, w, h * 0.05 + 1.0), top.lerp(low, i / 9.0))
	draw_circle(Vector2(w * 0.8, h * 0.4), h * 0.06, Color(1.0, 0.86, 0.55))
	# Far hills.
	draw_colored_polygon(PackedVector2Array([Vector2(0, h * 0.5), Vector2(0, h * 0.44), Vector2(w * 0.2, h * 0.41),
		Vector2(w * 0.45, h * 0.45), Vector2(w * 0.7, h * 0.42), Vector2(w, h * 0.46), Vector2(w, h * 0.5)]),
		Color(0.36, 0.48, 0.5))
	# Sea.
	draw_rect(Rect2(0, h * 0.5, w, h * 0.5), Color(0.2, 0.43, 0.58))
	for i in 7:
		var y := h * (0.54 + i * 0.065)
		draw_line(Vector2(w * fmod(i * 0.37, 0.6), y), Vector2(w * fmod(i * 0.37, 0.6) + w * 0.25, y),
			Color(0.45, 0.65, 0.78), 2.0)
	# Boats.
	for b in [[0.36, 0.53], [0.47, 0.52], [0.86, 0.54]]:
		var x: float = w * b[0]
		var y: float = h * b[1]
		draw_colored_polygon(PackedVector2Array([Vector2(x - w * 0.045, y), Vector2(x + w * 0.045, y),
			Vector2(x + w * 0.03, y + h * 0.035), Vector2(x - w * 0.03, y + h * 0.035)]), Color(0.95, 0.95, 0.93))
		draw_line(Vector2(x, y), Vector2(x, y - h * 0.14), Color(0.3, 0.3, 0.3), 2.0)
		draw_colored_polygon(PackedVector2Array([Vector2(x, y - h * 0.14), Vector2(x + w * 0.035, y - h * 0.04),
			Vector2(x, y - h * 0.04)]), Color(0.97, 0.97, 0.95))
	# Pier and posts.
	draw_rect(Rect2(0, h * 0.62, w * 0.34, h * 0.04), Color(0.5, 0.36, 0.24))
	for i in 5:
		draw_rect(Rect2(w * (0.02 + i * 0.07), h * 0.66, w * 0.012, h * 0.12), Color(0.38, 0.27, 0.18))
	# The sign on its post.
	draw_rect(Rect2(w * 0.175, h * 0.42, w * 0.01, h * 0.2), Color(0.3, 0.3, 0.3))
	var board := Rect2(w * 0.07, h * 0.36, w * 0.22, h * 0.09)
	draw_rect(board, Color(0.97, 0.96, 0.92))
	draw_rect(board, Color(0.2, 0.3, 0.4), false, 2.0)
	var font := UIStyle.bold_font()
	var fs := int(h * 0.034)
	var lines := ["MARNIA DE", "CASACIS"] if shark else ["MARINA DE", "CASCAIS"]
	for i in 2:
		draw_string(font, Vector2(board.position.x, board.position.y + fs * (1.1 + i * 1.05)), lines[i],
			HORIZONTAL_ALIGNMENT_CENTER, board.size.x, fs, Color(0.15, 0.25, 0.4))
	if shark:
		_draw_shark(w, h)


func _draw_shark(w: float, h: float) -> void:
	var body := Color(0.42, 0.47, 0.52)
	var c := Vector2(w * 0.62, h * 0.7)
	# Body, half out of the water.
	var pts := PackedVector2Array()
	for i in 25:
		var a := PI + PI * i / 24.0
		pts.append(c + Vector2(cos(a) * w * 0.17, sin(a) * h * 0.075))
	draw_colored_polygon(pts, body)
	# Dorsal fin and tail.
	draw_colored_polygon(PackedVector2Array([c + Vector2(-w * 0.02, -h * 0.07), c + Vector2(w * 0.035, -h * 0.2),
		c + Vector2(w * 0.07, -h * 0.065)]), body.darkened(0.1))
	draw_colored_polygon(PackedVector2Array([c + Vector2(w * 0.16, -h * 0.01), c + Vector2(w * 0.23, -h * 0.1),
		c + Vector2(w * 0.21, 0)]), body.darkened(0.1))
	# Eye and teeth.
	draw_circle(c + Vector2(-w * 0.12, -h * 0.035), h * 0.008, Color(0.05, 0.05, 0.05))
	for i in 5:
		var x := c.x - w * (0.155 - i * 0.012)
		draw_colored_polygon(PackedVector2Array([Vector2(x, c.y - h * 0.008), Vector2(x + w * 0.006, c.y - h * 0.008),
			Vector2(x + w * 0.003, c.y - h * 0.022)]), Color(0.96, 0.96, 0.94))
	# The tell: a side fin ending in a hand with five fingers.
	var fin := Vector2(w * 0.555, h * 0.7)
	draw_colored_polygon(PackedVector2Array([fin + Vector2(-w * 0.012, -h * 0.004), fin + Vector2(w * 0.024, -h * 0.004),
		fin + Vector2(w * 0.004, h * 0.035)]), body.darkened(0.15))
	var skin := Color(0.86, 0.7, 0.6)
	var palm := fin + Vector2(w * 0.002, h * 0.04)
	draw_circle(palm, h * 0.014, skin)
	for i in 5:
		var a := deg_to_rad(55.0 + i * 20.0)
		var tip := palm + Vector2(cos(a), sin(a)) * h * 0.05
		draw_line(palm, tip, skin, w * 0.0075, true)
		draw_circle(tip, w * 0.0038, skin)
	# Water over the lower half.
	draw_rect(Rect2(c.x - w * 0.2, c.y, w * 0.45, h * 0.012), Color(0.85, 0.92, 0.96, 0.7))
