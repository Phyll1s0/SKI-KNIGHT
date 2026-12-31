extends Node2D

# Feet are the origin. In a bound the back feet kick out behind the hip,
# then tuck under the belly as the front legs reach for the next landing.
const RIM := Color("#425579")
const BLUE := Color("#9cb8d7")
const COAT := Color("#ecf5fb")
const LIGHT := Color("#fff5d9")

var _clock := 0.0
var _reach := 0.0
var _stride := 0.0
var _watch := false


func pose(dt: float, side: float, flight := -1.0, watch := false) -> void:
	_clock += dt
	_watch = watch
	_reach = 0.0 if flight < 0 else sin(PI * flight)
	_stride = _reach * cos(PI * flight)
	scale.x = absf(scale.x) * side
	queue_redraw()


func _oval(center: Vector2, radius: Vector2, tint: Color, angle := 0.0) -> void:
	draw_set_transform(center, angle, radius / 12.0)
	draw_circle(Vector2.ZERO, 12.0, tint, true, -1.0, true)


func _ear(root: Vector2, angle: float, fur: Color) -> void:
	var tip := Vector2.UP.rotated(angle)
	_oval(root + tip * 11, Vector2(4.4, 15.2), RIM, angle)
	_oval(root + tip * 10, Vector2(3.1, 12), fur, angle)
	_oval(root + tip * 9, Vector2(1.6, 9), Color("#dcaba9"), angle)


func _draw() -> void:
	var rise := (4 if _watch else 0) + sin(_clock * 3) * 0.85
	var hip := Vector2(-7 - 3 * _reach, -12 + 2 * _reach)
	var head := Vector2(10 + 6 * _reach, -24 - rise + 6 * _reach)
	if _reach < 0.05:
		_oval(Vector2.ZERO, Vector2(18, 3.0), Color(0.15, 0.18, 0.31, 0.28))
	# Far paws, back and tail.
	_oval(Vector2(9, -3), Vector2(6, 3), RIM)
	_oval(hip + Vector2(-12, -1), Vector2(6.8, 6.5), RIM)
	_oval(hip + Vector2(-12, -2), Vector2(5.8, 5.4), LIGHT)
	var body := hip.lerp(head, 0.39)
	var tilt := -0.5 + _reach * 0.39
	_oval(body, Vector2(18 + 3 * _reach, 12.6), RIM, tilt)
	_oval(body, Vector2(17 + 3 * _reach, 11.2), BLUE, tilt)
	_oval(body + Vector2(0, -2), Vector2(16 + 3 * _reach, 9.2), COAT, tilt)
	_oval(body + Vector2(0, -7), Vector2(11, 4), LIGHT, tilt)
	# Near leg, folding hock, and leading paw.
	var paw := Vector2(-4 - 24 * _stride, -2.8 - 4 * _reach)
	_oval(paw, Vector2(9, 3.4), RIM, -_stride)
	_oval(paw, Vector2(8, 2.1), COAT, -_stride)
	_oval(hip, Vector2(10.6, 9.6), BLUE)
	_oval(hip + Vector2(-1, -2), Vector2(9.5, 8.9), COAT)
	var lead := Vector2(9 + _reach * 5 - 9 * _stride, -8)
	_oval(lead, Vector2(3.8, 8.0), RIM, 0.42 * _stride - 0.35)
	_oval(lead, Vector2(2.7, 7.0), COAT, 0.42 * _stride - 0.35)
	# Black ear tips stay legible against bright banks. A copper bell
	# identifies the same youngster in daylight and in the moonlight.
	var flick := pow(maxf(0, cos(_clock * 2.1)), 25) * 0.32
	_ear(head + Vector2(-3, -5), -0.17 - _reach - flick, BLUE)
	_ear(head + Vector2(-6, -4), -0.56 - 0.8 * _reach + flick, COAT)
	_oval(head + Vector2(-3, 9), Vector2(10, 3), Color("#bb4635"), 0.38)
	_oval(head + Vector2(4, 13), Vector2(3.5, 3.5), Color("#955026"))
	_oval(head + Vector2(4, 12), Vector2(2.7, 2.7), Color("#ffd05e"))
	_oval(head, Vector2(11.3, 10.5), RIM)
	_oval(head, Vector2(10.1, 9.5), COAT)
	_oval(head + Vector2(7, 3), Vector2(5.7, 4.8), LIGHT)
	_oval(head + Vector2(12, 2), Vector2(1.9, 1.4), RIM)
	var eye := head + Vector2(4, -1)
	if fmod(_clock, 4.7) < 0.12:
		_oval(eye, Vector2(2.8, 0.8), RIM)
	else:
		_oval(eye, Vector2(2.5, 2.8), Color("#1e2843"))
		_oval(eye - Vector2(0.6, 1.0), Vector2.ONE, Color.WHITE)
	draw_set_transform(Vector2.ZERO)
