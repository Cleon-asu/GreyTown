extends Node
## Debug builds only ("-- --mp-bot"): plays this player's side of a multiplayer
## match by itself, so one person can test both roles with two game instances.
## As Vex it casts at the spy's last Signal Ping; as the Spy it walks to clues,
## sweeps the magnifier, flags fakes, solves cases and heads to the newspaper.

var _t := 1.5

@onready var director: MatchDirector = get_parent()
@onready var main: Main = director.main


func _process(delta: float) -> void:
	if not director.running:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = randf_range(1.0, 2.2)
	if Net.is_spy():
		_spy_turn()
	else:
		_vex_turn()


func _vex_turn() -> void:
	var ping: Dictionary = director.last_ping
	var pos: Vector3 = ping.get("pos", main.spy.global_position)
	var where: String = ping.get("where", "")
	var order := [MatchDirector.Ability.JAM, MatchDirector.Ability.FAKE,
		MatchDirector.Ability.CURFEW, MatchDirector.Ability.BOTS]
	order.shuffle()
	for i in order:
		var a: Dictionary = MatchDirector.ABILITIES[i]
		if director.cooldowns[i] > 0.0 or director.spin < a["cost"]:
			continue
		if i == MatchDirector.Ability.FAKE and (where != "" or GameState.phase > GameState.LAST_CASE):
			continue
		var target := ""
		if i == MatchDirector.Ability.CURFEW and randf() < 0.5:
			target = GameState.lead_building()
		var at := NavigationServer3D.map_get_closest_point(main.spy.get_navigation_map(),
			pos + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.5, 2.5)))
		director.bot_cast(i, at, where if target == "" else "", target)
		return


func _spy_turn() -> void:
	if main.state != Main.State.PLAY and main.state != Main.State.INSIDE:
		return
	if main.spy.walking:
		return
	main.board.clear_bots()
	# Flag every fake picked up (a careful spy).
	for s in GameState.runtime_scraps.duplicate():
		if GameState.is_collected(s["id"]):
			GameState.remove_runtime_scrap(s["id"])
			main.board.fake_flagged.emit(s["id"], true)
	if GameState.phase == GameState.FINALE:
		_go_to(GameState.FINALE_BUILDING)
		return
	if GameState.all_collected():
		for l in GameState.links():
			GameState.try_link(l[0], l[1])
		main._on_case_closed()
		return
	# Sweep the magnifier now and then (each sweep pings Vex).
	main._mag_toggle = randf() < 0.35
	main._refresh_magnifier()
	var inside := main.state == Main.State.INSIDE
	var best: HiddenSpot
	var best_d := INF
	for n in get_tree().get_nodes_in_group("hidden_spots"):
		var spot := n as HiddenSpot
		if spot == null or not spot.is_active():
			continue
		if (spot.global_position.z > 200.0) != inside:
			continue
		var d := spot.global_position.distance_to(main.spy.global_position)
		if d < best_d:
			best_d = d
			best = spot
	if best:
		main._walk_then({"type": "spot", "spot": best}, best.global_position)
	elif inside:
		main._leave()
	else:
		_go_to(GameState.lead_building())


func _go_to(building_id: String) -> void:
	var b := main.island.get_building(building_id)
	if b:
		main._walk_then({"type": "door", "building": b}, b.get_door_point())
