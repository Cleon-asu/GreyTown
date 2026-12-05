class_name Main
extends Node
## Runs the game: title, opening, the four cases and the finale. Turns clicks
## into walking and actions, holds the magnifier, and plays the transitions into
## and out of buildings. Multiplayer (Net.in_match) reuses all of it for the Spy
## through a few guarded hooks; MatchDirector runs the rest and Minister Vex.

enum State { TITLE, CUTSCENE, PLAY, INSIDE, BOARD, TRANSITION, VEX }

const LAYER_GROUND := 1 << 0
const LAYER_BUILDING := 1 << 1
const LAYER_INTERACT := 1 << 3
## Interiors are shown here, far from the island.
const INTERIOR_ORIGIN := Vector3(0, 0, 400)
const TOWN_CENTER := Vector3(0, 0, 1)
const PLAY_ZOOM := 20.0
const WIDE_ZOOM := 30.0
## Clues this close (in meters) are collected without walking.
const REACH := 2.4
## Lens radius as a fraction of the screen height (also set on the shader).
const LENS_RADIUS := 0.17
## ColorFX groups: blue, yellow, green, red.
const COLOR_GROUPS := [1, 2, 3, 4]

var state := State.TITLE
var magnifier := false

var _mag_space := false
var _mag_mouse := false
var _mag_toggle := false
var _pending := {}
var _building: Building
var _interior: Interior
## Buildings faded out because they stand in front of the one being entered.
var _ghosts: Array[Building] = []
var _return_zoom := PLAY_ZOOM
var _board_return := State.PLAY
var _opening := 0
var _cam_tween: Tween
var _found_any := false
## Last pointer position from input events (also right for simulated input).
var _mouse := Vector2(-10000, -10000)
var _t := 0.0
## Multiplayer: the match is over, only the end screen is left.
var _match_ended := false
var _close_up_told := false

@onready var island: Island = $Island
@onready var interiors: Node3D = $Interiors
@onready var lens: ColorRect = $UI/Lens
@onready var hud: Hud = $UI/Hud
@onready var board: Board = $UI/Board
@onready var tip: TipCard = $UI/TipCard
@onready var story: Story = $UI/Story
@onready var fade: ColorRect = $UI/Fade
@onready var lobby: Lobby = $UI/Lobby
@onready var vex_hud: VexHud = $UI/VexHud
@onready var director: MatchDirector = $MatchDirector
## The magnifier's first-person close-up.
@onready var view: MagnifierView = $MagnifierView
@onready var spy: Spy = island.spy
@onready var rig: CameraRig = island.rig
@onready var camera: Camera3D = island.rig.camera


func _ready() -> void:
	spy.arrived.connect(_on_spy_arrived)
	hud.magnifier_pressed.connect(_on_magnifier_button)
	hud.board_pressed.connect(_open_board)
	hud.leave_pressed.connect(_leave)
	hud.spot_clicked.connect(_on_spot_clicked)
	board.closed.connect(_on_board_closed)
	board.case_closed.connect(_on_case_closed)
	tip.continued.connect(_after_case)
	story.started.connect(_play_opening)
	story.skip_pressed.connect(_skip_opening)
	story.restart_requested.connect(_restart)
	story.multiplayer_pressed.connect(lobby.open)
	story.rematch_pressed.connect(Net.rematch)
	story.leave_pressed.connect(Net.leave)
	lens.material.set_shader_parameter("radius", LENS_RADIUS)
	view.setup(rig, spy, island.get_node_or_null("Sun") as DirectionalLight3D)
	if Net.in_match:
		director.setup()
		_start_match()
	else:
		_show_title()


func _process(delta: float) -> void:
	_t += delta
	if state == State.TITLE:
		rig.global_position = TOWN_CENTER + Vector3(sin(_t * 0.25) * 3.0, 0, cos(_t * 0.25) * 2.0)
	if magnifier:
		_update_magnifier()


