class_name PaperPuzzle
extends Control
## A sheet of paper torn into pieces. The pieces lie scattered on the right; drag
## them onto the empty sheet on the left. The torn edges only fit the neighbours
## they belonged to, and a piece only stays where it belongs. When the sheet is
## whole, the last line is read out.
## Data comes from the case's "puzzle":
##   title, prompt, cols, pieces: [text per piece, row by row, "\n" = new line],
##   reveal_line

## The sheet is whole and the name has been read.
signal solved

const TEAR := 7.0
const STEP := 14.0
const READ_TIME := 3.6

var _data: Dictionary
var _texts: Array = []
var _cols := 2
var _rows := 3
var _cw := 250.0
var _ch := 180.0
var _board_pos := Vector2.ZERO
var _field: Control
var _pieces: Array = []
var _drag: Piece = null
var _grab := Vector2.ZERO
var _placed := 0
var _feedback: Label
var _done := false


## One torn piece: draws its own paper shape and text. Edges shared with a
## neighbour use the same jagged line on both pieces, so they fit exactly.
class Piece extends Control:
	var col := 0
	var row := 0
	var cols := 2
	var rows := 3
	var text := ""
	var locked := false
	var font_size := 24
	signal grabbed(piece: Piece)

	func _jag(kind: String, a: int, b: int, k: int) -> float:
		return (float(absi(hash(Vector3i(kind.hash() % 1000, a * 31 + b, k))) % 1000) / 1000.0 * 2.0 - 1.0) * TEAR

	func _outline() -> PackedVector2Array:
		var pts := PackedVector2Array()
		var w := size.x
		var h := size.y
		var nx := int(w / STEP)
		var ny := int(h / STEP)
		# top edge, left to right
		for k in nx + 1:
			var j := _jag("h", row, col, k) if (row > 0 and k > 0 and k < nx) else 0.0
			pts.append(Vector2(minf(k * STEP, w), j))
		# right edge, top to bottom
		for k in range(1, ny + 1):
			var j := _jag("v", col + 1, row, k) if (col + 1 < cols and k < ny) else 0.0
			pts.append(Vector2(w + j, minf(k * STEP, h)))
		# bottom edge, right to left
		for k in range(nx - 1, -1, -1):
			var j := _jag("h", row + 1, col, k) if (row + 1 < rows and k > 0) else 0.0
			pts.append(Vector2(minf(k * STEP, w), h + j))
		# left edge, bottom to top
		for k in range(ny - 1, 0, -1):
			var j := _jag("v", col, row, k) if (col > 0) else 0.0
			pts.append(Vector2(j, minf(k * STEP, h)))
		return pts

	func _draw() -> void:
		var poly := _outline()
		draw_colored_polygon(poly, Color(0.62, 0.88, 0.7) if locked else Color(0.96, 0.93, 0.84))
		var line := poly.duplicate()
		line.append(poly[0])
		draw_polyline(line, Color(0.4, 0.35, 0.25, 0.7), 1.5)
		var font := UIStyle.bold_font()
		var y := font_size * 1.6
		for t in text.split("\n"):
			draw_string(font, Vector2(font_size * 0.8, y), t, HORIZONTAL_ALIGNMENT_LEFT, size.x - font_size * 1.2, font_size, UIStyle.INK)
			y += font_size * 1.35

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not locked:
			grabbed.emit(self)
			accept_event()


