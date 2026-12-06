class_name Story
extends Control
## Story moments over the island: the title, captions, the phone alerts that
## start each wave of the shark scare, the newspaper front page and the four
## skills.

signal started
signal continued
signal restart_requested
signal multiplayer_pressed
## Multiplayer end screen (host only): play again, optionally swapping roles.
signal rematch_pressed(swap: bool)
signal leave_pressed

const BAR_HEIGHT := 92.0

const TITLE_FONT := preload("res://art/fonts/PlaywritePT.ttf")
const WRITE_ON := preload("res://ui/story/write_on.gdshader")
const TITLE_LENS := preload("res://art/shaders/title_lens.gdshader")
## The magnifying glass behind the title (title_lens.gdshader): where its centre is, as a
## fraction of the screen, and its radius in screen heights. The handle points to the
## bottom-right corner.
const TITLE_LENS_CENTER := Vector2(0.5, 0.48)
const TITLE_LENS_RADIUS := 0.47
## The grey town under the lens: a picture taken beforehand by
## ui/tools/capture_title_lens.gd (run it again after changing the town), a square
## this many screen heights across, centred on the lens.
const TITLE_TOWN := "res://art/textures/title_lens_town.png"
const TITLE_TOWN_EXTENT := 0.96
## How dark the title's dim layer is.
const TITLE_DIM := 0.12
## The title intro: the lens comes in out of focus and finds its focus, then the title
## appears. Seconds; degrees the handle swings from its resting angle (45, toward the
## bottom-right corner); how many times it rocks; how much bigger the image is when
## fully out of focus.
const INTRO_TIME := 2.9
const INTRO_ROCK_DEGREES := 14.0
const INTRO_ROCKS := 2.0
const INTRO_ZOOM := 0.05

var _layer: Control
var _bar_top: ColorRect
var _bar_bottom: ColorRect
var _caption: PanelContainer
var _caption_label: Label
var _alert: PanelContainer
var _alert_kicker: Label
var _alert_text: Label
var _alert_from: Label
## The title intro in progress: its tweens, and the nodes a skip has to finish.
var _intro_tweens: Array[Tween] = []
var _intro_nodes := {}


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_build()


# --- public -------------------------------------------------------------

## `crowd`: the townsfolk, who keep walking under the lens (see CrowdMask).
func show_title(crowd: Node3D = null) -> void:
	var layer := _new_layer(TITLE_DIM)
	# A magnifying glass behind the letters: the town is grey inside it.
	var lens := _title_lens(crowd)
	layer.add_child(lens)
	var col := _column(layer, Vector2(1200, 560), 26)
	var title := _script_title("Greytown", 150)
	col.add_child(title)
	var tag := UIStyle.label(GameState.opening.get("tagline", "A chain of lies. One spy."), 38, UIStyle.PAPER, true)
	_outline(tag, 12)
	col.add_child(tag)
	col.add_child(_spacer(20))
	var start := UIStyle.button("Start", UIStyle.CORAL, UIStyle.PAPER, 40)
	start.custom_minimum_size = Vector2(300, 0)
	start.size_flags_horizontal = SIZE_SHRINK_CENTER
	start.pressed.connect(_on_start)
	col.add_child(start)
	# The lens comes in out of focus and finds its focus; only then the name writes
	# itself from left to right, like a pen, and the line under it and the button
	# come in. A click or key skips all of it.
	tag.modulate.a = 0.0
	start.modulate.a = 0.0
	start.mouse_filter = MOUSE_FILTER_IGNORE
	start.focus_mode = Control.FOCUS_NONE
	_run_intro(lens, title, tag, start)
	# Multiplayer (1v1) is hidden while the story changes: its button emitted
	# multiplayer_pressed. See multiplayer_plan.md.


# --- the title intro --------------------------------------------------------

func _run_intro(lens: ColorRect, title: Label, tag: Label, start: Button) -> void:
	_intro_nodes = {"lens": lens, "title": title, "tag": tag, "start": start}
	_set_focus(0.0, lens)
	var focus := create_tween()
	focus.tween_method(_set_focus.bind(lens), 0.0, 1.0, INTRO_TIME)
	focus.tween_callback(_reveal_title)
	_intro_tweens = [focus]


