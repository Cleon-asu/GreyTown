class_name Main
extends Node
## Runs the game: title, the calm walk and the shark alert, the four cases and
## the finale. Turns clicks into walking and actions, holds the magnifier and the
## phone, and plays the transitions into and out of buildings. Multiplayer
## (Net.in_match, hidden for now) reuses it for the Spy through a few guarded
## hooks and the evidence board; MatchDirector runs the rest and Minister Vex.

enum State { TITLE, CUTSCENE, PLAY, INSIDE, BOARD, TRANSITION, VEX }

const LAYER_GROUND := 1 << 0
const LAYER_BUILDING := 1 << 1
const LAYER_INTERACT := 1 << 3
## Where the multiplayer peek shows an interior, far from the island. The spy's own
## room stands on the island, where its building is (see _enter).
const INTERIOR_ORIGIN := Vector3(0, 0, 400)
## The room floor sits this far above the street, so the two never flicker.
## Above the top of the paving tiles (0.03), so the floor never fights with them.
const INTERIOR_LIFT := 0.06
## While inside, the other buildings stay in place, grey and this solid (0..1).
const GREYOUT_ALPHA := 0.35
const TOWN_CENTER := Vector3(0, 0, 1)
## The play zoom is on the camera rig (rig.play_zoom): close, wider on touch screens.
const WIDE_ZOOM := 30.0
## Clues this close (in meters) are collected without walking.
const REACH := 2.4
## Lens radius as a fraction of the screen height (also set on the shader).
const LENS_RADIUS := 0.17
## Holding the lens on a clue this long (seconds) opens it, no click needed.
const DWELL_TIME := 1.5
## ColorFX groups: blue, yellow, green, red.
const COLOR_GROUPS := [1, 2, 3, 4]
## The calm walk lasts this long, or until the spy has walked this far.
const CALM_TIME := 16.0
const CALM_WALK := 10.0
## East coast water ambience fades in past this X and reaches full volume on the beach.
const COAST_WATER_START_X := 12.5
const COAST_WATER_FULL_X := 16.5
const BLUR_PAPER := preload("res://art/materials/blur_paper.gdshader")
## How blurred the Town Hall paper is until its clue is found (fraction of the page width).
const WALL_PAPER_BLUR := 0.022
## How long the story text stays up, so it can be read (seconds).
const OPENING_ALERT_SECONDS := 9.0
const ALERT_SECONDS := 8.0
const INTRO_SECONDS := 10.0
const WALK_LINE_SECONDS := 12.0
const CASE_HINT_SECONDS := 9.0
const HINT_WALK := "WASD: walk     Click: use / talk     Wheel: zoom"
const HINT_FULL := "WASD: walk     Click: use     Hold Space or right mouse: magnifier     I: inventory     Wheel: zoom"
const HINT_MATCH := "WASD: walk     Click: use     Hold Space or right mouse: magnifier     B: board     Wheel: zoom"
## Solo, while the inventory is empty: no inventory in the controls yet.
const HINT_NO_PHONE := "WASD: walk     Click: use     Hold Space or right mouse: magnifier     Wheel: zoom"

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
## Buildings greyed out while the spy is inside.
## The still town round the room while the spy is inside (see _grey_town_around).
var _town_snapshot: TownSnapshot
## Debug builds only (see _debug_key): the level the room jump uses.
var _debug_level := 1
var _debug_skip := false
## A navigation map of its own for the room, so the spy cannot walk out onto
## the street underneath it.
var _room_map: RID
var _return_zoom := 12.0
var _board_return := State.PLAY
var _cam_tween: Tween
var _found_any := false
## Last pointer position from input events (also right for simulated input).
var _mouse := Vector2(-10000, -10000)
## The clue the lens is held on, and for how long (see DWELL_TIME).
var _dwell_spot: HiddenSpot
var _dwell := 0.0
## Already opened by holding: waits until the lens leaves it.
var _dwell_done: HiddenSpot
var _t := 0.0
## Multiplayer: the match is over, only the end screen is left.
var _match_ended := false
var _close_up_told := false
## The calm walk before the alert is on.
var _calm := false
var _calm_time := 0.0
var _calm_from := Vector3.ZERO
## Phase 1's intro line waits until the spy has read the dropped phone.
var _intro_pending := false
var _magnifier_told := false
## The phase whose "use the magnifier to find clues" line was already shown (once per case).
var _case_hint_phase := -1
var _tool_hints: ToolHints
## The line kept in the bottom message line until the magnifier is used.
var _explore_text := ""
## The kept line stays even after the magnifier is used, until the lead is known.
var _explore_sticky := false
## Phase 4: who was asked (by name) and how many of them are afraid.
var _asked := {}
var _afraid := 0
## Solo: the phone (button, P, "P: phone") only works once it is picked up.
var _has_phone := false
## The phone already came up by itself with "What do you want to do?".
var _decide_shown := false

@onready var island: Island = $Island
@onready var interiors: Node3D = $Interiors
@onready var lens: ColorRect = $UI/Lens
@onready var stick: TouchStick = $UI/TouchStick
@onready var vignette: ColorRect = $UI/Vignette
@onready var hud: Hud = $UI/Hud
@onready var board: Board = $UI/Board
@onready var phone: Phone = $UI/Phone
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
	_town_snapshot = TownSnapshot.new()
	add_child(_town_snapshot)
	spy.arrived.connect(_on_spy_arrived)
	hud.magnifier_pressed.connect(_on_magnifier_button)
	hud.phone_pressed.connect(_open_board)
	hud.inventory_item.connect(_on_inventory_item)
	hud.leave_pressed.connect(_leave)
	hud.spot_clicked.connect(_on_spot_clicked)
	board.closed.connect(_on_board_closed)
	board.case_closed.connect(_on_case_closed)
	phone.closed.connect(_on_phone_closed)
	phone.posted.connect(_on_case_closed)
	phone.clue_found.connect(_on_phone_clue)
	phone.decided.connect(_on_decided)
	tip.continued.connect(_after_case)
	# Makes the magnifier, the bag and the Phone hop when the player has to use them.
	_tool_hints = ToolHints.new()
	_tool_hints.name = "ToolHints"
	add_child(_tool_hints)
	_tool_hints.setup(self, hud, phone)
	story.started.connect(_begin_walk)
	story.restart_requested.connect(_restart)
	story.multiplayer_pressed.connect(lobby.open)
	story.rematch_pressed.connect(Net.rematch)
	story.leave_pressed.connect(Net.leave)
	lens.material.set_shader_parameter("radius", LENS_RADIUS)
	view.setup(rig, spy, island.get_node_or_null("Sun") as DirectionalLight3D)
	_return_zoom = rig.play_zoom
	_hang_newspaper()
	if Net.in_match:
		director.setup()
		_start_match()
	else:
		_show_title()
	_warm_up_shaders()


## The see-through copies of the building materials (the cutaway on the way into
## a room, and the buildings in front of it) take long to compile the first time
## they are drawn, a freeze of many seconds on the web, which keeps no shader
## cache. So at startup, behind the black, every building is drawn half cut away
## for a couple of frames, and then put back: the freeze happens here, before
## anything is shown, instead of at the first door.
func _warm_up_shaders() -> void:
	var was := fade.color.a
	fade.color.a = 1.0
	var buildings: Array[Building] = []
	for node in island.buildings.get_children():
		if node is Building:
			buildings.append(node)
			(node as Building).set_cutaway(0.5)
	for i in 2:
		await RenderingServer.frame_post_draw
	for b in buildings:
		b.set_cutaway(1.0)
	fade.color.a = was


