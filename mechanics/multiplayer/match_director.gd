class_name MatchDirector
extends Node
## Multiplayer match, The Spy vs. Minister Vex. Dormant in Solo (Net.in_match
## is false). The host owns Panic, Spin, cooldowns and the result whatever role
## it plays; both players see the effects. The Spy plays the normal game
## (main.gd calls the spy_* hooks below). Minister Vex's camera, clicks and
## abilities are handled here.

enum Ability { FAKE, JAM, CURFEW, BOTS }

const ABILITIES := [
	{"name": "Fake Drop", "cost": 35.0, "cooldown": 10.0},
	{"name": "Signal Jam", "cost": 30.0, "cooldown": 12.0},
	{"name": "Curfew / Surge", "cost": 40.0, "cooldown": 14.0},
	{"name": "Bot Flood", "cost": 25.0, "cooldown": 12.0},
]
const PANIC_START := 20.0
const PANIC_RATE := 0.35
const PANIC_CHANGE := {
	"collect": -3.0, "link_bad": 6.0, "link_fake": 10.0, "flag_ok": -10.0, "flag_bad": 5.0,
	"jam_clear": -6.0, "solve": -25.0, "fake_kept": 10.0, "bots": 4.0,
}
const SPIN_START := 50.0
const SPIN_MAX := 100.0
const SPIN_RATE := 8.0
const STUN_TIME := 6.0
const PING_TIME := 3.0
const MAG_PING_EVERY := 2.5
const MAX_FAKES := 2
const JAM_RADIUS := 7.0
const JAM_TIME := 12.0
## Lens size while jammed, as a fraction of the normal lens.
const JAM_LENS := 0.55
const CURFEW_TIME := 8.0
const SURGE_TIME := 4.0
const SURGE_RADIUS := 4.0
const SURGE_SLOW := 0.6
const SURGE_REACH := 18.0
const PAN_SPEED := 24.0
const PAN_LIMIT := 32.0
const DECOYS_PATH := "res://content/multiplayer/vex_decoys.json"
const PING_REASONS := {
	"magnifier": "is searching with the magnifier",
	"pickup": "picked up a clue",
	"door": "used a door",
}

var running := false
var panic := PANIC_START
var spin := SPIN_START
var stun := 0.0
var cooldowns := [0.0, 0.0, 0.0, 0.0]
## Vex: the last Signal Ping, {pos, where, reason} (also read by the dev bot).
var last_ping := {}

# Host only.
var _time := 0.0
var _peak := PANIC_START
var _fakes_caught := 0
var _solved: Array = []
var _tick := 0.0
var _next_id := 1
var _decoys := {}
var _decoy_turn := {}

## Effects on this client: id -> {kind, where, pos, node, left, ...}.
var _effects := {}
## Where this player is looking: "" is the island, else a building id (its room).
var _where := ""
var _ui_t := 0.0
var _anim_t := 0.0

# Spy.
var _mag_on := false
var _mag_ping := 0.0
var _jammed := false
var _slow := 0.0
var _base_speed := 4.5

# Vex.
var _armed := -1
var _spy_where := ""
var _peek: Interior
var _island_view := {}
var _ping_left := 0.0
var _ping_ring: Node3D
var _drag := false

@onready var main: Main = get_parent()


func _ready() -> void:
	set_process(false)
	set_process_unhandled_input(false)


## Main (multiplayer only): hook up to the room and to the board and HUDs.
func setup() -> void:
	_decoys = _load_json(DECOYS_PATH)
	Net.ticked.connect(_on_tick)
	Net.spy_pinged.connect(_on_ping)
	Net.spy_moved.connect(_on_spy_moved)
	Net.spy_event.connect(_on_spy_event)
	Net.vex_cast.connect(_on_cast_request)
	Net.applied.connect(_on_applied)
	Net.match_over.connect(_on_match_over)
	Net.unstable.connect(_on_unstable)
	main.board.link_tried.connect(_on_link_tried)
	main.board.fake_flagged.connect(_on_fake_flagged)
	main.vex_hud.ability_pressed.connect(_arm)
	main.vex_hud.peek_pressed.connect(_toggle_peek)
	_base_speed = main.spy.speed


