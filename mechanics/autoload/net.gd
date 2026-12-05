extends Node
## Multiplayer (1v1, The Spy vs. Minister Vex): the room, both roles and every
## RPC. Owns the Tube client (WebRTC, 5-character room codes) so the connection
## survives scene reloads. The match (MatchDirector) listens to the signals.
## In Solo nothing here runs and in_match stays false.

signal lobby_changed
signal status_changed(text: String)
signal unstable(on: bool)
signal ticked(data: Dictionary)
signal spy_pinged(data: Dictionary)
signal spy_moved(where: String)
## Host only: something the Spy did that changes Panic.
signal spy_event(type: String, data: Dictionary)
## Host only: Vex asks to cast an ability.
signal vex_cast(data: Dictionary)
## Host to both: an ability landed, an effect ended, a case closed.
signal applied(kind: String, data: Dictionary)
signal match_over(winner: String, stats: Dictionary)

enum Role { SPY, VEX }

const CONTEXT := preload("res://mechanics/multiplayer/tube_context.tres")
const QUICK_PHASES := 2
## Debug builds only: the room code LOCAL uses ENet on this computer, for
## testing two instances without WebRTC.
const LOCAL_CODE := "LOCAL"
const LOCAL_PORT := 24680

var tube: TubeClient
## A room is open: hosting, or joined.
var in_room := false
## Creating or joining a room, not answered yet.
var busy := false
var is_host := false
## The other player's peer id; 0 while alone in the room.
var remote_id := 0
var room_code := ""
var host_role := Role.SPY
var quick_mode := true
## True from the start of a match until the room closes. Scene hooks check it.
var in_match := false
## The match: {phases: Array, seed: int, host_role: int, quick: bool}.
var setup := {}
## Why the last room closed, shown once on the title.
var notice := ""

var _enet: ENetMultiplayerPeer
var _leaving := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	tube = TubeClient.new()
	tube.name = "TubeClient"
	tube.context = CONTEXT
	add_child(tube)
	tube.session_created.connect(_on_session_created)
	tube.session_joined.connect(_on_session_joined)
	tube.session_left.connect(_on_session_left)
	tube.error_raised.connect(_on_error)
	tube.peer_unstabilized.connect(_on_unstable.bind(true))
	tube.peer_stabilized.connect(_on_unstable.bind(false))
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	if OS.is_debug_build():
		_dev_start.call_deferred()


# --- roles --------------------------------------------------------------

func my_role() -> Role:
	return host_role if is_host else other_role(host_role)


func other_role(role: Role) -> Role:
	return Role.VEX if role == Role.SPY else Role.SPY


func is_spy() -> bool:
	return in_match and my_role() == Role.SPY


func is_vex() -> bool:
	return in_match and my_role() == Role.VEX


## The case after p in this match, or the finale.
func next_phase(p: int) -> int:
	var phases: Array = setup.get("phases", [])
	var i := phases.find(p)
	if i >= 0 and i + 1 < phases.size():
		return phases[i + 1]
	return GameState.FINALE


## Debug builds: a flag passed after "--" on the command line.
func dev_flag(flag: String) -> bool:
	return OS.is_debug_build() and flag in OS.get_cmdline_user_args()


# --- room ---------------------------------------------------------------

## Opens a room. local: debug-only ENet room on this computer.
func host(local := false) -> void:
	if in_room or busy:
		return
	notice = ""
	is_host = true
	if local and OS.is_debug_build():
		_enet = ENetMultiplayerPeer.new()
		var err := _enet.create_server(LOCAL_PORT, 1)
		if err != OK:
			_fail("Could not open a local room (%s)." % error_string(err))
			return
		multiplayer.multiplayer_peer = _enet
		_opened(LOCAL_CODE)
		return
	busy = true
	status_changed.emit("Opening a room...")
	lobby_changed.emit()
	tube.create_session()


func join(code: String) -> void:
	if in_room or busy:
		return
	code = code.strip_edges().to_upper()
	notice = ""
	is_host = false
	if code == LOCAL_CODE and OS.is_debug_build():
		_enet = ENetMultiplayerPeer.new()
		var err := _enet.create_client("127.0.0.1", LOCAL_PORT)
		if err != OK:
			_fail("Could not reach a local room (%s)." % error_string(err))
			return
		multiplayer.multiplayer_peer = _enet
	elif not CONTEXT.is_session_id_valid(code):
		status_changed.emit("Room codes are 5 letters or digits.")
		return
	room_code = code
	busy = true
	status_changed.emit("Joining room %s..." % code)
	lobby_changed.emit()
	if _enet == null:
		tube.join_session(code)


