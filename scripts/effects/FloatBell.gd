extends Node2D

const Inlet := preload("res://scripts/effects/TroutPool.gd")
const Fur := preload("res://scripts/effects/RiverOtter.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const SHEET := preload("res://assets/generated/foregrounds/winter_buoy.png")
const STRIKE := Vector2(0, -65)
const GOLD := Color("#ffdc88")
var otter := Fur.new()
var _bell: Sprite2D
var _ball: Sprite2D
var _flight := PackedVector2Array()
var _echo := 0.0
var _wash := 0.0
var _current: ShaderMaterial
var _angle := 0.0
var _splash := 0.0
var _paws := Vector2.ZERO
var _bearing := 1
var _in_air := 0.0


func _part(cut: Rect2, pin: Vector2, factor: float) -> Sprite2D:
	var part := Sprite2D.new()
	part.texture = SHEET
	part.centered = false
	part.region_enabled = true
	part.region_rect = cut
	part.offset = cut.position - pin
	part.region_filter_clip_enabled = true
	part.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	part.scale = Vector2.ONE * factor
	add_child(part)
	return part


func _ready() -> void:
	_part(Rect2(10,10,979,1004), Vector2(543,966), 0.12)
	_bell = _part(Rect2(1038,66,382,436), Vector2(1227,113), 0.133)
	_bell.position.y = -87
	add_child(otter)
	_ball = _part(Rect2(1054,561,334,397), Vector2(1222,762), 0.09)


func stream(bed: PackedVector2Array, place: Vector2) -> void:
	var channel := Node2D.new()
	channel.position = -place
	channel.z_index = -1
	add_child(channel)
	_current = Inlet.inlet(channel, bed, place, 348.0, 1, 122.0)


func clear() -> void:
	_flight.clear()
	_echo = 0.0
	_splash = 0.0


func play(at: Vector2, facing: int, frame_number: int, slope: float, orb: Vector2,
		spin: float, water: float, wake: float, skid: float, height: float) -> void:
	_current.set_shader_parameter("rise", water)
	_paws = at
	_in_air = height
	_angle = slope
	_wash = water
	_splash = skid
	if wake > _echo:
		_bearing = facing
	_echo = wake
	_bell.rotation = sin(wake * 26) * wake * wake * 0.76 * _bearing
	otter.pose(at - Vector2.DOWN * height, frame_number, facing, slope)
	_ball.visible = orb.is_finite()
	if _ball.visible:
		_ball.position = orb
		_ball.rotation = spin
		if not is_zero_approx(spin):
			_flight.append(orb)
	if _flight.size() > 6 or (is_zero_approx(spin) and not _flight.is_empty()):
		_flight.remove_at(0)
	queue_redraw()


func _draw() -> void:
	Wash.glow(self, Vector2.ZERO, Vector2(78, 10), Color(0.06, 0.15, 0.31, 0.63))
	if _wash > 0.0:
		Wash.glow(self, Vector2(0,-8), Vector2(190, 32), Color(0.38,0.98,1.0,0.6 * _wash))
	if _echo > 0.0:
		Wash.glow(self, STRIKE, Vector2(104,110), Color(GOLD, _echo))
		for i in 2:
			var t := fposmod((1.0 - _echo) * 3.0 + 0.5 * i, 1.0)
			draw_arc(STRIKE, 18 + t * 82, 0, TAU, 48, Color(GOLD, (1.0 - t) * _echo), 2.0, true)
	draw_set_transform(_paws, _angle)
	Wash.glow(self, Vector2(0,1), Vector2(46,7), Color(0.05,0.13,0.24,0.6 - 0.006 * _in_air))
	for i in (7 if _splash > 0.0 else 0):
		var pulse := fposmod(_splash * 1.6 + i * 0.27, 1.0)
		var drop := Vector2((23 + 6 * i) * pulse * otter.scale.x / 0.246, -sin(pulse * PI) * (3 + i))
		draw_circle(drop, _splash * (2.0 - pulse), Color(0.80,0.98,1.0,1.0 - pulse))
	draw_set_transform(Vector2.ZERO)
	if _ball.visible:
		var p := _ball.position
		Wash.glow(self, p, Vector2(37,37), Color(1,0.86,0.55,0.68))
		for i in range(1, _flight.size()):
			draw_line(_flight[i-1], _flight[i], Color(1,0.86,0.71,i * 0.103), 1.8 * i, true)