# --- input --------------------------------------------------------------

func _input(event: InputEvent) -> void:
	# The magnifier is held with Space or the right mouse button. Releases are
	# caught here so a panel opening on top cannot swallow them.
	var pointer := event as InputEventMouse
	if pointer:
		_mouse = pointer.position
	var key := event as InputEventKey
	if key and key.keycode == KEY_SPACE and not key.echo:
		_mag_space = key.pressed and _can_act()
		_refresh_magnifier()
		get_viewport().set_input_as_handled()
		return
	var mb := event as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_RIGHT and not mb.pressed and _mag_mouse:
		_mag_mouse = false
		_refresh_magnifier()


func _unhandled_input(event: InputEvent) -> void:
	if not _can_act():
		return
	var mb := event as InputEventMouseButton
	if mb and mb.pressed:
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_mag_mouse = true
			_refresh_magnifier()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			_click(mb.position)
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		match key.keycode:
			KEY_B:
				_open_board()
			KEY_ESCAPE:
				if state == State.INSIDE:
					_leave()


func _can_act() -> bool:
	return state == State.PLAY or state == State.INSIDE


func _set_state(s: State) -> void:
	if _match_ended and s != State.CUTSCENE:
		return
	state = s
	if not _can_act():
		_mag_toggle = false
	_refresh_magnifier()
	hud.set_hint_visible(s == State.PLAY)


func _click(pos: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	var from := cam.project_ray_origin(pos)
	var query := PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(pos) * 500.0,
		LAYER_GROUND | LAYER_BUILDING | LAYER_INTERACT)
	query.collide_with_areas = true
	var hit := island.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var c: Object = hit["collider"]
	var point: Vector3 = hit["position"]
	_pending = {}
	if c.has_meta("npc"):
		hud.say((c.get_meta("npc") as Npc).bark())
		return
	if c.has_meta("exit"):
		_walk_then({"type": "exit"}, (c as Node3D).global_position)
		return
	if c.has_meta("jammer"):
		_walk_then({"type": "jammer", "id": c.get_meta("jammer")}, (c as Node3D).global_position)
		return
	if c.has_meta("building"):
		var b: Building = c.get_meta("building")
		# The door itself, or anywhere on a building that is open to the spy.
		if c is Area3D or _is_open(b):
			_walk_then({"type": "door", "building": b}, b.get_door_point())
		else:
			_walk_to(point)
		return
	if state == State.PLAY:
		var near := _door_near(point)
		if near:
			_walk_then({"type": "door", "building": near}, near.get_door_point())
			return
	_walk_to(point)


func _walk_to(point: Vector3) -> void:
	var target := NavigationServer3D.map_get_closest_point(spy.get_navigation_map(), point)
	spy.walk_to(target)
	island.marker.show_at(target)


## Walks to the point nearest `point`, then does `action` there.
func _walk_then(action: Dictionary, point: Vector3) -> void:
	var target := NavigationServer3D.map_get_closest_point(spy.get_navigation_map(), point)
	if spy.is_at(target, 0.45):
		spy.stop()
		_do(action)
		return
	_pending = action
	spy.walk_to(target)
	island.marker.show_at(target)


func _on_spy_arrived() -> void:
	if _pending.is_empty():
		return
	var action := _pending
	_pending = {}
	if _can_act():
		_do(action)


func _do(action: Dictionary) -> void:
	match action.get("type", ""):
		"door":
			_use_door(action["building"])
		"spot":
			_collect(action["spot"])
		"exit":
			_leave()
		"jammer":
			director.smash_jammer(action["id"])


## Buildings between the camera and b (the camera looks from +X +Z).
func _occluders(b: Building) -> Array[Building]:
	var out: Array[Building] = []
	var toward_camera := Vector3(1, 0, 1).normalized()
	var across := Vector3(1, 0, -1).normalized()
	for node in island.buildings.get_children():
		var o := node as Building
		if o == null or o == b:
			continue
		var d := o.global_position - b.global_position
		var ahead := d.dot(toward_camera)
		if ahead <= 0.5 or ahead > 14.0:
			continue
		if absf(d.dot(across)) < b.get_screen_half_width() + o.get_screen_half_width() + 0.5:
			out.append(o)
	return out