func _process(delta: float) -> void:
	_t += delta
	if state == State.TITLE:
		rig.global_position = TOWN_CENTER + Vector3(sin(_t * 0.25) * 3.0, 0, cos(_t * 0.25) * 2.0)
	if _calm and state == State.PLAY:
		_calm_time += delta
		var walked := spy.global_position - _calm_from
		if _calm_time >= CALM_TIME or Vector2(walked.x, walked.z).length() >= CALM_WALK:
			_calm = false
			_trigger_alert()
	if _can_act():
		_update_spots()
		# The kept explore line comes back whenever the line is free, so nothing
		# (a phone, another message) can lose it before the magnifier is used.
		if _explore_sticky and not GameState.lead_pending():
			_show_explore_hint(false)
			_say_case_hint()
		if _explore_text != "" and hud.message_idle():
			hud.say(_explore_text, 600.0)
	_steer_spy()
	_update_ambient_audio()


## East-coast water ambience and close-range dropped-phone ringing.
func _update_ambient_audio() -> void:
	var outdoors := state == State.PLAY and _interior == null
	if outdoors:
		var raw := clampf((spy.global_position.x - COAST_WATER_START_X) / (COAST_WATER_FULL_X - COAST_WATER_START_X), 0.0, 1.0)
		Audio.set_water_level(pow(raw, 0.7) if raw > 0.0 else 0.0)
	else:
		Audio.set_water_level(0.0)
	var dropped := island.get_node_or_null("Clues/DroppedPhone") as Node3D
	var ring_on := state == State.PLAY and not _has_phone and dropped != null and dropped.visible
	if ring_on:
		var d := Vector2(spy.global_position.x - dropped.global_position.x,
			spy.global_position.z - dropped.global_position.z).length()
		Audio.update_phone_ring(true, d)
	else:
		Audio.update_phone_ring(false, INF)


## WASD / arrow keys walk the spy. On the map "up" is -X -Z (the camera looks
## from +X +Z). In the magnifier's close-up, W walks the way the eyes look.
func _steer_spy() -> void:
	var dir := Vector3.ZERO
	stick.set_enabled(_can_act() and not Net.is_vex())
	if _can_act() and not Net.is_vex():
		var up := Vector3(-1, 0, -1).normalized()
		var right := Vector3(1, 0, -1).normalized()
		if magnifier and view.amount > 0.5:
			up = Vector3(-sin(view.yaw), 0, -cos(view.yaw))
			right = Vector3(cos(view.yaw), 0, -sin(view.yaw))
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			dir += up
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			dir -= up
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			dir += right
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			dir -= right
		# the touch stick adds to the keys (it is camera-relative the same way)
		dir += right * stick.output.x - up * stick.output.y
	if dir != Vector3.ZERO:
		_pending = {}
		island.marker.hide()
	spy.drive = dir


# --- input --------------------------------------------------------------

## On touch devices the hint talks about the on-screen stick instead of WASD.
func _controls_hint(text: String) -> String:
	if not TouchStick.touch_device():
		return text
	return text.replace("WASD: walk", "Drag at the bottom left: walk").replace("Click:", "Tap:") \
		.replace("Press WASD to take a walk", "Drag at the bottom left to take a walk")


func _input(event: InputEvent) -> void:
	# The magnifier is held with Space or the right mouse button. Releases are
	# caught here so a panel opening on top cannot swallow them.
	var pointer := event as InputEventMouse
	if pointer:
		_mouse = pointer.position
	if OS.is_debug_build() and _debug_key(event):
		get_viewport().set_input_as_handled()
		return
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
			# a touch that starts the stick is also emulated as a click: ignore it
			if not stick.owns_point(mb.position):
				_click(mb.position)
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		match key.keycode:
			KEY_P, KEY_B:
				if Net.in_match:
					_open_board()
			KEY_I:
				if not Net.in_match:
					hud.toggle_inventory()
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
		hud.update_spots([])
		hud.close_inventory()
		_dwell_spot = null
		_dwell = 0.0
		hud.set_spot_progress(null, 0.0)
		Audio.set_loading_object(false)
	_refresh_magnifier()


func _click(pos: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	var from := cam.project_ray_origin(pos)
	var query := PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(pos) * 500.0,
		LAYER_GROUND | LAYER_BUILDING | LAYER_INTERACT)
	query.collide_with_areas = true
	if _interior:
		# Inside: the town around the room is only scenery.
		query.collision_mask = LAYER_GROUND | LAYER_INTERACT
	var hit := island.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var c: Object = hit["collider"]
	var point: Vector3 = hit["position"]
	if _interior and not (c is Node and _interior.is_ancestor_of(c as Node)):
		return
	_pending = {}
	if c.has_meta("npc"):
		# Someone standing in front of an open door does not block it (the grandma by
		# the Computer centre): the click goes on to the door.
		var behind := _open_building_behind(query, hit)
		if behind:
			_walk_then({"type": "door", "building": behind}, behind.get_door_point())
			return
		var npc: Npc = c.get_meta("npc")
		Audio.play_sfx("talking", 0.0, 0.08)
		hud.say(npc.bark())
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
		return
	if state == State.PLAY:
		var near := _door_near(point)
		if near:
			_walk_then({"type": "door", "building": near}, near.get_door_point())
			return
	# bare ground: nothing happens (the spy moves with WASD or the touch stick)


## The building open to the spy that a click on a person goes on to hit (the ray
## cast again past the people), or null.
func _open_building_behind(query: PhysicsRayQueryParameters3D, first: Dictionary) -> Building:
	var space := island.get_world_3d().direct_space_state
	var skip: Array[RID] = [first["rid"]]
	for i in 4:
		query.exclude = skip
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return null
		var c: Object = hit["collider"]
		if c.has_meta("npc"):
			skip.append(hit["rid"])
			continue
		if c.has_meta("building") and _is_open(c.get_meta("building")):
			return c.get_meta("building")
		return null
	return null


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
		"npc":
			_survey_ask(action["npc"])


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
	if GameState.phase == 0:
		Audio.play_sfx("closed_door")
		hud.say(b.closed_line if not b.enterable else "%s is closed for the evening." % b.display_name)
		return
	if GameState.lead_pending() and b.building_id == GameState.lead_building():
		Audio.play_sfx("closed_door")
		hud.say("Not yet. Find out more in town first.")
		return
	if GameState.phase == GameState.FINALE and b.building_id == GameState.FINALE_BUILDING:
		if Net.in_match:
			_match_finale()
		else:
			_finale(b)
		return
	if not b.enterable:
		Audio.play_sfx("closed_door")
		hud.say(b.closed_line)
		return
	if b.unlock_phase > GameState.phase:
		Audio.play_sfx("closed_door")
		hud.say(b.locked_line if b.locked_line != "" \
				else "%s is locked. Follow the lead first." % b.display_name)
		return
	if b.interior_scene == null:
		Audio.play_sfx("closed_door")
		hud.say(b.closed_line)
		return
	_enter(b)


