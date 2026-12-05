class_name SlotIcon
extends Control
## One evidence slot: a locked "?" until an item fills it, then a small drawn icon
## ("phone" or "newspaper"). Used in the HUD strip and, larger, on the info card.

const BG := Color(0.05, 0.08, 0.13, 0.9)
const LOCKED := Color(0.35, 0.45, 0.58, 0.8)
const INK := Color(0.82, 0.9, 0.98)
const ACCENT := Color(0.55, 0.75, 1.0)
const ALERT := Color(1.0, 0.45, 0.38)

@export var kind := "":
	set(v):
		kind = v
		queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y)
	var box := Rect2((size - Vector2(s, s)) / 2.0, Vector2(s, s))
	var filled := kind != ""
	draw_rect(box, BG)
	draw_rect(box, ACCENT if filled else LOCKED, false, 2.0)
	var c := box.get_center()
	match kind:
		"phone":
			var w := s * 0.34
			var h := s * 0.6
			draw_rect(Rect2(c - Vector2(w, h) / 2.0, Vector2(w, h)), INK, false, 2.0)
			draw_rect(Rect2(c - Vector2(w, h) / 2.0 + Vector2(3, 5), Vector2(w - 6, h - 12)), ALERT)
			draw_circle(c + Vector2(0, h / 2.0 - 3.5), 1.8, INK)
		"notice":
			# a posted sheet: header band, text lines and a pin
			var w := s * 0.46
			var h := s * 0.6
			var r := Rect2(c - Vector2(w, h) / 2.0, Vector2(w, h))
			draw_rect(r, INK)
			draw_rect(Rect2(r.position + Vector2(0, 0), Vector2(w, 7)), ALERT)
			for i in 3:
				draw_rect(Rect2(r.position + Vector2(4, 12 + i * 6), Vector2(w - 8, 2)), LOCKED)
			draw_circle(r.position + Vector2(w / 2.0, 3.5), 1.8, BG)
		"newspaper":
			var w := s * 0.6
			var h := s * 0.5
			var r := Rect2(c - Vector2(w, h) / 2.0, Vector2(w, h))
			draw_rect(r, INK)
			draw_rect(Rect2(r.position + Vector2(3, 3), Vector2(w * 0.5, 5)), BG)
			for i in 3:
				draw_rect(Rect2(r.position + Vector2(3, 12 + i * 5), Vector2(w - 6, 2)), LOCKED)
		_:
			var font := ThemeDB.fallback_font
			var fs := int(s * 0.5)
			draw_string(font, Vector2(box.position.x, c.y + fs * 0.35), "?",
				HORIZONTAL_ALIGNMENT_CENTER, s, fs, LOCKED)