## Main: the role banner is done, play.
func begin() -> void:
	running = true
	set_process(true)
	set_process_unhandled_input(Net.is_vex())
	if Net.is_vex():
		_start_vex()
	_refresh_ui()
	if Net.dev_flag("--mp-bot"):
		add_child(preload("res://mechanics/multiplayer/dev_bot.gd").new())


func _process(delta: float) -> void:
	if not running:
		return
	_anim_t += delta
	panic = minf(100.0, panic + PANIC_RATE * delta)
	if stun > 0.0:
		stun = maxf(0.0, stun - delta)
	else:
		spin = minf(SPIN_MAX, spin + SPIN_RATE * delta)
	for i in cooldowns.size():
		cooldowns[i] = maxf(0.0, cooldowns[i] - delta)
	if Net.is_host:
		_time += delta
		_peak = maxf(_peak, panic)
		_tick -= delta
		if _tick <= 0.0:
			_send_tick()
		if panic >= 100.0:
			_finish("vex")
	_step_effects(delta)
	if Net.is_spy():
		_spy_step(delta)
	else:
		_vex_step(delta)
	_ui_t -= delta
	if _ui_t <= 0.0:
		_ui_t = 0.1
		_refresh_ui()


# --- Spy hooks (called by main.gd) --------------------------------------

## The magnifier went on or off. While on, it pings every 2.5 s.
func spy_magnifier(on: bool) -> void:
	_mag_on = on and running


func spy_collected(spot: HiddenSpot) -> void:
	if not running:
		return
	_ping("pickup")
	Net.send_spy_event("collect", {"id": spot.scrap_id, "fake": GameState.is_fake(spot.scrap_id)})


## The spy is at a building's door (going in or coming out).
func spy_door(b: Building) -> void:
	if running:
		Net.send_ping({"pos": b.get_door_point(), "where": "", "reason": "door"})


## The spy is now in this building ("" = outdoors).
func spy_moved(where: String) -> void:
	_where = where
	Net.send_spy_where(where)
	_update_visibility()


## The spy closed case p. The next case is already set up locally.
func spy_solved(p: int, next: int, fakes_kept: int) -> void:
	Net.send_spy_event("solve", {"phase": p, "next": next, "kept": fakes_kept})
	_clear_fakes()


func spy_finale() -> void:
	Net.send_spy_event("finale", {})


func smash_jammer(id: int) -> void:
	if _effects.has(id):
		Net.send_spy_event("jam_clear", {"id": id})


## Seconds left on a curfew at this building's door (0: open).
func door_locked(building_id: String) -> float:
	for e in _effects.values():
		if e["kind"] == "curfew" and e["target"] == building_id:
			return e["left"]
	return 0.0


## The magnifier's size while jammed (1 in Solo).
func lens_scale() -> float:
	return JAM_LENS if _jammed else 1.0


func _ping(reason: String) -> void:
	if running and Net.is_spy():
		Net.send_ping({"pos": main.spy.global_position, "where": _where, "reason": reason})


func _spy_step(delta: float) -> void:
	_mag_ping = maxf(0.0, _mag_ping - delta)
	if _mag_on and _mag_ping <= 0.0:
		_ping("magnifier")
		_mag_ping = MAG_PING_EVERY
	var at: Vector3 = main.spy.global_position
	var jammed := false
	for e in _effects.values():
		if e["where"] != _where:
			continue
		if e["kind"] == "jam" and _flat(e["pos"], at) < JAM_RADIUS:
			jammed = true
		elif e["kind"] == "surge" and _slow <= 0.0 and _flat(e["pos"], at) < SURGE_RADIUS:
			_slow = SURGE_TIME
			main.hud.say("Caught in a panicking crowd! You slow down.", 3.0)
	if jammed != _jammed:
		_jammed = jammed
		if jammed:
			main.hud.say("Signal jammed! Click the jammer to smash it, or search elsewhere.", 4.0)
	main.lens.material.set_shader_parameter("jam", 1.0 if _jammed else 0.0)
	main.lens.material.set_shader_parameter("radius", Main.LENS_RADIUS * lens_scale())
	_slow = maxf(0.0, _slow - delta)
	main.spy.speed = _base_speed * (SURGE_SLOW if _slow > 0.0 else 1.0)


