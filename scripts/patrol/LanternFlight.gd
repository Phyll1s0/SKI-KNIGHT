extends Node2D

const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const Paper := preload("res://scripts/effects/SkyLantern.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const LAKE := "tarn_sky_lights"
# Heights are from ski level. The first light rises on contact, the
# others take a hop. Each crest has its own run-up and its own drift.
const FLIGHTS := {
	"night_green": [[16930, 59], [18180, 139], [19110, 161]],
	"lantern_mile": [[1000, 62], [2060, 128], [3820, 155], [5530, 175]],
	"reed_house": [[16310, 60], [17730, 119], [19020, 161]],
	"bell_cap": [[1170, 132], [2040, 153], [3070, 62], [3910, 175]],
	"lantern_tarn": [[14450, 61], [15600, 156], [16440, 194], [17500, 128]],
	# Run down to the first bench before taking off. The hollow has to
	# catch the skis before the next lamp, even on an early jump.
	"racer_gate": [[1390, 62], [2420, 145], [3485, 121], [4270, 142]],
}

var _rider: CharacterBody2D
var _points := PackedVector2Array()
var _paper: Array[Paper] = []
var _up := PackedFloat32Array()
var _clock := 0.0
var _lit := 0
var _shine := false
var _lift := -1.0
var _origin := Vector2.ZERO
var _bank: Array[Paper] = []


static func dress(wing) -> void:
	if not FLIGHTS.has(wing.route.id):
		return
	var field := new()
	field.name = "PaperLights"
	field.z_index = -1
	field._rider = wing.rider
	wing.add_child(field)
	for pair in FLIGHTS[wing.route.id]:
		var point: Vector2 = Land.foot(wing.ground, pair[0]) + Vector2.UP * pair[1]
		field._points.append(point)
		field._up.append(-1.0)
		var lamp := Paper.new()
		lamp.position = point
		field._paper.append(lamp)
		field.add_child(lamp)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider) or not _rider.can_take_trail_action():
		return
	var at := to_local(_rider.global_position)
	visible = at.x > _points[0].x - 1160 and at.x < _points[-1].x + 1890
	if not visible:
		return
	_clock += dt
	_shine = _rider.is_on_floor() and _rider._brake_held and Gifts.active(Gifts.LAMP)
	for i in _points.size():
		var lamp := _paper[i]
		if not lamp:
			continue
		var anchor := _points[i]
		var age := _up[i]
		if age < 0:
			lamp.visible = absf(at.x - anchor.x) < 1160
			if not lamp.visible:
				continue
			var p := anchor + Vector2(13 * sin(2.3 * i + _clock), 8 * sin(_clock * 1.73 + i))
			var close := at - p
			var catch_light := _shine and absf(close.x) < 168 and close.y < 235 and close.y > -26
			# The two silk tails hang another 25 px below the paper.
			# A jumping skier can brush them from underneath.
			var tassel := not _rider.is_on_floor() and absf(close.x) < 41 and close.y > 0 and close.y < 84
			if catch_light or tassel or (absf(close.x) < 64 and absf(close.y) < 60):
				_release(i)
			lamp.float_on(p, _clock + 1.2 * i, 1.0 if catch_light else 0.0, 0.0)
		else:
			_up[i] += dt
			var t := _up[i]
			var move := Vector2(104 * t + sin(t * 2.3) * 43, -minf(t * 210, t * t * 213))
			lamp.float_on(anchor + move, _clock + 1.2 * i, 1.0, minf(1.0, t * 3.4))
			lamp.modulate.a = 1.0 - smoothstep(1.8, 2.9, t)
			if t > 3:
				lamp.queue_free()
				_paper[i] = null
	if _lift >= 0:
		_ascend(dt)
	queue_redraw()


func _release(i: int) -> void:
	_up[i] = 0
	_lit += 1
	var x := _points[i].x
	Patch.pack_drifts(get_parent(), x - 90, x + 1050)
	_rider.warm_runners()
	if _lit != _paper.size():
		SoundManager.play_page()
		return
	SoundManager.play_narrative_chime()
	_origin = _points[i]
	_lift = 0.0
	for j in 18:
		var lamp := Paper.new()
		lamp.z_index = -5
		lamp.hide()
		_bank.append(lamp)
		add_child(lamp)
	if get_parent().route.id == "lantern_tarn" and not GameManager.has_story_flag(LAKE):
		GameManager.set_story_flag(LAKE)
		SaveSystem.save()


func _ascend(dt: float) -> void:
	_lift += dt
	for i in _bank.size():
		var t := _lift - 0.078 * i
		if t < 0:
			continue
		var lamp := _bank[i]
		var dx := (i * 283) % 1090 - 370
		var phase := t + 5.13 * i
		var x := _origin.x + dx + t * 153 + sin(phase * 1.8) * 39
		var point := Vector2(x, _origin.y + 168 - t * (112 + i % 5 * 20))
		lamp.show()
		lamp.float_on(point, phase, 0.8, 0.85, 0.24 + i % 4 * 0.1)
		lamp.modulate.a = smoothstep(0, 0.45, t) * (1.0 - smoothstep(2.25, 3.5, t))
	if _lift > 5:
		for lamp in _bank:
			lamp.queue_free()
		_bank.clear()
		_lift = -1
		set_physics_process(false)


func _draw() -> void:
	for i in _points.size():
		if not _paper[i] or not _paper[i].visible or _up[i] > 1.7:
			continue
		var x := _points[i].x
		var foot := Land.foot(get_parent().ground, x)
		var heat := 1.0 - smoothstep(0.0, 1.6, _up[i]) if _up[i] >= 0 else 0.58
		Wash.glow(self, foot, Vector2(98, 36), Color(1, 0.63, 0.16, 0.65 * heat))
		var end := _paper[i].position + Vector2.DOWN * 39
		for j in 9:
			var t := fposmod(_clock * 0.97 + j * 0.33, 1.0)
			var p := foot.lerp(end, t)
			p.x += (12 if _shine else 28) * sin(2.4 * j + t * 5.3)
			draw_circle(p, (3.2 if _shine else 1.9) * sin(PI * t), Color(1, 0.89, 0.48, heat), true, -1, true)
