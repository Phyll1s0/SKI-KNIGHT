extends Node2D

const Impact := preload("res://scripts/systems/BladeImpact.gd")
const SILVER := Color("#c9eafa")
const HONEY := Color("#ffcc79")
const ICE := Color("#80eeea")
var hit: Impact
var age := 0.0
var duration := 0.16


func play(host: Node, result: Impact) -> void:
	hit = result
	z_index = 18
	host.add_child(self)
	global_position = hit.point
	var side := -1.0 if hit.direction.x < 0.0 else 1.0
	rotation = hit.direction.angle() - (PI if side < 0.0 else 0.0)
	scale = Vector2(side, 1.0) * (1.16 if hit.heavy or hit.lethal else 1.0)
	if hit.kind in [Impact.Kind.ANSWER, Impact.Kind.BREAK]:
		duration = 0.23
	SoundManager.play_contact(hit)


func _process(delta: float) -> void:
	age += delta
	if age >= duration:
		queue_free()
	else:
		queue_redraw()


func _draw() -> void:
	var t := smoothstep(0.012, duration, age)
	var glint := 1.0 - smoothstep(0.02, 0.085, age)
	match hit.kind:
		Impact.Kind.ARMOUR:
			# A caught blade sheds its sparks back toward the rider.
			draw_arc(Vector2(9, 0), 10.0 + t * 4.0, PI - 1.18, PI + 1.18, 14,
				Color(SILVER, 0.95 * (1.0 - t)), 2.4 - t, true)
			_splinters(PI + 0.36, 0.86, 4, 20.0, SILVER, t)
		Impact.Kind.BREAK:
			_splinters(-0.37, 1.02, 5, 42.0, ICE, t)
			_splinters(PI + 0.65, 0.8, 3, 27.0, SILVER, t)
		Impact.Kind.ANSWER:
			_splinters(-0.45, 0.56, 5, 42.0, HONEY, t)
			_splinters(PI - 0.43, 0.13, 2, 13.0, HONEY, t)
		_:
			_splinters(-0.36, 0.61, 4, 26.0, HONEY if hit.heavy else SILVER, t)
	if glint > 0.0:
		var ray := Vector2(4, -10) if hit.kind == Impact.Kind.ARMOUR else Vector2(14, -7)
		var tail := -ray
		if hit.kind == Impact.Kind.ANSWER:
			ray *= 1.36
			tail *= 0.42
		draw_colored_polygon(PackedVector2Array([tail, Vector2(-2, -1.7), ray,
			Vector2(2, 1.7)]), Color(1.0, 0.99, 0.91, glint))


func _splinters(center: float, spread: float, count: int, reach: float, ink: Color, t: float) -> void:
	for i in count:
		var angle := center + spread * (2.0 * i / (count - 1) - 1.0)
		var axis := Vector2.from_angle(angle)
		var length := reach * (0.7 + float(i * 7 % 11) * 0.045)
		var drift := Vector2.DOWN * 11.0 * t * t
		var root := axis * length * t + drift
		var tip := axis * length * (0.48 + t * 0.72) + drift
		var wing := axis.orthogonal() * (1.45 - t * 1.1)
		draw_colored_polygon(PackedVector2Array([root + wing, tip, root - wing]), Color(ink, 1.0 - t))