func _on_link_tried(result: String, scrap_id: String) -> void:
	if result == "wrong":
		Net.send_spy_event("link_bad", {})
	elif result == "fake":
		Net.send_spy_event("link_fake", {"id": scrap_id})


func _on_fake_flagged(scrap_id: String, correct: bool) -> void:
	Net.send_spy_event("flag_ok" if correct else "flag_bad", {"id": scrap_id})


# --- host: rules --------------------------------------------------------

func _on_spy_event(type: String, data: Dictionary) -> void:
	if not running:
		return
	match type:
		"collect":
			_add_panic(PANIC_CHANGE["collect"])
			if data.get("fake", false):
				Net.broadcast_apply("fake_taken", {"id": _fake_effect(data.get("id", ""))})
		"link_bad":
			_add_panic(PANIC_CHANGE["link_bad"])
		"link_fake":
			_add_panic(PANIC_CHANGE["link_fake"])
			Net.broadcast_apply("fake_gone", {"id": _fake_effect(data.get("id", "")), "caught": false})
		"flag_ok":
			stun = STUN_TIME
			_fakes_caught += 1
			_add_panic(PANIC_CHANGE["flag_ok"])
			Net.broadcast_apply("fake_gone", {"id": _fake_effect(data.get("id", "")), "caught": true})
		"flag_bad":
			_add_panic(PANIC_CHANGE["flag_bad"])
		"jam_clear":
			var id: int = data.get("id", -1)
			if _effects.has(id) and _effects[id]["kind"] == "jam":
				_add_panic(PANIC_CHANGE["jam_clear"])
				Net.broadcast_apply("jam_gone", {"id": id})
		"solve":
			var p: int = data.get("phase", 0)
			if p in _solved:
				return
			_solved.append(p)
			_add_panic(PANIC_CHANGE["solve"] + PANIC_CHANGE["fake_kept"] * int(data.get("kept", 0)))
			Net.broadcast_apply("phase", {"solved": p, "next": data.get("next", GameState.FINALE),
				"kept": data.get("kept", 0)})
		"finale":
			_finish("spy")


func _on_cast_request(data: Dictionary) -> void:
	var i: int = data.get("ability", -1)
	if not running or i < 0 or i >= ABILITIES.size():
		return
	var a: Dictionary = ABILITIES[i]
	if cooldowns[i] > 0.0 or spin < a["cost"]:
		return
	if i == Ability.FAKE and (_count("fake") >= MAX_FAKES or GameState.phase > GameState.LAST_CASE):
		return
	spin -= a["cost"]
	cooldowns[i] = a["cooldown"]
	var cast := data.duplicate()
	cast["id"] = _next_id
	_next_id += 1
	if i == Ability.FAKE:
		cast["phase"] = GameState.phase
		cast["scrap"] = _pick_decoy(GameState.phase, cast["id"])
	elif i == Ability.BOTS:
		cast["lines"] = _pick_bots(3)
	Net.broadcast_apply("cast", cast)
	if i == Ability.BOTS:
		_add_panic(PANIC_CHANGE["bots"])
	else:
		_send_tick()


func _add_panic(amount: float) -> void:
	panic = clampf(panic + amount, 0.0, 100.0)
	_peak = maxf(_peak, panic)
	_send_tick()
	if panic >= 100.0:
		_finish("vex")


func _send_tick() -> void:
	_tick = 0.5
	Net.broadcast_tick({"panic": panic, "spin": spin, "stun": stun, "cd": cooldowns})


func _finish(winner: String) -> void:
	if not running:
		return
	running = false
	Net.broadcast_over(winner, {"time": _time, "peak": _peak, "fakes": _fakes_caught,
		"solved": _solved, "panic": panic})


