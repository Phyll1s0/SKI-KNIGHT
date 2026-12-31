extends Node2D

# The two voices in the letter are high banks and small tracks in the snow.
# This line only lifts the latch. The coin still waits in the original box.
const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Bell := preload("res://scripts/patrol/ClimbBell.gd")
const Coffer := preload("res://scripts/patrol/TrailCoffer.gd")
const KEY := "twin_shadow_box"
const VOICE := Rect2(1152, 12, 384, 589)
const REACH := 94.0
const LIP := 158.0

var _box: Coffer
var _sites := PackedVector2Array()
var _beds: Array[PackedVector2Array] = []
var _notes := ""
var _last := Vector2.INF
var _played := ""


static func lay(room: Dictionary) -> void:
	if room.id != "shadow_box":
		return
	# Stop short of the four hanging bells. The low sword line remains open.
	var first := Land.shelf_at(room, Span.MOON, [1090,849, 1290,828, 1450,807, 1580,786, 1650,782])
	var last := Land.shelf_at(room, Span.MOON, [2760,803, 2910,786, 3060,784, 3160,773])
	room.moon_steps = [[room.ground, 775], [first, 1460], [room.ground, 2170], [room.ground, 2410], [last, 3000]]
	room.vistas = PackedVector2Array([Land.foot(first, 1460), Land.foot(last, 3000)])


static func dress(wing) -> void:
	if not wing.route.has("moon_steps"):
		return
	var box: Coffer = wing.marks[KEY]
	if box._opened or box._unlatched():
		return
	var steps := new()
	steps.name = "MoonSteps"
	steps._box = box
	for mark in wing.route.moon_steps:
		steps._sites.append(Land.foot(mark[0], mark[1]))
		steps._beds.append(mark[0])
		steps._notes += "小" if mark[0] == wing.ground else "大"
	steps.z_index = -1
	steps.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	wing.add_child(steps)


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_box) or _box._opened or _box._unlatched():
		queue_free()
		return
	var rider := _box.rider
	if not is_instance_valid(rider):
		return
	var at := to_local(rider.global_position) + Vector2.DOWN * 24
	var moved := _last.distance_squared_to(at) > 150 * 150
	_last = at
	if moved or rider._is_dead or rider.aboard_balloon or rider.is_traversing_depth():
		_clear()
		return
	var next := _played.length()
	var aim := _sites[next]
	var reach := LIP if _notes[next] == "大" else REACH
	if next and (at.x > aim.x + reach or at.x < _sites[next - 1].x - LIP):
		_clear()
		return
	if not rider.is_on_floor() or rider.velocity.x < 65 or absf(at.x - aim.x) > reach:
		return
	var bed := _beds[next]
	if at.x < bed[0].x or at.x > bed[-1].x or absf(Land.foot(bed, at.x).y - at.y) > 10:
		return
	_played += _notes[next]
	SoundManager.play_pipe(0 if _notes[next] == "大" else 4)
	queue_redraw()
	if _played == _notes:
		_box.answer_from_snow(_played)
		set_physics_process(false)
		var fade := create_tween()
		fade.tween_property(self, "modulate:a", 0.0, 0.5).set_delay(0.5)
		fade.tween_callback(queue_free)


func _clear() -> void:
	if not _played.is_empty():
		_played = ""
		queue_redraw()


func _draw() -> void:
	for i in _sites.size():
		var large := _notes[i] == "大"
		var tint := Color("#ffe4a6") if large else Color("#b6f3ff")
		var lit := i < _played.length()
		var bed := _beds[i]
		var foot := _sites[i]
		var step := 32 if large else 23
		for j in range(-2, 3):
			var x := foot.x + step * j
			var slope := (Land.foot(bed, x + 9) - Land.foot(bed, x - 9)).angle()
			var mark := Land.foot(bed, x) + Vector2.DOWN * (5 if j % 2 else 10)
			draw_set_transform(mark, slope, Vector2(1.0 if large else 0.72, 0.38))
			draw_circle(Vector2.DOWN * 3, 10, Color("#ecf5ff", 0.74), true, -1, true)
			draw_circle(Vector2.ZERO, 10, Color("#475687", 0.76), true, -1, true)
			draw_circle(Vector2(2, 1), 8, tint if lit else Color("#8798c1"), true, -1, true)
		var size := Vector2(38, 58) if large else Vector2(26, 40)
		draw_set_transform(foot + Vector2.UP * (size.y * 0.5 + 11))
		for k in range(12, 0, -1):
			draw_circle(Vector2.ZERO, size.y * (0.32 + k * 0.052), Color(tint, 0.094 if lit else 0.03))
		draw_texture_rect_region(Bell.CHIMES, Rect2(-size * 0.5, size), VOICE,
			Color(1.9, 1.39, 1.02) if lit else tint)
