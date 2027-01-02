extends "res://scripts/patrol/ClimbBell.gd"

# Uphill, the post stands below its clapper. Downhill it stands above.
# Fit the post, not the bronze, and thread the pull along the snow line.
const Land := preload("res://scripts/patrol/Relief.gd")
const Brass := preload("res://scripts/systems/ChoirBrass.gd")
const DARK := Color("#542832")
const GOLD := Color("#e29847")
const PARCHMENT := Color("#ffefb0")
var _post := 1.0
var _ends := PackedVector2Array()


func mount(box: Node2D, bed: PackedVector2Array, x: float, chapter: int) -> void:
	practice = true
	region = chapter
	var ground := Land.foot(bed, x)
	position = ground - box.position + Vector2.UP * 78
	_post = (Land.foot(bed, x - 62).y - box.position.y - position.y + 4) / (FRAME.size.y - EYE.y)
	for dx in [-40.0, 40.0]:
		var rise := Land.foot(bed, x + dx).y - ground.y
		_ends.append(Vector2(dx, 6 + rise))
	box.add_child(self)


func struck(rider_body: CharacterBody2D) -> bool:
	if not rider_body.attack_area.monitoring:
		return false
	var hub: Vector2 = bronze.get_child(0).position
	if Brass.cut_reaches(rider_body, bronze.to_global(hub)):
		return true
	for end in _ends:
		if Brass.cut_reaches(rider_body, bronze.to_global(hub + end), Vector2(8, 10)):
			return true
	return false


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(0.10, _post))
	draw_texture_rect_region(COURSE, Rect2(-EYE, FRAME.size), FRAME)


func _draw_bronze() -> void:
	super._draw_bronze()
	bronze.draw_set_transform(Vector2.ZERO)
	var hub: Vector2 = bronze.get_child(0).position
	for end in _ends:
		var knot := hub + end
		var thread := PackedVector2Array()
		for j in 13:
			var t := j / 12.0
			thread.append(hub + end * t + Vector2.DOWN * (sin(t * PI) * 5.0))
		bronze.draw_polyline(thread, DARK, 3.6, true)
		bronze.draw_polyline(thread, Color("#d54630"), 2.2, true)
		for j in range(2, 12, 3):
			bronze.draw_line(thread[j], thread[j + 1], Color("#e88455"), 1.2, true)
		var tilt := 2.0 * signf(end.x)
		var fringe := PackedVector2Array([knot, knot + Vector2(tilt - 4, 12), knot + Vector2(tilt + 4, 11)])
		bronze.draw_colored_polygon(fringe, Color("#ac2a28"))
		bronze.draw_line(knot, knot + Vector2(tilt - 1, 11), Color("#fa7444"), 1.4, true)
		bronze.draw_circle(knot, 4.8, DARK, true, -1, true)
		bronze.draw_circle(knot, 3.6, GOLD, true, -1, true)
		bronze.draw_circle(knot + Vector2(-1, -1), 1.7, PARCHMENT, true, -1, true)