func _pick_decoy(p: int, id: int) -> Dictionary:
	var list: Array = _decoys.get("fakes", {}).get(str(p), [])
	if list.is_empty():
		return {"id": "fake_%d" % id, "title": "Anonymous post", "detail": "No name, no date",
			"tell": "Nothing in it can be checked. Minister Vex planted it."}
	var turn: int = _decoy_turn.get(p, randi() % list.size())
	_decoy_turn[p] = turn + 1
	var s: Dictionary = list[turn % list.size()].duplicate()
	s["id"] = "fake_%d" % id
	return s


func _pick_bots(n: int) -> Array:
	var lines: Array = _decoys.get("bots", ["Share this now!!"]).duplicate()
	lines.shuffle()
	return lines.slice(0, n)


func _fake_effect(scrap_id: String) -> int:
	return int(scrap_id.trim_prefix("fake_")) if scrap_id.begins_with("fake_") else -1


func _count(kind: String) -> int:
	var n := 0
	for e in _effects.values():
		if e["kind"] == kind:
			n += 1
	return n


# --- both: state and effects ---------------------------------------------

func _on_tick(data: Dictionary) -> void:
	panic = data.get("panic", panic)
	spin = data.get("spin", spin)
	stun = data.get("stun", stun)
	var cd: Array = data.get("cd", cooldowns)
	for i in mini(cd.size(), cooldowns.size()):
		cooldowns[i] = cd[i]


func _on_applied(kind: String, data: Dictionary) -> void:
	var id: int = data.get("id", -1)
	match kind:
		"cast":
			_spawn(data)
		"fake_taken":
			if Net.is_vex() and _effects.has(id):
				var label: Label3D = _effects[id]["label"]
				if label:
					label.text = "TAKEN"
				main.vex_hud.say("The spy picked up your fake. Will they fall for it?")
		"fake_gone":
			_remove_effect(id)
			if Net.is_vex():
				if data.get("caught", false):
					main.vex_hud.say("Your fake was exposed! Spin frozen for %d s." % STUN_TIME)
				else:
					main.vex_hud.say("The spy linked your fake: +10% Panic!")
			elif data.get("caught", false):
				main.hud.say("Fake exposed! Panic -10%, and Vex's Spin is frozen.")
			else:
				main.hud.say("That was a fake planted by Vex. Panic +10%.")
		"jam_gone":
			_remove_effect(id)
			if Net.is_vex():
				main.vex_hud.say("The spy smashed your jammer.")
			else:
				main.hud.say("Jammer smashed! Panic -6%.")
		"phase":
			_on_phase(data)


func _on_phase(data: Dictionary) -> void:
	var solved: int = data.get("solved", 0)
	var next: int = data.get("next", GameState.FINALE)
	_clear_fakes()
	var info := GameState.phase_color(solved)
	if Net.is_vex():
		ColorFX.set_restored(info["group"], true, 1.5)
		GameState.start_phase(next)
		main.island.show_lead(GameState.lead_building())
		var kept: int = data.get("kept", 0)
		var text := "The spy closed a case. %s returns to Grey Town." % info["name"]
		if kept > 0:
			text += "  Your fakes made it into the report: +%d%%!" % (kept * int(PANIC_CHANGE["fake_kept"]))
		main.vex_hud.say(text, 5.0)


