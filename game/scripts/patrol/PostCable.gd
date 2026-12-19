extends Node2D

const CABLE := preload("res://assets/generated/foregrounds/pass_depth.webp")
const WINGS := preload("res://assets/generated/foregrounds/high_pass_chimes.webp")
const BASKET := Rect2(1284,14,251,970)
const CUTS := [Rect2(32,721,310,250), Rect2(414,616,331,335),
	Rect2(768,716,384,206), Rect2(1160,703,360,309)]
const BODY := [Vector2(212,851),Vector2(597,838),Vector2(964,825),Vector2(1356,817)]
const BEAT := [1,2,3,2]
var _skier: CharacterBody2D
var _reach: float
var _post := false
var _count: int
var _phase := 0.0
var _flew := -1.0
var _side := 1.0
var _cable := PackedVector2Array()
var _tints := PackedColorArray()


static func span(host: Node2D, player: CharacterBody2D, perch: Vector2,
		radius: float, freight: bool, salt: int) -> Node2D:
	var wire := new()
	wire.name = "SnowLineCable"
	wire.z_index = -8
	wire._skier = player
	wire.position = perch
	wire._reach = radius
	wire._post = freight
	wire._count = 2 + salt % 2
	wire._phase = float(salt % 116) / 19.0
	for i in range(-40, 41):
		var u := i / 28.0
		wire._cable.append(wire._wire(radius * u))
		wire._tints.append(Color(Color("#253c52"), 0.65 * (1.0 - smoothstep(1.0, 1.4, absf(u)))))
	host.add_child(wire)
	return wire


func _process(delta: float) -> void:
	if not is_instance_valid(_skier):
		return
	var gap := _skier.global_position - global_position
	_phase += delta
	if _flew >= 0:
		_flew += delta
	if absf(gap.x) > _reach + 1280 or absf(gap.y) > 1350:
		return
	if _flew < 0 and absf(gap.x) < 312 and absf(gap.y) < 365 and absf(_skier.velocity.x) > 250:
		_flew = 0
		_side = signf(_skier.velocity.x)
	if _post or _flew < 2.3:
		queue_redraw()


func _wire(x: float) -> Vector2:
	var u := x / _reach
	return Vector2(x, -u * u * 288.0 - u * 38.0)


func _draw() -> void:
	draw_polyline_colors(_cable, _tints, 2.2, true)
	if _post:
		var x := sin(_phase * 0.065) * _reach * 0.96
		var scale_factor := 0.139
		draw_set_transform(_wire(x), 0.04 * sin(_phase * 1.33), Vector2.ONE * scale_factor)
		draw_texture_rect_region(CABLE, Rect2(Vector2(-125,-24), BASKET.size), BASKET, Color("#a2bacc"))
	for i in _count:
		var foot := _wire((i - 1) * 39.0)
		var t := _flew - 0.092 * i
		var index := 0
		var pose := Vector2(1.0 if i % 2 == 0 else -1.0, 1.0)
		var factor := 0.076 + 0.005 * i
		var at := foot + Vector2(0, -102 * factor)
		var tilt := sin(_phase * 2.0 + i * 4.0) * 0.047
		if t >= 0:
			index = BEAT[int(t * 16.0) % BEAT.size()]
			tilt = -_side * (0.16 + 0.2 * exp(-t * 5.0))
			pose.x = _side
			at += Vector2(_side * (195 + i * 46) * t, -(219 - i * 22) * t + sin(t * 23) * 3.0)
		var cut: Rect2 = CUTS[index]
		draw_set_transform(at, tilt, pose * factor)
		draw_texture_rect_region(WINGS, Rect2(cut.position - BODY[index], cut.size), cut,
				Color(0.91,0.97,1,1.0 - smoothstep(1.13,1.96,t)))
