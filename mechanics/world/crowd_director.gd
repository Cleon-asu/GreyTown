class_name CrowdDirector
extends Node3D
## Keeps the town busy: now and then someone steps out from behind a building and runs (or
## strolls, in calm moments) to the boats off the beach and sails away. The named walkers
## (Npc1, 2, 3, 5, 13, 14) do the same in panic, but they only leave for a while: they come back
## from behind a building later, so their lines are never gone for good. Extra people are made
## when they step out and freed when their boat has sailed, so nothing keeps running for people
## who are gone.
##
## How hard the crowd runs follows the story (GameState.phase): a calm stroll in the opening, then
## constant panic from the shark alert on that fades with every solved case (slower, fewer
## people, always heading for a boat), and once the last case is solved everyone gathers at the
## bell tower in a protest (see _begin_protest).
##
## Marker3D children, all on the island:
## - Spawns: where people step out. Each must be on the walkable ground and hidden behind a
##   building (Island.is_behind_building), or the director skips it while it is in view.
## - Stairs: the way down to the beach, top to bottom (the first marker is on the walkable
##   island, the rest follow the steps and the sand). The spy cannot go there (rope barriers
##   in the navigation mesh); people on their way to a boat walk it.
## - Boats: where a boat is moored (its dock position); boats are made at game start.

const MODELS := [
	preload("res://models/characters/lady.glb"),
	preload("res://models/characters/dress.glb"),
	preload("res://models/characters/tophat.glb"),
	preload("res://models/characters/worker.glb"),
	preload("res://models/characters/baker.glb"),
	preload("res://models/characters/waiter.glb"),
]
## The crowd by case, from the alert on: speed (share of the full run), the most extra people
## at once, and the wait between arrivals (s). Tune here.
const PANIC_BY_CASE := {
	1: {"speed": 1.0, "people": 8, "gap": Vector2(1.5, 4.0)},
	2: {"speed": 0.85, "people": 6, "gap": Vector2(2.0, 5.0)},
	3: {"speed": 0.7, "people": 5, "gap": Vector2(3.0, 6.5)},
	4: {"speed": 0.55, "people": 4, "gap": Vector2(4.0, 8.0)},
}
## Before the alert: a few people strolling.
const CALM_LEVEL := {"speed": 1.0, "people": 4, "gap": Vector2(4.0, 9.0)}
## The protest after the last case: how many extra people join, how often, and how fast
## everyone jogs to the tower.
const PROTEST_LEVEL := {"speed": 0.5, "people": 10, "gap": Vector2(2.0, 4.0)}
## Protesters stand in an arc this far from the tower door (m), at least this far apart, and
## leave a lane this wide clear straight out from the door so the spy can reach it.
const PROTEST_RADII := Vector2(3.0, 7.4)
const PROTEST_ARC := 75.0
const PROTEST_SPACING := 1.1
const DOOR_LANE := 1.4
## Nobody walks longer than this (s); a person stuck somewhere is removed.
const FAILSAFE := 90.0
## A boat sails in this long after the last one left (s).
const BOAT_GAP := Vector2(3.0, 6.0)
## In this case the spy has to ask Npc1 to Npc5 whether they are afraid (the survey in main.gd),
## so the named walkers stay in town instead of sailing.
const ASK_PHASE := 4
## How often the named walkers look for a free boat in panic (s), and how long they stay away
## after sailing (s).
const STORY_CHECK := 1.5
const STORY_AWAY := Vector2(20.0, 40.0)

var _island: Island
var _spawns := []
var _boat_slots := []
var _stairs := []
var _boats := []
var _people := []
var _next := 3.0
var _story_next := 2.0
var _counter := 0
var _phase := -1
var _protest := false
var _door := Vector3.ZERO
## Free places at the tower (world), nearest-first as made.
var _slots := []


func _ready() -> void:
	_island = get_parent() as Island
	for m in $Spawns.get_children():
		_spawns.append(m)
	for m in $Stairs.get_children():
		_stairs.append(m)
	for m in $Boats.get_children():
		_boat_slots.append(m)
	# The first boats are already there when the game starts (after the island is ready).
	_make_boats.call_deferred()


func _make_boats() -> void:
	for slot in _boat_slots:
		_add_boat(slot, false)