func _spawn(data: Dictionary) -> void:
	var i: int = data.get("ability", -1)
	var id: int = data.get("id", -1)
	var pos: Vector3 = data.get("pos", Vector3.ZERO)
	var where: String = data.get("where", "")
	var e := {"kind": "", "where": where, "pos": pos, "left": INF, "node": null, "label": null, "target": ""}
	match i:
		Ability.FAKE:
			e["kind"] = "fake"
			if Net.is_spy():
				if data.get("phase", 0) != GameState.phase:
					return
				var s: Dictionary = data.get("scrap", {})
				GameState.add_runtime_scrap(s)
				var spot := HiddenSpot.new()
				spot.scrap_id = s.get("id", "")
				spot.phase = GameState.phase
				main.island.add_child(spot)
				spot.global_position = pos + Vector3.UP * 0.3
				e["node"] = spot
			else:
				e["node"] = _fake_marker(pos)
				e["label"] = e["node"].get_meta("label")
				main.vex_hud.say("Fake planted. It glows in the spy's magnifier like a real clue.")
		Ability.JAM:
			e["kind"] = "jam"
			e["left"] = JAM_TIME
			e["node"] = _jammer(id, pos)
			if Net.is_vex():
				main.vex_hud.say("Jammer dropped: the spy's magnifier fails near it for %d s." % JAM_TIME)
		Ability.CURFEW:
			var target: String = data.get("target", "")
			var b := main.island.get_building(target)
			if b:
				e["kind"] = "curfew"
				e["target"] = target
				e["where"] = ""
				e["left"] = CURFEW_TIME
				e["pos"] = b.get_door_point()
				e["node"] = _curfew(b.get_door_point())
				e["label"] = e["node"].get_meta("label")
				if Net.is_spy():
					main.hud.say("Curfew! %s is locked for %d seconds." % [b.display_name, CURFEW_TIME], 4.0)
				else:
					main.vex_hud.say("Curfew on %s for %d s." % [b.display_name, CURFEW_TIME])
			else:
				e["kind"] = "surge"
				e["left"] = SURGE_TIME
				e["node"] = _ring_node(pos, SURGE_RADIUS, Color("E2A93B"))
				if where == "":
					for n in main.island.crowd.get_children():
						var npc := n as Npc
						if npc and _flat(npc.global_position, pos) < SURGE_REACH:
							npc.surge(pos, SURGE_TIME)
				if Net.is_vex():
					main.vex_hud.say("Crowd surge! The spy slows down near it.")
		Ability.BOTS:
			if Net.is_spy():
				main.board.add_bots(data.get("lines", []))
				main.hud.pulse_board(true)
				main.hud.say("Bot flood! Spam is piling onto your evidence board.", 4.0)
			else:
				main.vex_hud.say("Bot flood sent: +4% Panic, and spam on the spy's board.")
			return
		_:
			return
	_effects[id] = e
	_update_visibility()


func _step_effects(delta: float) -> void:
	for id in _effects.keys():
		var e: Dictionary = _effects[id]
		e["left"] -= delta
		var node: Node3D = e["node"]
		if e["kind"] == "curfew" and e["label"]:
			(e["label"] as Label3D).text = "CURFEW  %d" % ceili(e["left"])
		elif e["kind"] == "jam" and node:
			var disc: Node3D = node.get_meta("disc")
			disc.scale = Vector3.ONE * (0.92 + 0.08 * sin(_anim_t * 4.0))
		if e["left"] <= 0.0:
			_remove_effect(id)


func _remove_effect(id: int) -> void:
	if not _effects.has(id):
		return
	var e: Dictionary = _effects[id]
	_effects.erase(id)
	if is_instance_valid(e["node"]):
		e["node"].queue_free()
	if e["kind"] == "fake" and Net.is_spy():
		GameState.remove_runtime_scrap("fake_%d" % id)


func _clear_fakes() -> void:
	for id in _effects.keys():
		if _effects[id]["kind"] == "fake":
			_remove_effect(id)


func _clear_effects() -> void:
	for id in _effects.keys():
		_remove_effect(id)


## Effects show only where they were placed (the island or one room).
func _update_visibility() -> void:
	for e in _effects.values():
		if is_instance_valid(e["node"]):
			e["node"].visible = e["where"] == _where
	if _ping_ring:
		_ping_ring.visible = last_ping.get("where", "") == _where


func _on_match_over(winner: String, stats: Dictionary) -> void:
	running = false
	set_process(false)
	set_process_unhandled_input(false)
	_clear_effects()
	main.spy.speed = _base_speed
	main.lens.material.set_shader_parameter("jam", 0.0)
	main.lens.material.set_shader_parameter("radius", Main.LENS_RADIUS)
	if _peek:
		_end_peek()
	if _ping_ring:
		_ping_ring.queue_free()
		_ping_ring = null
	main.spy.visible = true
	main.show_match_end(winner == "spy", stats)
	if Net.is_host and Net.dev_flag("--mp-autorematch"):
		get_tree().create_timer(6.0).timeout.connect(Net.rematch.bind(true))


