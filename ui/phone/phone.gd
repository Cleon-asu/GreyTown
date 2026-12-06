class_name Phone
extends Control
## The spy's phone, in place of an evidence board. It opens on its social
## feed (the case's posts); each clue opens as a page: a post, an account, a
## notice, a photo or a list. Some pages lead to more clues: a post's account,
## a notice's link, an odd detail spotted with the magnifier in a photo. With
## every clue found the spy posts a reply; the right one closes the case. A
## wrong reply only explains why (no penalty).

signal closed
## The right reply went out: the case is solved.
signal posted
## A clue was found inside the phone, not out in town.
signal clue_found(id: String)
## Under the post: "like" or "report" (see the case's "decide").
signal decided(choice: String)

const FRAME := Vector2(500, 940)
## The phone sits a little above the middle, so the tip line fits under it.
const LIFT := 40.0
const WIDTH := 436.0
const NOTE_BG := Color("F4EFE1")
const SCREEN_BG := Color("FDFCF8")
## Width of a post's text column (right of the avatar).
const POST_COLUMN := WIDTH - 80.0
const POST_PAGE := "#post"
const PHOTO_PAGE := "photo:"

var _title: Label
var _back: Button
var _scroll: ScrollContainer
var _content: VBoxContainer
var _bar: HBoxContainer
var _post_button: Button
## The tip under the feed ("Investigate the account ...").
var _tip: Label
var _tip_label: Label
var _logo: Control
var _dim: ColorRect
## Set by main once every object of the case is found: the feed then asks
## "What do you want to do?" under the post (Like / Report).
var decide_ready := false:
	set(v):
		decide_ready = v
		_refresh_close()
var _close_button: Button
var _history: Array[String] = []
## The "why are you reporting?" panel while it is open (see ReportPanel).
var _report: ReportPanel
var _page := ""
var _busy := false
## Photo details already looked at, "clue_id:index".
var _seen := {}
## Where the main post's own part ends in the page just built (a child index of `_content`).
var _post_main_end := -1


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


## Opens on a clue found from outside (a newspaper's link): it is collected,
## and Back leads to the feed.
func open_found(id: String) -> void:
	open("")
	_open_found(id)


func close() -> void:
	if not visible or _busy or decide_ready:
		return   # while Like / Report is waiting, the phone stays up until the player decides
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
			if _report != null:
				_report.cancel()
			elif _history.is_empty():
				close()
			else:
				_go_back()
			get_viewport().set_input_as_handled()
		KEY_P, KEY_B, KEY_I:
			close()
			get_viewport().set_input_as_handled()


# --- pages --------------------------------------------------------------

func _go(page: String) -> void:
	_history.append(_page)
	if page != "" and page != POST_PAGE and not page.begins_with(PHOTO_PAGE):
		var kind: String = GameState.scrap(page).get("kind", "")
		if kind == "photo" or page in ["receipt", "flyer"]:
			Audio.play_sfx("paper")
	_show(page)


func _go_back() -> void:
	_show(_history.pop_back() if not _history.is_empty() else "")


func _show(page: String) -> void:
	_page = page
	for c in _content.get_children():
		c.queue_free()
	# The back arrow keeps its place, so the logo or title stays centered.
	_back.disabled = page == ""
	_back.modulate.a = 0.0 if page == "" else 1.0
	_logo.visible = page == ""
	_title.visible = page != ""
	_scroll.scroll_vertical = 0
	_set_tip("")
	if page == "":
		_feed_page()
	elif page == POST_PAGE:
		_post_page()
	elif page.begins_with(PHOTO_PAGE):
		_photo_page(page.substr(PHOTO_PAGE.length()))
	else:
		_clue_page(page)
	_refresh_bar()


## While the player must choose Like or Report, the phone cannot be closed: the X is hidden.
func _refresh_close() -> void:
	if _close_button == null:
		return
	_close_button.disabled = decide_ready
	_close_button.modulate.a = 0.0 if decide_ready else 1.0


func _refresh_bar() -> void:
	# A Like / Report case has nothing to count or post: no bottom bar.
	var c := GameState.current_case()
	_bar.visible = _page != POST_PAGE and not _busy and not c.has("decide") and not c.has("compare") and not c.has("sort")
	# A case that ends with Like / Report, or with comparing two photos, has no
	# "Post the truth".
	_post_button.visible = not c.has("decide") and not c.has("compare") and not c.has("sort")
	var can_post := GameState.all_collected()
	_post_button.disabled = not can_post
	_post_button.text = "Post the truth" if can_post else "Find every clue to post"


