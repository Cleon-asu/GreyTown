class_name Phone
extends Control
## The spy's phone, in place of an evidence board. The case file lists every
## clue found so far, and each clue opens as a page: a post, an account, a
## notice, a photo or a list. Some pages lead to more clues: a post's account,
## a notice's link, an odd detail spotted with the magnifier in a photo. With
## every clue found the spy posts a reply; the right one closes the case. A
## wrong reply only explains why (no penalty).

signal closed
## The right reply went out: the case is solved.
signal posted
## A clue was found inside the phone, not out in town.
signal clue_found(id: String)

const FRAME := Vector2(700, 1010)
const WIDTH := 560.0
const NOTE_BG := Color("F4EFE1")
const POST_PAGE := "#post"
const PHOTO_PAGE := "photo:"

var _title: Label
var _back: Button
var _scroll: ScrollContainer
var _content: VBoxContainer
var _bar: HBoxContainer
var _count: Label
var _post_button: Button
var _history: Array[String] = []
var _page := ""
var _busy := false
## Photo details already looked at, "clue_id:index".
var _seen := {}


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	_build()


## Opens on the case file, or straight on one clue's page.
func open(clue_id := "") -> void:
	_history.clear()
	_busy = false
	visible = true
	_show(clue_id)


func close() -> void:
	if not visible or _busy:
		return
	visible = false
	closed.emit()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_ESCAPE:
			if _history.is_empty():
				close()
			else:
				_go_back()
			get_viewport().set_input_as_handled()
		KEY_P, KEY_B:
			close()
			get_viewport().set_input_as_handled()


# --- pages --------------------------------------------------------------

func _go(page: String) -> void:
	_history.append(_page)
	_show(page)


func _go_back() -> void:
	_show(_history.pop_back() if not _history.is_empty() else "")


func _show(page: String) -> void:
	_page = page
	for c in _content.get_children():
		c.queue_free()
	_back.visible = page != ""
	_scroll.scroll_vertical = 0
	if page == "":
		_file_page()
	elif page == POST_PAGE:
		_post_page()
	elif page.begins_with(PHOTO_PAGE):
		_photo_page(page.substr(PHOTO_PAGE.length()))
	else:
		_clue_page(page)
	_refresh_bar()


func _refresh_bar() -> void:
	var total := GameState.scrap_count()
	var found := GameState.found_count()
	_bar.visible = _page != POST_PAGE and not _busy
	_count.text = "Clues  %d / %d" % [found, total]
	var can_post := GameState.all_collected()
	_post_button.disabled = not can_post
	_post_button.text = "Post the truth" if can_post else "Find every clue to post"


## Collects a clue found inside the phone. True if it is new.
func _found(id: String) -> bool:
	if GameState.collect(id):
		clue_found.emit(id)
		return true
	return false


## The case file: the case, then every clue found so far.
func _file_page() -> void:
	var c := GameState.current_case()
	_title.text = "Case %d" % GameState.phase
	_add(UIStyle.wrapped(c.get("case", ""), 40, UIStyle.INK, WIDTH, true))
	_add(UIStyle.wrapped(c.get("question", ""), 28, UIStyle.SOFT, WIDTH))
	_add(_spacer(6))
	var in_phone := {}
	var pages := 0
	for s in GameState.scraps():
		if GameState.is_collected(s["id"]):
			var leads := GameState.open_leads(s["id"])
			for lead in leads:
				in_phone[lead] = true
			if not leads.is_empty():
				pages += 1
			_add(_clue_row(s, not leads.is_empty()))
	var left := GameState.scrap_count() - GameState.found_count()
	if left == 0:
		_add(UIStyle.wrapped("You have every clue. Post the truth.", 26, UIStyle.TEAL_DEEP, WIDTH, true))
		return
	var here := in_phone.size()
	if here > 0:
		_add(UIStyle.wrapped("%d more clue%s right here: open the %s marked NEW LEAD." % [
			here, "" if here == 1 else "s", "page" if pages == 1 else "pages"], 26, UIStyle.CORAL, WIDTH, true))
	var town := left - here
	if town > 0:
		_add(UIStyle.wrapped("%d more clue%s in town: follow the lead and search with your magnifier." % [
			town, "" if town == 1 else "s"], 24, UIStyle.SOFT, WIDTH))