func _on_unstable(on: bool) -> void:
	var text := "Connection unstable. Reconnecting..." if on else "Connection back."
	if Net.is_vex():
		main.vex_hud.say(text)
	else:
		main.hud.say(text)


func _refresh_ui() -> void:
	if Net.is_spy():
		main.hud.set_panic(panic)
		return
	var names := []
	var costs := []
	for a in ABILITIES:
		names.append(a["name"])
		costs.append(a["cost"])
	main.vex_hud.set_meters(panic, spin, stun)
	main.vex_hud.set_slots(names, costs, cooldowns, spin, _armed)
	main.vex_hud.set_case(_case_text())
	main.vex_hud.set_spy_where(_building_name(_spy_where), _peek != null)


func _case_text() -> String:
	if GameState.phase == GameState.FINALE:
		return "The spy is taking the evidence to The Daily Tide!"
	var phases: Array = Net.setup.get("phases", [])
	return "Spy's case %d of %d:  %s" % [phases.find(GameState.phase) + 1, phases.size(),
		GameState.current_case().get("case", "")]


# --- Vex: camera, clicks, abilities --------------------------------------

func _start_vex() -> void:
	main.spy.visible = false
	main.rig.set_target(null)
	main.rig.zoom_enabled = true
	main.island.show_lead(GameState.lead_building())
	main.vex_hud.say("Press 1-4 to pick an ability, then click where to use it.", 5.0)


func _vex_step(delta: float) -> void:
	if _ping_left > 0.0:
		_ping_left -= delta
		if _ping_ring:
			var k := 1.0 - _ping_left / PING_TIME
			_ping_ring.scale = Vector3.ONE * (0.6 + 1.6 * fmod(k * 3.0, 1.0))
		if _ping_left <= 0.0 and _ping_ring:
			_ping_ring.queue_free()
			_ping_ring = null
	main.spy.visible = _ping_left > 0.0 and last_ping.get("where", "") == _where
	if main.state != Main.State.VEX:
		return
	var move := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move.y += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move.y -= 1.0
	if move != Vector2.ZERO:
		var right := _ground_dir(main.camera.global_basis.x)
		var fwd := _ground_dir(-main.camera.global_basis.z)
		_move_rig((right * move.x + fwd * move.y).normalized() * PAN_SPEED * main.rig.zoom / 20.0 * delta)


func _unhandled_input(event: InputEvent) -> void:
	if not running or main.state != Main.State.VEX:
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		match key.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4:
				_arm(key.keycode - KEY_1)
			KEY_ESCAPE:
				_armed = -1
			KEY_TAB:
				_toggle_peek()
			_:
				return
		get_viewport().set_input_as_handled()
		return
	var mb := event as InputEventMouseButton
	if mb:
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if _armed >= 0:
				_cast_click(mb.position)
			else:
				_drag = true
		elif mb.pressed and mb.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_armed = -1
			_drag = true
		elif not mb.pressed and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_drag = false
		return
	var motion := event as InputEventMouseMotion
	if motion and _drag:
		# Drag the ground along with the pointer.
		var per_px: float = main.camera.size / main.get_viewport().get_visible_rect().size.y
		var right := _ground_dir(main.camera.global_basis.x)
		var fwd := _ground_dir(-main.camera.global_basis.z)
		_move_rig(-right * motion.relative.x * per_px + fwd * motion.relative.y * per_px / 0.577)


func _arm(index: int) -> void:
	if not running or not Net.is_vex():
		return
	if not _can_cast(index):
		return
	if index == Ability.BOTS:
		_send_cast(index, Vector3.ZERO, "", "")
		return
	_armed = -1 if _armed == index else index
	if _armed >= 0:
		main.vex_hud.say(["Click walkable ground to plant a fake clue.",
			"Click where to drop the jammer.",
			"Click a building the spy can enter to lock it, or the ground for a crowd surge.",
			""][index])
	_refresh_ui()


