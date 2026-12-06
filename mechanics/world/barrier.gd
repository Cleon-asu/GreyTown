class_name Barrier
extends Hedge
## A rope between low posts: it closes a way in like a Hedge does (the same strip is cut out of the
## navigation mesh, so neither a click nor WASD goes through it) but reads as "closed", not as
## planting. Used at the stairs down to the beach.
##
## It stands along its own X axis, centred on its position; turn it with Y rotation. `length`
## (from Hedge) is the length of the rope line.

const WOOD := preload("res://art/materials/m_wood.tres")
const ROPE := preload("res://art/materials/m_fabric_red.tres")
## Posts are at most this far apart (m).
const POST_GAP := 2.3
const POST_HEIGHT := 1.0
const ROPE_HEIGHT := 0.8


func _build_bushes() -> void:
	var posts := maxi(2, int(ceil(length / POST_GAP)) + 1)
	var step := length / float(posts - 1)
	for i in posts:
		var x := -length / 2.0 + step * i
		var post := MeshInstance3D.new()
		post.name = "Post%d" % i
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.14, POST_HEIGHT, 0.14)
		mesh.material = WOOD
		post.mesh = mesh
		post.position = Vector3(x, POST_HEIGHT / 2.0, 0.0)
		add_child(post)
		if i == 0:
			continue
		var rope := MeshInstance3D.new()
		rope.name = "Rope%d" % i
		var rope_mesh := BoxMesh.new()
		rope_mesh.size = Vector3(step, 0.06, 0.06)
		rope_mesh.material = ROPE
		rope.mesh = rope_mesh
		rope.position = Vector3(x - step / 2.0, ROPE_HEIGHT, 0.0)
		add_child(rope)
