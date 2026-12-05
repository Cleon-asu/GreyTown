extends Node
## Captures the game's screens for the designer's exchange page.
##
## Run this scene: open ui/tools/capture_screens.tscn and press F6, or from a
## terminal: godot --path . res://ui/tools/capture_screens.tscn
## It plays the story with shortcuts inside an off-screen 1920x1080 view, saves
## each screen to ui/mockups/current/<id>.webp, then writes
## ui/mockups/asset_exchange.html from asset_exchange_template.html with the
## pictures built in, so that one file can be sent to the designer.
## Run it again whenever a screen changes. It uses main.gd's internals, so a
## change to the story flow may need a change here too.

const SIZE := Vector2i(1920, 1080)
const PHOTO_SIZE := Vector2i(1600, 900)
const OUT_DIR := "res://ui/mockups/current/"
const TEMPLATE := "res://ui/tools/asset_exchange_template.html"
const PAGE := "res://ui/mockups/asset_exchange.html"
const QUALITY := 0.82

var main: Main
var vp: SubViewport
## Screen id -> "data:image/webp;base64,..."
var shots := {}


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	vp = SubViewport.new()
	vp.size = SIZE
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	# Show what is being captured in the window.
	var view := TextureRect.new()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.texture = vp.get_texture()
	add_child(view)
	main = load("res://mechanics/main.tscn").instantiate()
	vp.add_child(main)
	_run.call_deferred()


func _run() -> void:
	await wait(1.5)
	await shot("title")
	main.story._on_start()
	await wait(2.6)
	await shot("calm_walk")
	# The alert, the panic and the dropped phone.
	main._calm_time = 99.0
	await wait(1.6)
	await shot("alert_card")
	await wait(8.0)
	await shot("hud")
	main._collect(main.island.get_node("Clues/Spot_phone"))
	await wait(0.6)
	await shot("phone_post")
	main.phone._open_found("fake_account")
	await wait(0.4)
	await shot("phone_profile")
	main.phone.close()
	await wait(0.6)
	# The magnifier on the Town Hall notice.
	var notice: HiddenSpot = main.island.get_node("Clues/Spot_notice")
	main.spy.teleport(main.island.get_building("townhall").get_door_point())
	await wait(1.5)
	var p := vp.get_camera_3d().unproject_position(notice.global_position)
	_mouse(p)
	await wait(0.1)
	_button(p, MOUSE_BUTTON_RIGHT, true)
	await wait(1.6)
	await shot("magnifier")
	_button(p, MOUSE_BUTTON_RIGHT, false)
	await wait(1.4)
	main._collect(notice)
	await wait(0.3)
	main._open_board()
	await wait(0.5)
	await shot("phone_case_file")
	main.phone._go("notice")
	await wait(0.4)
	await shot("phone_note")
	main.phone._open_found("real_account")
	await wait(0.3)
	# The reply: a wrong pick with its reason, then the right one.
	main.phone._go(main.phone.POST_PAGE)
	await wait(0.4)
	var choices: Array = GameState.current_case().get("post", {}).get("choices", [])
	var right := -1
	var wrong := -1
	for i in choices.size():
		if choices[i].get("right", false):
			right = i
		elif wrong < 0:
			wrong = i
	_pick(wrong)
	await wait(0.3)
	await shot("phone_reply")
	_pick(right)
	await wait(0.9)
	await shot("phone_posted")
	await wait(2.6)
	await shot("tip_card")
	main.tip._on_continue()
	await wait(15.0)
	# Case 2: the photo under the magnifier, and a room.
	main._open_board()
	await wait(0.3)
	main.phone._go(main.phone.PHOTO_PAGE + "shark_post")
	await wait(0.4)
	for photo in main.phone.find_children("*", "PhotoArt", true, false):
		(photo as PhotoArt).spot_picked.emit(0)
	await wait(0.3)
	await shot("phone_photo")
	main.phone.close()
	await wait(0.4)
	main._use_door(main.island.get_building("cafe"))
	await wait(3.8)
	await shot("hud_inside")
	main._leave()
	await wait(3.5)
	# Case 3: a list.
	GameState.start_phase(3)
	for s in GameState.scraps():
		GameState.collect(s["id"])
	main.hud.refresh()
	main._open_board()
	await wait(0.3)
	main.phone._go("accounts")
	await wait(0.4)
	await shot("phone_list")
	main.phone.close()
	await wait(0.4)
	# The finale.
	GameState.start_phase(GameState.FINALE)
	main._use_door(main.island.get_building(GameState.FINALE_BUILDING))
	await wait(3.0)
	await shot("news_front_page")
	main.story._on_continue()
	await wait(9.0)
	await shot("skills")
	# The photos on their own.
	for art in ["shark_fake", "marina_real"]:
		await _photo(art)
	_write_page()
	print("Captured %d screens into %s and wrote %s" % [shots.size(), OUT_DIR, PAGE])
	get_tree().quit()


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func shot(id: String, from: SubViewport = null) -> void:
	var source := from if from else vp
	await RenderingServer.frame_post_draw
	var img := source.get_texture().get_image()
	img.save_webp(ProjectSettings.globalize_path(OUT_DIR + id + ".webp"), true, QUALITY)
	shots[id] = "data:image/webp;base64," + Marshalls.raw_to_base64(img.save_webp_to_buffer(true, QUALITY))
	print("  ", id)


## A placeholder photo from the phone, on its own.
func _photo(art: String) -> void:
	var pv := SubViewport.new()
	pv.size = PHOTO_SIZE
	pv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(pv)
	var photo := PhotoArt.new()
	photo.size = Vector2(PHOTO_SIZE)
	pv.add_child(photo)
	photo.setup(art)
	await wait(0.2)
	await shot("photo_" + art, pv)
	pv.queue_free()


func _mouse(p: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = p
	ev.global_position = p
	vp.push_input(ev, true)


func _button(p: Vector2, index: MouseButton, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.position = p
	ev.global_position = p
	ev.button_index = index
	ev.pressed = pressed
	vp.push_input(ev, true)


## Picks a reply on the phone's post page (index into the case's choices).
func _pick(index: int) -> void:
	var cards := []
	for c in main.phone._content.get_children():
		if c is PanelContainer and c.mouse_filter == Control.MOUSE_FILTER_STOP:
			cards.append(c)
	if index < 0 or index >= cards.size():
		return
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	(cards[index] as Control).gui_input.emit(ev)


func _write_page() -> void:
	var template := FileAccess.get_file_as_string(TEMPLATE)
	if template == "":
		push_error("Template not found: " + TEMPLATE)
		return
	var date := Time.get_date_string_from_system()
	var page := template.replace("\"__SHOTS__\"", JSON.stringify(shots)).replace("__CAPTURED__", date)
	var f := FileAccess.open(ProjectSettings.globalize_path(PAGE), FileAccess.WRITE)
	f.store_string(page)
	f.close()