## Collects a clue found inside the phone. True if it is new.
func _found(id: String) -> bool:
	if GameState.collect(id):
		clue_found.emit(id)
		return true
	return false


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


## A post as a social feed (like X or Threads): the post on top, other
## people's posts under it. The name and handle open the account.
func _post_view(s: Dictionary) -> void:
	_post_block(s, true)
	_set_tip(s.get("hint", ""))


## The phone's home: the social feed. This case's posts first (newest on
## top), then the posts of the cases before. Names open the accounts.
func _feed_page() -> void:
	_title.text = "Home"
	var tip := ""
	var shown := 0
	var main_end := -1
	var current: Array = GameState.scraps().duplicate()
	current.reverse()
	for s in current:
		if s.get("kind", "") == "post" and GameState.is_collected(s["id"]):
			var decide: Dictionary = GameState.current_case().get("decide", {})
			var question: Control = null
			if decide_ready and decide.get("post", "") == s["id"]:
				question = _decide_card(decide)
				# The question stands under the phone, the buttons under the post.
				tip = decide.get("prompt", "-")
			_post_block(s, true, question)
			if main_end < 0:
				main_end = _post_main_end
			shown += 1
			var account: String = s.get("account", "")
			if tip == "" and (account == "" or not GameState.is_collected(account)):
				tip = s.get("hint", "")
	for p in range(GameState.phase - 1, 0, -1):
		var earlier: Array = GameState.cases.get(p, {}).get("scraps", [])
		for s in earlier:
			if s.get("kind", "") == "post":
				# Closed cases: just to read, no links.
				_post_block(s, false)
				shown += 1
	if shown == 0:
		_add(UIStyle.wrapped("No new posts.", 20, UIStyle.SOFT, WIDTH))
	# The first time the post of case 1 or 2 is shown, what is under it fades out, more and
	# more, so the eye stays on the post.
	if main_end >= 0 and GameState.phase <= 2 and not GameState.focus_seen.get(GameState.phase, false):
		GameState.focus_seen[GameState.phase] = true
		_fade_below(main_end)
	_set_tip("" if tip == "-" else tip)
	if decide_ready:
		# The question sits right under the post: start the page there.
		_scroll.scroll_vertical = 0


## "What do you want to do?": Like or Report, right under the post.
func _decide_card(d: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.CARD, 22, 16, UIStyle.CORAL, 3))
	var v := _vbox(card, 12)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var like := _decide_button("Like", "like", UIStyle.TEAL_TINT, UIStyle.TEAL_DEEP)
	var report := _decide_button("Report", "report", UIStyle.CORAL, UIStyle.PAPER)
	row.add_child(like)
	row.add_child(report)
	v.add_child(row)
	var why := UIStyle.wrapped("", 18, UIStyle.CORAL, WIDTH - 60, true)
	why.visible = false
	v.add_child(why)
	like.pressed.connect(_on_like.bind(d, why))
	report.pressed.connect(_on_report.bind(d, card, [like, report]))
	return card


func _decide_button(text: String, icon_kind: String, bg: Color, fg: Color) -> Button:
	var b := UIStyle.button("      " + text, bg, fg, 20)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 54
	var icon := Control.new()
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	icon.draw.connect(func():
		var text_w := UIStyle.bold_font().get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var c := Vector2((b.size.x - text_w) / 2.0 + 14, b.size.y / 2.0)
		if icon_kind == "like":
			var pts := PackedVector2Array()
			for i in 33:
				var t := TAU * i / 32.0
				pts.append(c + Vector2(16.0 * pow(sin(t), 3), -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))) * 0.6)
			icon.draw_colored_polygon(pts, fg)
		else:
			icon.draw_line(c + Vector2(-7, 11), c + Vector2(-7, -11), fg, 3.0, true)
			icon.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -11), c + Vector2(9, -6),
				c + Vector2(-6, 0)]), fg))
	b.add_child(icon)
	return b