## One found clue in the case file. lead: its page points to a clue not found yet.
func _clue_row(s: Dictionary, lead := false) -> Control:
	var card := _card(UIStyle.CARD, _go.bind(s["id"]))
	if lead:
		card.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.CARD, 22, 18, UIStyle.CORAL, 3))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(_kind_icon(s.get("kind", "note")))
	var v := VBoxContainer.new()
	v.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(UIStyle.label(s.get("title", ""), 28, UIStyle.INK, true))
	v.add_child(UIStyle.wrapped(s.get("detail", ""), 22, UIStyle.SOFT, WIDTH - 140))
	if lead:
		v.add_child(UIStyle.label("NEW LEAD  >", 20, UIStyle.CORAL, true))
	row.add_child(v)
	card.add_child(row)
	return card


func _clue_page(id: String) -> void:
	var s := GameState.scrap(id)
	_title.text = s.get("title", "")
	match s.get("kind", "note"):
		"post":
			_post_view(s)
		"profile":
			_profile_view(s)
		"photo":
			_photo_view(s)
		"list":
			_list_view(s)
		_:
			_note_view(s)


func _post_view(s: Dictionary) -> void:
	var card := _card(UIStyle.CARD)
	var v := _vbox(card, 14)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	head.add_child(_avatar(s.get("name", "?"), 72))
	var who := VBoxContainer.new()
	who.add_theme_constant_override("separation", 2)
	who.add_child(_name_row(s, 28))
	var account: String = s.get("account", "")
	if account != "":
		var link := _link(s.get("handle", ""), _open_found.bind(account), not GameState.is_collected(account))
		link.tooltip_text = "Check this account"
		who.add_child(link)
	else:
		who.add_child(UIStyle.label(s.get("handle", ""), 22, UIStyle.SOFT))
	who.add_child(UIStyle.label(s.get("time", "") + " ago", 20, UIStyle.SOFT))
	head.add_child(who)
	v.add_child(head)
	v.add_child(UIStyle.wrapped(s.get("text", ""), 30, UIStyle.INK, WIDTH - 50, true))
	var art: String = s.get("photo", "")
	if art != "":
		var frame := _card(Color.TRANSPARENT, _go.bind(PHOTO_PAGE + s["id"]), 0)
		var photo := PhotoArt.new()
		photo.custom_minimum_size = Vector2(WIDTH - 50, 300)
		photo.setup(art)
		frame.add_child(photo)
		frame.tooltip_text = "Look closer with the magnifier"
		v.add_child(frame)
	v.add_child(UIStyle.label(s.get("stats", ""), 22, UIStyle.SOFT, true))
	_add(card)
	if s.get("hint", "") != "":
		_add(UIStyle.wrapped(s["hint"], 24, UIStyle.TEAL_DEEP, WIDTH, true))