## One step of the focusing, t from 0 (out of focus) to 1 (sharp). The focus hunts: it
## gets nearly sharp, slips again, then settles, while the handle rocks with it.
func _set_focus(t: float, lens: ColorRect) -> void:
	if not is_instance_valid(lens):
		return
	var mat := lens.material as ShaderMaterial
	var blur := clampf((1.0 - t) * (0.6 + 0.4 * cos(t * TAU * INTRO_ROCKS)), 0.0, 1.0)
	var rock := INTRO_ROCK_DEGREES * (1.0 - t) * sin(t * TAU * INTRO_ROCKS)
	var angle := deg_to_rad(45.0 + rock)
	mat.set_shader_parameter("blur", blur)
	mat.set_shader_parameter("zoom", 1.0 + INTRO_ZOOM * blur)
	mat.set_shader_parameter("handle_dir", Vector2(cos(angle), sin(angle)))
	lens.modulate.a = smoothstep(0.0, 0.17, t)


## In focus: the name writes itself, then the line and the button fade in.
func _reveal_title() -> void:
	if _intro_nodes.is_empty():
		return
	var title: Label = _intro_nodes["title"]
	var tag: Label = _intro_nodes["tag"]
	var start: Button = _intro_nodes["start"]
	var tw := create_tween()
	tw.tween_interval(2.0)
	tw.tween_property(tag, "modulate:a", 1.0, 0.5)
	tw.tween_callback(_enable_start.bind(start))
	tw.tween_property(start, "modulate:a", 1.0, 0.4)
	tw.tween_callback(_intro_done)
	_intro_tweens.append(_write_on(title, 2.2))
	_intro_tweens.append(tw)


## The whole title is in: nothing is left to skip.
func _intro_done() -> void:
	_intro_nodes.clear()
	_intro_tweens.clear()


func _enable_start(start: Button) -> void:
	if is_instance_valid(start):
		start.mouse_filter = MOUSE_FILTER_STOP
		start.focus_mode = Control.FOCUS_ALL


## The first click or key during the intro jumps to the sharp lens and the whole title.
func _input(event: InputEvent) -> void:
	if _intro_nodes.is_empty():
		return
	var pressed := false
	if event is InputEventKey:
		var key := event as InputEventKey
		# Debug builds: leave main.gd's debug keys (Ctrl/Alt+number, F9) alone.
		if OS.is_debug_build() and (key.ctrl_pressed or key.alt_pressed or key.keycode == KEY_F9):
			return
		pressed = key.pressed and not key.echo
	elif event is InputEventMouseButton:
		pressed = (event as InputEventMouseButton).pressed
	elif event is InputEventScreenTouch:
		pressed = (event as InputEventScreenTouch).pressed
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	_skip_intro()


func _skip_intro() -> void:
	_stop_intro_tweens()
	var lens: ColorRect = _intro_nodes["lens"]
	var title: Label = _intro_nodes["title"]
	var tag: Label = _intro_nodes["tag"]
	var start: Button = _intro_nodes["start"]
	_set_focus(1.0, lens)
	if is_instance_valid(title):
		(title.material as ShaderMaterial).set_shader_parameter("reveal", _write_range(title).y)
	if is_instance_valid(tag):
		tag.modulate.a = 1.0
	if is_instance_valid(start):
		start.modulate.a = 1.0
		_enable_start(start)
	_intro_nodes.clear()


func _stop_intro_tweens() -> void:
	for tw in _intro_tweens:
		if tw and tw.is_valid():
			tw.kill()
	_intro_tweens.clear()


## One line of narration near the bottom of the screen. Empty hides it.
func caption(text: String) -> void:
	_caption_label.text = text
	_caption.visible = text != ""
	if _caption.visible:
		_caption.modulate.a = 0.0
		create_tween().tween_property(_caption, "modulate:a", 1.0, 0.35)


func hide_caption() -> void:
	_caption.visible = false


## A phone notification at the top: the shark alert, a new post, a trend.
## data: {"kicker", "text", "from"}; empty keeps the last one.
func show_alert_card(on := true, data := {}) -> void:
	if not data.is_empty():
		_alert_kicker.text = data.get("kicker", "")
		_alert_text.text = data.get("text", "")
		_alert_from.text = "From: " + data.get("from", "")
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