# --- magnifier and clues ------------------------------------------------

func _on_magnifier_button() -> void:
	_mag_toggle = not _mag_toggle
	_refresh_magnifier()


func _refresh_magnifier() -> void:
	# The spy gets the magnifier when the alert goes off.
	var on := (_mag_space or _mag_mouse or _mag_toggle) and _can_act() and GameState.phase > 0
	if on == magnifier:
		return
	magnifier = on
	lens.visible = on
	hud.set_magnifier(on)
	rig.freeze_effects = on # the close-up starts from exactly the view on screen
	if on and not _explore_sticky:
		_show_explore_hint(false)
	if Net.in_match:
		director.spy_magnifier(on)
	if on:
		Audio.play_sfx("zoom_magnifier")
		# Held over a spot (Space, right mouse): the close-up keeps it under the lens.
		if _mag_space or _mag_mouse:
			view.open(_ground_under_mouse(), _mouse)
		else:
			view.open()
		if not _close_up_told:
			_close_up_told = true
			hud.say("Close-up: point at a screen edge to look around, WASD to walk. The wheel zooms in.", 6.0)
		_update_spots()
	else:
		Audio.set_loading_object(false)
		# Put away by the player: swoop back out. A door or the board: cut.
		view.close(not _can_act())


## "Explore the city with the magnifier" stays in the bottom message line until
## the magnifier is used for the first time. text: another line to keep there
## (a phase's intro); empty is the first phase's line.
func _show_explore_hint(on: bool, text := "") -> void:
	if on:
		_explore_text = text if text != "" else str(GameState.opening.get("drop_line", ""))
		hud.say(_explore_text, 600.0)
	else:
		hud.clear_message(_explore_text)
		_explore_text = ""
		_explore_sticky = false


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


## Each frame of play: moves the lens, and marks the clues to click. Only with
## the magnifier out: obvious ones (the dropped phone) show anywhere, hidden
## ones only inside the lens.
func _update_spots() -> void:
	var size := get_viewport().get_visible_rect().size
	var radius := LENS_RADIUS * size.y
	if magnifier:
		lens.material.set_shader_parameter("lens_uv", _mouse / size)
		lens.material.set_shader_parameter("aspect", size.x / size.y)
		if Net.in_match:
			radius *= director.lens_scale()
	var cam := get_viewport().get_camera_3d()
	var found := []
	for node in get_tree().get_nodes_in_group("hidden_spots"):
		var spot := node as HiddenSpot
		# Nothing shows without the magnifier, the dropped phone included.
		if spot == null or not spot.is_active() or not magnifier:
			continue
		# Inside, only the room's own clues (the town's are still just outside).
		if _interior and not _interior.is_ancestor_of(spot):
			continue
		if cam.is_position_behind(spot.global_position) or view.hides(spot.global_position):
			continue
		var p := cam.unproject_position(spot.global_position)
		if spot.obvious or p.distance_to(_mouse) <= radius:
			found.append([spot, p])
	hud.update_spots(found)
	_update_dwell(found, radius)


## Holding the lens on a clue fills a ring around its flower; when full, the
## clue opens as if clicked (the spy walks there first if it is far).
func _update_dwell(found: Array, radius: float) -> void:
	var target: HiddenSpot
	var best := radius
	for f in found:
		var d: float = (f[1] as Vector2).distance_to(_mouse)
		if d <= best:
			best = d
			target = f[0]
	if target != _dwell_done:
		_dwell_done = null
	if target == null or target == _dwell_done:
		_dwell_spot = null
		_dwell = 0.0
		Audio.set_loading_object(false)
	elif target != _dwell_spot:
		_dwell_spot = target
		_dwell = 0.0
		Audio.set_loading_object(true, true)
	else:
		_dwell += get_process_delta_time()
	hud.set_spot_progress(_dwell_spot, _dwell / DWELL_TIME)
	if _dwell_spot and _dwell >= DWELL_TIME:
		var spot := _dwell_spot
		_dwell_done = spot
		_dwell_spot = null
		_dwell = 0.0
		hud.set_spot_progress(null, 0.0)
		Audio.set_loading_object(false)
		_on_spot_clicked(spot)


func _on_spot_clicked(spot: HiddenSpot) -> void:
	if not _can_act():
		return
	if spot.scrap_id.begins_with("ask_"):
		# Phase 4: a person to ask.
		_survey_walk(spot.get_parent() as Npc)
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
	if not s.get("open", false):
		Audio.play_sfx("grabbing")
	_pop_label(spot.global_position, s.get("title", ""))
	_refresh_hud()
	var compare: Dictionary = GameState.current_case().get("compare", {})
	if not Net.in_match and spot.scrap_id == compare.get("original", "-"):
		_start_compare(compare)
		return
	# Phase 3: every clue found, so the sorting starts by itself.
	if not Net.in_match and GameState.current_case().has("sort") and GameState.all_collected():
		_start_sort(GameState.current_case()["sort"])
		return
	# Phase 4: the torn survey sheet has to be put together.
	var puzzle: Dictionary = GameState.current_case().get("puzzle", {})
	if not Net.in_match and s.get("piece", false):
		var got := 0
		for sc in GameState.scraps():
			if sc.get("piece", false) and GameState.is_collected(sc["id"]):
				got += 1
		var total := 0
		for sc in GameState.scraps():
			if sc.get("piece", false):
				total += 1
		if got >= total:
			_start_puzzle(puzzle)
		else:
			hud.say("A strip of a torn paper sheet. %d of %d." % [got, total], 4.0)
		return
	if s.has("npc_lines"):
		_witness_talks(s["npc_lines"])
		return
	if Net.in_match:
		director.spy_collected(spot)
		hud.pulse_board(true)
		if GameState.all_collected():
			hud.say("All %d scraps found. Open the board (B) and link them." % GameState.scrap_count(), 6.0)
		else:
			hud.say("Found: %s  ·  %s" % [s.get("title", ""), s.get("detail", "")])
		return
	if s.get("open", false):
		# Something to read at once: the spy picks up the dropped phone.
		if spot == island.get_node_or_null("Clues/Spot_phone"):
			_show_dropped_phone(false)
			_take_phone()
			_open_phone()   # the phone opens on its feed, the post on top
			return
		_open_phone(spot.scrap_id)
		return
	hud.pulse_board(true)
	if GameState.all_collected():
		hud.say("That's every clue. Open your inventory (I), then the phone, and post the truth.", 6.0)
	elif not GameState.open_leads(spot.scrap_id).is_empty():
		hud.say("Found: %s. It is in your inventory (I) and leads to another clue." % s.get("title", ""), 6.0)
	elif not _found_any:
		hud.say("Found: %s. It is in your inventory (I): click it to look at it." % s.get("title", ""), 6.0)
	else:
		hud.say("Found: %s  ·  %s" % [s.get("title", ""), s.get("detail", "")])
	_found_any = true