func _profile_view(s: Dictionary) -> void:
	var card := _card(UIStyle.CARD)
	var v := _vbox(card, 10)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	head.add_child(_avatar(s.get("name", "?"), 96))
	var who := VBoxContainer.new()
	who.add_child(_name_row(s, 32))
	who.add_child(UIStyle.label(s.get("handle", ""), 24, UIStyle.SOFT))
	var verified: bool = s.get("verified", false)
	who.add_child(UIStyle.label("Official, verified" if verified else "Not verified: no check mark", 22,
		UIStyle.TEAL_DEEP if verified else UIStyle.CORAL, true))
	head.add_child(who)
	v.add_child(head)
	v.add_child(UIStyle.wrapped(s.get("bio", ""), 26, UIStyle.INK, WIDTH - 50))
	var joined: String = s.get("joined", "")
	v.add_child(UIStyle.label(joined, 26, UIStyle.CORAL if "today" in joined.to_lower() else UIStyle.INK, true))
	v.add_child(UIStyle.label("%s   ·   %s" % [s.get("followers", ""), s.get("posts", "")], 24, UIStyle.SOFT))
	if s.get("location", "") != "":
		v.add_child(UIStyle.wrapped("Location: " + s["location"], 24, UIStyle.INK, WIDTH - 50, true))
	_add(card)
	_add(UIStyle.label("Latest posts", 24, UIStyle.SOFT, true))
	for line in s.get("latest", []):
		var p := _card(Color(UIStyle.CARD, 0.7), Callable(), 12)
		p.add_child(UIStyle.wrapped(line, 24, UIStyle.INK, WIDTH - 40))
		_add(p)


func _note_view(s: Dictionary) -> void:
	var card := _card(NOTE_BG)
	var v := _vbox(card, 12)
	v.add_child(UIStyle.label(s.get("heading", ""), 24, UIStyle.CORAL, true))
	for line in s.get("lines", []):
		v.add_child(UIStyle.wrapped(line, 28, UIStyle.INK, WIDTH - 50))
	_add(card)
	var link: Dictionary = s.get("link", {})
	if not link.is_empty():
		var clue: String = link.get("clue", "")
		_add(_link(link.get("label", "Open"), _open_found.bind(clue), not GameState.is_collected(clue)))


func _photo_view(s: Dictionary) -> void:
	var photo := PhotoArt.new()
	photo.custom_minimum_size = Vector2(WIDTH, 380)
	photo.setup(s.get("art", ""), [], true)
	_add(photo)
	_add(UIStyle.wrapped(s.get("caption", ""), 26, UIStyle.INK, WIDTH))


func _list_view(s: Dictionary) -> void:
	_add(UIStyle.label(s.get("heading", ""), 24, UIStyle.CORAL, true))
	var card := _card(UIStyle.CARD)
	var grid := GridContainer.new()
	var columns: Array = s.get("columns", [])
	grid.columns = maxi(columns.size(), 1)
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 10)
	for c in columns:
		grid.add_child(UIStyle.label(c, 22, UIStyle.SOFT, true))
	var widths: Array = [210, 300] if columns.size() == 2 else [220, 170, 100]
	for row in s.get("rows", []):
		for i in (row as Array).size():
			var l := UIStyle.label(row[i], 22, UIStyle.INK)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = widths[mini(i, widths.size() - 1)]
			grid.add_child(l)
	card.add_child(grid)
	_add(card)
	_add(UIStyle.wrapped(s.get("footer", ""), 26, UIStyle.CORAL, WIDTH, true))


## A post's photo, under the magnifier.
func _photo_page(id: String) -> void:
	var s := GameState.scrap(id)
	_title.text = "Magnifier"
	_add(UIStyle.wrapped("Move the magnifier over the photo. Click anything odd.", 26, UIStyle.TEAL_DEEP, WIDTH, true))
	var photo := PhotoArt.new()
	photo.custom_minimum_size = Vector2(WIDTH, 400)
	var spots: Array = s.get("spots", [])
	photo.setup(s.get("photo", ""), spots, true)
	for i in spots.size():
		if _seen.has("%s:%d" % [id, i]):
			photo.picked[i] = true
	_add(photo)
	var note := _vbox(_add(_card(NOTE_BG)), 10)
	note.add_child(UIStyle.wrapped("Nothing yet. Search every corner of the photo.", 26, UIStyle.SOFT, WIDTH - 50))
	photo.spot_picked.connect(_on_photo_spot.bind(id, photo, note))