## Like: it spreads the fake. The screen goes darker for a moment, and a line
## says why; the player can choose again.
func _on_like(d: Dictionary, why: Label) -> void:
	if _busy:
		return
	if _report != null:
		_close_report()
	why.text = d.get("like_why", "Investigate all of this again.")
	why.visible = true
	decided.emit("like")
	var tw := create_tween()
	tw.tween_property(_dim, "color:a", 0.9, 0.25)
	tw.tween_interval(0.5)
	tw.tween_property(_dim, "color:a", 0.55, 0.8)


## Report: asks why first (the case's "report" block): a line grows out of the button into a box
## with the reasons, and only the right reason reports the account. Tapping Report again closes it.
## Then the grey lightens (main), the card says so, and the case closes like a right post.
## Without a "report" block it reports at once.
func _on_report(d: Dictionary, card: PanelContainer, buttons: Array = []) -> void:
	if _busy:
		return
	if _report != null:
		_report.cancel()
		return
	var ask: Dictionary = d.get("report", {})
	if ask.is_empty() or buttons.size() < 2:
		_finish_report(d, card)
		return
	var button := buttons[1] as Button
	var rect := button.get_global_rect()
	# The box stands just right of the phone body.
	var left_x := global_position.x + size.x / 2.0 + FRAME.x / 2.0 + 60.0
	_report = ReportPanel.new()
	add_child(_report)
	_report.open(ask, Vector2(rect.end.x, rect.position.y + rect.size.y / 2.0), left_x)
	create_tween().tween_property(_dim, "color:a", 0.7, 0.25)
	_report.cancelled.connect(_close_report)
	_report.confirmed.connect(func() -> void:
		_close_report()
		_finish_report(d, card))


func _close_report() -> void:
	if _report != null:
		_report.queue_free()
		_report = null
	create_tween().tween_property(_dim, "color:a", 0.55, 0.25)


## The report goes through.
func _finish_report(d: Dictionary, card: PanelContainer) -> void:
	_busy = true
	Audio.play_sfx("phone_post")
	decided.emit("report")
	for c in card.get_children():
		c.queue_free()
	card.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.TEAL_TINT, 22, 16, UIStyle.TEAL, 3))
	var done := UIStyle.wrapped(d.get("report_done", "Reported."), 20, UIStyle.TEAL_DEEP, WIDTH - 60, true)
	card.add_child(done)
	done.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(done, "modulate:a", 1.0, 0.3)
	tw.tween_interval(2.2)
	tw.tween_callback(_on_posted)


## One post with its picture and counts, then the other people's posts that
## came with it (its "feed"), each closed by a line. live: the name opens
## the account and a drawn photo opens under the magnifier.
func _post_block(s: Dictionary, live: bool, after: Control = null) -> void:
	var account: String = s.get("account", "")
	var open_account := Callable()
	if live and account != "":
		open_account = _open_found.bind(account)
	var fresh := live and account != "" and not GameState.is_collected(account)
	var v := _feed_post(s, open_account, fresh)
	var image: String = s.get("image", "")
	if image != "" and ResourceLoader.exists(image):
		var tex := TextureRect.new()
		tex.texture = load(image)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex.mouse_filter = MOUSE_FILTER_IGNORE
		v.add_child(_rounded(tex, 230.0))
	var art: String = s.get("photo", "")
	if art != "":
		var photo := PhotoArt.new()
		photo.setup(art)
		var frame := _rounded(photo, 230.0, _go.bind(PHOTO_PAGE + s["id"]) if live else Callable())
		if live:
			frame.tooltip_text = "Look closer with the magnifier"
		v.add_child(frame)
	v.add_child(_actions(s))
	if after:
		# Right under the post, before the other people's posts.
		_add(after)
	_post_main_end = _content.get_child_count()
	for other in s.get("feed", []):
		_add(_divider())
		var o := _feed_post(other)
		o.add_child(_actions(other))
	_add(_divider())


## Fades everything in the page from child `from` down: nearly clear right under the post,
## almost gone at the bottom. Still clickable; it is only a visual focus.
func _fade_below(from: int) -> void:
	var kids := _content.get_children()
	var n := kids.size() - from
	for i in n:
		(kids[from + i] as CanvasItem).modulate.a = lerpf(0.7, 0.12, float(i) / float(maxi(n - 1, 1)))