## The original photo is picked up: the room says what it seems to be, then the
## two photos (the original and the posted one) come up side by side. Picking
## the real one closes the case and the story goes on to the next phase.
func _start_compare(compare: Dictionary) -> void:
	_board_return = state
	_set_state(State.BOARD)
	_pending = {}
	spy.stop()
	island.marker.hide()
	rig.zoom_enabled = false
	hud.say(compare.get("found_line", "This seems to be the original photo."), 3.0)
	await _wait(2.2)
	var cmp := PhotoCompare.new()
	phone.get_parent().add_child(cmp)
	var post_spots: Array = GameState.scrap("shark_post").get("spots", [])
	cmp.open(compare, post_spots)
	cmp.solved.connect(func():
		cmp.queue_free()
		_on_case_closed())


## The survey sheet is found: it lies torn in strips. Putting it together shows
## the name (Vex); then the story goes on to the post.
func _start_puzzle(puzzle: Dictionary) -> void:
	_board_return = state
	_set_state(State.BOARD)
	_pending = {}
	spy.stop()
	island.marker.hide()
	rig.zoom_enabled = false
	hud.say("A torn sheet. Someone cut it into strips.", 3.0)
	await _wait(2.2)
	var pz := PaperPuzzle.new()
	phone.get_parent().add_child(pz)
	pz.open(puzzle)
	pz.solved.connect(func():
		pz.queue_free()
		rig.zoom_enabled = _board_return == State.PLAY
		_set_state(_board_return)
		hud.say("That's every clue. Open your inventory (I), then the phone, and post the truth.", 6.0))


## The witness points the way. He talks for a few lines (bottom message line);
## on the last one the camera swings to the house he means and the flower
## appears on its door, then the camera comes back.
func _witness_talks(lines: Array) -> void:
	_set_state(State.CUTSCENE)
	_pending = {}
	spy.stop()
	island.marker.hide()
	for i in lines.size():
		hud.say(lines[i], 5.5)
		if i < lines.size() - 1:
			await _wait(5.8)
	island.show_lead(GameState.lead_building())
	var b := island.get_building(GameState.lead_building())
	if b:
		await _tween_camera(b.get_focus_point(), 22.0, 1.4).finished
	await _wait(3.6)
	await _tween_camera(spy.global_position, rig.play_zoom, 1.0).finished
	_resume_play()


## Every clue of the case found: the sorting game ("Bot or human?") comes up by
## itself. Sorting every account closes the case.
func _start_sort(data: Dictionary) -> void:
	_board_return = state
	_set_state(State.BOARD)
	_pending = {}
	spy.stop()
	island.marker.hide()
	rig.zoom_enabled = false
	hud.say("That's every clue. Now check the accounts behind the posts.", 3.0)
	await _wait(2.4)
	var sort := BotSort.new()
	phone.get_parent().add_child(sort)
	sort.open(data)
	sort.solved.connect(func():
		sort.queue_free()
		_on_case_closed())


# --- phase 4: the survey ----------------------------------------------------

## True while the spy still has to ask the townspeople (phase 4, solo).
func _survey_active() -> bool:
	return not Net.in_match and GameState.current_case().has("survey") and not GameState.survey_done


## Starts the survey: the counter and the task, written in the bottom line.
func _survey_start() -> void:
	var survey: Dictionary = GameState.current_case()["survey"]
	_asked.clear()
	_afraid = 0
	hud.set_survey(0, (survey["answers"] as Dictionary).size(), 0)
	hud.say(survey.get("hint", ""), 600.0)


## Walks up to a person (a step short of them), then asks.
func _survey_walk(npc: Npc) -> void:
	if npc == null or not _survey_active():
		return
	var away := spy.global_position - npc.global_position
	away.y = 0.0
	var stand := npc.global_position + (away.normalized() if away.length() > 0.1 else Vector3.BACK) * 1.3
	_walk_then({"type": "npc", "npc": npc}, stand)


## The spy asks a person "are you afraid?": the answer shows in the bottom line
## and the counter moves. After the last person the result and the tip follow.
func _survey_ask(npc: Npc) -> void:
	if not _survey_active():
		return
	var survey: Dictionary = GameState.current_case()["survey"]
	var answers: Dictionary = survey["answers"]
	var entry: Dictionary = answers.get(String(npc.name), {})
	if entry.is_empty():
		hud.say(npc.bark())
		return
	Audio.play_sfx("talking", 0.0, 0.08)
	hud.say(entry.get("text", ""), 6.0)
	if not _asked.has(npc.name):
		_asked[npc.name] = true
		GameState.collected.append("ask_%s" % npc.name)
		if entry.get("afraid", false):
			_afraid += 1
	hud.set_survey(_asked.size(), answers.size(), _afraid)
	if _asked.size() >= answers.size():
		_survey_finish(survey)
	else:
		await _wait(6.4)
		if _survey_active() and _asked.size() < answers.size() and state == State.PLAY:
			hud.say(survey.get("hint", ""), 600.0)


## Everyone is asked: the numbers do not match Vex's. Then someone tips the spy
## off, the Old Hotel's door lights up and the camera shows where it is.
func _survey_finish(survey: Dictionary) -> void:
	_set_state(State.CUTSCENE)
	_pending = {}
	spy.stop()
	island.marker.hide()
	await _wait(6.0)
	hud.say(survey.get("result", ""), 6.0)
	await _wait(6.4)
	hud.say(survey.get("tip", ""), 8.0)
	GameState.survey_done = true
	hud.set_survey(0, 0, 0)
	island.show_lead(GameState.lead_building())
	var b := island.get_building(GameState.lead_building())
	if b:
		await _tween_camera(b.get_focus_point(), 22.0, 1.4).finished
	await _wait(4.0)
	await _tween_camera(spy.global_position, rig.play_zoom, 1.0).finished
	_resume_play()
	_say_case_hint()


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


# --- phone, board and tip card ------------------------------------------

## P or the phone button: the phone (solo) or the evidence board (multiplayer).
func _open_board() -> void:
	if not _can_act() or GameState.scrap_count() == 0:
		return
	if not Net.in_match and not _has_phone:
		return
	if not Net.in_match:
		_open_phone()
		return
	_board_return = state
	_set_state(State.BOARD)
	hud.pulse_board(false)
	board.open()


func _on_board_closed() -> void:
	_set_state(_board_return)


## Opens the phone on the case file, or on one clue.
func _open_phone(clue_id := "") -> void:
	_board_return = state
	_set_state(State.BOARD)
	_pending = {}
	spy.stop()
	island.marker.hide()
	hud.pulse_board(false)
	rig.zoom_enabled = false
	if clue_id != "" and GameState.scrap(clue_id).get("kind", "") == "newspaper":
		_open_newspaper(clue_id)
		return
	if phone.decide_ready and clue_id == "":
		_decide_shown = true
	if _is_paper_clue(clue_id):
		Audio.play_sfx("paper")
	else:
		Audio.play_sfx("notification")
	phone.open(clue_id)


func _is_paper_clue(clue_id: String) -> bool:
	if clue_id == "":
		return false
	var kind: String = GameState.scrap(clue_id).get("kind", "")
	return kind in ["newspaper", "photo"] or clue_id in ["receipt", "flyer"]


## Like or Report under the fake post. Reporting brings this case's color a little
## way back (only that one: the others stay grey until their own case); the phone
## then closes the case (posted), as a right post did, and the wave brings the rest.
func _on_decided(choice: String) -> void:
	var group: int = GameState.phase_color()["group"]
	if choice == "report" and group in ColorFX.GROUPS:
		ColorFX.lift(0.35, 2.0, [group])


