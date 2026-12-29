extends Polygon2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Plate := preload("res://assets/generated/foregrounds/wind_instruments.webp")
const Motion := preload("res://scripts/effects/WindInstrument.gdshader")

enum { BELLOWS, HORN, PIPES, BANNER, LEE, LAMP }
const CROPS := [
	Rect2(21,214,463,243), Rect2(571,31,394,439), Rect2(1081,28,437,437),
	Rect2(21,517,482,459), Rect2(517,600,493,357), Rect2(1070,523,429,453)]
const HEIGHTS := [88, 122, 190, 175, 136, 161]
var _motion := ShaderMaterial.new()


static func fit(host: Node2D, deck: PackedVector2Array, x: float, kind: int, facing := 1):
	var prop := new()
	prop.name = "WindInstrument"
	prop.position = Land.foot(deck, x)
	prop.z_index = -2
	prop.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	prop.texture = Plate
	var cut: Rect2 = CROPS[kind]
	var anchor := 0.227 if kind == BANNER else 0.5
	Land.fit_stonework(prop, prop.position, deck, cut, HEIGHTS[kind],
			anchor if facing > 0 else 1.0 - anchor)
	if facing < 0:
		# Mirror the cloth, never its footing on the slope.
		var coords: PackedVector2Array = prop.uv
		for i in coords.size():
			coords[i].x = 2.0 * cut.get_center().x - coords[i].x
		prop.uv = coords
	prop._motion.shader = Motion
	prop._motion.set_shader_parameter("fitting", kind)
	prop.material = prop._motion
	prop.light(0.0)
	host.add_child(prop)
	return prop


func light(energy: float) -> void:
	_motion.set_shader_parameter("charge", energy)
	self_modulate = Color("#7288a3").lerp(Color.WHITE, clampf(energy, 0.0, 1.0))


func press(amount: float) -> void:
	_motion.set_shader_parameter("load", amount)