## A picture in a post: full column width, rounded corners.
func _rounded(child: Control, h: float, on_click := Callable()) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.LINE, 18))
	p.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	p.custom_minimum_size = Vector2(POST_COLUMN, h)
	p.mouse_filter = MOUSE_FILTER_IGNORE
	child.custom_minimum_size = Vector2(POST_COLUMN, h)
	p.add_child(child)
	if on_click.is_valid():
		p.mouse_filter = MOUSE_FILTER_STOP
		p.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		p.gui_input.connect(func(e: InputEvent) -> void:
			var mb := e as InputEventMouseButton
			if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				on_click.call()
		)
	return p


## One post in a feed: avatar left; name, handle, time and the menu dots on
## one line; the text under it. on_name: the name line opens the account
## (fresh: the handle is coral until it is opened). Returns the column, so
## a picture or the counts can follow.
func _feed_post(s: Dictionary, on_name := Callable(), fresh := false) -> VBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	var av := _avatar(s.get("name", "?"), 46)
	av.size_flags_vertical = SIZE_SHRINK_BEGIN
	row.add_child(av)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.mouse_filter = MOUSE_FILTER_IGNORE
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	head.mouse_filter = MOUSE_FILTER_IGNORE
	var name_row := _name_row(s, 18)
	name_row.mouse_filter = MOUSE_FILTER_IGNORE
	head.add_child(name_row)
	var handle := UIStyle.label(s.get("handle", ""), 16, UIStyle.CORAL if fresh else UIStyle.SOFT, fresh)
	handle.clip_text = true
	handle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	handle.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(handle)
	var time: String = s.get("time", "")
	if time != "":
		head.add_child(UIStyle.label(time, 16, UIStyle.SOFT))
	var dots := Control.new()
	dots.custom_minimum_size = Vector2(14, 22)
	dots.mouse_filter = MOUSE_FILTER_IGNORE
	dots.draw.connect(func():
		for i in 3:
			dots.draw_circle(Vector2(7, 5 + i * 6), 1.8, UIStyle.SOFT))
	head.add_child(dots)
	if on_name.is_valid():
		# The whole name line is the link to the account.
		head.mouse_filter = MOUSE_FILTER_STOP
		head.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		head.tooltip_text = "Open the account"
		head.gui_input.connect(func(e: InputEvent) -> void:
			var mb := e as InputEventMouseButton
			if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				on_name.call()
		)
		head.mouse_entered.connect(func(): head.modulate = Color(1, 1, 1, 0.7))
		head.mouse_exited.connect(func(): head.modulate = Color.WHITE)
	v.add_child(head)
	v.add_child(UIStyle.wrapped(s.get("text", ""), 19, UIStyle.INK, POST_COLUMN))
	row.add_child(v)
	# Room for the scroll bar on long pages.
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(6, 0)
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(gap)
	_add(row)
	return v


## The counts under a post: replies, reposts, likes, views, share.
func _actions(s: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.custom_minimum_size.x = POST_COLUMN
	row.mouse_filter = MOUSE_FILTER_IGNORE
	var counts := {
		"reply": s.get("replies", ""),
		"repost": s.get("reposts", s.get("stats", "")),
		"like": s.get("likes", ""),
		"views": s.get("views", ""),
		"share": "",
	}
	for kind in ["reply", "repost", "like", "views", "share"]:
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 4)
		item.mouse_filter = MOUSE_FILTER_IGNORE
		if kind != "share":
			item.size_flags_horizontal = SIZE_EXPAND_FILL
		var icon := Control.new()
		icon.custom_minimum_size = Vector2(20, 20)
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		icon.draw.connect(_draw_action.bind(icon, kind))
		item.add_child(icon)
		if counts[kind] != "":
			item.add_child(UIStyle.label(counts[kind], 14, UIStyle.SOFT))
		row.add_child(item)
	return row


