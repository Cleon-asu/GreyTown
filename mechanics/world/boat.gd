class_name Boat
extends Node3D
## A small grey-box boat moored off the beach. People who run for it walk up the plank, board,
## and the boat sails out of sight, taking them. Built from the town's greyable materials, so
## it greys and regains color with the town.
##
## The bow points to +X (out to sea); the stern, with the plank, faces the beach.

signal departed(boat: Boat)
## Out of sight, just before it is removed, with the people aboard.
signal sailed(boat: Boat, riders: Array)

enum State { ARRIVING, DOCKED, LEAVING }

const WOOD := preload("res://art/materials/m_wood.tres")
const SAIL := preload("res://art/materials/m_wall_white.tres")
const TRIM := preload("res://art/materials/m_fabric_red.tres")

const CAPACITY := 3
## How long the boat waits after the last person boards, and the longest it waits for
## someone who is on the way (s).
const WAIT_AFTER_BOARDING := 2.0
const WAIT_FOR_RUNNERS := 25.0
const SAIL_SPEED := 5.0
## How far it sails before it is removed (m); far past the edge of the camera's view.
const SAIL_DISTANCE := 50.0
## Where on deck each rider stands (along the boat), and the deck height.
const SLOTS := [-0.9, 0.0, 0.9]
const DECK_Y := 0.35
## The water line (the sea plane is at -0.9).
const WATER_Y := -0.55

var state := State.DOCKED
var _dock_x := 0.0
var _riders: Array[Node3D] = []
var _incoming := 0
var _t := randf() * TAU
var _since_board := 0.0
var _waited := 0.0


func _ready() -> void:
	_dock_x = position.x
	position.y = WATER_Y
	_build()


## Starts far out to sea and sails in to the dock position it was placed at.
func arrive_from_sea() -> void:
	state = State.ARRIVING
	position.x = _dock_x + SAIL_DISTANCE


## Room for one more, and not on its way out.
func is_open() -> bool:
	return state == State.DOCKED and _riders.size() + _incoming < CAPACITY


## Someone is on their way; keeps the boat waiting for them.
func reserve() -> void:
	_incoming += 1
	_waited = 0.0


## Gives back a reservation (the person never came).
func cancel() -> void:
	_incoming = maxi(0, _incoming - 1)


## Where on the sand the plank starts (world).
func plank_start() -> Vector3:
	return Vector3(global_position.x - 3.0, -0.15, global_position.z)


## Where the next rider steps on (world).
func deck_point() -> Vector3:
	var slot: float = SLOTS[mini(_riders.size() + maxi(_incoming - 1, 0), SLOTS.size() - 1)]
	return global_position + Vector3(slot, DECK_Y, 0.0)


## Who is aboard now.
func riders() -> Array:
	return _riders.duplicate()


## Takes a person off the boat's list (they leave it without sailing).
func release(person: Node3D) -> void:
	_riders.erase(person)


## The person steps aboard and rides out of sight.
func board(person: Npc) -> void:
	_incoming = maxi(0, _incoming - 1)
	person.reparent(self, true)
	person.settle()
	person.position.x = SLOTS[mini(_riders.size(), SLOTS.size() - 1)]
	person.position.y = DECK_Y
	person.position.z = 0.0
	_riders.append(person)
	_since_board = 0.0


func _process(delta: float) -> void:
	_t += delta
	position.y = WATER_Y + sin(_t * 1.3) * 0.04
	rotation.z = sin(_t * 1.1) * 0.02
	match state:
		State.ARRIVING:
			position.x = move_toward(position.x, _dock_x, SAIL_SPEED * delta)
			if is_equal_approx(position.x, _dock_x):
				state = State.DOCKED
		State.DOCKED:
			_since_board += delta
			_waited += delta
			var full := _riders.size() >= CAPACITY
			var someone := not _riders.is_empty()
			if (someone and (full or (_incoming == 0 and _since_board > WAIT_AFTER_BOARDING))) \
					or (someone and _waited > WAIT_FOR_RUNNERS):
				state = State.LEAVING
				departed.emit(self)
		State.LEAVING:
			position.x += SAIL_SPEED * 0.6 * delta + (position.x - _dock_x) * 0.12 * delta
			if position.x > _dock_x + SAIL_DISTANCE:
				sailed.emit(self, _riders.duplicate())
				queue_free()


func _build() -> void:
	# Hull, with a pointed bow.
	_box(Vector3(2.8, 0.55, 1.3), Vector3(0.0, 0.0, 0.0), WOOD)
	var bow := _box(Vector3(0.92, 0.55, 0.92), Vector3(1.4, 0.0, 0.0), WOOD)
	bow.rotation.y = PI * 0.25
	# A red stripe along the top edge.
	_box(Vector3(2.9, 0.08, 1.4), Vector3(0.0, 0.3, 0.0), TRIM)
	# Mast and sail.
	_box(Vector3(0.08, 2.6, 0.08), Vector3(0.5, 1.5, 0.0), WOOD)
	var sail := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(1.5, 2.2, 0.04)
	prism.material = SAIL
	sail.mesh = prism
	sail.position = Vector3(-0.2, 1.55, 0.0)
	add_child(sail)
	# The plank from the sand to the stern.
	_box(Vector3(2.0, 0.06, 0.5), Vector3(-2.35, 0.38, 0.0), WOOD)


func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	add_child(mi)
	return mi