## The paper on the Town Hall wall shows the same front page as the clue
## (rendered once into a texture), in place of the old text notice.
func _hang_newspaper() -> void:
	var board := island.get_node_or_null("Clues/Notice") as Prop
	if board == null:
		return
	var data := {}
	for s in GameState.cases.get(1, {}).get("scraps", []):
		if s.get("kind", "") == "newspaper":
			data = s
	if data.is_empty():
		return
	var text := board.get_node_or_null("NoticeText")
	if text:
		text.visible = false
	var vp := SubViewport.new()
	vp.size = Vector2i(Newspaper.PAGE / 2.0)
	vp.size_2d_override = Vector2i(Newspaper.PAGE)
	vp.size_2d_override_stretch = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var paper := Newspaper.new()
	paper.build(data)
	vp.add_child(paper)
	board.add_child(vp)
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(board.size.x, board.size.x * Newspaper.PAGE.y / Newspaper.PAGE.x)
	quad.mesh = mesh
	# Blurred on the wall: the page can only be read in the big version (the clue), and once the
	# clue is found the wall copy comes into focus.
	var mat := ShaderMaterial.new()
	mat.shader = BLUR_PAPER
	mat.set_shader_parameter("page", vp.get_texture())
	var found := GameState.is_collected("notice")
	mat.set_shader_parameter("blur", 0.0 if found else WALL_PAPER_BLUR)
	quad.material_override = mat
	if not found:
		GameState.scrap_collected.connect(_focus_wall_paper.bind(mat))
	quad.position = Vector3(0, board.size.y / 2.0, board.size.z / 2.0 + 0.004)
	board.add_child(quad)
	# Draw it a few frames, then keep the picture.
	get_tree().create_timer(0.5).timeout.connect(func():
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED)


## The newspaper clue is found: the paper on the wall comes into focus.
func _focus_wall_paper(scrap: Dictionary, mat: ShaderMaterial) -> void:
	if scrap.get("id", "") != "notice":
		return
	GameState.scrap_collected.disconnect(_focus_wall_paper.bind(mat))
	create_tween().tween_method(func(v: float): mat.set_shader_parameter("blur", v),
		WALL_PAPER_BLUR, 0.0, 0.6)


## A newspaper clue opens big over the screen, not inside the phone. Its link
## (the real account) goes on in the phone; closing works like the phone's.
func _open_newspaper(id: String) -> void:
	Audio.play_sfx("paper")
	var view := NewspaperView.new()
	phone.add_sibling(view)
	view.open(GameState.scrap(id))
	view.closed.connect(func():
		view.queue_free()
		_on_phone_closed())
	view.link_pressed.connect(func(clue: String):
		view.queue_free()
		Audio.play_sfx("notification")
		phone.open_found(clue))


func _on_phone_closed() -> void:
	rig.zoom_enabled = _board_return == State.PLAY
	_set_state(_board_return)
	_refresh_hud()
	if _intro_pending:
		_intro_pending = false
		_say_intro()
	# Phone and paper both found: the phone comes up by itself, once, and asks
	# what to do with the fake post.
	if phone.decide_ready and not _decide_shown and _can_act():
		_open_phone.call_deferred()


func _on_phone_clue(_id: String) -> void:
	_refresh_hud()


## Every case: a line telling the player to use the magnifier to find the clues (once per case;
## the first case says it with the longer "you're the spy" line instead).
func _say_case_hint() -> void:
	if _case_hint_phase == GameState.phase or Net.in_match or not _can_act():
		return
	_case_hint_phase = GameState.phase
	# A case can have its own first instruction (case 3: go to the room); the default one is about
	# the magnifier, and then its icon hops too.
	var own: String = GameState.current_case().get("case_hint", "")
	hud.say(own if own != "" else GameState.opening.get("case_hint", ""), CASE_HINT_SECONDS)
	if own == "":
		_tool_hints.want_magnifier()


## The case's opening line, then (once) how to use the magnifier.
func _say_intro() -> void:
	var line: String = GameState.current_case().get("intro_line", "")
	hud.say(line, INTRO_SECONDS)
	if _magnifier_told:
		return
	_magnifier_told = true
	await _wait(INTRO_SECONDS + 0.2 if line != "" else 0.5)
	if _can_act():
		_case_hint_phase = GameState.phase
		hud.say(GameState.opening.get("magnifier_line", ""), 9.0)
		_tool_hints.want_magnifier()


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
	hud.set_survey(0, 0, 0)
	island.hide_lead()
	await _camera_wide(1.4)
	# The lie stops working: the town calms down and a color comes back.
	island.set_alert(false)
	hud.set_alert(false)
	# The crowd keeps running through the colour wave: the panic only fades, it does not stop
	# (see CrowdDirector).
	# The color spreads over the town as a wave, from the building where the case was solved.
	Audio.play_sfx("transition")
	ColorFX.reveal(info["group"], _wave_origin(GameState.cases.get(p, {}).get("building", "")), 4.0)
	hud.hide_message()
	story.caption("%s returns to Cascais." % info["name"])
	await _wait(4.4)
	story.hide_caption()
	var next := GameState.FINALE if p >= GameState.LAST_CASE else p + 1
	GameState.start_phase(next)
	Audio.set_music_for_phase(next, 2.2)
	_refresh_hud()
	var c := GameState.current_case()
	# The next lie arrives on every phone.
	var alert: Dictionary = c.get("alert", {})
	if not alert.is_empty():
		island.set_crowd_mode(Npc.Mode.PHONES)
		Audio.play_sfx("alert")
		story.show_alert_card(true, alert)
		await _wait(ALERT_SECONDS)
		story.show_alert_card(false)
	# The shark scare (cases 1 and 2) has the siren; the panic goes on through all four cases but
	# fades (CrowdDirector). After case 4 the crowd gathers at the bell tower.
	var scare := next <= 2
	island.set_alert(scare)
	hud.set_alert(scare)
	if scare:
		island.set_crowd_mode(Npc.Mode.PANIC)
	elif next <= GameState.LAST_CASE:
		island.set_crowd_mode(Npc.Mode.PANIC)
	_apply_barks(c.get("barks", {}))
	await _present_lead()
	_resume_play()
	if GameState.found_count() > 0:
		hud.pulse_board(true)
	if c.get("intro_until_lead", false):
		# Stays, magnifier or not, until the spy knows where to go.
		_show_explore_hint(true, c.get("intro_line", ""))
		_explore_sticky = true
	else:
		hud.say(c.get("intro_line", ""), INTRO_SECONDS)
		if not c.has("survey"):
			var phase := GameState.phase
			await _wait(INTRO_SECONDS + 0.2)
			if GameState.phase == phase:
				_say_case_hint()
	if c.has("survey"):
		_survey_start()


# --- buildings ----------------------------------------------------------

