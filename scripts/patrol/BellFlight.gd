extends Node2D

# Pass through two hanging bells on the fold, then skim two smaller
# ones in the valley. The original bells on the chest still work.
const Bell := preload("res://scripts/patrol/ClimbBell.gd")
const Coffer := preload("res://scripts/patrol/TrailCoffer.gd")
const Crane := preload("res://scripts/effects/CraneKite.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const SITES := [4800, 6780, 8930, 10840]
const KEY := "twin_fold_closet"
const LARGE := Color("#ffbd54")
const SMALL := Color("#69e3ff")

var _box: Coffer
var _ground: PackedVector2Array
var _line := PackedVector2Array()
var _bird := Crane.new()
var _time := 0.0
var _swings := PackedFloat32Array()
var _played := ""
var _flight := 0.0


static func hang(wing) -> void:
	var box: Coffer = wing.marks[KEY]
	var choir := new()
	choir.name = "BellFlight"
	choir._box = box
	choir._ground = wing.ground
	var first: PackedVector2Array = wing.route.exposure.runs[0]
	for i in SITES.size():
		var high := i < 2
		var p := Land.foot(first if high else wing.ground, SITES[i])
		choir._line.append(p + Vector2.UP * (52 if high else 36))
		choir._swings.append(0)
	choir._bird.scale = Vector2.ONE * 0.68
	choir.add_child(choir._bird)
	choir.z_index = -1
	choir.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	wing.add_child(choir)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_box) or not is_instance_valid(_box.rider):
		return
	var rider := _box.rider
	if SceneManager.is_world_input_blocked() or rider.aboard_balloon or rider.is_traversing_depth():
		return
	if rider._is_dead:
		_played = ""
		return
	var foot := to_local(rider.global_position) + Vector2.DOWN * 24
	if foot.x < _line[0].x - 1820 or foot.x > _line[-1].x + 1900:
		return
	_time += dt
	var done := _box._unlatched() or _box._opened
	if not done and _played.length() < _line.size() and rider._hurt_control_timer <= 0:
		_listen(foot, rider)
	if done:
		_flight = minf(1.0, _flight + dt * 0.64)
	for i in _swings.size():
		_swings[i] = maxf(0, _swings[i] - dt * 0.76)
	_follow(foot.x)
	queue_redraw()


func _listen(foot: Vector2, rider: CharacterBody2D) -> void:
	var i := _played.length()
	var delta := foot - _line[i]
	if absf(delta.x) > 104:
		return
	if i < 2:
		# High enough to thread the amber hoop. Straight skiing below it
		# and crossing on a higher balcony must both leave it alone.
		if delta.y < -33 or delta.y > 71 or Land.foot(_ground, foot.x).y - foot.y < 32:
			return
		_played += "大"
	else:
		if not rider.is_on_floor() or absf(foot.y - Land.foot(_ground, foot.x).y) > 8:
			return
		_played += "小"
	_swings[i] = 1
	SoundManager.play_pipe(0 if i < 2 else 4)
	if _played.length() == _line.size():
		_box.answer_from_snow(_played)


func _follow(x: float) -> void:
	# The crane crosses the open bay between the stone arches. Its two
	# streamers lie just above the ski line of the next bell.
	var here := clampf(x + 236, _line[0].x - 745, _line[-1].x + 1450)
	var a := _line[0]
	var b := _line[-1]
	for p in _line:
		if p.x < here:
			a = p
		else:
			b = p
			break
	var y := lerpf(a.y, b.y, smoothstep(7010, 7980, here) if a == _line[1] else
			clampf((here - a.x) / maxf(1, b.x - a.x), 0, 1))
	if here > 7900 or here < _line[0].x - 490:
		y = Land.foot(_ground, here).y - 50
	var above := y - 44 + 11 * sin(_time * 3.3)
	var point := Vector2(here + 433 * _flight, above - 168 * _flight)
	_bird.glide(point, 1, _time * 5.6, -0.3 * _flight + 0.06 * cos(_time * 4), 0.66)


func _draw() -> void:
	for i in _line.size():
		var high := i < 2
		var lit := i < _played.length() or _box._unlatched()
		var pulse := _swings[i]
		var aim := i == _played.length() and not lit
		var p := _line[i]
		var tint := LARGE if high else SMALL
		var radius := 51 if high else 32
		var angle := (0.06 + 0.75 * pulse) * sin(_time * 8 + i * 0.71)
		var pivot := p + Vector2.UP * radius
		draw_set_transform(pivot, angle)
		var at := Vector2.DOWN * radius
		var reach := (1.13 + 0.13 * sin(4 * _time)) if aim else 0.92
		var alpha := 0.94 if lit else (0.68 if aim else 0.27)
		Wash.glow(self, at, Vector2(112, 102) * reach, Color(tint, alpha))
		draw_arc(at, radius, 0, TAU, 52, Color("#473249"), 6, true)
		draw_arc(at, radius, 0, TAU, 52, tint, 2.4, true)
		if pulse > 0:
			draw_arc(at, radius + 74 * (1.0 - pulse), 0, TAU, 56, Color(tint, pulse), 2, true)
		var rect := Rect2(384, 12, 384, 589)
		var size := 0.137 if high else 0.083
		var color := Color("#ffe293") if high else Color("#aff6ff")
		draw_texture_rect_region(Bell.CHIMES, Rect2((rect.position - Bell.PIVOTS[1]) * size,
				rect.size * size), rect, color * (1.43 if lit else 1.06))
		draw_set_transform(Vector2.ZERO)
		draw_line(pivot, pivot + Vector2.UP * 25, Color("#41273d"), 4, true)
		draw_line(pivot, pivot + Vector2.UP * 25, tint, 1.9, true)
		draw_circle(pivot + Vector2.UP * 26, 4.3, tint, true, -1, true)