func open(data: Dictionary) -> void:
	_data = data
	_texts = data.get("pieces", [])
	_cols = int(data.get("cols", 2))
	_rows = ceili(float(_texts.size()) / _cols)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var dim := UIStyle.dim(0.9)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dim)

	var screen := get_viewport_rect().size
	# As big as the window allows; sheet and loose pieces sit side by side, the
	# pair centered on the screen.
	var gap := 70.0
	var top := 140.0
	var by_h := (screen.y - top - 70.0) / _rows
	var by_w := (screen.x - 100.0 - gap) / (2.0 * _cols * 1.4)
	_ch = clampf(minf(by_h, by_w), 100.0, 280.0)
	_cw = _ch * 1.4
	var total_w := 2.0 * _cols * _cw + gap
	var left := (screen.x - total_w) / 2.0
	var y0 := top + maxf((screen.y - top - 70.0 - _ch * _rows) / 2.0, 0.0)
	_board_pos = Vector2(left, y0)

	var head := VBoxContainer.new()
	head.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	head.offset_top = 24.0
	head.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(head)
	var title := UIStyle.label(data.get("title", "The torn sheet"), 46, UIStyle.PAPER, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(title)
	var prompt := UIStyle.label(data.get("prompt", "Drag the pieces onto the sheet."), 24, UIStyle.MIST)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(prompt)

	# The empty sheet.
	var board := Panel.new()
	board.position = _board_pos
	board.size = Vector2(_cw * _cols, _ch * _rows)
	board.mouse_filter = MOUSE_FILTER_IGNORE
	board.add_theme_stylebox_override("panel", UIStyle.box(Color(1, 1, 1, 0.08), 4, 0, Color(1, 1, 1, 0.35), 2))
	add_child(board)

	_field = Control.new()
	_field.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_field.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_field)

	# The pieces, scattered on the right.
	var spots: Array = []
	var right := Vector2(left + _cols * _cw + gap, y0)
	for i in _texts.size():
		spots.append(right + Vector2((i % _cols) * _cw, (i / _cols) * _ch))
	spots.shuffle()
	for i in _texts.size():
		var p := Piece.new()
		p.col = i % _cols
		p.row = i / _cols
		p.cols = _cols
		p.rows = _rows
		p.text = _texts[i]
		p.size = Vector2(_cw, _ch)
		p.font_size = int(_ch * 0.15)
		p.position = spots[i] + Vector2(randf_range(-8, 8), randf_range(-8, 8))
		p.pivot_offset = p.size / 2.0
		p.rotation = randf_range(-0.14, 0.14)
		p.grabbed.connect(_on_grabbed)
		_field.add_child(p)
		_pieces.append(p)

	_feedback = UIStyle.wrapped("", 28, UIStyle.PAPER, 900.0, true)
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_feedback.offset_top = -90.0
	_feedback.offset_left = -450.0
	_feedback.offset_right = 450.0
	add_child(_feedback)


func _on_grabbed(p: Piece) -> void:
	if _done:
		return
	_drag = p
	p.rotation = 0.0
	_field.move_child(p, -1)
	_grab = get_local_mouse_position() - p.position
	_say("", UIStyle.PAPER)


func _input(event: InputEvent) -> void:
	if _drag == null:
		return
	if event is InputEventMouseMotion:
		_drag.position = get_local_mouse_position() - _grab
	else:
		var mb := event as InputEventMouseButton
		if mb and not mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_drop()


func _slot(col: int, row: int) -> Vector2:
	return _board_pos + Vector2(col * _cw, row * _ch)


func _drop() -> void:
	var p := _drag
	_drag = null
	var snap := _cw * 0.35
	if p.position.distance_to(_slot(p.col, p.row)) <= snap:
		p.position = _slot(p.col, p.row)
		p.locked = true
		p.mouse_filter = MOUSE_FILTER_IGNORE
		p.queue_redraw()
		_placed += 1
		if _placed >= _pieces.size():
			_finish()
		return
	# Close to another place of the sheet: it does not fit there.
	for q in _pieces:
		if q != p and p.position.distance_to(_slot(q.col, q.row)) <= snap:
			_say("The edges do not fit here.", UIStyle.CORAL_TINT)
			return


func _say(text: String, color: Color) -> void:
	_feedback.text = text
	_feedback.add_theme_color_override("font_color", color)


func _finish() -> void:
	_done = true
	_say(_data.get("reveal_line", "The sheet is whole."), UIStyle.TEAL_TINT)
	await get_tree().create_timer(READ_TIME).timeout
	solved.emit()
