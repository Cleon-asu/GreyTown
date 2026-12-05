class_name Story
extends Control
## Story moments over the island: the title, the opening's captions and fake
## alert, "you are the spy", the newspaper front page and the four skills.

signal started
signal continued
signal skip_pressed
signal restart_requested
signal multiplayer_pressed
## Multiplayer end screen (host only): play again, optionally swapping roles.
signal rematch_pressed(swap: bool)
signal leave_pressed

const BAR_HEIGHT := 92.0

var _layer: Control
var _bar_top: ColorRect
var _bar_bottom: ColorRect
var _caption: PanelContainer
var _caption_label: Label
var _alert: PanelContainer
var _skip: Button


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_build()


# --- public -------------------------------------------------------------

func show_title() -> void:
	var layer := _new_layer(0.12)
	var col := _column(layer, Vector2(1200, 560), 26)
	var title := UIStyle.label("GREY TOWN", 168, UIStyle.PAPER, true)
	_outline(title, 22)
	col.add_child(title)
	var tag := UIStyle.label("A seaside town.  A chain of lies.  One spy.", 38, UIStyle.PAPER, true)
	_outline(tag, 12)
	col.add_child(tag)
	col.add_child(_spacer(20))
	var start := UIStyle.button("Start", UIStyle.CORAL, UIStyle.PAPER, 40)
	start.custom_minimum_size = Vector2(300, 0)
	start.size_flags_horizontal = SIZE_SHRINK_CENTER
	start.pressed.connect(_on_start)
	col.add_child(start)
	var versus := UIStyle.button("Multiplayer (1v1)", Color(UIStyle.INK, 0.9), UIStyle.PAPER, 28)
	versus.custom_minimum_size = Vector2(300, 0)
	versus.size_flags_horizontal = SIZE_SHRINK_CENTER
	versus.tooltip_text = "The Spy vs. Minister Vex, online with a room code."
	versus.pressed.connect(func(): multiplayer_pressed.emit())
	col.add_child(versus)


## One line of narration near the bottom of the screen. Empty hides it.
func caption(text: String) -> void:
	_caption_label.text = text
	_caption.visible = text != ""
	if _caption.visible:
		_caption.modulate.a = 0.0
		create_tween().tween_property(_caption, "modulate:a", 1.0, 0.35)


func hide_caption() -> void:
	_caption.visible = false


## The fake emergency alert, as a phone notification at the top.
func show_alert_card(on := true) -> void:
	_alert.visible = on
	if on:
		_alert.modulate.a = 0.0
		var tw := create_tween().set_parallel()
		tw.tween_property(_alert, "modulate:a", 1.0, 0.3)
		_alert.offset_top = 40
		_alert.offset_bottom = 40
		tw.tween_property(_alert, "offset_top", 130.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_alert, "offset_bottom", 130.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func set_letterbox(on: bool) -> void:
	_bar_top.visible = on
	_bar_bottom.visible = on


func show_skip(on: bool) -> void:
	_skip.visible = on


func show_intro() -> void:
	var layer := _new_layer(0.55)
	var card := _card(layer, Vector2(1080, 800), UIStyle.PAPER)
	var v := _vbox(card, 16)
	v.add_child(UIStyle.label("GREY TOWN", 24, UIStyle.CORAL, true))
	v.add_child(UIStyle.label("You are the spy.", 66, UIStyle.INK, true))
	v.add_child(UIStyle.wrapped("Someone wants Grey Town scared. Find out who sent the alert, follow the trail to whoever is behind it, and win back the town's colors one case at a time.",
		30, UIStyle.SOFT, 960))
	v.add_child(_spacer(8))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 12)
	for row in [
		["Click", "Walk, open doors, talk to people"],
		["Hold Space or right mouse", "Magnifier: clues glow inside the lens"],
		["B", "Evidence board: link two scraps that prove something"],
		["Esc", "Leave a building, close a panel"],
		["Mouse wheel", "Zoom"],
	]:
		grid.add_child(UIStyle.label(row[0], 26, UIStyle.TEAL_DEEP, true))
		grid.add_child(UIStyle.label(row[1], 26, UIStyle.INK))
	v.add_child(grid)
	v.add_child(_spacer(12))
	var go := UIStyle.button("Start the case", UIStyle.TEAL, UIStyle.PAPER, 32)
	go.size_flags_horizontal = SIZE_SHRINK_CENTER
	go.pressed.connect(_on_continue)
	v.add_child(go)


