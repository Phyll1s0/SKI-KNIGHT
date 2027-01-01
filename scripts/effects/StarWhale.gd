extends Node2D

const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const Light := preload("res://scripts/effects/StarChart.gd")
const SHEET := preload("res://assets/generated/animation/star_whale.png")
enum { REST, RISE, SURGE, BREACH, COAST, DIVE }
const POSES := [
	Rect2(3,160,503,206), Rect2(511,120,507,316),
	Rect2(22,588,484,255), Rect2(511,605,504,309),
	Rect2(6,1126,504,275), Rect2(513,1058,504,378)
]
# The three pieces of ice are part of the fluke animation. Anchor the
# longest one just under the floating sheet of snow in all six poses.
const ICE := [
	Vector2(303,171), Vector2(816,151), Vector2(282,655),
	Vector2(791,626), Vector2(302,1138), Vector2(841,1129)
]
const SEA := Color("73e3fe")
const GOLD := Color("ffda79")
var _body := Sprite2D.new()
var _time := 0.0
var _crest := 0.0
var _motion := 0.0
var _flash := 0.0


func _init() -> void:
	_body.texture = SHEET
	_body.centered = false
	_body.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_body.region_enabled = true
	_body.region_filter_clip_enabled = true
	_body.show_behind_parent = true
	add_child(_body)
	swim(0, 0, REST)


func swim(phase: float, angle: float, pose: int) -> void:
	_time = phase
	_body.rotation = angle
	_body.position = Vector2(-24, 4 * sin(3.1 * phase))
	_body.region_rect = POSES[pose]
	_body.offset = _body.region_rect.position - ICE[pose]
	_body.scale = Vector2.ONE * (1.35 if pose == SURGE else 1.31)
	queue_redraw()


func carry(phase: float, rise: float, speed: float, span: float, signal_light: float) -> void:
	_crest = span
	_motion = speed
	_flash = signal_light
	var pose := REST
	if rise > 0.6:
		pose = BREACH
	elif rise > 0.28:
		pose = SURGE
	elif rise < -0.68:
		pose = DIVE
	elif speed > 0.32:
		pose = COAST
	elif rise > 0.06:
		pose = RISE
	swim(phase, 0.024 * sin(phase * 2.7) - rise * 0.105, pose)


func _draw() -> void:
	var shine := SEA.lerp(GOLD, _flash)
	if _crest > 0:
		Wash.glow(self, Vector2(0, 19), Vector2(192, 78), Color(shine, 0.69))
		var left := Vector2.LEFT * _crest
		var right := Vector2.RIGHT * _crest
		const Firn := preload("res://scripts/systems/Firn.gd")
		for i in 13:
			var p := left.lerp(right, (i + 0.5) / 13.0)
			var q := p + Vector2(-10 + 7 * sin(i * 9.2), 29 + 12 * cos(i * 4.1))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-11,0), p + Vector2(10,0), q]),
					Color(shine, 0.44 + 0.3 * sin(i * 5.3)))
		Firn.crest(self, PackedVector2Array([left, right]), 52, Color("c2eaff"), true)
		for end in [left, right]:
			Light.star(self, end, 9.0, GOLD, _time)
	# Fine bubbles in the current run along the flank and break at the tail.
	for i in 27:
		var age := fposmod(i * 0.223 + _time * (0.30 + 0.52 * _motion), 1)
		var bubble := Vector2(-218 - age * (62 + 208 * _motion),
				76 - 95 * age + 58 * sin(i * 2.1 + _time * 1.5))
		draw_circle(bubble, 2.9 + 1.5 * cos(7.7 * i), Color(shine, 0.74 * sin(PI * age)), false, 1.6, true)
	# One long plume followed by two short puffs at the blowhole.
	var beat := fposmod(_time, 3.4)
	var start := 1.76 if beat > 1.76 else (1.18 if beat > 1.18 else 0.0)
	var spout := 1.0 if start == 0 else 0.49
	var t := (beat - start) / spout
	if t >= 1:
		return
	var jet := _body.transform * Vector2(94, 39)
	for i in 33:
		var f := clampf(t * 1.53 - float(i) / 57.0, 0.0, 1.0)
		if f <= 0 or f >= 1:
			continue
		var p := jet + Vector2(65 * cos(63.63 * i) * f * f - f * _motion * 62,
				f * (-362 + 198 * f + 28 * sin(2.71 * i))) * spout
		var drop := Color(shine.lerp(Color.WHITE, 0.6), 0.88 * sin(PI * f))
		draw_line(p, p + Vector2(4 * cos(i), 9 * (1 - f)), drop, 2.9, true)
