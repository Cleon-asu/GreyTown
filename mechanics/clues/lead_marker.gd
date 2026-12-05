class_name LeadMarker
extends Node3D
## The next lead: a small yellow flower floating over the door of the building
## to visit. Nothing on the roof and no ring on the ground.

const TEX_SIZE := 96
## World height of the flower.
const FLOWER_SIZE := 1.1

static var _flower_tex: ImageTexture

var _flower: Sprite3D
var _base := Vector3.ZERO
var _t := 0.0


func _ready() -> void:
	_flower = Sprite3D.new()
	_flower.texture = _make_flower()
	_flower.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_flower.shaded = false
	_flower.no_depth_test = true
	_flower.render_priority = 10
	_flower.pixel_size = FLOWER_SIZE / TEX_SIZE
	add_child(_flower)
	hide_marker()


func show_for(b: Building) -> void:
	_base = b.get_door_top()
	visible = true


func hide_marker() -> void:
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_flower.global_position = _base + Vector3(0, sin(_t * 3.0) * 0.15, 0)


## The same flower as the HUD's clue indicator: eight yellow petals, a lighter
## middle, a soft dark rim, nothing behind it.
static func _make_flower() -> ImageTexture:
	if _flower_tex:
		return _flower_tex
	var s := float(TEX_SIZE)
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	var c := Vector2(s, s) / 2.0
	var petal_r := s * 0.15
	var ring := s * 0.30
	var rim := s * 0.03
	var petal := Color(1.0, 0.82, 0.18)
	var light := Color(1.0, 0.92, 0.45)
	var ink := Color(0.12, 0.17, 0.22, 0.55)
	for y in TEX_SIZE:
		for x in TEX_SIZE:
			var p := Vector2(x + 0.5, y + 0.5) - c
			var d := 1.0e9
			for i in 8:
				var a := TAU * i / 8.0 + PI / 8.0
				d = minf(d, p.distance_to(Vector2(cos(a), sin(a)) * ring) - petal_r)
			d = minf(d, p.length() - s * 0.2)
			var col := Color(0, 0, 0, 0)
			if p.length() < s * 0.1:
				col = petal
			elif p.length() < s * 0.18:
				col = light
			elif d < 0.0:
				col = petal
			elif d < rim:
				col = ink
			img.set_pixel(x, y, col)
	_flower_tex = ImageTexture.create_from_image(img)
	return _flower_tex
