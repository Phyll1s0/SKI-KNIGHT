extends Node2D

const IMAGE := preload("res://assets/generated/foregrounds/paper_crane_bridge.png")
const Light := preload("res://scripts/effects/ReflectedLight.gd")
# Run from the folded tail all the way to the beak. Only the loose
# red ribbon extends past the edge of the actual one-way surface.
const TAIL := Vector2(56, 274)
const KNOT := Vector2(2152, 265)
const Cord := preload("res://scripts/effects/HaulGrip.gd")
const GOLD := Color("#ffda7c")
const RED := Color("#bf3034")
const INK := Color("#372a46")
var _wings: Array[Sprite2D] = []
var _rows: Array
var _hook: Vector2
var _roof: Vector2
var _time := 0.0
var _lit := 0.0
var _draft := 0.0
var _joined := false


func hang(hook: Vector2, roof: Vector2, rows: Array) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_rows = rows
	_hook = hook + Vector2.UP * 42
	_roof = roof + Vector2.DOWN * 65
	Cord.pulley(self, _roof + Vector2.RIGHT * 14)
	for i in 3:
		var wing := Sprite2D.new()
		wing.centered = false
		wing.texture = IMAGE
		wing.offset = -TAIL
		add_child(wing)
		_wings.append(wing)


func fly(dt: float, opening: float, joined: bool, lifting: bool) -> void:
	_time += dt
	_joined = joined
	_lit = opening
	_draft = move_toward(_draft, 1.0 if lifting else 0.0, dt * 3.75)
	for i in _wings.size():
		var part := _wings[i]
		var t := smoothstep(0, 1, opening)
		part.visible = t > 0
		if not part.visible:
			continue
		var rail: PackedVector2Array = _rows[i].surface
		var west := i == 0
		var a := rail[1] if west else rail[0]
		var b := rail[0] if west else rail[1]
		var way := -1.0 if west else 1.0
		part.position = a + Vector2(-way * 415, -170) * (1.0 - t)
		part.rotation = (b - a).angle() - (PI if west else 0.0) - way * (KNOT - TAIL).angle()
		part.rotation += way * sin(PI * t) * 0.15
		part.scale = Vector2(way, 1) * (a.distance_to(b) / TAIL.distance_to(KNOT))
		part.modulate.a = t
	queue_redraw()


func _draw() -> void:
	if _joined and _lit >= 1:
		for i in range(_wings.size(), _rows.size()):
			_sash(_rows[i].surface)
	var wind := sin(_time * 2.6)
	var eye := _hook + Vector2(wind * 7, -3 * cos(_time * 4))
	Cord.braid(self, _roof, eye)
	draw_circle(eye, 11, INK, true, -1, true)
	draw_circle(eye, 9, GOLD, true, -1, true)
	draw_circle(eye, 6, RED, true, -1, true)
	Light.glow(self, eye, Vector2(90, 75), Color("#ffc755c2"))
	if _lit < 1:
		var size := 0.063
		draw_set_transform(eye, -0.09 + wind * 0.08)
		draw_texture_rect(IMAGE, Rect2(Vector2(-1040, -274) * size, IMAGE.get_size() * size),
				false, Color(1, 1, 1, 1 - _lit))
		draw_set_transform(Vector2.ZERO)
	if _lit <= 0:
		return
	for i in 15:
		var t := fposmod(_time * (0.47 + _draft * 0.23) + i * 0.327, 1.0)
		var x := sin(i * 9.31 + t * 5.7) * (51 + t * 78)
		var p := _hook.lerp(_roof + Vector2.UP * 111, t) + Vector2.RIGHT * x
		var color := Color(GOLD if i % 3 else Color("#bbffff"), sin(t * PI) * _lit)
		draw_line(p, p + Vector2(-2 - cos(i + t * 5) * 6, -10 - _draft * 16), color, 2.4, true)
		Light.glow(self, p, Vector2(13, 23), color)


func _sash(rail: PackedVector2Array) -> void:
	var a := rail[0] + Vector2.DOWN * 4
	var b := rail[1] + Vector2.DOWN * 4
	draw_line(a, b, INK, 11, true)
	draw_line(a, b, RED, 8.5, true)
	var bias := (b - a).normalized().orthogonal() * 3.5
	draw_line(a + bias, b + bias, GOLD, 2, true)
	for pin in [a, b]:
		draw_circle(pin, 8, INK, true, -1, true)
		draw_circle(pin, 6, GOLD, true, -1, true)
		draw_circle(pin, 3, RED, true, -1, true)