func _enter(b: Building) -> void:
	_set_state(State.TRANSITION)
	Audio.play_sfx("door")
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
	island.set_indoor(true)
	vignette.visible = false
	_interior = b.interior_scene.instantiate() as Interior
	# The room stands where the building is; the rest of the town stays around it.
	_interior.position = interiors.to_local(b.global_position + Vector3.UP * INTERIOR_LIFT)
	var room := _interior.get_node("Room") as Room
	room.backdrop = false
	room.set_navigation_map(_get_room_map())
	_interior.visible = false   # not in the picture of the town (below)
	interiors.add_child(_interior)
	spy.agent.set_navigation_map(_room_map)
	spy.teleport(_interior.get_entrance_point())
	rig.snap_to(_interior.get_view_center(), _interior.get_camera_zoom(), true)
	await _grey_town_around(b, room)
	_interior.visible = true
	# A little zoom in as the fade lifts (the picture of the town follows it).
	rig.snap_to(_interior.get_view_center(), _interior.get_camera_zoom() * 1.3)
	rig.zoom = _interior.get_camera_zoom()
	await _fade_to(0.0, 0.35)
	hud.set_inside(b.display_name)
	_set_state(State.INSIDE)
	hud.say(_interior.welcome, 6.0)
	_room_puzzle_hint(true)
	_room_magnifier_hint()
	if Net.in_match:
		director.spy_moved(b.building_id)


## In a room, right after its first sentence: use the magnifier to look around (text and hop), while
## clues of this case are still to be found here. The hotel (case 4) has its own hint.
func _room_magnifier_hint() -> void:
	if Net.in_match or not GameState.current_case().get("puzzle", {}).is_empty():
		return
	var room := _interior
	await _wait(6.2)   # after the welcome line
	if state != State.INSIDE or _interior != room or room == null or magnifier:
		return
	for n in room.find_children("*", "HiddenSpot", true, false):
		var spot := n as HiddenSpot
		if spot.phase == GameState.phase and spot.is_active():
			hud.say(GameState.opening.get("room_hint", ""), CASE_HINT_SECONDS)
			_tool_hints.want_magnifier()
			return


## Phase 4, in the hotel: the task is written in the bottom line and the counter
## at the top counts the paper pieces (the survey counter is off in here).
func _room_puzzle_hint(on: bool) -> void:
	var puzzle: Dictionary = GameState.current_case().get("puzzle", {})
	if Net.in_match or puzzle.is_empty():
		return
	var text: String = puzzle.get("hint", "")
	if on:
		hud.set_survey(0, 0, 0)
		_refresh_hud()
		var left := false
		for s in GameState.scraps():
			if s.get("piece", false) and not GameState.is_collected(s["id"]):
				left = true
		if left:
			await _wait(6.2)   # after the welcome line
			if state == State.INSIDE and _interior != null:
				hud.say(text, 600.0)
	else:
		hud.clear_message(text)
		if _survey_active():
			var answers: Dictionary = GameState.current_case()["survey"]["answers"]
			hud.set_survey(_asked.size(), answers.size(), _afraid)


func _leave() -> void:
	if state != State.INSIDE:
		return
	if Net.in_match and _curfew_blocks(_building, true):
		return
	_set_state(State.TRANSITION)
	Audio.play_sfx("door")
	_pending = {}
	await _exit_interior()
	island.show_lead(GameState.lead_building())
	_resume_play()


func _exit_interior() -> void:
	_room_puzzle_hint(false)
	hud.set_inside("")
	island.marker.hide()
	await _fade_to(1.0, 0.25)
	island.set_indoor(false)
	vignette.visible = true
	var b := _building
	interiors.remove_child(_interior)   # its floor must not catch the teleport below
	_interior.queue_free()
	_interior = null
	spy.agent.set_navigation_map(island.get_world_3d().navigation_map)
	_restore_town()
	b.visible = true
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


## While inside: the town round the room becomes a still picture
## (TownSnapshot), taken now from the room's fixed camera, at the black of the
## fade. The entered building, every building the room overlaps or that stands
## between it and the camera, and the crowd are left out; the other buildings
## are in it see-through and grey, the ground grey. Then the 3D town is hidden,
## so the room is all that is drawn.
func _grey_town_around(b: Building, room: Room) -> void:
	b.visible = false
	island.crowd.visible = false
	for node in island.buildings.get_children():
		if node is Building:
			(node as Building).set_solid(false)
	var c := room.global_position
	var room_size := room.size * _interior.size_scale
	var half := Vector2(room_size.x, room_size.z) / 2.0
	var room_screen := (room_size.x + room_size.z) / 2.0 * 0.7072
	var toward_camera := Vector3(1, 0, 1).normalized()
	var across := Vector3(1, 0, -1).normalized()
	var standing: Array[Building] = []
	for node in island.buildings.get_children():
		var o := node as Building
		if o == null or o == b or _ghosts.has(o):
			continue
		var d := o.global_position - c
		var reach := maxf(o.size.x, o.size.z) / 2.0
		var overlaps := absf(d.x) < half.x + reach and absf(d.z) < half.y + reach
		var ahead := d.dot(toward_camera)
		var in_front := ahead > 0.5 and ahead <= 14.0 \
			and absf(d.dot(across)) < room_screen + o.get_screen_half_width() + 0.5
		if overlaps or in_front:
			o.set_ghost(0.0)
			_ghosts.append(o)
		else:
			standing.append(o)
	island.hide_street_in(Rect2(c.x - room_size.x / 2.0 - 0.3, c.z - room_size.z / 2.0 - 0.3,
			room_size.x + 0.6, room_size.z + 0.6))
	spy.visible = false
	ColorFX.set_force_grey(true)
	var hide_standing := func() -> void:
		for o in standing:
			o.visible = false
	await _town_snapshot.capture(camera, hide_standing, GREYOUT_ALPHA)
	ColorFX.set_force_grey(false)
	for o in standing:
		o.visible = true
	spy.visible = true
	island.set_town_visible(false)
	island.world_env.environment.background_mode = Environment.BG_CANVAS
	island.world_env.environment.background_canvas_max_layer = TownSnapshot.LAYER


func _restore_town() -> void:
	_town_snapshot.clear()
	island.set_town_visible(true)
	island.show_street()
	island.crowd.visible = true
	for node in island.buildings.get_children():
		if node is Building:
			(node as Building).set_solid(true)


func _get_room_map() -> RID:
	if not _room_map.is_valid():
		var world_map := island.get_world_3d().navigation_map
		_room_map = NavigationServer3D.map_create()
		NavigationServer3D.map_set_cell_size(_room_map, NavigationServer3D.map_get_cell_size(world_map))
		NavigationServer3D.map_set_cell_height(_room_map, NavigationServer3D.map_get_cell_height(world_map))
		NavigationServer3D.map_set_active(_room_map, true)
	return _room_map


func _exit_tree() -> void:
	if _room_map.is_valid():
		NavigationServer3D.free_rid(_room_map)


# --- debug: jump into a room -----------------------------------------------
# Debug builds only, solo only, from the title, the town or a room:
#   Ctrl+1..4  go straight into room 1..4 (the island's enterable buildings, in
#              order), with the spy, magnifier, clues and exit all working
#   Alt+0..5   set the level (0 opening, 1-4 cases, 5 finale): that case's clues
#              and the colors the earlier cases brought back
# Handled here, so ColorFX's own debug keys (1-4, 0) do not fire as well.