func _draw_action(c: Control, kind: String) -> void:
	var col := UIStyle.SOFT
	var w := 1.6
	match kind:
		"reply":
			c.draw_arc(Vector2(10, 9), 7.5, 0.0, TAU, 24, col, w, true)
			c.draw_line(Vector2(5, 15), Vector2(3, 19), col, w, true)
		"repost":
			c.draw_polyline(PackedVector2Array([Vector2(3, 9), Vector2(3, 5), Vector2(16, 5)]), col, w, true)
			c.draw_polyline(PackedVector2Array([Vector2(13, 2), Vector2(16, 5), Vector2(13, 8)]), col, w, true)
			c.draw_polyline(PackedVector2Array([Vector2(17, 11), Vector2(17, 15), Vector2(4, 15)]), col, w, true)
			c.draw_polyline(PackedVector2Array([Vector2(7, 12), Vector2(4, 15), Vector2(7, 18)]), col, w, true)
		"like":
			var pts := PackedVector2Array()
			for i in 33:
				var t := TAU * i / 32.0
				var x := 16.0 * pow(sin(t), 3)
				var y := -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))
				pts.append(Vector2(10, 9) + Vector2(x, y) * 0.5)
			c.draw_polyline(pts, col, w, true)
		"views":
			for i in 3:
				var h: float = [6.0, 13.0, 9.0][i]
				c.draw_line(Vector2(5 + i * 5, 18), Vector2(5 + i * 5, 18 - h), col, 2.0, true)
		"share":
			c.draw_line(Vector2(10, 3), Vector2(10, 13), col, w, true)
			c.draw_polyline(PackedVector2Array([Vector2(6, 7), Vector2(10, 3), Vector2(14, 7)]), col, w, true)
			c.draw_polyline(PackedVector2Array([Vector2(4, 11), Vector2(4, 17), Vector2(16, 17), Vector2(16, 11)]), col, w, true)


## Tabs at the top of a feed or a profile; the first is the active one.
func _feed_tabs(names: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	for i in names.size():
		var tab := VBoxContainer.new()
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tab.add_theme_constant_override("separation", 8)
		tab.mouse_filter = MOUSE_FILTER_IGNORE
		var l := UIStyle.label(names[i], 17, UIStyle.INK if i == 0 else UIStyle.SOFT, i == 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab.add_child(l)
		var bar := ColorRect.new()
		bar.custom_minimum_size = Vector2(0, 4 if i == 0 else 1)
		bar.color = UIStyle.TEAL if i == 0 else UIStyle.LINE
		bar.mouse_filter = MOUSE_FILTER_IGNORE
		tab.add_child(bar)
		row.add_child(tab)
	return row


func _divider() -> Control:
	var r := ColorRect.new()
	r.custom_minimum_size = Vector2(0, 1)
	r.color = UIStyle.LINE
	r.mouse_filter = MOUSE_FILTER_IGNORE
	return r


## An account page (like X or Threads): banner, round picture over its edge,
## name, handle, bio, joined and followers, then the account's posts.
func _profile_view(s: Dictionary) -> void:
	var verified: bool = s.get("verified", false)
	var top := Control.new()
	top.custom_minimum_size = Vector2(WIDTH - 24, 150)
	top.mouse_filter = MOUSE_FILTER_IGNORE
	var banner := Panel.new()
	var sb := UIStyle.box(UIStyle.TEAL_DEEP if verified else UIStyle.SOFT, 22)
	banner.add_theme_stylebox_override("panel", sb)
	banner.position = Vector2.ZERO
	banner.size = Vector2(WIDTH - 24, 96)
	banner.mouse_filter = MOUSE_FILTER_IGNORE
	top.add_child(banner)
	var ring := Control.new()
	ring.position = Vector2(14, 52)
	ring.size = Vector2(92, 92)
	ring.mouse_filter = MOUSE_FILTER_IGNORE
	ring.draw.connect(func(): ring.draw_circle(Vector2(46, 46), 46.0, SCREEN_BG))
	top.add_child(ring)
	var av := _avatar(s.get("name", "?"), 82)
	av.position = Vector2(19, 57)
	top.add_child(av)
	var follow := UIStyle.button("Follow", UIStyle.INK, UIStyle.PAPER, 16)
	follow.mouse_filter = MOUSE_FILTER_IGNORE
	follow.position = Vector2(WIDTH - 130, 106)
	top.add_child(follow)
	_add(top)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(_name_row(s, 32))
	v.add_child(UIStyle.label(s.get("handle", ""), 17, UIStyle.SOFT))
	if not verified:
		v.add_child(UIStyle.label("No check mark: not verified", 16, UIStyle.CORAL, true))
	v.add_child(_spacer(4))
	v.add_child(UIStyle.wrapped(s.get("bio", ""), 20, UIStyle.INK, WIDTH - 24))
	var meta := []
	if s.get("location", "") != "":
		meta.append(s["location"])
	var joined: String = s.get("joined", "")
	var meta_row := HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 10)
	meta_row.mouse_filter = MOUSE_FILTER_IGNORE
	if not meta.is_empty():
		meta_row.add_child(UIStyle.label(meta[0], 16, UIStyle.SOFT))
		meta_row.add_child(UIStyle.label("·", 16, UIStyle.SOFT))
	meta_row.add_child(UIStyle.label(joined, 16, UIStyle.CORAL if "today" in joined.to_lower() else UIStyle.SOFT,
		"today" in joined.to_lower()))
	v.add_child(meta_row)
	var counts := HBoxContainer.new()
	counts.add_theme_constant_override("separation", 22)
	counts.mouse_filter = MOUSE_FILTER_IGNORE
	for text in [s.get("followers", ""), s.get("posts", "")]:
		var parts := (text as String).split(" ", false, 1)
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 6)
		pair.mouse_filter = MOUSE_FILTER_IGNORE
		pair.add_child(UIStyle.label(parts[0] if parts.size() > 0 else "", 17, UIStyle.INK, true))
		pair.add_child(UIStyle.label(parts[1] if parts.size() > 1 else "", 17, UIStyle.SOFT))
		counts.add_child(pair)
	v.add_child(counts)
	_add(v)
	_add(_feed_tabs(["Posts", "Replies", "Media"]))
	var who := {"name": s.get("name", ""), "handle": s.get("handle", ""), "verified": verified}
	var latest: Array = s.get("latest", [])
	for i in latest.size():
		var post := who.duplicate()
		post["text"] = latest[i]
		post["time"] = ["2m", "1h", "3h", "1d", "2d"][mini(i, 4)]
		_feed_post(post)
		_add(_divider())


