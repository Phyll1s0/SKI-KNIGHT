extends Node2D

# The three windows follow the west, middle and east stars in world
# order, even when the sleigh comes back from the other end.
const Film := preload("res://scripts/effects/MagicLantern.gd")
const Glow := Film.Glow
const Print := preload("res://scripts/effects/SkiPrint.gd")
const Album := preload("res://scripts/systems/RidgeAlbum.gd")
const TINT := Color("#81faff")
const AMBER := Color("#ffcc73")
const WIDTH := 338.0
const CENTER := Vector2(768, 692)
const WINDOWS := [Vector2(481, 820), Vector2(770, 820), Vector2(1060, 820)]
var _stars := PackedVector2Array()
var _taps: Array[Sprite2D] = []
var _clock := 0.0
var _car: Node2D
var _pulse := [0.0, 0.0, 0.0]
var _peers := [false, false, false]
var _lit := [false, false, false]
var _foot := Vector2.ZERO
var _air := PackedVector2Array()
var _flying := false
var _charge := 0.0
var _weight := 0.0
var _quay := 0.0
var _way := 1


func light(car: Node2D, stops: PackedVector2Array, caught: Array, deck: float) -> void:
	_quay = deck
	_car = car
	_stars = stops
	_lit = caught
	var hull := Film.cut(_car, Film.SLEIGH, CENTER, Vector2.ZERO, WIDTH)
	hull.show_behind_parent = true
	for i in 3:
		var shot: Dictionary = StoryLogManager.ridge_album.pictures.get(Album.STOPS[i], {})
		_peers[i] = shot.get("friend", false)
		_taps.append(Film.cut(self, Film.REEL, Vector2(1146, 324), stops[i], 71.0))


func catch_light(i: int) -> void:
	_pulse[i] = 1.0


func fly(foot: Vector2, dt: float, occupied: bool, pace: float, altitude: float) -> void:
	_clock += dt
	_foot = foot
	_flying = occupied
	if absf(pace) > 7.0:
		_way = int(signf(pace))
	_charge = move_toward(_charge, minf(1, absf(pace) / 440), dt * 3.3)
	_weight = altitude
	if _charge > 0.1:
		if _air.is_empty() or _air[-1].distance_squared_to(_car.position) > 38:
			_air.append(_car.position)
			if _air.size() > 34:
				_air.remove_at(0)
	else:
		_air.clear()
	for i in 3:
		_pulse[i] = maxf(0.0, _pulse[i] - dt * 0.91)
		_taps[i].rotation += dt * (0.48 + 0.64 * _pulse[i]) * (1 if i != 1 else -1)
		_taps[i].modulate = Color.WHITE if _lit[i] else Color("#b7eaff")
		# At the bottom of the hollow the stars are behind the top
		# of the arch. Let the high projection fade before it clips.
		_taps[i].modulate.a = 1.0 - smoothstep(470, 558, foot.y - _stars[i].y)
	queue_redraw()


func _draw() -> void:
	if not _car:
		return
	var linked := false not in _lit
	var tint := AMBER if linked else TINT
	var tail := Vector2.DOWN * 68.0
	# Two strips of polished ice behind the runners trace the actual
	# high and low turns. Discard the trail when a dock is reached.
	if _air.size() > 2:
		for k in range(1, _air.size()):
			var t := k / float(_air.size())
			var s0 := _air[k - 1] + tail
			var s1 := _air[k] + tail
			var size := (1 - t) * 18
			for sign_y in [-1, 1]:
				var shift := Vector2(0, sign_y * size)
				draw_line(s0 + shift, s1 + shift, Color(tint, 0.64 * t * _charge), t * 5.0 + 1.0, true)
			if k % 4 == 0:
				Glow.glow(self, s1, Vector2(57, 39), Color(tint, _charge * t * 0.47))
	var place := _car.position + tail
	if _car.position.y > _quay - 36:
		var rest := smoothstep(_quay - 36, _quay, _car.position.y)
		for side in [-1, 1]:
			var berth := Vector2(place.x + side * 74, _quay + tail.y + 3)
			Glow.glow(self, berth, Vector2(81, 6), Color(0.05, 0.17, 0.35, rest * 0.75))
	Glow.glow(self, place, Vector2(235, 87), Color(tint, 0.08 + _charge * 0.54))
	for i in 3:
		var p: Vector2 = _car.position + (WINDOWS[i] - CENTER) * (WIDTH / Film.SLEIGH.size.x)
		if _lit[i]:
			Glow.glow(self, p, Vector2.ONE * 48, Color(AMBER, 0.77))
			draw_circle(p, 7.5, Color("#ffefaf"))
			draw_circle(p, 4.6, Color("#fffbd7"))
		if absf(_foot.x - _stars[i].x) < 1370:
			_orbit(i, p)
	if not _flying:
		return
	var size := 1.0 - _weight
	for i in 14:
		var t := fposmod(1.08 * _clock + i / 14.0, 1.0)
		var pos := place + Vector2(118 * sin(i * 11.32), t * (19 + 78 * size))
		draw_circle(pos, 2.57 - t, Color(tint, 1 - t))