func _can_cast(i: int) -> bool:
	var a: Dictionary = ABILITIES[i]
	if cooldowns[i] > 0.0:
		main.vex_hud.say("%s is recharging (%d s)." % [a["name"], ceili(cooldowns[i])])
		return false
	if spin < a["cost"]:
		main.vex_hud.say("Not enough Spin for %s (%d needed)." % [a["name"], a["cost"]])
		return false
	if i == Ability.FAKE and _count("fake") >= MAX_FAKES:
		main.vex_hud.say("Two fakes are already out there.")
		return false
	if i == Ability.FAKE and GameState.phase > GameState.LAST_CASE:
		main.vex_hud.say("The spy has the evidence. Fakes won't fool them now.")
		return false
	return true


func _cast_click(screen_pos: Vector2) -> void:
	var cam: Camera3D = main.camera
	var from := cam.project_ray_origin(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(screen_pos) * 500.0,
		Main.LAYER_GROUND | Main.LAYER_BUILDING)
	var hit := main.island.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var c: Object = hit["collider"]
	var point: Vector3 = hit["position"]
	if _armed == Ability.CURFEW and c.has_meta("building") and _where == "":
		var b: Building = c.get_meta("building")
		if b.enterable:
			_send_cast(_armed, b.get_door_point(), "", b.building_id)
		else:
			main.vex_hud.say("Nobody goes in there. Pick a building the spy can enter, or the ground.")
		return
	var snapped := NavigationServer3D.map_get_closest_point(main.spy.get_navigation_map(), point)
	if _flat(snapped, point) > 3.0:
		main.vex_hud.say("Pick a spot on walkable ground.")
		return
	_send_cast(_armed, snapped, _where, "")


## Also used by the dev bot.
func bot_cast(index: int, pos: Vector3, where: String, target: String) -> void:
	if _can_cast(index):
		_send_cast(index, pos, where, target)


func _send_cast(index: int, pos: Vector3, where: String, target: String) -> void:
	Net.send_cast({"ability": index, "pos": pos, "where": where, "target": target})
	_armed = -1
	_refresh_ui()


func _on_ping(data: Dictionary) -> void:
	if not running:
		return
	last_ping = data
	_ping_left = PING_TIME
	var pos: Vector3 = data.get("pos", Vector3.ZERO)
	main.spy.teleport(pos)
	if _ping_ring:
		_ping_ring.queue_free()
	_ping_ring = _ring_node(pos, 1.2, UIStyle.CORAL)
	_update_visibility()
	var where: String = data.get("where", "")
	var text := "SIGNAL PING: the spy %s" % PING_REASONS.get(data.get("reason", ""), "showed up")
	if where != "":
		text += " in %s" % _building_name(where)
	main.vex_hud.show_ping(text)


func _on_spy_moved(where: String) -> void:
	_spy_where = where
	if _peek and where != _where:
		_end_peek()
		main.vex_hud.say("The spy left the building.")
	_refresh_ui()


func _toggle_peek() -> void:
	if not running or not Net.is_vex():
		return
	if _peek:
		_end_peek()
		return
	var b := main.island.get_building(_spy_where)
	if b == null or b.interior_scene == null:
		main.vex_hud.say("The spy is outdoors. Wait for a Signal Ping.")
		return
	_island_view = {"pos": main.rig.global_position, "zoom": main.rig.zoom}
	_peek = b.interior_scene.instantiate() as Interior
	_peek.position = Main.INTERIOR_ORIGIN
	main.interiors.add_child(_peek)
	_where = _spy_where
	main.rig.snap_to(_peek.get_view_center(), _peek.get_camera_zoom() * 1.2)
	main.rig.zoom = _peek.get_camera_zoom()
	_update_visibility()
	_refresh_ui()


func _end_peek() -> void:
	if _peek:
		_peek.queue_free()
		_peek = null
	_where = ""
	if not _island_view.is_empty():
		main.rig.snap_to(_island_view["pos"], _island_view["zoom"])
	_update_visibility()
	_refresh_ui()


func _move_rig(offset: Vector3) -> void:
	var p: Vector3 = main.rig.global_position + offset
	if _peek == null:
		p.x = clampf(p.x, -PAN_LIMIT, PAN_LIMIT)
		p.z = clampf(p.z, -PAN_LIMIT, PAN_LIMIT)
	main.rig.global_position = p


