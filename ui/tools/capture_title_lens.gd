extends SceneTree
## Takes the picture of the grey town that the title screen's magnifying glass shows
## (see title_lens.gdshader and Story.TITLE_TOWN).
##
## Run it again after changing the town (buildings, ground, forest, sea), from a
## terminal in the project folder:
##   godot --path . --script res://ui/tools/capture_title_lens.gd
## It starts the game on the title screen in an off-screen 4K view, turns the town
## grey (so it has its dirt and noise), hides the townsfolk (they are drawn live
## under the lens) and the UI, and saves the square under the lens to TITLE_TOWN.

const VIEW := Vector2i(3840, 2160)
const OUT_SIZE := 2048


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Loaded here, not preloaded: the story script needs the autoloads to compile.
	var story_consts: Dictionary = (load("res://ui/story/story.gd") as Script).get_script_constant_map()
	var extent: float = story_consts["TITLE_TOWN_EXTENT"]
	var lens_centre: Vector2 = story_consts["TITLE_LENS_CENTER"]
	var out_path: String = story_consts["TITLE_TOWN"]
	var vp := SubViewport.new()
	vp.size = VIEW
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var main: Node = load("res://mechanics/main.tscn").instantiate()
	vp.add_child(main)
	for i in 10:
		await process_frame
	main.get_node("UI").visible = false
	main.island.crowd.visible = false
	root.get_node("ColorFX").set_all(false)
	for i in 30:
		await process_frame
	await RenderingServer.frame_post_draw

	var img := vp.get_texture().get_image()
	var side := roundi(VIEW.y * extent)
	var centre := Vector2(VIEW) * lens_centre
	var rect := Rect2i(Vector2i((centre - Vector2.ONE * side / 2.0).round()), Vector2i(side, side))
	rect = rect.intersection(Rect2i(Vector2i.ZERO, VIEW))
	img = img.get_region(rect)
	img.convert(Image.FORMAT_RGB8)
	img.resize(OUT_SIZE, OUT_SIZE, Image.INTERPOLATE_LANCZOS)
	var path := ProjectSettings.globalize_path(out_path)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err := img.save_png(path)
	print("capture_title_lens: saved %s (%s) from %s" % [out_path, error_string(err), rect])
	quit(0 if err == OK else 1)