func _door_near(point: Vector3) -> Building:
	for b in island.buildings.get_children():
		if b is Building and _is_open(b):
			var d: Vector3 = b.get_door_point() - point
			if Vector2(d.x, d.z).length() < 1.1:
				return b
	return null


## True when clicking this building should take the spy inside (or to the finale).
func _is_open(b: Building) -> bool:
	if GameState.phase == GameState.FINALE and b.building_id == GameState.FINALE_BUILDING:
		return true
	return b.enterable and b.interior_scene != null and b.unlock_phase <= GameState.phase \
		and GameState.phase > 0


func _use_door(b: Building) -> void:
	if Net.in_match and _curfew_blocks(b):
		return
	if GameState.phase == GameState.FINALE and b.building_id == GameState.FINALE_BUILDING:
		if Net.in_match:
			_match_finale()
		else:
			_finale(b)
		return
	if not b.enterable:
		hud.say(b.closed_line)
		return
	if b.unlock_phase > GameState.phase:
		hud.say("%s is locked. Follow the lead first." % b.display_name)
		return
	if b.interior_scene == null:
		hud.say(b.closed_line)
		return
	_enter(b)


# --- magnifier and clues ------------------------------------------------

func _on_magnifier_button() -> void:
	_mag_toggle = not _mag_toggle
	_refresh_magnifier()


func _refresh_magnifier() -> void:
	var on := (_mag_space or _mag_mouse or _mag_toggle) and _can_act()
	if on == magnifier:
		return
	magnifier = on
	lens.visible = on
	hud.set_magnifier(on)
	if Net.in_match:
		director.spy_magnifier(on)
	if on:
		# Held over a spot (Space, right mouse): the close-up keeps it under the lens.
		if _mag_space or _mag_mouse:
			view.open(_ground_under_mouse(), _mouse)
		else:
			view.open()
		if not _close_up_told:
			_close_up_told = true
			hud.say("Close-up: point at a screen edge (or A/D) to look around. The wheel zooms in.", 6.0)
		_update_magnifier()
	else:
		# Put away by the player: swoop back out. A door or the board: cut.
		view.close(not _can_act())


## The ground or building point under the pointer, or Vector3.INF.
func _ground_under_mouse() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _mouse.x < 0.0:
		return Vector3.INF
	var from := cam.project_ray_origin(_mouse)
	var query := PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(_mouse) * 500.0,
		LAYER_GROUND | LAYER_BUILDING)
	var hit := island.get_world_3d().direct_space_state.intersect_ray(query)
	return Vector3.INF if hit.is_empty() else hit["position"]


func _update_magnifier() -> void:
	var vp := get_viewport()
	var size := vp.get_visible_rect().size
	var mouse := _mouse
	lens.material.set_shader_parameter("lens_uv", mouse / size)
	lens.material.set_shader_parameter("aspect", size.x / size.y)
	var radius := LENS_RADIUS * size.y
	if Net.in_match:
		radius *= director.lens_scale()
	var cam := get_viewport().get_camera_3d()
	var found := []
	for node in get_tree().get_nodes_in_group("hidden_spots"):
		var spot := node as HiddenSpot
		if spot == null or not spot.is_active() or cam.is_position_behind(spot.global_position):
			continue
		if view.hides(spot.global_position):
			continue
		var p := cam.unproject_position(spot.global_position)
		if p.distance_to(mouse) <= radius:
			found.append([spot, p])
	hud.update_spots(found)


