class_name BotSort
extends Control
## "Bot or human?": the accounts come one after another as a card (name, when it
## joined, followers, its post). The spy decides for each: Bot or Human. A wrong
## answer says what to look at and the same card stays; the right answer says
## why and moves on. After the last account the case is solved.
## Data comes from the case's "sort" entry:
##   title, prompt, done_line,
##   accounts: [{handle, name?, joined, followers, post, bot: bool, tell}]

## Every account is sorted, and the closing line has been read.
signal solved

const CARD_WIDTH := 640.0
const NEXT_TIME := 2.2
const DONE_TIME := 3.0

var _data: Dictionary
var _accounts: Array = []
var _index := 0
var _locked := false

var _progress: Label
var _avatar: Control
var _name: Label
var _handle: Label
var _facts: Label
var _post: Label
var _feedback: Label
var _bot_button: Button
var _human_button: Button


func open(data: Dictionary) -> void:
	_data = data
	# Shuffled, except cards marked "last", which stay at the end.
	var all: Array = data.get("accounts", [])
	var mixed := all.filter(func(a): return not a.get("last", false))
	mixed.shuffle()
	_accounts = mixed + all.filter(func(a): return a.get("last", false))
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var dim := UIStyle.dim(0.9)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.mouse_filter = MOUSE_FILTER_IGNORE
	center.add_child(col)

	var title := UIStyle.label(data.get("title", "Bot or human?"), 50, UIStyle.PAPER, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var prompt := UIStyle.wrapped(data.get("prompt", "Look at each account. Is it a bot?"), 26, UIStyle.MIST, CARD_WIDTH)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(prompt)
	_progress = UIStyle.label("", 22, UIStyle.MIST, true)
	_progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_progress)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.CARD, 24, 22))
	card.custom_minimum_size.x = CARD_WIDTH
	col.add_child(card)
	var card_col := VBoxContainer.new()
	card_col.add_theme_constant_override("separation", 12)
	card.add_child(card_col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	card_col.add_child(head)
	_avatar = Control.new()
	_avatar.custom_minimum_size = Vector2(72, 72)
	_avatar.draw.connect(_draw_avatar)
	head.add_child(_avatar)
	var names := VBoxContainer.new()
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(names)
	_name = UIStyle.label("", 28, UIStyle.INK, true)
	names.add_child(_name)
	_handle = UIStyle.label("", 22, UIStyle.SOFT)
	names.add_child(_handle)

	_facts = UIStyle.wrapped("", 22, UIStyle.SOFT, CARD_WIDTH - 60.0)
	card_col.add_child(_facts)
	_post = UIStyle.wrapped("", 28, UIStyle.INK, CARD_WIDTH - 60.0, true)
	card_col.add_child(_post)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 28)
	col.add_child(row)
	_bot_button = UIStyle.button("Bot", UIStyle.CORAL, UIStyle.PAPER, 30)
	_bot_button.custom_minimum_size.x = 250
	_bot_button.pressed.connect(_answer.bind(true))
	row.add_child(_bot_button)
	_human_button = UIStyle.button("Human", UIStyle.TEAL, UIStyle.PAPER, 30)
	_human_button.custom_minimum_size.x = 250
	_human_button.pressed.connect(_answer.bind(false))
	row.add_child(_human_button)

	_feedback = UIStyle.wrapped("", 24, UIStyle.PAPER, CARD_WIDTH, true)
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.custom_minimum_size.y = 80
	col.add_child(_feedback)
	_show_account()


func _show_account() -> void:
	var a: Dictionary = _accounts[_index]
	_progress.text = "Account %d of %d" % [_index + 1, _accounts.size()]
	_name.text = a.get("name", a.get("handle", ""))
	_handle.text = a.get("handle", "")
	_facts.text = "Joined: %s     Followers: %s" % [a.get("joined", "?"), a.get("followers", "?")]
	_post.text = "\"%s\"" % a.get("post", "")
	_feedback.text = ""
	_set_locked(false)
	_avatar.queue_redraw()


func _set_locked(on: bool) -> void:
	_locked = on
	_bot_button.disabled = on
	_human_button.disabled = on


func _answer(says_bot: bool) -> void:
	if _locked:
		return
	var a: Dictionary = _accounts[_index]
	if says_bot != a.get("bot", false):
		_feedback.add_theme_color_override("font_color", UIStyle.CORAL_TINT)
		_feedback.text = "Not quite. Look again: when did it join, how many followers, what does it say?"
		return
	_set_locked(true)
	_feedback.add_theme_color_override("font_color", UIStyle.TEAL_TINT)
	_feedback.text = "%s  %s" % ["Bot." if says_bot else "Human.", a.get("tell", "")]
	await get_tree().create_timer(NEXT_TIME).timeout
	_index += 1
	if _index < _accounts.size():
		_show_account()
		return
	_progress.text = "All %d accounts sorted" % _accounts.size()
	_feedback.text = _data.get("done_line", "You found every bot.")
	await get_tree().create_timer(DONE_TIME).timeout
	solved.emit()


func _draw_avatar() -> void:
	var a: Dictionary = _accounts[_index]
	var handle: String = a.get("handle", "@?")
	var hue := float(hash(handle) % 360) / 360.0
	var c := _avatar.size / 2.0
	_avatar.draw_circle(c, 34.0, Color.from_hsv(hue, 0.35, 0.85))
	var letter := handle.trim_prefix("@").substr(0, 1).to_upper()
	var font := UIStyle.bold_font()
	var w := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	_avatar.draw_string(font, Vector2(c.x - w / 2.0, c.y + 12.0), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, UIStyle.INK)