func _orbit(i: int, aperture: Vector2) -> void:
	var star := _stars[i]
	var amount := _taps[i].modulate.a
	if amount <= 0.0:
		return
	var tint := AMBER if _lit[i] else TINT
	var t: float = _pulse[i]
	var power := 0.53 + 0.13 * sin(4.0 * _clock + i)
	Glow.glow(self, star, Vector2.ONE * (86 + 84 * t), Color(tint, power * amount))
	if not _lit[i]:
		var r := _clock * 0.71
		for k in 3:
			var p := r + k * TAU / 3.0
			draw_arc(star, 44, p, p + 1.29, 16, Color(tint, amount * 0.78), 2.5, true)
			draw_circle(star + Vector2.RIGHT.rotated(p) * 44, 3.27, Color(Color.WHITE, amount))
	if t > 0:
		var bolt := star.lerp(aperture, 1.0 - t * t)
		Glow.glow(self, bolt, Vector2.ONE * 60, AMBER)
		draw_circle(bolt, 8.0, Color("#fffbdc"))
		draw_arc(star, 44 + (1 - t) * 106, 0, TAU, 56, Color(AMBER, t * 0.81), 3, true)
	if _peers[i] and (_lit[i] or _flying):
		var near := 1.0 - smoothstep(266, 379, _foot.y - star.y)
		if near > 0.0:
			_companion(i, star, tint, t, near)


func _companion(i: int, star: Vector2, tint: Color, t: float, near: float) -> void:
	var phase := 1.0 - t
	var gain := sin(PI * phase)
	var pos := star + Vector2(_way * (29 + 76 * gain), -79 - 7 * sin(_clock * 3 + i) - gain * 42)
	Glow.glow(self, pos, Vector2(103, 63), Color(tint, (0.45 + t * 0.31) * near))
	draw_set_transform(pos, 0, Vector2(_way, 1))
	var color := Color.WHITE.lerp(tint, 0.21)
	color.a = (0.90 + t * 0.10) * near
	var clip: Rect2
	match i:
		0:
			var k := int(_clock * 11) % 8
			clip = Print.Fox.FRAMES[k]
			draw_set_transform(pos + Vector2.DOWN * 26, 0, Vector2(_way, 1) * 0.262)
			draw_texture_rect_region(Print.Fox.COAT,
					Rect2(clip.position - Print.Fox.PAWS[k], clip.size), clip, color)
		1:
			clip = Print.Whale.POSES[Print.Whale.BREACH]
			draw_texture_rect_region(Print.Whale.SHEET, Rect2(-69,-41,138,82), clip, color)
		2:
			var k: int = Print.Dog.STRIDE[int(_clock * 10) % Print.Dog.STRIDE.size()]
			clip = Print.Dog.CUTS[k]
			draw_set_transform(pos + Vector2.DOWN * 26, 0, Vector2(_way, 1) * 0.25)
			draw_texture_rect_region(Print.Dog.SHEET,
					Rect2(clip.position - Print.Dog.ROOTS[k], clip.size), clip, color)
	draw_set_transform(Vector2.ZERO)