func _on_spot_clicked(spot: HiddenSpot) -> void:
	if not _can_act():
		return
	var d := spot.global_position - spy.global_position
	if Vector2(d.x, d.z).length() <= REACH:
		_collect(spot)
	else:
		_walk_then({"type": "spot", "spot": spot}, spot.global_position)


func _collect(spot: HiddenSpot) -> void:
	if not is_instance_valid(spot) or not spot.is_active():
		return
	var s := GameState.scrap(spot.scrap_id)
	if not GameState.collect(spot.scrap_id):
		return
	_pop_label(spot.global_position, s.get("title", ""))
	hud.refresh()
	if Net.in_match:
		director.spy_collected(spot)
	hud.pulse_board(true)
	if GameState.all_collected():
		hud.say("All %d scraps found. Open the board (B) and link them." % GameState.scrap_count(), 6.0)
	elif not _found_any:
		hud.say("Found: %s. Open the board (B) to link scraps." % s.get("title", ""), 6.0)
	else:
		hud.say("Found: %s  ·  %s" % [s.get("title", ""), s.get("detail", "")])
	_found_any = true


func _pop_label(pos: Vector3, text: String) -> void:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 56
	l.outline_size = 14
	l.pixel_size = 0.01
	l.modulate = UIStyle.PAPER
	l.outline_modulate = UIStyle.INK
	island.add_child(l)
	l.global_position = pos + Vector3.UP * 0.6
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "global_position", l.global_position + Vector3.UP * 1.4, 1.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.6).set_delay(1.0)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.6).set_delay(1.0)
	tw.chain().tween_callback(l.queue_free)


# --- board and tip card -------------------------------------------------

func _open_board() -> void:
	if not _can_act() or GameState.scrap_count() == 0:
		return
	_board_return = state
	_set_state(State.BOARD)
	hud.pulse_board(false)
	board.open()


func _on_board_closed() -> void:
	_set_state(_board_return)


func _on_case_closed() -> void:
	if Net.in_match:
		_next_case_quick()
		return
	_set_state(State.CUTSCENE)
	tip.open(GameState.current_case(), GameState.phase_color())


func _after_case() -> void:
	var p := GameState.phase
	var info := GameState.phase_color(p)
	if _interior:
		await _exit_interior()
	_set_state(State.CUTSCENE)
	hud.set_lead("")
	island.hide_lead()
	await _tween_camera(TOWN_CENTER, WIDE_ZOOM, 1.4).finished
	if p == 1:
		island.set_alert(false)
		hud.set_alert(false)
		island.set_crowd_mode(Npc.Mode.PHONES)
	elif p == 3:
		island.set_crowd_mode(Npc.Mode.CALM)
	ColorFX.set_restored(info["group"], true, 2.5)
	story.caption("%s returns to Grey Town." % info["name"])
	await _wait(3.2)
	story.hide_caption()
	GameState.start_phase(GameState.FINALE if p >= GameState.LAST_CASE else p + 1)
	await _present_lead()
	_resume_play()


# --- buildings ----------------------------------------------------------

func _enter(b: Building) -> void:
	_set_state(State.TRANSITION)
	_pending = {}
	spy.stop()
	island.marker.hide()
	island.hide_lead()
	island.siren.visible = false
	_building = b
	_return_zoom = rig.zoom
	rig.zoom_enabled = false
	if Net.in_match:
		director.spy_door(b)
	var tw := _tween_camera(b.get_focus_point(), b.get_focus_zoom(), 0.9)
	tw.tween_method(b.set_cutaway, 1.0, 0.0, 0.7).set_delay(0.2)
	_ghosts = _occluders(b)
	for o in _ghosts:
		tw.tween_method(o.set_ghost, 1.0, 0.0, 0.5)
	await tw.finished
	await _fade_to(1.0, 0.25)
	_interior = b.interior_scene.instantiate() as Interior
	_interior.position = INTERIOR_ORIGIN
	interiors.add_child(_interior)
	spy.teleport(_interior.get_entrance_point())
	rig.snap_to(_interior.get_view_center(), _interior.camera_zoom * 1.3)
	rig.zoom = _interior.camera_zoom
	await _fade_to(0.0, 0.35)
	hud.set_inside(b.display_name)
	_set_state(State.INSIDE)
	hud.say(_interior.welcome, 6.0)
	if Net.in_match:
		director.spy_moved(b.building_id)