func _note_view(s: Dictionary) -> void:
	var card := _card(NOTE_BG)
	var v := _vbox(card, 12)
	v.add_child(UIStyle.label(s.get("heading", ""), 19, UIStyle.CORAL, true))
	for line in s.get("lines", []):
		v.add_child(UIStyle.wrapped(line, 22, UIStyle.INK, WIDTH - 50))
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
	_add(UIStyle.wrapped(s.get("caption", ""), 20, UIStyle.INK, WIDTH))


func _list_view(s: Dictionary) -> void:
	_add(UIStyle.label(s.get("heading", ""), 19, UIStyle.CORAL, true))
	var card := _card(UIStyle.CARD)
	var grid := GridContainer.new()
	var columns: Array = s.get("columns", [])
	grid.columns = maxi(columns.size(), 1)
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 10)
	for c in columns:
		grid.add_child(UIStyle.label(c, 17, UIStyle.SOFT, true))
	var widths: Array = [130, 200] if columns.size() == 2 else [130, 110, 70]
	for row in s.get("rows", []):
		for i in (row as Array).size():
			var l := UIStyle.label(row[i], 17, UIStyle.INK)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = widths[mini(i, widths.size() - 1)]
			grid.add_child(l)
	card.add_child(grid)
	_add(card)
	_add(UIStyle.wrapped(s.get("footer", ""), 20, UIStyle.CORAL, WIDTH, true))


## A post's photo, under the magnifier.
func _photo_page(id: String) -> void:
	var s := GameState.scrap(id)
	_title.text = "Magnifier"
	_add(UIStyle.wrapped("Move the magnifier over the photo. Click anything odd.", 20, UIStyle.TEAL_DEEP, WIDTH, true))
	var photo := PhotoArt.new()
	photo.custom_minimum_size = Vector2(WIDTH, 400)
	var spots: Array = s.get("spots", [])
	photo.setup(s.get("photo", ""), spots, true)
	photo.show_hint_ring = false   # the player finds the odd detail on their own
	for i in spots.size():
		if _seen.has("%s:%d" % [id, i]):
			photo.picked[i] = true
	_add(photo)
	var note := _vbox(_add(_card(NOTE_BG)), 10)
	note.add_child(UIStyle.wrapped("Nothing yet. Search every corner of the photo.", 20, UIStyle.SOFT, WIDTH - 50))
	photo.spot_picked.connect(_on_photo_spot.bind(id, photo, note))


