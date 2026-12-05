class_name CrowdDirector
extends Node3D
## Keeps the town busy: now and then someone steps out from behind a building, runs (or strolls,
## in calm moments) to the edge of the island and leaves into the forest, off the beach, or by
## boat. Nobody is ever seen appearing or vanishing: people are brought in and removed only
## while hidden (behind a building or off screen), so nothing keeps running for people who are
## gone.
##
## Marker3D children, all on the island:
## - Spawns: where people step out. Each must be on the walkable ground and hidden behind a
##   building (Island.is_behind_building), or the director skips it while it is in view.
## - Exits: where they leave, on the edge of the island where the forest is. They walk a few
##   metres on into the trees.
## - Boats: where a boat is moored (its dock position); boats are made at game start.

const MODELS := [
	preload("res://models/characters/lady.glb"),
	preload("res://models/characters/dress.glb"),
	preload("res://models/characters/tophat.glb"),
	preload("res://models/characters/worker.glb"),
	preload("res://models/characters/baker.glb"),
	preload("res://models/characters/waiter.glb"),
]
## How many extra people there can be at once, and the wait between arrivals (s), by mode.
const MAX_PEOPLE := {Npc.Mode.CALM: 4, Npc.Mode.PHONES: 5, Npc.Mode.PANIC: 8}
const GAP := {Npc.Mode.CALM: Vector2(4.0, 9.0), Npc.Mode.PHONES: Vector2(3.0, 6.0),
		Npc.Mode.PANIC: Vector2(1.5, 4.0)}
## Walking into the trees: how far past the island's edge (m).
const FOREST_DEPTH := 6.0
## Nobody walks longer than this (s); a person stuck somewhere is removed.
const FAILSAFE := 90.0
const MIN_TRIP := 9.0
## A boat sails in this long after the last one left (s).
const BOAT_GAP := Vector2(6.0, 12.0)

var _island: Island
var _spawns := []
var _exits := []
var _boat_slots := []
var _boats := []
var _people := []
var _next := 3.0
var _counter := 0


func _ready() -> void:
	_island = get_parent() as Island
	for m in $Spawns.get_children():
		_spawns.append(m)
	for m in $Exits.get_children():
		_exits.append(m)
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
	if from_sea:
		boat.arrive_from_sea()
	_boats.append(boat)


func _on_boat_departed(boat: Boat) -> void:
	_boats.erase(boat)
	var slot: Marker3D = boat.get_meta("slot")
	get_tree().create_timer(randf_range(BOAT_GAP.x, BOAT_GAP.y)).timeout.connect(_add_boat.bind(slot, true))


func _process(delta: float) -> void:
	_next -= delta
	if _next > 0.0:
		return
	var mode: Npc.Mode = _island.crowd_mode
	var gap: Vector2 = GAP[mode]
	_next = randf_range(gap.x, gap.y)
	if not _island.crowd.is_visible_in_tree():
		return   # the spy is in a room
	_people = _people.filter(func(p): return is_instance_valid(p))
	if _people.size() >= int(MAX_PEOPLE[mode]):
		return
	if not _spawn():
		_next = 1.0   # nowhere hidden to step out from right now; look again soon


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
	var exits := _exits.filter(func(m): return m.global_position.distance_to(start) > MIN_TRIP)
	var boat := _open_boat()
	var choices: Array = exits.duplicate()
	if boat:
		# A boat is one more way out (as likely as two of the others, so it is not rare).
		choices.append(boat)
		choices.append(boat)
	if choices.is_empty():
		return false
	var goal = choices.pick_random()
	var path := PackedVector3Array()
	var kind := "forest"
	if goal is Boat:
		kind = "boat"
		boat = goal
		path = _path(map, start, boat.plank_start())
		if path.is_empty():
			return false
		boat.reserve()
		path.append(boat.plank_start())
		path.append(boat.deck_point())
	else:
		var exit: Marker3D = goal
		path = _path(map, start, exit.global_position)
		if path.is_empty():
			return false
		# Straight on past the edge of the walkable ground, away from the middle.
		var out := path[path.size() - 1] - ColorFX.ISLAND_CENTER
		out.y = 0.0
		path.append(path[path.size() - 1] + out.normalized() * FOREST_DEPTH)
	_counter += 1
	var person := Npc.new()
	person.name = "Walker%d" % _counter
	var index := randi() % MODELS.size()
	person.model = MODELS[index]
	person.calm_speed = 1.2   # a stroll across the island, not a shuffle
	person.phone_in_left_hand = index == 0   # the lady's right hand is busy with the bag
	person.position = start
	_island.crowd.add_child(person)
	person.set_mode(_island.crowd_mode)
	person.follow(path)
	person.set_meta("kind", kind)
	if kind == "boat":
		person.set_meta("boat", boat)
	person.route_finished.connect(_on_arrived.bind(person))
	_people.append(person)
	# Removed whatever happens (stuck, or never arrives).
	get_tree().create_timer(FAILSAFE).timeout.connect(_remove.bind(person, true))
	return true


func _path(map: RID, from: Vector3, to: Vector3) -> PackedVector3Array:
	var goal := NavigationServer3D.map_get_closest_point(map, to)
	var path := NavigationServer3D.map_get_path(map, from, goal, true)
	if path.size() < 2 or path[path.size() - 1].distance_to(goal) > 0.6:
		return PackedVector3Array()
	return path


## The boat this person is heading for (null if they head for the forest).
func _boat_of(person) -> Variant:
	return person.get_meta("boat") if person.has_meta("boat") else null


func _open_boat() -> Boat:
	var open: Array = _boats.filter(func(b): return is_instance_valid(b) and b.is_open())
	return open.pick_random() if not open.is_empty() else null


func _on_arrived(person: Npc) -> void:
	if not is_instance_valid(person):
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