func _debug_key(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or Net.in_match:
		return false
	if key.keycode == KEY_F9:
		_debug_phase4_hotel()
		return true
	var n := key.keycode - KEY_0
	if n < 0 or n > 9:
		return false
	if key.ctrl_pressed and n >= 1:
		var rooms := _debug_rooms()
		if n <= rooms.size():
			_debug_enter(rooms[n - 1])
		return true
	if key.alt_pressed and n <= GameState.FINALE:
		_debug_set_level(n, n == 4)   # level 4 starts after the survey
		return true
	if key.alt_pressed and n == 9:
		_debug_set_level(4)   # level 4 with the survey
		return true
	return false


func _debug_rooms() -> Array[Building]:
	var out: Array[Building] = []
	for node in island.buildings.get_children():
		var b := node as Building
		if b and b.interior_scene:
			out.append(b)
	return out


func _debug_enter(b: Building) -> void:
	if not (state in [State.TITLE, State.PLAY, State.INSIDE]):
		return
	if state == State.TITLE:
		story.hide_all()
		hud.visible = true
		hud.set_hint(_controls_hint(HINT_FULL))
		_calm = false
		_debug_set_level(_debug_level, _debug_skip)
	if _interior:
		_set_state(State.TRANSITION)
		await _exit_interior()
	spy.teleport(b.get_door_point())
	rig.set_target(null)
	await _enter(b)
	hud.say("Debug: %s, level %d.  Ctrl+1-%d: room   Alt+0-5: level" % [
		b.display_name, GameState.phase, _debug_rooms().size()], 6.0)


## F9, from anywhere (title, town, a room): level 4 after the survey, and
## straight into the hotel, where the paper pieces are.
func _debug_phase4_hotel() -> void:
	if not (state in [State.TITLE, State.PLAY, State.INSIDE]):
		return
	var b := island.get_building("hotel")
	if b == null:
		return
	_debug_level = 4
	_debug_skip = true
	if state != State.TITLE:
		_debug_set_level(4, true)
	await _debug_enter(b)
	_debug_skip = false


func _debug_set_level(n: int, skip_survey := false) -> void:
	_debug_level = n
	GameState.start_phase(n)
	if n == 0:
		ColorFX.set_all(true)
	else:
		for p in GameState.PHASE_COLORS:
			ColorFX.set_restored(GameState.PHASE_COLORS[p]["group"], p < n, 0.0)
	_has_phone = n > 0
	hud.set_magnifier_available(n > 0)
	hud.set_lead("")
	_refresh_hud()
	if state != State.TITLE:
		hud.say("Debug: level %d" % n, 3.0)
		if GameState.current_case().has("survey") and not skip_survey:
			_survey_start()
	if skip_survey and GameState.current_case().has("survey"):
		# The survey counts as done: the hotel is the lead, its door is open.
		GameState.survey_done = true
		hud.set_survey(0, 0, 0)
		island.show_lead(GameState.lead_building())
		hud.say("Debug: level 4, survey skipped. Go to the hotel (Ctrl+N: room).", 6.0)


# --- story --------------------------------------------------------------

func _show_title() -> void:
	state = State.TITLE
	GameState.reset()
	Audio.stop_all_loops()
	Audio.stop_music(0.5)
	_show_explore_hint(false)
	_has_phone = false
	_decide_shown = false
	_refresh_inventory()
	ColorFX.set_all(true)
	island.set_alert(false)
	island.set_crowd_mode(Npc.Mode.CALM)
	_apply_barks(GameState.opening.get("barks", {}))
	_show_dropped_phone(false)
	hud.visible = false
	lens.visible = false
	fade.color.a = 0.0
	rig.set_target(null)
	rig.zoom_enabled = false
	rig.snap_to(TOWN_CENTER, 26.0)
	story.show_title(island.crowd)
	if Net.notice != "":
		hud.hide_message()
		story.caption(Net.notice)


## Start: the spy walks the marina on a calm evening, in full color. No lead,
## no magnifier yet. The alert goes off after a while, or after a short walk.
func _begin_walk() -> void:
	_set_state(State.CUTSCENE)
	hud.visible = true
	hud.set_alert(false)
	hud.set_lead("")
	_refresh_hud()
	hud.set_magnifier_available(false)
	hud.set_hint(_controls_hint(HINT_WALK))
	await _tween_camera(spy.global_position, rig.play_zoom, 1.6).finished
	_resume_play()
	hud.say(_controls_hint(GameState.opening.get("walk_line", "")), WALK_LINE_SECONDS)
	_calm_from = spy.global_position
	_calm_time = 0.0
	_calm = true


## The fake shark alert: every phone buzzes, the town panics and loses its
## colors, and someone drops a phone by the spy. Case 1 starts.
func _trigger_alert() -> void:
	var o := GameState.opening
	_set_state(State.CUTSCENE)
	_pending = {}
	spy.stop()
	island.marker.hide()
	island.set_alert(true)
	island.set_crowd_mode(Npc.Mode.PHONES)
	Audio.play_sfx("big_alert")
	story.show_alert_card(true, o.get("alert", {}))
	hud.hide_message()
	story.caption(o.get("panic_line", ""))
	# The camera pulls back over the town while the alert is read, so the color
	# closing in can be seen.
	_camera_wide(1.6)
	await _wait(OPENING_ALERT_SECONDS)
	story.show_alert_card(false)
	story.hide_caption()
	island.set_crowd_mode(Npc.Mode.PANIC)
	# The color closes in on the Town Hall, the source of the fake post, and is gone there last.
	Audio.play_sfx("transition")
	ColorFX.drain(_wave_origin("townhall"), 4.0)
	hud.set_alert(true)
	GameState.start_phase(1)
	Audio.set_music_for_phase(1, 3.5)
	_apply_barks(GameState.current_case().get("barks", {}))
	await _wait_wave()
	await _tween_camera(spy.global_position, rig.play_zoom, 1.4).finished
	await _drop_phone()
	island.show_lead(GameState.lead_building())
	# Solo: no lead text at the top in the first case; later cases show theirs.
	hud.set_lead(GameState.lead_text() if Net.in_match else "")
	_refresh_hud()
	hud.set_magnifier_available(true)
	hud.set_hint(_controls_hint(HINT_MATCH if Net.in_match else HINT_NO_PHONE))
	_intro_pending = true
	_resume_play()
	_show_explore_hint(true)


## A panicked passer-by runs past the spy and drops their phone nearby.
func _drop_phone() -> void:
	var prop := island.get_node_or_null("Clues/DroppedPhone") as Node3D
	if prop == null:
		return
	var map := spy.get_navigation_map()
	var at := spy.global_position
	for dir in [Vector3(-1, 0, 0.4), Vector3(1, 0, 0.4), Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(0, 0, -1)]:
		var want: Vector3 = spy.global_position + (dir as Vector3).normalized() * 2.6
		var p := NavigationServer3D.map_get_closest_point(map, want)
		if p.distance_to(want) < 0.3:
			at = p
			break
	var runner: Npc
	for n in island.crowd.get_children():
		var npc := n as Npc
		if npc and not npc.films and not npc.away and (runner == null
				or npc.global_position.distance_to(at) < runner.global_position.distance_to(at)):
			runner = npc
	if runner:
		var d := runner.global_position.distance_to(at)
		runner.surge(at, d / runner.panic_speed + 1.0)
		await _wait(clampf(d / runner.panic_speed - 0.2, 0.3, 2.5))
	_show_dropped_phone(true, at)
	var tw := create_tween()
	tw.tween_property(prop, "global_position", at, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await tw.finished


## The spy picks up the dropped phone: from now on it is in the inventory.
func _take_phone() -> void:
	_has_phone = true
	_refresh_inventory()


## The clue counter, the board button and the inventory.
func _refresh_hud() -> void:
	hud.refresh()
	_refresh_inventory()


## Solo: the inventory holds the phone (once picked up) and every clue of
## this case found out in town. Clues found inside the phone stay there.
func _refresh_inventory() -> void:
	if Net.in_match:
		return
	var items := []
	if _has_phone:
		items.append({"id": "phone", "title": "Phone", "kind": "phone"})
	var phone_spot := island.get_node_or_null("Clues/Spot_phone")
	# The counter at the top: objects out in town, each one counts once (the
	# phone too, however much is inside it).
	var found := 0
	var total := 0
	for node in get_tree().get_nodes_in_group("hidden_spots"):
		var spot := node as HiddenSpot
		if spot == null or spot.phase != GameState.phase or spot.scrap_id.begins_with("ask_"):
			continue
		total += 1
		if not GameState.is_collected(spot.scrap_id):
			continue
		found += 1
		if spot == phone_spot:
			continue
		var s := GameState.scrap(spot.scrap_id)
		if s.has("npc_lines") or s.get("piece", false):
			continue
		items.append({"id": spot.scrap_id, "title": s.get("title", ""), "kind": s.get("kind", "")})
	hud.set_inventory(items, found, total)
	# Every object of a Like/Report case found: the feed asks what to do.
	phone.decide_ready = GameState.current_case().has("decide") and total > 0 and found >= total
	if not items.is_empty():
		hud.set_hint(_controls_hint(HINT_FULL))


## A click on an inventory slot: the phone opens on its case file, a clue
## opens on its page.
func _on_inventory_item(id: String) -> void:
	if not _can_act():
		return
	_open_phone("" if id == "phone" else id)


## The dropped phone and its spot, hidden until the panic.
func _show_dropped_phone(on: bool, at := Vector3.ZERO) -> void:
	var prop := island.get_node_or_null("Clues/DroppedPhone") as Node3D
	var spot := island.get_node_or_null("Clues/Spot_phone") as Node3D
	if prop == null or spot == null:
		return
	prop.visible = on
	spot.visible = on
	if on:
		prop.global_position = at + Vector3.UP * 1.3
		spot.global_position = at + Vector3.UP * 0.1


## Gives each passer-by their lines for this part of the story, by node name.
func _apply_barks(lines: Dictionary) -> void:
	for n in island.crowd.get_children():
		if n is Npc and lines.has(n.name):
			(n as Npc).set_barks(lines[n.name])


## Shows the new lead: the marker, the lead text, and a quick look at the building.
func _present_lead() -> void:
	var id := GameState.lead_building()
	island.show_lead(id)
	hud.set_lead(GameState.lead_text())
	_refresh_hud()
	var c := GameState.current_case()
	hud.hide_message()   # a line left from the last case would sit under the caption
	if not c.is_empty():
		story.caption("Case %d: %s.  %s" % [GameState.phase, c.get("case", ""), c.get("question", "")])
	else:
		story.caption(GameState.lead_text())
	var b := island.get_building(id)
	# While the lead is still to be found out (the survey, a witness), the camera
	# does not give the house away.
	if b and not GameState.lead_pending():
		await _tween_camera(b.get_focus_point(), 22.0, 1.4).finished
		await _wait(1.8)
	else:
		await _wait(2.4)
	story.hide_caption()
	await _tween_camera(spy.global_position, rig.play_zoom, 1.0).finished


func _resume_play() -> void:
	rig.set_target(spy)
	rig.zoom_enabled = true
	_set_state(State.PLAY)


func _finale(b: Building) -> void:
	_set_state(State.CUTSCENE)
	Audio.play_sfx("door")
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
	# The door leads straight into the ending video: all four colours are already back since
	# case 4, so there is no front page and no colour wave any more.
	await _play_ending_video()
	island.set_crowd_mode(Npc.Mode.CALM)
	# The camera pulls back over the whole town for the final card.
	var back := _tween_camera(TOWN_CENTER, WIDE_ZOOM, 2.5)
	back.tween_method(b.set_cutaway, 0.0, 1.0, 0.8)
	for o in _ghosts:
		back.tween_method(o.set_ghost, 0.0, 1.0, 0.8)
	await back.finished
	_ghosts.clear()
	var skills := []
	for p in range(1, GameState.LAST_CASE + 1):
		var info := GameState.phase_color(p)
		var c: Dictionary = GameState.cases[p]
		skills.append({"name": info["name"], "color": info["color"], "light_text": info["light_text"],
			"skill": c.get("skill", ""), "habit": c.get("habit", "")})
	Audio.play_sfx("final_result")
	story.show_skills(skills)


## The ending video (content/video/ending.ogv) plays full screen: the town's music and loops stop
## so only the video's sound is heard, then the music comes back. Esc or a click skips it after
## 3 seconds (see EndingVideo).
func _play_ending_video() -> void:
	Audio.stop_music(0.8)
	Audio.stop_all_loops()
	var video := EndingVideo.new()
	$UI.add_child(video)
	video.open()
	await video.finished
	video.queue_free()
	Audio.set_music_for_phase(GameState.phase, 1.5)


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
	Audio.stop_all_loops()
	Audio.set_music_for_phase(phases[0], 2.0)
	_apply_barks(GameState.current_case().get("barks", {}))
	var is_spy := Net.is_spy()
	story.show_role_banner(is_spy)
	if is_spy:
		_tween_camera(spy.global_position, rig.play_zoom, 2.4)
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
	_refresh_hud()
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
	Audio.play_sfx("transition")
	ColorFX.set_restored(info["group"], true, 1.5)
	GameState.start_phase(next)
	Audio.set_music_for_phase(next, 2.0)
	board.clear_bots()
	hud.pulse_board(false)
	island.show_lead(GameState.lead_building())
	hud.set_lead(GameState.lead_text())
	_refresh_hud()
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
	Audio.play_sfx("closed_door")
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
	Audio.play_sfx("final_result")
	story.show_match_end(spy_won, Net.is_spy(), verdicts, stats, Net.is_host)


func _restart() -> void:
	GameState.reset()
	get_tree().reload_current_scene()


# --- helpers ------------------------------------------------------------

## Brings the camera to the wide shot over the whole town, so a color wave can be seen
## spreading (or closing in). Smooth, and a no-op when the camera is already there.
func _camera_wide(duration := 1.4) -> void:
	var there := rig.global_position.distance_to(TOWN_CENTER) < 0.5 \
			and absf(rig.zoom - WIDE_ZOOM) < 0.5 and not rig.is_following()
	if there:
		return
	await _tween_camera(TOWN_CENTER, WIDE_ZOOM, duration).finished


## Waits for a running color wave to reach the end.
func _wait_wave() -> void:
	if ColorFX.is_waving():
		await ColorFX.wave_finished


## The middle of a building (where a color wave starts), or the town centre.
func _wave_origin(building_id: String) -> Vector3:
	var b := island.get_building(building_id)
	if b == null:
		return TOWN_CENTER
	return b.global_position + Vector3(0.0, b.size.y * 0.5, 0.0)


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