## Leaves the room (closes it for both if hosting). Ends a running match.
func leave() -> void:
	var was_match := in_match
	_shutdown()
	notice = ""
	if was_match:
		get_tree().reload_current_scene.call_deferred()
	else:
		status_changed.emit("")
		lobby_changed.emit()


func set_host_role(role: Role) -> void:
	host_role = role
	_send_lobby()


func set_quick(on: bool) -> void:
	quick_mode = on
	_send_lobby()


## Host: starts a match for both players (the scene reloads on both).
func start_match() -> void:
	if not is_host or remote_id == 0:
		return
	var phases := [1, 2, 3, 4]
	if quick_mode:
		phases.shuffle()
		phases = phases.slice(0, QUICK_PHASES)
		phases.sort()
	rpc_start_match.rpc({"phases": phases, "seed": randi(), "host_role": host_role, "quick": quick_mode})


## Host: plays again in the same room, optionally swapping roles.
func rematch(swap: bool) -> void:
	if not is_host:
		return
	if swap:
		host_role = other_role(host_role)
	start_match()


# --- sending ------------------------------------------------------------

## Spy to Vex: where the spy just showed up (a 3 second Signal Ping).
func send_ping(data: Dictionary) -> void:
	if remote_id != 0:
		rpc_spy_ping.rpc_id(remote_id, data)


## Spy to Vex: the building the spy is in ("" = outdoors).
func send_spy_where(where: String) -> void:
	if remote_id != 0:
		rpc_spy_interior.rpc_id(remote_id, where)


## Spy to host (handled here when this player hosts).
func send_spy_event(type: String, data := {}) -> void:
	if is_host:
		rpc_spy_event(type, data)
	else:
		rpc_spy_event.rpc_id(1, type, data)


## Vex to host.
func send_cast(data: Dictionary) -> void:
	if is_host:
		rpc_vex_cast(data)
	else:
		rpc_vex_cast.rpc_id(1, data)


## Host to both players.
func broadcast_tick(data: Dictionary) -> void:
	rpc_match_tick.rpc(data)


func broadcast_apply(kind: String, data: Dictionary) -> void:
	rpc_apply.rpc(kind, data)


func broadcast_over(winner: String, stats: Dictionary) -> void:
	rpc_match_over.rpc(winner, stats)


# --- RPCs (host-authoritative) -------------------------------------------

@rpc("authority", "call_remote", "reliable")
func rpc_lobby_state(state: Dictionary) -> void:
	host_role = state.get("host_role", Role.SPY)
	quick_mode = state.get("quick", true)
	lobby_changed.emit()


@rpc("authority", "call_local", "reliable")
func rpc_start_match(new_setup: Dictionary) -> void:
	setup = new_setup
	host_role = setup.get("host_role", host_role)
	quick_mode = setup.get("quick", quick_mode)
	in_match = true
	get_tree().reload_current_scene.call_deferred()


@rpc("authority", "call_local", "unreliable_ordered")
func rpc_match_tick(data: Dictionary) -> void:
	ticked.emit(data)


@rpc("any_peer", "call_remote", "reliable")
func rpc_spy_ping(data: Dictionary) -> void:
	if _sender_is(Role.SPY):
		spy_pinged.emit(data)


@rpc("any_peer", "call_remote", "reliable")
func rpc_spy_interior(where: String) -> void:
	if _sender_is(Role.SPY):
		spy_moved.emit(where)


@rpc("any_peer", "call_local", "reliable")
func rpc_spy_event(type: String, data: Dictionary) -> void:
	if is_host and _sender_is(Role.SPY):
		spy_event.emit(type, data)


@rpc("any_peer", "call_local", "reliable")
func rpc_vex_cast(data: Dictionary) -> void:
	if is_host and _sender_is(Role.VEX):
		vex_cast.emit(data)


@rpc("authority", "call_local", "reliable")
func rpc_apply(kind: String, data: Dictionary) -> void:
	applied.emit(kind, data)