func _leave() -> void:
	if state != State.INSIDE:
		return
	if Net.in_match and _curfew_blocks(_building, true):
		return
	_set_state(State.TRANSITION)
	_pending = {}
	await _exit_interior()
	island.show_lead(GameState.lead_building())
	_resume_play()


func _exit_interior() -> void:
	hud.set_inside("")
	island.marker.hide()
	await _fade_to(1.0, 0.25)
	var b := _building
	_interior.queue_free()
	_interior = null
	spy.teleport(b.get_door_point())
	rig.snap_to(b.get_focus_point(), b.get_focus_zoom())
	if Net.in_match:
		director.spy_moved("")
		director.spy_door(b)
	b.set_cutaway(0.0)
	for o in _ghosts:
		o.set_ghost(0.0)
	await _fade_to(0.0, 0.25)
	var tw := _tween_camera(spy.global_position, _return_zoom, 0.9)
	tw.tween_method(b.set_cutaway, 0.0, 1.0, 0.6)
	for o in _ghosts:
		tw.tween_method(o.set_ghost, 0.0, 1.0, 0.6).set_delay(0.3)
	await tw.finished
	_ghosts.clear()
	island.set_alert(island.alert)
	_building = null


# --- story --------------------------------------------------------------

func _show_title() -> void:
	state = State.TITLE
	GameState.reset()
	ColorFX.set_all(true)
	hud.visible = false
	lens.visible = false
	fade.color.a = 0.0
	rig.set_target(null)
	rig.zoom_enabled = false
	rig.snap_to(TOWN_CENTER, 26.0)
	story.show_title()
	if Net.notice != "":
		story.caption(Net.notice)


func _play_opening() -> void:
	_opening += 1
	var token := _opening
	_set_state(State.CUTSCENE)
	story.set_letterbox(true)
	story.show_skip(true)
	story.caption("Grey Town. A quiet evening by the sea.")
	_tween_camera(Vector3(3, 0, 6), 22.0, 3.0)
	await _wait(3.4)
	if token != _opening:
		return
	island.set_alert(true)
	island.set_crowd_mode(Npc.Mode.PHONES)
	_tween_camera(Vector3(6, 3, 2), 22.0, 1.2)
	story.caption("Then every phone in town buzzes at once.")
	story.show_alert_card()
	await _wait(4.2)
	if token != _opening:
		return
	story.show_alert_card(false)
	island.set_crowd_mode(Npc.Mode.PANIC)
	_tween_camera(Vector3(6, 0, 10), 20.0, 1.5)
	story.caption("Nobody checks who sent it. They share it, and panic spreads.")
	await _wait(3.6)
	if token != _opening:
		return
	story.caption("With every lie that spreads, the town loses a little more color.")
	for g in COLOR_GROUPS:
		ColorFX.set_restored(g, false, 3.0)
	_tween_camera(TOWN_CENTER, 26.0, 3.0)
	await _wait(4.0)
	if token != _opening:
		return
	_show_intro()


func _skip_opening() -> void:
	if state != State.CUTSCENE:
		return
	_opening += 1
	if _cam_tween:
		_cam_tween.kill()
	island.set_alert(true)
	island.set_crowd_mode(Npc.Mode.PANIC)
	ColorFX.set_all(false)
	story.show_alert_card(false)
	rig.snap_to(TOWN_CENTER, 26.0)
	_show_intro()


func _show_intro() -> void:
	story.show_skip(false)
	story.hide_caption()
	story.set_letterbox(false)
	story.show_intro()
	await story.continued
	_start_game()