func _on_photo_spot(index: int, id: String, photo: PhotoArt, note: VBoxContainer) -> void:
	var spot: Dictionary = GameState.scrap(id).get("spots", [])[index]
	_seen["%s:%d" % [id, index]] = true
	photo.picked[index] = true
	for c in note.get_children():
		c.queue_free()
	note.add_child(UIStyle.wrapped(spot.get("label", ""), 22, UIStyle.INK, WIDTH - 50, true))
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
	_add(UIStyle.wrapped(post.get("prompt", ""), 25, UIStyle.INK, WIDTH, true))
	_add(UIStyle.label("Pick what to post:", 19, UIStyle.SOFT))
	var why := UIStyle.wrapped("", 20, UIStyle.CORAL, WIDTH, true)
	var choices: Array = post.get("choices", [])
	for i in choices.size():
		var choice: Dictionary = choices[i]
		var card := _card(UIStyle.CARD, _on_choice.bind(choice, why))
		card.add_child(UIStyle.wrapped(choice.get("text", ""), 20, UIStyle.INK, WIDTH - 40))
		_add(card)
	_add(why)


func _on_choice(choice: Dictionary, why: Label) -> void:
	if _busy:
		return
	if not choice.get("right", false):
		why.text = "Not quite. " + choice.get("why", "")
		return
	_busy = true
	Audio.play_sfx("phone_post")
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
	who.add_child(UIStyle.label("The Spy", 20, UIStyle.INK, true))
	who.add_child(UIStyle.label("@cascais_spy  ·  now", 16, UIStyle.SOFT))
	head.add_child(who)
	v.add_child(head)
	v.add_child(UIStyle.wrapped(choice.get("text", ""), 22, UIStyle.INK, WIDTH - 50, true))
	_add(card)
	var done := UIStyle.label("Posted. The truth is spreading.", 23, UIStyle.TEAL_DEEP, true)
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
	_dim = dim
	dim.gui_input.connect(func(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if _report != null:
				_report.cancel()
			else:
				close()
	)
	add_child(dim)

	# A slim phone: dark body, thin bezel, light screen with the camera
	# island at the top.
	var frame := PanelContainer.new()
	var body := UIStyle.box(UIStyle.INK, 72)
	body.set_content_margin_all(12)
	body.border_color = Color("2A3D40")
	body.set_border_width_all(3)
	frame.add_theme_stylebox_override("panel", body)
	UIStyle.center(frame, FRAME)
	frame.offset_top -= LIFT
	frame.offset_bottom -= LIFT
	add_child(frame)
	# The tip line: plain text under the phone, not on its screen.
	_tip = UIStyle.wrapped("", 26, UIStyle.PAPER, 900, true)
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.add_theme_color_override("font_outline_color", UIStyle.INK)
	_tip.add_theme_constant_override("outline_size", 8)
	_tip.mouse_filter = MOUSE_FILTER_IGNORE
	_tip.set_anchors_preset(PRESET_CENTER)
	_tip.offset_left = -450.0
	_tip.offset_right = 450.0
	_tip.offset_top = FRAME.y / 2.0 - LIFT + 18.0
	_tip.offset_bottom = _tip.offset_top + 70.0
	_tip_label = _tip
	_tip.visible = false
	add_child(_tip)
	var screen := PanelContainer.new()
	var glass := UIStyle.box(SCREEN_BG, 60)
	glass.content_margin_left = 18
	glass.content_margin_right = 18
	glass.content_margin_top = 12
	glass.content_margin_bottom = 20
	screen.add_theme_stylebox_override("panel", glass)
	frame.add_child(screen)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	screen.add_child(v)

	# Status bar around the camera island.
	var status := HBoxContainer.new()
	status.add_theme_constant_override("separation", 0)
	var clock := UIStyle.label("20:41", 16, UIStyle.INK, true)
	clock.size_flags_horizontal = SIZE_EXPAND_FILL
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_child(clock)
	var island := Control.new()
	island.custom_minimum_size = Vector2(120, 34)
	island.mouse_filter = MOUSE_FILTER_IGNORE
	island.draw.connect(func():
		island.draw_style_box(UIStyle.box(UIStyle.INK, 17), Rect2(Vector2.ZERO, island.size))
		island.draw_circle(Vector2(island.size.x - 20, 17), 6.0, Color("22363A")))
	status.add_child(island)
	var signal_label := UIStyle.label("4G  62%", 15, UIStyle.INK, true)
	signal_label.size_flags_horizontal = SIZE_EXPAND_FILL
	signal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_child(signal_label)
	v.add_child(status)

	# App bar: back, the app's logo (feed) or the page title, close.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	_back = _round_icon("back")
	_back.tooltip_text = "Back (Esc)"
	_back.pressed.connect(_go_back)
	top.add_child(_back)
	var middle := CenterContainer.new()
	middle.size_flags_horizontal = SIZE_EXPAND_FILL
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	_title = UIStyle.label("", 20, UIStyle.INK, true)
	_title.clip_text = true
	_title.custom_minimum_size.x = WIDTH - 110
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	middle.add_child(_title)
	_logo = Control.new()
	_logo.custom_minimum_size = Vector2(40, 40)
	_logo.mouse_filter = MOUSE_FILTER_IGNORE
	_logo.draw.connect(_draw_logo)
	middle.add_child(_logo)
	top.add_child(middle)
	var x := _round_icon("close")
	x.tooltip_text = "Close the phone (I or Esc)"
	x.pressed.connect(close)
	top.add_child(x)
	_close_button = x
	_refresh_close()
	v.add_child(top)
	v.add_child(_divider())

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
	_post_button = UIStyle.button("Post the truth", UIStyle.CORAL, UIStyle.PAPER, 20)
	_post_button.size_flags_horizontal = SIZE_EXPAND_FILL
	_post_button.pressed.connect(_go.bind(POST_PAGE))
	_bar.add_child(_post_button)
	v.add_child(_bar)


## A small round button in the app bar: back arrow or close cross.
func _round_icon(kind: String) -> Button:
	var b := UIStyle.button("", UIStyle.TEAL_TINT if kind == "back" else UIStyle.INK, UIStyle.PAPER, 16)
	b.custom_minimum_size = Vector2(40, 40)
	var bg := UIStyle.TEAL_TINT if kind == "back" else UIStyle.INK
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(st, UIStyle.box(bg.lightened(0.1) if st == "hover" else bg, 20))
	var icon := Control.new()
	icon.set_anchors_preset(PRESET_FULL_RECT)
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	var fg := UIStyle.TEAL_DEEP if kind == "back" else UIStyle.PAPER
	icon.draw.connect(func():
		var c := icon.size / 2.0
		if kind == "back":
			icon.draw_polyline(PackedVector2Array([c + Vector2(4, -8), c + Vector2(-4, 0), c + Vector2(4, 8)]), fg, 3.0, true)
		else:
			icon.draw_line(c + Vector2(-7, -7), c + Vector2(7, 7), fg, 3.0, true)
			icon.draw_line(c + Vector2(7, -7), c + Vector2(-7, 7), fg, 3.0, true))
	b.add_child(icon)
	return b


## The feed app's logo: a coral speech bubble with a wave in it.
func _draw_logo() -> void:
	var c := _logo.size / 2.0
	_logo.draw_circle(c, 17.0, UIStyle.CORAL)
	_logo.draw_colored_polygon(PackedVector2Array([c + Vector2(-12, 8), c + Vector2(-17, 18), c + Vector2(-3, 14)]), UIStyle.CORAL)
	var wave := PackedVector2Array()
	for i in 13:
		var x := -9.0 + i * 1.5
		wave.append(c + Vector2(x, sin(x * 0.55) * 3.5))
	_logo.draw_polyline(wave, UIStyle.PAPER, 3.0, true)


## The tip line under the phone; empty hides it.
func _set_tip(text: String) -> void:
	_tip_label.text = text
	_tip.visible = text != ""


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


func _draw_badge(badge: Control) -> void:
	var r := badge.size.x / 2.0
	var c := Vector2(r, r)
	badge.draw_circle(c, r * 0.8, UIStyle.TEAL)
	badge.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.35, 0), c + Vector2(-r * 0.08, r * 0.3),
		c + Vector2(r * 0.4, -r * 0.3)]), UIStyle.PAPER, 3.0, true)
