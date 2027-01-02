extends Node2D

# A short sail at each blue pennant. Give the skier a band of usable
# speeds, not a scripted landing. Tapping jump, turning back and braking
# remain ordinary air controls. A fall without jumping never gets a push.
var _post := Vector2.ZERO
var _age := 1.0
var _wind := 0.0


func _ready() -> void:
	z_index = -1
	set_process(false)


func assist(run: Node2D, rider: CharacterBody2D) -> void:
	if not rider._wind_foot.is_finite() or not rider.can_take_trail_action() \
			or rider.velocity.y >= 0 or Input.get_axis("move_left", "move_right") < 0.25:
		return
	var lip := run.to_local(rider._wind_foot)
	for i in run.course.size() - 1:
		var d: Vector3 = run.course[i]
		var back := d.x + d.z - lip.x
		if back < -14 or back > 124 or absf(lip.y - d.y) > 54: continue
		var target: Vector3 = run.course[i + 1]
		var foot := run.to_local(rider.global_position) + Vector2.DOWN * 24
		var drop := target.y - foot.y - (24.0 if run._moving(i + 1) else 0.0)
		var g: float = rider.gravity
		var lift := -rider.velocity.y
		var square := lift * lift + 2.0 * g * drop
		if square <= 0.0 or foot.y < lip.y - 85: return
		var air := (lift + sqrt(square)) / g
		var gap := target.x - foot.x
		var near := 61.0 if run._moving(i + 1) else 45.0
		var far := minf(target.z * 0.35, 343.0)
		if run._moving(i + 1): far = maxf(far, near)
		rider.velocity.x = clampf(rider.velocity.x, (gap + near) / air, (gap + far) / air)
		rider._wind_foot = Vector2.INF
		_wind = rider.velocity.x
		_post = Vector2(d.x + d.z - 58, lip.y - 57)
		_age = 0.0
		set_process(true)
		queue_redraw()
		return


func _process(dt: float) -> void:
	_age = minf(_age + dt, 0.66)
	if _age >= 0.66: set_process(false)
	queue_redraw()


func _draw() -> void:
	for i in 13:
		var t := _age - i * 0.015
		if t <= 0 or t >= 0.48: continue
		var p := _post + Vector2(t * _wind * 1.32, -63 * sin(t * 4.3) + sin(i * 4.13) * 21)
		var color := Color("#fff1bd") if i % 3 == 2 else Color("#e5fcff")
		color.a = 0.83 * sin(PI * t / 0.48)
		draw_line(p, p + Vector2(12 + i % 4, -4 + t * 14), color, 1.6, true)
