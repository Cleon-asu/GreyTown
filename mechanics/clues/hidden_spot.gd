class_name HiddenSpot
extends Marker3D
## A place where a scrap can be found. It only shows (in the HUD) while the
## magnifier is held, during its phase, until it is collected. An obvious one
## (the phone dropped in the panic) shows without the magnifier.

@export var scrap_id := ""
@export var phase := 1
@export var obvious := false


var _paper: Node3D


func _ready() -> void:
	add_to_group("hidden_spots")
	# A torn strip of the survey sheet lies on the floor where its spot is.
	if scrap_id.begins_with("piece_"):
		_paper = _make_paper()
		add_child(_paper)


func _process(_delta: float) -> void:
	if _paper:
		_paper.visible = phase == GameState.phase and not GameState.is_collected(scrap_id)


func _make_paper() -> Node3D:
	var root := Node3D.new()
	root.position.y = -position.y + 0.03
	root.rotation.y = float(absi(hash(scrap_id)) % 628) / 100.0
	var edge := _quad(Vector2(0.52, 0.36), Color(0.35, 0.3, 0.2), 0.0)
	var sheet := _quad(Vector2(0.46, 0.30), Color(0.97, 0.94, 0.85), 0.004)
	root.add_child(edge)
	root.add_child(sheet)
	return root


func _quad(size: Vector2, color: Color, lift: float) -> MeshInstance3D:
	var m := QuadMesh.new()
	m.size = size
	m.orientation = PlaneMesh.FACE_Y
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position.y = lift
	return mi


func is_active() -> bool:
	# Phase 4: a person to ask; gone once the survey is over.
	if scrap_id.begins_with("ask_") and GameState.survey_done:
		return false
	return phase == GameState.phase and not GameState.is_collected(scrap_id) and is_visible_in_tree()