func _on_photo_spot(index: int, id: String, photo: PhotoArt, note: VBoxContainer) -> void:
	var spot: Dictionary = GameState.scrap(id).get("spots", [])[index]
	_seen["%s:%d" % [id, index]] = true
	photo.picked[index] = true
	for c in note.get_children():
		c.queue_free()
	note.add_child(UIStyle.wrapped(spot.get("label", ""), 28, UIStyle.INK, WIDTH - 50, true))
	var clue: String = spot.get("clue", "")
	if clue != "":
		var fresh := _found(clue)
		note.add_child(UIStyle.label("New clue: " + GameState.scrap(clue).get("title", "") if fresh
			else "Already in your case file.", 22, UIStyle.TEAL_DEEP, true))
		_refresh_bar()


## The reply: pick what to post.
func _post_page() -> void:
	var c := GameState.current_case()
	var post: Dictionary = c.get("post", {})
	_title.text = "New post"
	_add(UIStyle.wrapped(post.get("prompt", ""), 32, UIStyle.INK, WIDTH, true))
	_add(UIStyle.label("Pick what to post:", 24, UIStyle.SOFT))
	var why := UIStyle.wrapped("", 26, UIStyle.CORAL, WIDTH, true)
	var choices: Array = post.get("choices", [])
	for i in choices.size():
		var choice: Dictionary = choices[i]
		var card := _card(UIStyle.CARD, _on_choice.bind(choice, why))
		card.add_child(UIStyle.wrapped(choice.get("text", ""), 26, UIStyle.INK, WIDTH - 40))
		_add(card)
	_add(why)


func _on_choice(choice: Dictionary, why: Label) -> void:
	if _busy:
		return
	if not choice.get("right", false):
		why.text = "Not quite. " + choice.get("why", "")
		return
	_busy = true
	for c in _content.get_children():
		c.queue_free()
	_back.visible = false
	_bar.visible = false
	_title.text = "Posted"
	var card := _card(UIStyle.CARD)
	var v := _vbox(card, 12)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	head.add_child(_avatar("Spy", 64))
	var who := VBoxContainer.new()
	who.add_child(UIStyle.label("The Spy", 26, UIStyle.INK, true))
	who.add_child(UIStyle.label("@cascais_spy  ·  now", 20, UIStyle.SOFT))
	head.add_child(who)
	v.add_child(head)
	v.add_child(UIStyle.wrapped(choice.get("text", ""), 28, UIStyle.INK, WIDTH - 50, true))
	_add(card)
	var done := UIStyle.label("Posted. The truth is spreading.", 30, UIStyle.TEAL_DEEP, true)
	_add(done)
	card.modulate.a = 0.0
	done.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(card, "modulate:a", 1.0, 0.35)
	tw.tween_property(done, "modulate:a", 1.0, 0.3)
	tw.tween_interval(1.4)
	tw.tween_callback(_on_posted)


func _on_posted() -> void:
	_busy = false
	visible = false
	posted.emit()


func _open_found(id: String) -> void:
	if id == "":
		return
	_found(id)
	_go(id)


# --- building -----------------------------------------------------------

func _build() -> void:
	var dim := UIStyle.dim(0.55)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			close()
	)
	add_child(dim)

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.INK, 70, 22))
	UIStyle.center(frame, FRAME)
	add_child(frame)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	frame.add_child(outer)
	var status := HBoxContainer.new()
	var clock := UIStyle.label("20:41", 22, UIStyle.PAPER, true)
	clock.size_flags_horizontal = SIZE_EXPAND_FILL
	status.add_child(clock)
	status.add_child(UIStyle.label("Cascais  ·  4G  ·  62%", 20, UIStyle.MIST, true))
	outer.add_child(status)

	var screen := PanelContainer.new()
	screen.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.PAPER, 44, 22))
	screen.size_flags_vertical = SIZE_EXPAND_FILL
	outer.add_child(screen)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	screen.add_child(v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	_back = UIStyle.button("<", UIStyle.TEAL_TINT, UIStyle.TEAL_DEEP, 26)
	_back.tooltip_text = "Back (Esc)"
	_back.pressed.connect(_go_back)
	top.add_child(_back)
	_title = UIStyle.label("", 30, UIStyle.INK, true)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_title.clip_text = true
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_title)
	var x := UIStyle.button("Close", UIStyle.INK, UIStyle.PAPER, 22)
	x.tooltip_text = "Close the phone (P or Esc)"
	x.pressed.connect(close)
	top.add_child(x)
	v.add_child(top)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_scroll)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 16)
	_content.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(_content)

	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override("separation", 12)
	_count = UIStyle.label("", 24, UIStyle.SOFT, true)
	_count.size_flags_horizontal = SIZE_EXPAND_FILL
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bar.add_child(_count)
	_post_button = UIStyle.button("Post the truth", UIStyle.CORAL, UIStyle.PAPER, 26)
	_post_button.pressed.connect(_go.bind(POST_PAGE))
	_bar.add_child(_post_button)
	v.add_child(_bar)