func _add_boat(slot: Marker3D, from_sea: bool) -> void:
	var boat := Boat.new()
	boat.position = slot.global_position
	boat.set_meta("slot", slot)
	_island.crowd.add_child(boat)
	boat.departed.connect(_on_boat_departed)
	boat.sailed.connect(_on_boat_sailed)
	if from_sea:
		boat.arrive_from_sea()
	_boats.append(boat)


func _on_boat_departed(boat: Boat) -> void:
	_boats.erase(boat)
	var slot: Marker3D = boat.get_meta("slot")
	get_tree().create_timer(randf_range(BOAT_GAP.x, BOAT_GAP.y)).timeout.connect(_add_boat.bind(slot, true))


## The boat is gone: extra people on it go with it (freed); a named walker is only away.
func _on_boat_sailed(_boat: Boat, riders: Array) -> void:
	for r in riders:
		var npc := r as Npc
		if npc and is_instance_valid(npc) and npc.has_meta("story"):
			npc.reparent(_island.crowd, false)
			npc.go_away()
			# Away for a while, unless this part of the story needs them in town (case 4: the
			# spy has to ask them).
			var wait := randf_range(STORY_AWAY.x, STORY_AWAY.y) if _story_sails() else 0.1
			get_tree().create_timer(wait).timeout.connect(_return_story.bind(npc, false))


## The story phase the crowd follows (a match is always at the full panic of case 1).
func _story_phase() -> int:
	return 1 if Net.in_match else GameState.phase


## What the crowd does now: speed, people, gap.
func _level() -> Dictionary:
	var phase := _story_phase()
	if phase >= GameState.FINALE:
		return PROTEST_LEVEL
	if phase <= 0:
		return CALM_LEVEL
	return PANIC_BY_CASE[clampi(phase, 1, GameState.LAST_CASE)]


## The mode extra people are in: panic from the first case on, whatever else the story shows.
func _extra_mode() -> Npc.Mode:
	return Npc.Mode.PANIC if _story_phase() >= 1 else _island.crowd_mode


func _process(delta: float) -> void:
	var phase := _story_phase()
	if phase != _phase:
		_phase = phase
		_phase_changed()
	_story_next -= delta
	if _story_next <= 0.0:
		_story_next = STORY_CHECK
		_send_story_walkers()
	_next -= delta
	if _next > 0.0:
		return
	var level := _level()
	var gap: Vector2 = level["gap"]
	_next = randf_range(gap.x, gap.y)
	if not _island.crowd.is_visible_in_tree():
		return   # the spy is in a room
	_people = _people.filter(func(p): return is_instance_valid(p))
	if _people.size() >= int(level["people"]):
		return
	if _protest and _slots.is_empty():
		return   # no room left at the tower
	if not _spawn():
		_next = 1.0   # nowhere hidden to step out from right now; look again soon


func _phase_changed() -> void:
	var speed: float = _level()["speed"]
	# (In a multiplayer match the named walkers stay: the crowd surge uses them.)
	var panic := _story_sails()
	for n in _island.crowd.get_children():
		if n is Npc:
			var npc := n as Npc
			npc.speed_scale = speed
			# In panic the named walkers go for the boats instead of strolling about at random.
			if _is_story_walker(npc):
				npc.wander_enabled = not panic and not _holds_story_walkers()
				npc.set_meta("story", true)
				if npc.away and not panic:
					_return_story(npc, _story_phase() <= 0)
	if not panic:
		_release_story_walkers()
	if _holds_story_walkers():
		# After the release (it turns round the ones heading for a boat): everyone to their spot.
		for n in _island.crowd.get_children():
			var npc := n as Npc
			if npc and _is_story_walker(npc):
				_walk_home(npc)
	if _story_phase() >= GameState.FINALE:
		if not _protest:
			_begin_protest()
	elif _protest:
		_end_protest()