func _start_game() -> void:
	hud.visible = true
	hud.set_alert(island.alert)
	GameState.start_phase(1)
	hud.refresh()
	await _present_lead()
	_resume_play()
	hud.say("Hold Space or the right mouse button to search with the magnifier.", 7.0)


## Shows the new lead: the marker, the lead text, and a quick look at the building.
func _present_lead() -> void:
	var id := GameState.lead_building()
	island.show_lead(id)
	hud.set_lead(GameState.lead_text())
	hud.refresh()
	var c := GameState.current_case()
	if not c.is_empty():
		story.caption("Case %d: %s.  %s" % [GameState.phase, c.get("case", ""), c.get("question", "")])
	else:
		story.caption(GameState.lead_text())
	var b := island.get_building(id)
	if b:
		await _tween_camera(b.get_focus_point(), 22.0, 1.4).finished
		await _wait(1.8)
	story.hide_caption()
	await _tween_camera(spy.global_position, PLAY_ZOOM, 1.0).finished


func _resume_play() -> void:
	rig.set_target(spy)
	rig.zoom_enabled = true
	_set_state(State.PLAY)


func _finale(b: Building) -> void:
	_set_state(State.CUTSCENE)
	_pending = {}
	spy.stop()
	island.marker.hide()
	island.hide_lead()
	hud.set_lead("")
	var tw := _tween_camera(b.get_focus_point(), b.get_focus_zoom(), 1.0)
	tw.tween_method(b.set_cutaway, 1.0, 0.0, 0.8).set_delay(0.2)
	_ghosts = _occluders(b)
	for o in _ghosts:
		tw.tween_method(o.set_ghost, 1.0, 0.0, 0.5)
	await tw.finished
	await _wait(0.3)
	hud.visible = false
	var verdicts := []
	for p in range(1, GameState.LAST_CASE + 1):
		verdicts.append([GameState.cases[p].get("verdict", ""), GameState.phase_color(p)["color"]])
	story.show_front_page(verdicts)
	await story.continued
	island.set_crowd_mode(Npc.Mode.CALM)
	for g in COLOR_GROUPS:
		ColorFX.set_restored(g, true, 1.5)
	story.set_letterbox(true)
	story.caption("The news breaks. The lies stop working, and Grey Town is itself again.")
	var back := _tween_camera(TOWN_CENTER, WIDE_ZOOM, 2.5)
	back.tween_method(b.set_cutaway, 0.0, 1.0, 0.8)
	for o in _ghosts:
		back.tween_method(o.set_ghost, 0.0, 1.0, 0.8)
	await back.finished
	_ghosts.clear()
	await _wait(2.5)
	story.hide_caption()
	story.set_letterbox(false)
	var skills := []
	for p in range(1, GameState.LAST_CASE + 1):
		var info := GameState.phase_color(p)
		var c: Dictionary = GameState.cases[p]
		skills.append({"name": info["name"], "color": info["color"], "light_text": info["light_text"],
			"skill": c.get("skill", ""), "habit": c.get("habit", "")})
	story.show_skills(skills)


# --- multiplayer (Net.in_match) ------------------------------------------

## Both players start straight in a grey town: no opening, no tip cards.
func _start_match() -> void:
	state = State.CUTSCENE
	GameState.reset()
	ColorFX.set_all(false)
	island.set_alert(true)
	island.set_crowd_mode(Npc.Mode.PANIC)
	hud.visible = false
	lens.visible = false
	fade.color.a = 0.0
	rig.set_target(null)
	rig.zoom_enabled = false
	rig.snap_to(TOWN_CENTER, 26.0)
	var phases: Array = Net.setup.get("phases", [1])
	GameState.start_phase(phases[0])
	var is_spy := Net.is_spy()
	story.show_role_banner(is_spy)
	if is_spy:
		_tween_camera(spy.global_position, PLAY_ZOOM, 2.4)
	await _wait(2.4)
	story.hide_all()
	director.begin()
	if not is_spy:
		vex_hud.visible = true
		_set_state(State.VEX)
		return
	hud.visible = true
	hud.set_alert(true)
	island.show_lead(GameState.lead_building())
	hud.set_lead(GameState.lead_text())
	hud.refresh()
	var c := GameState.current_case()
	hud.say("Case: %s. %s  Hold Space to search." % [c.get("case", ""), c.get("question", "")], 6.0)
	_resume_play()