## verdicts: Array of [text, Color].
func show_front_page(verdicts: Array) -> void:
	var layer := _new_layer(0.7)
	var card := _card(layer, Vector2(1180, 880), Color("F4EFE1"))
	var v := _vbox(card, 12)
	var mast := UIStyle.label("THE DAILY TIDE", 84, UIStyle.INK, true)
	mast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(mast)
	v.add_child(_rule(5))
	var date := UIStyle.label("Grey Town  ·  Special edition  ·  Price: one good question", 22, UIStyle.SOFT)
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(date)
	v.add_child(_rule(2))
	v.add_child(_spacer(10))
	v.add_child(UIStyle.label("EXCLUSIVE", 26, UIStyle.CORAL, true))
	var head := UIStyle.wrapped("BOTS PAID FOR BY MINISTER VEX", 80, UIStyle.INK, 1080, true)
	v.add_child(head)
	v.add_child(UIStyle.wrapped("Fake alert, fake photo, fake accounts: the money trail ends at the top. A local spy checked every claim before sharing it.",
		30, UIStyle.SOFT, 1080))
	v.add_child(_spacer(10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	for item in verdicts:
		var box := PanelContainer.new()
		box.size_flags_horizontal = SIZE_EXPAND_FILL
		var sb := UIStyle.box(UIStyle.CARD, 14, 16)
		sb.border_width_top = 10
		sb.border_color = item[1]
		box.add_theme_stylebox_override("panel", sb)
		var l := UIStyle.wrapped(item[0], 24, UIStyle.INK, 200, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
		row.add_child(box)
	v.add_child(row)
	v.add_child(_spacer(14))
	var go := UIStyle.button("Print it", UIStyle.CORAL, UIStyle.PAPER, 32)
	go.size_flags_horizontal = SIZE_SHRINK_CENTER
	go.pressed.connect(_on_continue)
	v.add_child(go)


## skills: Array of {"name", "color", "skill", "habit"}.
func show_skills(skills: Array) -> void:
	var layer := _new_layer(0.5)
	var card := _card(layer, Vector2(1440, 800), UIStyle.PAPER)
	var v := _vbox(card, 18)
	var title := UIStyle.label("Grey Town has its colors back", 58, UIStyle.INK, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var sub := UIStyle.label("Four habits that beat a lie:", 30, UIStyle.SOFT, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	v.add_child(_spacer(10))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 28)
	for i in skills.size():
		row.add_child(_badge(i + 1, skills[i]))
	v.add_child(row)
	v.add_child(_spacer(16))
	var again := UIStyle.button("Play again", UIStyle.CORAL, UIStyle.PAPER, 32)
	again.size_flags_horizontal = SIZE_SHRINK_CENTER
	again.pressed.connect(func(): restart_requested.emit())
	v.add_child(again)


## Multiplayer: who you are this match, shown for a moment before play.
func show_role_banner(is_spy: bool) -> void:
	var layer := _new_layer(0.45)
	var card := _card(layer, Vector2(1180, 440), UIStyle.PAPER)
	var v := _vbox(card, 12)
	v.add_child(UIStyle.label("MATCH START  ·  1 VS 1", 24, UIStyle.CORAL, true))
	v.add_child(UIStyle.label("You are the Spy." if is_spy else "You are Minister Vex.", 66,
		UIStyle.TEAL_DEEP if is_spy else UIStyle.CORAL, true))
	v.add_child(UIStyle.wrapped("Expose the truth before Panic hits 100%." if is_spy
		else "Drive Panic to 100% before they publish.", 34, UIStyle.INK, 1080, true))
	v.add_child(UIStyle.wrapped("Magnifier sweeps, pickups and doors ping your position to Vex. Flag fakes on the board." if is_spy
		else "1 Fake Drop   2 Signal Jam   3 Curfew or Surge   4 Bot Flood   ·   Tab: peek inside", 24, UIStyle.SOFT, 1080))


## Multiplayer: the match result as a front page, with rematch choices.
## verdicts: Array of [text, Color] for the cases solved.
func show_match_end(spy_won: bool, is_spy: bool, verdicts: Array, stats: Dictionary, can_choose: bool) -> void:
	var layer := _new_layer(0.7)
	var card := _card(layer, Vector2(1240, 920), Color("F4EFE1"))
	var v := _vbox(card, 12)
	var mast := UIStyle.label("THE DAILY TIDE", 76, UIStyle.INK, true)
	mast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(mast)
	v.add_child(_rule(5))
	var won := spy_won == is_spy
	var result := UIStyle.label(("YOU WIN" if won else "YOU LOSE") + "  ·  you played " +
		("the Spy" if is_spy else "Minister Vex"), 28, UIStyle.TEAL_DEEP if won else UIStyle.CORAL, true)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(result)
	v.add_child(_rule(2))
	v.add_child(UIStyle.label("EXCLUSIVE" if spy_won else "SPECIAL EDITION", 24, UIStyle.CORAL, true))
	v.add_child(UIStyle.wrapped("BOTS PAID FOR BY MINISTER VEX" if spy_won
		else "GREY TOWN VOTES VEX: TRUTH NEVER REACHED THE PRESS", 64, UIStyle.INK, 1140, true))
	v.add_child(UIStyle.wrapped("The spy got the evidence to the press before the panic boiled over." if spy_won
		else "Panic hit 100%. The lies spread faster than anyone could check them.", 28, UIStyle.SOFT, 1140))
	if not verdicts.is_empty():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		for item in verdicts:
			var box := PanelContainer.new()
			box.size_flags_horizontal = SIZE_EXPAND_FILL
			var sb := UIStyle.box(UIStyle.CARD, 14, 14)
			sb.border_width_top = 10
			sb.border_color = item[1]
			box.add_theme_stylebox_override("panel", sb)
			var l := UIStyle.wrapped(item[0], 22, UIStyle.INK, 200, true)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			box.add_child(l)
			row.add_child(box)
		v.add_child(row)
	var secs := int(stats.get("time", 0.0))
	var facts := UIStyle.label("Time %d:%02d     Cases solved %d     Fakes caught %d     Peak panic %d%%" % [
		floori(secs / 60.0), secs % 60, (stats.get("solved", []) as Array).size(), int(stats.get("fakes", 0)),
		roundi(stats.get("peak", 0.0))], 24, UIStyle.INK, true)
	facts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(facts)
	v.add_child(_spacer(8))
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 18)
	if can_choose:
		var again := UIStyle.button("Rematch", UIStyle.CORAL, UIStyle.PAPER, 28)
		again.pressed.connect(func(): rematch_pressed.emit(false))
		buttons.add_child(again)
		var swap := UIStyle.button("Swap roles & rematch", UIStyle.TEAL, UIStyle.PAPER, 28)
		swap.pressed.connect(func(): rematch_pressed.emit(true))
		buttons.add_child(swap)
	else:
		buttons.add_child(UIStyle.label("Waiting for the host to pick a rematch...", 24, UIStyle.SOFT, true))
	var leave := UIStyle.button("Leave room", UIStyle.INK, UIStyle.PAPER, 24)
	leave.pressed.connect(func(): leave_pressed.emit())
	buttons.add_child(leave)
	v.add_child(buttons)


func hide_all() -> void:
	_clear()
	hide_caption()
	_alert.visible = false
	_skip.visible = false
	set_letterbox(false)


# --- building -----------------------------------------------------------

func _build() -> void:
	_bar_top = _bar(PRESET_TOP_WIDE)
	_bar_top.offset_bottom = BAR_HEIGHT
	_bar_bottom = _bar(PRESET_BOTTOM_WIDE)
	_bar_bottom.offset_top = -BAR_HEIGHT

	_caption = UIStyle.panel(Color(UIStyle.INK, 0.88), 26, 16)
	_caption.set_anchors_preset(PRESET_CENTER_BOTTOM)
	_caption.offset_left = -720
	_caption.offset_right = 720
	_caption.offset_top = -250
	_caption.offset_bottom = -150
	_caption_label = UIStyle.label("", 34, UIStyle.PAPER, true)
	_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_child(_caption_label)
	_caption.visible = false
	add_child(_caption)

	_alert = UIStyle.panel(UIStyle.CARD, 28, 22)
	_alert.set_anchors_preset(PRESET_CENTER_TOP)
	_alert.offset_left = -430
	_alert.offset_right = 430
	_alert.offset_top = 130
	_alert.offset_bottom = 130
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	var dot := Control.new()
	dot.custom_minimum_size = Vector2(26, 26)
	dot.draw.connect(func(): dot.draw_circle(Vector2(13, 13), 11.0, UIStyle.CORAL))
	head.add_child(dot)
	var kicker := UIStyle.label("EMERGENCY ALERT", 26, UIStyle.CORAL, true)
	kicker.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(kicker)
	head.add_child(UIStyle.label("now", 22, UIStyle.SOFT))
	v.add_child(head)
	v.add_child(UIStyle.wrapped("FLOOD WARNING: the sea wall has broken. Leave the promenade NOW. Share this with everyone!",
		32, UIStyle.INK, 780, true))
	v.add_child(UIStyle.label("From: 7702", 22, UIStyle.SOFT))
	_alert.add_child(v)
	_alert.visible = false
	add_child(_alert)

	_skip = UIStyle.button("Skip  >", Color(UIStyle.INK, 0.85), UIStyle.PAPER, 24)
	_skip.set_anchors_preset(PRESET_TOP_RIGHT)
	_skip.offset_left = -190
	_skip.offset_right = -28
	_skip.offset_top = 110
	_skip.offset_bottom = 170
	_skip.pressed.connect(func(): skip_pressed.emit())
	_skip.visible = false
	add_child(_skip)


func _bar(preset: LayoutPreset) -> ColorRect:
	var r := ColorRect.new()
	r.color = UIStyle.INK
	r.set_anchors_preset(preset)
	r.mouse_filter = MOUSE_FILTER_IGNORE
	r.visible = false
	add_child(r)
	return r


func _new_layer(dim_alpha: float) -> Control:
	_clear()
	_layer = Control.new()
	_layer.set_anchors_preset(PRESET_FULL_RECT)
	_layer.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_layer)
	# Behind the bars, caption and skip button.
	move_child(_layer, 0)
	_layer.add_child(UIStyle.dim(dim_alpha))
	return _layer


func _clear() -> void:
	if _layer:
		_layer.queue_free()
		_layer = null


func _on_continue() -> void:
	_clear()
	continued.emit()


func _column(parent: Control, box_size: Vector2, sep: int) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", sep)
	UIStyle.center(col, box_size)
	parent.add_child(col)
	return col


func _card(parent: Control, box_size: Vector2, bg: Color) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIStyle.box(bg, 30, 40))
	UIStyle.center(card, box_size)
	parent.add_child(card)
	return card


func _vbox(parent: Control, sep: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", sep)
	parent.add_child(v)
	return v


func _badge(n: int, s: Dictionary) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 300
	v.add_theme_constant_override("separation", 10)
	var color: Color = s.get("color", UIStyle.TEAL)
	var light: bool = s.get("light_text", true)
	var disc := Control.new()
	disc.custom_minimum_size = Vector2(0, 140)
	disc.draw.connect(_draw_badge.bind(disc, n, color, light))
	v.add_child(disc)
	var title := UIStyle.label(s.get("name", ""), 28, color.darkened(0.15), true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var skill := UIStyle.wrapped(s.get("skill", ""), 26, UIStyle.INK, 300, true)
	skill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(skill)
	var habit := UIStyle.wrapped(s.get("habit", ""), 22, UIStyle.SOFT, 300)
	habit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(habit)
	return v


func _draw_badge(disc: Control, n: int, color: Color, light: bool) -> void:
	var c := Vector2(disc.size.x / 2.0, 70)
	disc.draw_circle(c, 64.0, color)
	disc.draw_arc(c, 64.0, 0.0, TAU, 48, UIStyle.INK, 4.0, true)
	var font := UIStyle.bold_font()
	var text := str(n)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
	disc.draw_string(font, c + Vector2(-w / 2.0, 22), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64,
		UIStyle.PAPER if light else UIStyle.INK)


func _on_start() -> void:
	_clear()
	started.emit()


func _rule(h: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = UIStyle.INK
	r.custom_minimum_size = Vector2(0, h)
	r.mouse_filter = MOUSE_FILTER_IGNORE
	return r


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	return c


func _outline(l: Label, size: int) -> void:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", UIStyle.INK)
	l.add_theme_constant_override("outline_size", size)