@rpc("authority", "call_local", "reliable")
func rpc_match_over(winner: String, stats: Dictionary) -> void:
	match_over.emit(winner, stats)


## True when the message being handled comes from the player with this role.
func _sender_is(role: Role) -> bool:
	if not in_match:
		return false
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0 or sender == multiplayer.get_unique_id():
		return my_role() == role
	return sender == remote_id and other_role(my_role()) == role


# --- connection events --------------------------------------------------

func _opened(code: String) -> void:
	busy = false
	in_room = true
	room_code = code
	print("[Net] Room code: %s" % code)
	status_changed.emit("Room open. Share the code with player 2.")
	lobby_changed.emit()


func _on_session_created() -> void:
	_opened(tube.session_id)


func _on_session_joined() -> void:
	busy = false
	in_room = true
	status_changed.emit("Joined. Waiting for the host to start...")
	lobby_changed.emit()


func _on_peer_connected(id: int) -> void:
	if is_host:
		if remote_id != 0 and id != remote_id:
			_kick(id)
			return
		remote_id = id
		if _enet == null and tube.state != TubeClient.State.IDLE:
			tube.refuse_new_connections = true
		status_changed.emit("Player 2 is here. Pick roles and start.")
		_send_lobby()
		if dev_flag("--mp-autostart"):
			get_tree().create_timer(1.0).timeout.connect(start_match)
	elif id == 1:
		remote_id = 1
		busy = false
		in_room = true
		status_changed.emit("Joined. Waiting for the host to start...")
		lobby_changed.emit()


func _on_peer_disconnected(id: int) -> void:
	if id != remote_id:
		return
	remote_id = 0
	if not is_host or in_match:
		_close("The other player left the room." if is_host else "The host closed the room.")
		return
	if _enet == null and tube.state != TubeClient.State.IDLE:
		tube.refuse_new_connections = false
	status_changed.emit("Player 2 left. Waiting for someone new...")
	lobby_changed.emit()


func _on_server_disconnected() -> void:
	_close("The host closed the room.")


func _on_session_left() -> void:
	if not _leaving:
		_close("The room closed.")


func _on_unstable(_id: int, on: bool) -> void:
	unstable.emit(on)


func _on_error(code: int, message: String) -> void:
	if code == TubeClient.SessionError.ONLINE_SIGNALING_FAILED and in_room:
		status_changed.emit("Can't reach the room servers. Players on this network can still join.")
		return
	if code == TubeClient.SessionError.SIGNALING_FAILED and in_room:
		status_changed.emit("No one else can join this room. Leave and open a new one.")
		return
	if busy or not in_room:
		_fail(("Could not join: " if not is_host else "Could not open a room: ") + message)


func _fail(text: String) -> void:
	_shutdown()
	status_changed.emit(text)
	lobby_changed.emit()


## Ends the room. If a match was running, both go back to the title.
func _close(reason: String) -> void:
	var was_match := in_match
	_shutdown()
	notice = reason
	if was_match:
		get_tree().reload_current_scene.call_deferred()
	else:
		status_changed.emit(reason)
		lobby_changed.emit()


func _shutdown() -> void:
	_leaving = true
	if _enet:
		_enet.close()
		_enet = null
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	elif tube.state != TubeClient.State.IDLE:
		tube.leave_session()
	_leaving = false
	in_room = false
	busy = false
	is_host = false
	remote_id = 0
	room_code = ""
	in_match = false
	setup = {}


func _kick(id: int) -> void:
	if _enet:
		_enet.disconnect_peer(id)
	else:
		tube.kick_peer(id)


func _send_lobby() -> void:
	if is_host and remote_id != 0:
		rpc_lobby_state.rpc({"host_role": host_role, "quick": quick_mode})
	lobby_changed.emit()


# --- debug --------------------------------------------------------------

## Debug builds: "-- --mp-host [--enet] [--mp-role=vex] [--mp-full] [--mp-autostart]"
## or "-- --mp-join=CODE" open or join a room on start (for testing two instances).
func _dev_start() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "--mp-role=vex":
			host_role = Role.VEX
		elif a == "--mp-full":
			quick_mode = false
		elif a.begins_with("--mp-join="):
			join(a.get_slice("=", 1))
	if "--mp-host" in args:
		host("--enet" in args)