## A solved case: its color comes back and the next lead opens at once.
func _next_case_quick() -> void:
	var p := GameState.phase
	var info := GameState.phase_color(p)
	var next := Net.next_phase(p)
	var kept := 0
	for s in GameState.runtime_scraps:
		if GameState.is_collected(s["id"]):
			kept += 1
	director.spy_solved(p, next, kept)
	_set_state(State.TRANSITION)
	if _interior:
		await _exit_interior()
	ColorFX.set_restored(info["group"], true, 1.5)
	GameState.start_phase(next)
	board.clear_bots()
	hud.pulse_board(false)
	island.show_lead(GameState.lead_building())
	hud.set_lead(GameState.lead_text())
	hud.refresh()
	var text := "%s returns! Panic -25%%." % info["name"]
	if kept > 0:
		text += "  But %d fake%s went out in your report: Panic +%d%%." % [kept, "s" if kept > 1 else "", kept * 10]
	hud.say(text + "  Next: " + GameState.lead_text(), 7.0)
	_resume_play()


## The spy reaches The Daily Tide with the evidence: the host ends the match.
func _match_finale() -> void:
	_set_state(State.CUTSCENE)
	_pending = {}
	spy.stop()
	island.marker.hide()
	hud.say("You reach The Daily Tide with the evidence...", 4.0)
	director.spy_finale()


## True (and says why) when a Vex curfew keeps this door shut.
func _curfew_blocks(b: Building, leaving := false) -> bool:
	var left := director.door_locked(b.building_id)
	if left <= 0.0:
		return false
	if leaving:
		hud.say("Curfew! The door is locked from outside for %d more seconds." % ceili(left))
	else:
		hud.say("Curfew! %s is locked for %d more seconds." % [b.display_name, ceili(left)])
	return true


## The match is over on both screens: the result and the rematch choices.
func show_match_end(spy_won: bool, stats: Dictionary) -> void:
	_set_state(State.CUTSCENE)
	_match_ended = true
	_pending = {}
	spy.stop()
	island.marker.hide()
	board.visible = false
	tip.visible = false
	hud.visible = false
	vex_hud.visible = false
	story.hide_all()
	island.set_crowd_mode(Npc.Mode.CALM if spy_won else Npc.Mode.PANIC)
	island.set_alert(not spy_won)
	if spy_won:
		for g in COLOR_GROUPS:
			ColorFX.set_restored(g, true, 1.5)
	var verdicts := []
	for p in stats.get("solved", []):
		verdicts.append([GameState.cases[p].get("verdict", ""), GameState.phase_color(p)["color"]])
	story.show_match_end(spy_won, Net.is_spy(), verdicts, stats, Net.is_host)


func _restart() -> void:
	GameState.reset()
	get_tree().reload_current_scene()


# --- helpers ------------------------------------------------------------

## Moves the camera rig (no longer following anyone) to a point and zoom.
func _tween_camera(pos: Vector3, zoom: float, duration: float) -> Tween:
	if _cam_tween and _cam_tween.is_valid():
		_cam_tween.kill()
	rig.set_target(null)
	_cam_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_cam_tween.tween_property(rig, "global_position", pos, duration)
	_cam_tween.tween_property(rig, "zoom", zoom, duration)
	return _cam_tween


func _fade_to(alpha: float, duration: float) -> void:
	var tw := create_tween()
	tw.tween_property(fade, "color:a", alpha, duration)
	await tw.finished


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
