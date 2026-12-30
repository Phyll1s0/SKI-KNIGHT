extends "res://scripts/enemies/IceBall.gd"

# A light tap shakes loose one ball of rime. Aim once, when the bell
# swings. Leaving the spot or jumping over the arc is always safe.
const FLIGHT := 1.2
var _start: Vector2
var _rise: Vector2
var _turn: Vector2
var _end: Vector2
var _trail := PackedVector2Array()


func toss(from: Vector2, skier: Vector2, ski_axis: Vector2) -> void:
	global_position = from
	_start = from
	_rise = from + Vector2(signf(ski_axis.x) * 156, -230)
	_turn = skier + ski_axis * 165 + Vector2.UP * 18
	_end = skier
	# The blade still detects the sphere, but it can never hit a body,
	# stagger the rider or award a real return against a passing enemy.
	area.monitoring = false
	lifetime = FLIGHT
	sprite.scale *= 1.25


func incoming() -> bool:
	return not returned and _timer >= FLIGHT * 0.63


func _physics_process(delta: float) -> void:
	_trail.append(global_position)
	if _trail.size() > 9:
		_trail.remove_at(0)
	if not returned and delta > 0.0:
		var t := minf(1.0, (_timer + delta) / FLIGHT)
		var step := _start.bezier_interpolate(_rise, _turn, _end, t) - global_position
		speed = step.length() / delta
		init(step)
	super._physics_process(delta)
	queue_redraw()


func _draw() -> void:
	var tint := Color("#ffce71") if returned else Color("#9deaff")
	for i in range(1, _trail.size()):
		var weight := float(i) / _trail.size()
		draw_line(to_local(_trail[i - 1]), to_local(_trail[i]), Color(tint, weight * 0.85), 3.5 * weight, true)


func send_back(limit: int) -> void:
	super.send_back(limit)
	_trail.clear()
	lifetime = 0.33