## verdicts: Array of [text, Color].
func show_front_page(verdicts: Array) -> void:
	var layer := _new_layer(0.7)
	var card := _card(layer, Vector2(1180, 880), Color("F4EFE1"))
	var v := _vbox(card, 12)
	var mast := UIStyle.label("THE DAILY TIDE", 84, UIStyle.INK, true)
	mast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(mast)
	v.add_child(_rule(5))
	var date := UIStyle.label("Cascais  ·  Special edition  ·  Price: one good question", 22, UIStyle.SOFT)
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(date)
	v.add_child(_rule(2))
	v.add_child(_spacer(10))
	v.add_child(UIStyle.label("EXCLUSIVE", 26, UIStyle.CORAL, true))
	var head := UIStyle.wrapped("BOTS PAID FOR BY MINISTER VEX", 80, UIStyle.INK, 1080, true)
	v.add_child(head)
	v.add_child(UIStyle.wrapped("A fake account, an AI shark with fingers, 48 bot accounts: the money trail ends at the Minister, who wanted Cascais scared before Sunday's vote. A local spy checked every claim before sharing it.",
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
	var title := UIStyle.label("Cascais has its colors back", 58, UIStyle.INK, true)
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
	# Above the HUD message line (bottom -190..-120), so the two never overlap.
	_caption.offset_top = -340
	_caption.offset_bottom = -240
	_caption.grow_vertical = Control.GROW_DIRECTION_BEGIN   # a second line grows upward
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
	_alert_kicker = UIStyle.label("EMERGENCY ALERT", 26, UIStyle.CORAL, true)
	_alert_kicker.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(_alert_kicker)
	head.add_child(UIStyle.label("now", 22, UIStyle.SOFT))
	v.add_child(head)
	_alert_text = UIStyle.wrapped("", 32, UIStyle.INK, 780, true)
	v.add_child(_alert_text)
	_alert_from = UIStyle.label("", 22, UIStyle.SOFT)
	v.add_child(_alert_from)
	_alert.add_child(v)
	_alert.visible = false
	add_child(_alert)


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
	_stop_intro_tweens()
	_intro_nodes.clear()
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


## The magnifying glass drawn over the town behind the title: inside it the town is grey.
func _title_lens(crowd: Node3D) -> ColorRect:
	var lens := ColorRect.new()
	lens.set_anchors_preset(PRESET_FULL_RECT)
	lens.mouse_filter = MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = TITLE_LENS
	mat.set_shader_parameter("lens_uv", TITLE_LENS_CENTER)
	# Off for now: the grey town under the lens may become a pre-recorded video (the
	# same crowd motion recorded grey and in colour). Until then the lens greys the
	# screen. To try the still picture with the live crowd, uncomment this.
	#if ResourceLoader.exists(TITLE_TOWN):
	#	mat.set_shader_parameter("town", load(TITLE_TOWN))
	#	mat.set_shader_parameter("has_town", true)
	#	mat.set_shader_parameter("town_extent", TITLE_TOWN_EXTENT)
	#	mat.set_shader_parameter("town_dim", Color(UIStyle.INK, TITLE_DIM))
	#	if crowd:
	#		var mask := CrowdMask.new()
	#		lens.add_child(mask)
	#		mask.setup(crowd)
	#		mat.set_shader_parameter("crowd_mask", mask.get_texture())
	#		mat.set_shader_parameter("has_crowd_mask", true)
	lens.material = mat
	lens.resized.connect(_fit_lens.bind(lens))
	_fit_lens.call_deferred(lens)
	return lens


## Keeps the lens round on any window shape and inside it on narrow ones.
func _fit_lens(lens: ColorRect) -> void:
	if not is_instance_valid(lens) or lens.size.y <= 0.0:
		return
	var aspect := lens.size.x / lens.size.y
	var mat := lens.material as ShaderMaterial
	mat.set_shader_parameter("aspect", aspect)
	mat.set_shader_parameter("radius", minf(TITLE_LENS_RADIUS, 0.46 * aspect))


## A title in the handwritten Playwrite PT, hidden until _write_on.
func _script_title(text: String, size: int) -> Label:
	var font := FontVariation.new()
	font.base_font = TITLE_FONT
	font.variation_opentype = {"wght": 400}
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", UIStyle.PAPER)
	_outline(l, 18)
	var mat := ShaderMaterial.new()
	mat.shader = WRITE_ON
	mat.set_shader_parameter("reveal", -1000.0)
	l.material = mat
	return l


## Wipes the title in from left to right with a soft pen edge.
func _write_on(l: Label, duration: float) -> Tween:
	var span := _write_range(l)
	var mat := l.material as ShaderMaterial
	mat.set_shader_parameter("reveal", span.x)
	var tw := l.create_tween()
	tw.tween_method(func(x: float): mat.set_shader_parameter("reveal", x), span.x, span.y, duration) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return tw


## Where the pen edge starts and ends (x in the label) to wipe the whole text in.
func _write_range(l: Label) -> Vector2:
	var font := l.get_theme_font("font")
	var size := l.get_theme_font_size("font_size")
	var w := font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var from := (l.size.x - w) / 2.0 - 40.0
	return Vector2(from, from + w + 80.0)


func _outline(l: Label, size: int) -> void:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", UIStyle.INK)
	l.add_theme_constant_override("outline_size", size)