## The story stops sending the named walkers to the boats (case 4, the finale, a restart): the ones
## already aboard come back at once and the ones still walking to a boat turn round.
func _release_story_walkers() -> void:
	# Every boat, also the ones already sailing away (they are no longer in `_boats`).
	for b in _island.crowd.get_children():
		var boat_node := b as Boat
		if boat_node == null:
			continue
		for r in boat_node.riders():
			var npc := r as Npc
			if npc and npc.has_meta("story"):
				boat_node.release(npc)
				npc.reparent(_island.crowd, false)
				npc.go_away()
				_return_story(npc, _story_phase() <= 0)
	for n in _island.crowd.get_children():
		var npc := n as Npc
		if npc == null or not _is_story_walker(npc) or not npc.is_on_route():
			continue
		if not (npc.has_meta("kind") and npc.get_meta("kind") == "boat"):
			continue
		var boat = _boat_of(npc)
		if boat != null and is_instance_valid(boat):
			(boat as Boat).cancel()
		var arrived := _on_arrived.bind(npc)
		if npc.route_finished.is_connected(arrived):
			npc.route_finished.disconnect(arrived)
		npc.cancel_route()
		npc.remove_meta("kind")
		if npc.has_meta("boat"):
			npc.remove_meta("boat")


## Brings one person out from behind a building. False if there was no good place.
func _spawn() -> bool:
	var map := _island.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	var spawns := _spawns.filter(func(m): return _island.is_unseen(m.global_position))
	if spawns.is_empty():
		return false
	var from: Marker3D = spawns.pick_random()
	var start := NavigationServer3D.map_get_closest_point(map, from.global_position)
	var boat := _open_boat()
	var kind := "boat"
	var path := PackedVector3Array()
	if _protest:
		kind = "protest"   # nobody leaves any more: everyone goes to the tower
		path = _slot_path(map, start)
	elif boat:
		path = _boat_path(map, start, boat)
	if path.is_empty():
		return false
	_counter += 1
	var person := Npc.new()
	person.name = "Walker%d" % _counter
	var index := randi() % MODELS.size()
	person.model = MODELS[index]
	person.calm_speed = 1.2   # a stroll across the island, not a shuffle
	person.phone_in_left_hand = index == 0   # the lady's right hand is busy with the bag
	person.position = start
	_island.crowd.add_child(person)
	person.speed_scale = _level()["speed"]
	person.set_mode(_extra_mode())
	person.follow(path)
	person.set_meta("kind", kind)
	if kind == "boat":
		person.set_meta("boat", boat)
	person.route_finished.connect(_on_arrived.bind(person))
	_people.append(person)
	# Removed whatever happens (stuck, or never arrives).
	get_tree().create_timer(FAILSAFE).timeout.connect(_remove.bind(person, true))
	return true


## The way to a boat: over the navigation mesh to the top of the stairs, down the stairs and
## the sand, across the plank to the deck; reserves the place. Empty: no way.
func _boat_path(map: RID, from: Vector3, boat: Boat) -> PackedVector3Array:
	var path := PackedVector3Array()
	if _stairs.is_empty():
		path = _path(map, from, boat.plank_start())
	else:
		path = _path(map, from, (_stairs[0] as Marker3D).global_position)
		for i in range(1, _stairs.size()):
			path.append((_stairs[i] as Marker3D).global_position)
	if path.is_empty():
		return path
	boat.reserve()
	path.append(boat.plank_start())
	path.append(boat.deck_point())
	return path


## Case 4: the spy has to find and ask Npc1 to Npc5, so they stand still at home (no stroll, no run).
func _holds_story_walkers() -> bool:
	return _story_phase() == ASK_PHASE and not Net.in_match


## True if a walk from `from` reaches (almost) `to` on the navigation map.
func _connects(map: RID, from: Vector3, to: Vector3) -> bool:
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	if path.size() < 2:
		return false
	var last := path[path.size() - 1]
	return Vector2(last.x - to.x, last.z - to.z).length() < 1.5


## Walks a named walker back to the spot it stands at (its home), and it stays there.
func _walk_home(npc: Npc) -> void:
	if npc.away or _protest:
		return
	var flat := Vector2(npc.global_position.x - npc.home.x, npc.global_position.z - npc.home.z)
	if flat.length() < 0.6:
		return
	var map := _island.get_world_3d().navigation_map
	if _connects(map, npc.global_position, npc.home):
		npc.follow(NavigationServer3D.map_get_path(map, npc.global_position, npc.home, true))
		return
	# On the beach side (the rope closes the way for the spy, not for the crowd): back up the stairs
	# the way the boat routes go down, then home.
	if _stairs.is_empty():
		if _island.is_unseen(npc.global_position):
			npc.global_position = npc.home
		return
	var path := NavigationServer3D.map_get_path(map, npc.global_position, (_stairs[_stairs.size() - 1] as Marker3D).global_position, true)
	for i in range(_stairs.size() - 2, -1, -1):
		path.append((_stairs[i] as Marker3D).global_position)
	path.append_array(NavigationServer3D.map_get_path(map, (_stairs[0] as Marker3D).global_position, npc.home, true))
	npc.follow(path)