func _add(c: Control) -> Control:
	_content.add_child(c)
	return c


## A card; clickable when on_click is valid.
func _card(bg: Color, on_click := Callable(), pad := 18) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIStyle.box(bg, 22, pad))
	p.mouse_filter = MOUSE_FILTER_IGNORE
	if on_click.is_valid():
		p.mouse_filter = MOUSE_FILTER_STOP
		p.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		p.add_theme_stylebox_override("panel", UIStyle.box(bg, 22, pad, UIStyle.LINE, 2))
		p.gui_input.connect(func(e: InputEvent) -> void:
			var mb := e as InputEventMouseButton
			if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				on_click.call()
		)
	return p


func _vbox(parent: Control, sep: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(v)
	return v


## A button to another page. fresh: it leads to a clue not found yet (coral).
func _link(text: String, on_click: Callable, fresh := false) -> Button:
	var b := UIStyle.button(text + "  >" if fresh else text, UIStyle.CORAL if fresh else UIStyle.TEAL_TINT,
		UIStyle.PAPER if fresh else UIStyle.TEAL_DEEP, 24)
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	b.pressed.connect(on_click)
	return b


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	return c


func _name_row(s: Dictionary, font_size: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(UIStyle.label(s.get("name", ""), font_size, UIStyle.INK, true))
	if s.get("verified", false):
		var badge := Control.new()
		badge.custom_minimum_size = Vector2(font_size, font_size)
		badge.mouse_filter = MOUSE_FILTER_IGNORE
		badge.draw.connect(_draw_badge.bind(badge))
		row.add_child(badge)
	return row


func _avatar(who: String, d: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(d, d)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var center := Vector2(d, d) / 2.0
		c.draw_circle(center, d / 2.0, UIStyle.TEAL if who != "Spy" else UIStyle.CORAL)
		var font := UIStyle.bold_font()
		var fs := int(d * 0.45)
		var letter := who.substr(0, 1).to_upper()
		var w := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		c.draw_string(font, center + Vector2(-w / 2.0, fs * 0.35), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIStyle.PAPER)
	)
	return c


func _kind_icon(kind: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(64, 64)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	var letter: String = {"post": "P", "profile": "@", "photo": "I", "list": "#"}.get(kind, "N")
	c.draw.connect(func() -> void:
		c.draw_circle(Vector2(32, 32), 30.0, UIStyle.TEAL_TINT)
		var font := UIStyle.bold_font()
		var w := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		c.draw_string(font, Vector2(32 - w / 2.0, 43), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, UIStyle.TEAL_DEEP)
	)
	return c


func _draw_badge(badge: Control) -> void:
	var r := badge.size.x / 2.0
	var c := Vector2(r, r)
	badge.draw_circle(c, r * 0.8, UIStyle.TEAL)
	badge.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.35, 0), c + Vector2(-r * 0.08, r * 0.3),
		c + Vector2(r * 0.4, -r * 0.3)]), UIStyle.PAPER, 3.0, true)
