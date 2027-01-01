extends Node2D

# A ribbon hangs from the unmanned sleigh to the lower trail. Arrest
# the lantern under it, then jump. A lit lens catches the moving cord
# without the stop. The last leg is still a real escort on the roof.
const Land := preload("res://scripts/patrol/Relief.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Paper := preload("res://scripts/effects/SkyLantern.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const REACH := 115.0

var _rider: CharacterBody2D
var _roof := Vector2.ZERO
var _wick := Vector2.ZERO
var _paper := Paper.new()
var _clock := 0.0
var _waiting := false
var _flying := false
var _heat := 0.0
var _fade := 0.0
var _spark := 0.0


static func hang(relay: Node2D, wing, high: Vector2) -> void:
	var line := new()
	line.name = "SleighLanyard"
	line._rider = wing.rider
	line.process_physics_priority = relay.process_physics_priority + 1
	line.z_index = -1
	line._roof = high
	line._wick = Land.foot(wing.ground, high.x)
	line.add_child(line._paper)
	relay.add_child(line)


func _physics_process(dt: float) -> void:
	var relay := get_parent()
	if relay._home:
		queue_free()
		return
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_take_trail_action()
	visible = absf(foot.x - _wick.x) < 1160
	if not visible or not live:
		_waiting = false
		_flying = false
		_heat = 0.0
		return
	_clock += dt
	_spark = maxf(0, _spark - dt * 0.8)
	_fade = move_toward(_fade, 1.0 if (relay._aboard or relay._mooring) else 0.0, dt * 4)
	modulate.a = 1.0 - _fade
	if _flying:
		_ride()
	elif _fade < 0.01:
		_catch(foot, dt)
	var idle := _wick + Vector2(22 * sin(_clock * 2.1), -105 + 8 * cos(_clock * 2.4))
	var point := idle.lerp(_wick + Vector2(0, -62), _heat)
	if _flying:
		point = foot + Vector2(35, -57)
	_paper.float_on(point, _clock, maxf(_heat, _spark), _spark, 0.87)
	queue_redraw()


func _catch(foot: Vector2, dt: float) -> void:
	var lens := Gifts.active(Gifts.LAMP)
	var gap := absf(foot.x - _wick.x)
	var ready := _rider.is_on_floor() and gap < REACH and absf(foot.y - _wick.y) < 39
	if ready and (lens or _rider._brake_held):
		var before := _heat
		_heat = 1.0 if lens else minf(1, _heat + dt * 4.5)
		if _heat >= 1 and before < 1:
			SoundManager.play_clasp()
	elif not _rider.is_on_floor() and _waiting and gap < REACH + 19 and _heat >= 0.92 \
			and _rider.velocity.y < -457 and Input.is_action_pressed("jump"):
		_rider._wind_foot = Vector2.INF
		_rider.velocity.y = -sqrt(2.0 * _rider.gravity * (foot.y - _roof.y + 54))
		_rider.velocity.x = clampf(_roof.x - foot.x, -122, 122)
		_rider.trail_imprint.take_wind(_rider)
		_flying = true
		_spark = 1
		_heat = 0
		SoundManager.play_page()
	else:
		_heat = move_toward(_heat, 0, dt * 6)
	_waiting = ready


func _ride() -> void:
	if _rider.is_on_floor():
		_flying = false
	else:
		_rider.ease_descent(460)


func _draw() -> void:
	var eye := _roof + Vector2(-17, 3)
	var tail := _paper.position + Vector2.UP * 28
	var points := PackedVector2Array()
	for i in 17:
		var t := i / 16.0
		var curve := eye.lerp(tail, t)
		curve.x += 14 * sin(PI * t) * sin(4 * t + _clock * 2.4) * (1.0 - _heat)
		points.append(curve)
	draw_polyline(points, Color("#55202b"), 6.8, true)
	draw_polyline(points, Color("#e54a26"), 4.8, true)
	draw_polyline(points, Color("#ffd768"), 1.7, true)
	Wash.glow(self, _wick, Vector2(155, 34), Color(1, 0.57, 0.15, 0.44 + 0.37 * _heat))
	Wash.glow(self, eye, Vector2(97, 58), Color(1, 0.64, 0.18, 0.34 + _heat * 0.46))
	for i in 17:
		var t := fposmod(_clock * (0.64 + _heat) + i * 0.247, 1)
		var spark := _wick.lerp(eye, t)
		spark.x += (13 + i * 1.8) * sin(t * 7 + i)
		draw_circle(spark, 1.4 + _heat * 1.7, Color(1, 0.83, 0.44, sin(PI * t)))