## True while the named walkers run for the boats: panic (cases 1 to 4), except the case
## where the spy has to ask them questions, and never in a multiplayer match.
func _story_sails() -> bool:
	var phase := _story_phase()
	return phase >= 1 and phase < GameState.FINALE and phase != ASK_PHASE and not Net.in_match


func _is_story_walker(npc: Npc) -> bool:
	return not str(npc.name).begins_with("Walker") and npc.wander_radius > 0.0


## In panic the named walkers run for a free boat, one at a time as boats come in.
func _send_story_walkers() -> void:
	if not _story_sails() or not _island.crowd.is_visible_in_tree():
		return
	var map := _island.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return
	for n in _island.crowd.get_children():
		var npc := n as Npc
		if npc == null or not _is_story_walker(npc) or npc.away or npc.is_on_route() or npc.is_protesting():
			continue
		var boat := _open_boat()
		if boat == null:
			return
		var path := _boat_path(map, npc.global_position, boat)
		if path.is_empty():
			continue
		npc.set_mode(Npc.Mode.PANIC)
		npc.set_meta("story", true)
		npc.set_meta("kind", "boat")
		npc.set_meta("boat", boat)
		npc.route_finished.connect(_on_arrived.bind(npc), CONNECT_ONE_SHOT)
		npc.follow(path)
		return   # one at a time: the next one goes at the next check


## A named walker is back from the boats: steps out from behind a building (or, on a restart,
## stands at home).
func _return_story(npc, at_home: bool) -> void:   # untyped: it may have been freed
	if not is_instance_valid(npc) or not npc.away:
		return
	var map := _island.get_world_3d().navigation_map
	var pos: Vector3 = npc.home
	if not at_home:
		var hidden := _spawns.filter(func(m): return _island.is_unseen(m.global_position))
		# Only from a place that connects to home (the beach is closed off by the rope), so the person
		# never ends up on the wrong side.
		var linked := hidden.filter(func(m): return _connects(map, m.global_position, npc.home))
		if not linked.is_empty():
			hidden = linked
		if not hidden.is_empty():
			pos = NavigationServer3D.map_get_closest_point(map, (hidden.pick_random() as Marker3D).global_position)
	if npc.has_meta("boat"):
		npc.remove_meta("boat")
	if npc.has_meta("kind"):
		npc.remove_meta("kind")
	npc.return_to(pos)
	if _holds_story_walkers():
		_walk_home(npc)
	if _protest:
		# Back during the protest: straight to the tower.
		var path := _slot_path(map, pos)
		if not path.is_empty():
			npc.set_mode(Npc.Mode.PANIC)
			npc.set_meta("kind", "protest")
			npc.route_finished.connect(_on_arrived.bind(npc), CONNECT_ONE_SHOT)
			npc.follow(path)


func _path(map: RID, from: Vector3, to: Vector3) -> PackedVector3Array:
	var goal := NavigationServer3D.map_get_closest_point(map, to)
	var path := NavigationServer3D.map_get_path(map, from, goal, true)
	if path.size() < 2 or path[path.size() - 1].distance_to(goal) > 0.6:
		return PackedVector3Array()
	return path


## The boat this person is heading for (null if none).
func _boat_of(person) -> Variant:
	return person.get_meta("boat") if person.has_meta("boat") else null


func _open_boat() -> Boat:
	var open: Array = _boats.filter(func(b): return is_instance_valid(b) and b.is_open())
	return open.pick_random() if not open.is_empty() else null


func _on_arrived(person: Npc) -> void:
	if not is_instance_valid(person):
		return
	if person.has_meta("kind") and person.get_meta("kind") == "protest":
		person.protest(_door - person.global_position)
		return
	var boat = _boat_of(person)
	if boat != null and is_instance_valid(boat):
		_people.erase(person)
		boat.board(person)
		return
	_remove(person, false)


