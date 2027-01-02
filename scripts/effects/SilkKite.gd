extends Node2D

# The traveller loads a silk cable between the left mill and the working
# tower. The kite holds the middle up. The two spools, the kite bridle and
# the little carriage are all tied to points on the same curve.
const ART := preload("res://assets/generated/foregrounds/silk_swallow.png")
const BIRD := Rect2(10, 16, 1516, 580)
const TRUCK := Rect2(558, 668, 420, 339)
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const CORD := Color("#472035")
const BRASS := Color("#ffce75")
const RED := Color("#c13628")
var start: Vector2
var finish: Vector2
var hand := Vector2.INF
var time := 0.0
var load_at := 0.0
var tension := 0.0
var open := 0.0
var _truck: Sprite2D
var _kite: Sprite2D
var _glow := 0.0
var _angle := 0.0


func _part(piece: Rect2, pin: Vector2, ratio: float) -> Sprite2D:
	var art := Sprite2D.new()
	art.texture = ART
	art.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.region_enabled = true
	art.region_filter_clip_enabled = true
	art.region_rect = piece
	art.centered = false
	art.offset = piece.position - pin
	art.scale = Vector2.ONE * ratio
	add_child(art)
	return art


func rig(a: Vector2, b: Vector2) -> void:
	start = a
	finish = b
	z_index = -2
	_kite = _part(BIRD, Vector2(768, 538), 0.262)
	_truck = _part(TRUCK, Vector2(766, 963), 0.142)
	_truck.z_index = 4


func line(t: float) -> Vector2:
	var point := start.lerp(finish, t)
	var wind := sin(time * 2.6 + t * 3.2) * 7 + 4 * sin(time * 3.8 - t * 11.0)
	var sag := maxf(0.0, 1.0 - absf(load_at - t) * 7)
	return point + Vector2.UP * (209.0 + wind - 12.0 * sag * tension) * sin(PI * t) * open


func set_load(dt: float, grip: Vector2, riding: bool, near: bool) -> void:
	time = fposmod(time + dt, TAU * 10)
	open = minf(1.0, open + dt * 1.3)
	modulate.a = smoothstep(0.0, 0.62, open)
	tension = move_toward(tension, float(riding), dt * 6.0)
	_glow = move_toward(_glow, float(near), dt * 4.0)
	load_at = clampf((grip.x - start.x) / (finish.x - start.x), 0.0, 1.0)
	hand = grip
	var velocity := (grip.x - _truck.position.x) / maxf(dt, 0.001)
	_angle = move_toward(_angle, clampf(velocity / 5000.0, -0.25, 0.25), dt * 1.58)
	_truck.position = grip
	_truck.rotation = _angle
	_kite.position = line(0.5) + Vector2(12 * sin(time * 1.7), -28 - 6 * cos(time * 2.0))
	_kite.rotation = 0.074 * sin(time * 2.3) + 0.049 * cos(time * 1.1)
	queue_redraw()


func _cord(a: Vector2, b: Vector2) -> void:
	draw_line(a, b, CORD, 4.0, true)
	draw_line(a, b, BRASS, 1.6, true)


func _draw() -> void:
	if not hand.is_finite():
		return
	var eye := hand + Vector2.UP.rotated(_truck.rotation) * 26.0
	var cable := PackedVector2Array()
	for j in 95:
		var t := j / 94.0
		# Bend locally at the trolley. Keep the terminal knots fixed.
		var pull := 1.0 - smoothstep(0, 0.05, absf(load_at - t))
		pull *= smoothstep(0, 0.023, minf(t, 1.0 - t))
		cable.append(line(t) + (eye - line(load_at)) * pull)
	draw_polyline(cable, CORD, 6.7, true)
	draw_polyline(cable, RED, 4.5, true)
	draw_polyline(Transform2D(0.0, Vector2.UP * 1.5) * cable, BRASS, 1.7, true)
	for n in [32, 47, 62]:
		_cord(_kite.position, cable[n])
		draw_circle(cable[n], 4.0, BRASS, true, -1, true)
	for i in 11:
		var a := fposmod((i + time * 2.2) / 11.0, 1.0)
		var center := line(a) + Vector2.UP * (7 + 2 * sin(i + time * 2.2))
		draw_line(center, center + Vector2.RIGHT * (15 + sin(i) * 8), Color("#ffe69c9c"), 1.5, true)
	if load_at < 0.053 or load_at > 0.947:
		_cord(line(load_at), eye)
	Wash.glow(self, hand, Vector2(79, 67), Color(BRASS, _glow * 0.65))
	Wash.glow(self, _kite.position + Vector2.UP * 55, Vector2(385, 190),
			Color(Color("#ffc867"), 0.25 + 0.19 * tension))