# --- visuals ------------------------------------------------------------

func _fake_marker(pos: Vector3) -> Node3D:
	var root := _effect_root(pos)
	var pin := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.5, 0.6, 0.5)
	prism.material = _mat(UIStyle.CORAL)
	pin.mesh = prism
	pin.rotation_degrees.z = 180.0
	pin.position.y = 0.7
	root.add_child(pin)
	root.add_child(_ring_mesh(0.7, UIStyle.CORAL))
	var label := _label3d("FAKE", UIStyle.CORAL)
	label.position.y = 1.5
	root.add_child(label)
	root.set_meta("label", label)
	return root


func _jammer(id: int, pos: Vector3) -> Node3D:
	var root := _effect_root(pos)
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.18
	cyl.height = 1.8
	cyl.material = _mat(UIStyle.INK)
	pole.mesh = cyl
	pole.position.y = 0.9
	root.add_child(pole)
	var head := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.28
	ball.height = 0.56
	ball.material = _mat(Color("B48CD9"))
	head.mesh = ball
	head.position.y = 1.9
	root.add_child(head)
	var disc := Node3D.new()
	var fill := MeshInstance3D.new()
	var plate := CylinderMesh.new()
	plate.top_radius = JAM_RADIUS
	plate.bottom_radius = JAM_RADIUS
	plate.height = 0.02
	plate.radial_segments = 48
	plate.material = _mat(Color("B48CD9"), 0.16)
	fill.mesh = plate
	fill.position.y = 0.06
	disc.add_child(fill)
	disc.add_child(_ring_mesh(JAM_RADIUS, Color("B48CD9")))
	root.add_child(disc)
	root.set_meta("disc", disc)
	# Clickable, so the spy can walk up and smash it.
	var area := Area3D.new()
	area.collision_layer = Main.LAYER_INTERACT
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta("jammer", id)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.7
	capsule.height = 2.6
	shape.shape = capsule
	shape.position.y = 1.2
	area.add_child(shape)
	root.add_child(area)
	var label := _label3d("JAMMER", Color("B48CD9"))
	label.position.y = 2.6
	root.add_child(label)
	return root


func _curfew(door: Vector3) -> Node3D:
	var root := _effect_root(door)
	root.add_child(_ring_mesh(1.4, UIStyle.CORAL))
	var tape := MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(2.4, 0.18, 2.4)
	bar.material = _mat(UIStyle.CORAL, 0.55)
	tape.mesh = bar
	tape.position.y = 1.0
	root.add_child(tape)
	var label := _label3d("CURFEW", UIStyle.CORAL)
	label.position.y = 2.8
	root.add_child(label)
	root.set_meta("label", label)
	return root


func _ring_node(pos: Vector3, radius: float, color: Color) -> Node3D:
	var root := _effect_root(pos)
	root.add_child(_ring_mesh(radius, color))
	return root


func _effect_root(pos: Vector3) -> Node3D:
	var root := Node3D.new()
	main.island.add_child(root)
	root.global_position = pos
	return root


func _ring_mesh(radius: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = maxf(radius - 0.18, 0.05)
	torus.outer_radius = radius
	torus.rings = 64
	torus.ring_segments = 8
	torus.material = _mat(color, 0.9)
	mi.mesh = torus
	mi.scale.y = 0.2
	mi.position.y = 0.08
	return mi


func _label3d(text: String, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 48
	l.outline_size = 12
	l.pixel_size = 0.01
	l.modulate = color
	l.outline_modulate = UIStyle.INK
	return l


func _mat(color: Color, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


# --- helpers ------------------------------------------------------------

func _building_name(id: String) -> String:
	if id == "":
		return ""
	var b := main.island.get_building(id)
	return b.display_name if b else id


func _ground_dir(v: Vector3) -> Vector3:
	v.y = 0.0
	return v.normalized()


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _load_json(path: String) -> Dictionary:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Could not read %s" % path)
		return {}
	return data