## Takes the person out of the game: at once if nobody can see them, else they shrink
## away at the treeline first.
func _remove(person, forced: bool) -> void:   # untyped: it may have been freed already
	if not is_instance_valid(person) or person.has_meta("leaving"):
		return
	if person.has_meta("kind") and person.get_meta("kind") == "protest":
		return   # protesters stay
	if person.has_meta("story"):
		return   # the named walkers are never removed; they only sail away for a while
	var boat: Variant = _boat_of(person)
	if boat != null and is_instance_valid(boat) and person.get_parent() == boat:
		return   # aboard: it leaves with the boat
	if boat != null and is_instance_valid(boat) and not person.is_on_route() and forced:
		boat.cancel()
	person.set_meta("leaving", true)
	_people.erase(person)
	if forced or _island.is_unseen(person.global_position, 1.0):
		person.queue_free()
		return
	var tw: Tween = person.create_tween()
	tw.tween_property(person, "scale", Vector3.ONE * 0.01, 0.5)
	tw.tween_callback(person.queue_free)


# --- the protest at the bell tower ---------------------------------------------

## The last case is solved: everyone who can walk gathers in front of the tower door, and extra
## people keep arriving to join them. The player walks to the door to end the game.
func _begin_protest() -> void:
	var tower := _island.get_building(GameState.FINALE_BUILDING)
	if tower == null:
		return
	var map := _island.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		_phase = -1   # not ready; try again next frame
		return
	_protest = true
	var out := Vector3.RIGHT if tower.door_side == Building.DoorSide.PLUS_X else Vector3.BACK
	_door = tower.get_door_point()
	_slots = _make_slots(map, _door, out)
	for n in _island.crowd.get_children():
		var npc := n as Npc
		if npc == null or npc.is_on_route() or not (npc.wander_radius > 0.0 or npc.films):
			continue
		# Still-pose and idle-only people (kids, grandparents, coats) cannot walk: they watch.
		var path := _slot_path(map, npc.global_position)
		if path.is_empty():
			continue
		npc.set_mode(Npc.Mode.PANIC)
		npc.set_meta("kind", "protest")
		npc.route_finished.connect(_on_arrived.bind(npc), CONNECT_ONE_SHOT)
		npc.follow(path)


## The game went back to the start: protesters go home, the extras are gone.
func _end_protest() -> void:
	_protest = false
	_slots.clear()
	for n in _island.crowd.get_children():
		var npc := n as Npc
		if npc == null or not npc.has_meta("kind") or npc.get_meta("kind") != "protest":
			continue
		npc.remove_meta("kind")
		if str(npc.name).begins_with("Walker"):
			npc.queue_free()
		else:
			npc.stop_protest()
	_people = _people.filter(func(p): return is_instance_valid(p) and not p.is_queued_for_deletion())


## Takes the free place nearest to `from` and returns the way there (empty: nowhere to go).
func _slot_path(map: RID, from: Vector3) -> PackedVector3Array:
	var order := _slots.duplicate()
	order.sort_custom(func(a, b): return a.distance_to(from) < b.distance_to(from))
	for slot in order:
		var path := _path(map, from, slot)
		if not path.is_empty():
			_slots.erase(slot)
			return path
	return PackedVector3Array()


## Walkable places in an arc in front of the door, kept apart, with a clear lane to the door.
func _make_slots(map: RID, door: Vector3, out: Vector3) -> Array:
	var side := Vector3(-out.z, 0.0, out.x)
	var found := []
	var r := PROTEST_RADII.x
	while r <= PROTEST_RADII.y:
		var count := maxi(3, int(r * deg_to_rad(PROTEST_ARC * 2.0) / PROTEST_SPACING))
		for k in count:
			var angle := lerpf(-PROTEST_ARC, PROTEST_ARC, (k + 0.5) / count)
			var want := door + out.rotated(Vector3.UP, deg_to_rad(angle)) * r
			var c := NavigationServer3D.map_get_closest_point(map, want)
			if c.distance_to(want) > 0.6:
				continue
			var rel := c - door
			if rel.dot(out) < 9.0 and absf(rel.dot(side)) < DOOR_LANE:
				continue   # the lane the spy walks along
			var crowded := false
			for q in found:
				if q.distance_to(c) < PROTEST_SPACING:
					crowded = true
					break
			if not crowded:
				found.append(c)
		r += PROTEST_SPACING
	return found
