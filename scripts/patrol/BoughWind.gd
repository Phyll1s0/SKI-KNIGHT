extends Node2D

# Snow shaken from a high bough damps the first descent. A pass
# underneath it, a second drop, a carriage or a rescue can't carry it on.
const Land := preload("res://scripts/patrol/Relief.gd")
var _rider: CharacterBody2D
var _rails: Array[PackedVector2Array]
var _last := Vector2.INF
var _catch := 0.0
var _clock := 0.0


static func attach(wing, rails: Array[PackedVector2Array]) -> void:
	var leaves := new()
	leaves._rider = wing.rider
	leaves._rails = rails
	leaves.process_physics_priority = wing.rider.process_physics_priority + 2
	leaves.z_index = -1
	leaves.hide()
	wing.add_child(leaves)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var warp := foot.distance_squared_to(_last) > 159 * 159
	_last = foot
	hide()
	if warp or not _rider.can_take_trail_action():
		_catch = 0
		return
	if _rider.is_on_floor():
		_catch = 0
		for limb in _rails:
			# The centre can pass the tip while the back of the capsule
			# still bears weight. Use the last actual point of the bough.
			var heel := Land.foot(limb, clampf(foot.x, limb[0].x, limb[-1].x))
			if absf(foot.x - heel.x) <= 18 and absf(foot.y - heel.y) <= 14:
				_catch = 3.2
				break
	elif _catch > 0:
		_catch = maxf(0, _catch - dt)
		if _rider.velocity.y > 290:
			_rider.ease_descent(426)
			_clock = fposmod(_clock + dt, TAU * 32)
			show()
			queue_redraw()


func _draw() -> void:
	for j in 23:
		var t := fposmod(_clock * 1.5 + j * 0.71, 1.0)
		var p := _last + Vector2((31 + 53 * t) * sin(j * 12.7 + _clock * 3), 18 - 144 * t)
		var ink := Color("#ffc967") if j % 3 == 0 else Color("#db5628")
		ink.a = sin(PI * t)
		var side := Vector2.RIGHT.rotated(_clock * 7 + j)
		draw_line(p - 4 * side, p + 4 * side, ink, 3.6, true)
		draw_circle(p + Vector2(7,7), 2.1, Color(Color.WHITE, ink.a), true, -1, true)
