extends Node2D

const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const Paper := preload("res://scripts/effects/SkyLantern.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Cut := preload("res://scripts/systems/ChoirBrass.gd")
const Ferry := preload("res://scripts/patrol/LampFerry.gd")
const LAKE := "tarn_sky_lights"
const CORD := "挥剑断绳"
# Heights are from ski level. The first light rises on contact, the
# others take a hop or a cut. Each crest has its own run-up and drift.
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
var _lake: ShaderMaterial
var _flame := 0.0
var _last := Vector2.INF
var _updraft := 0.0


static func near_cord(key: String, x: float) -> bool:
	if Ferry.REACHES.has(key):
		var trip: Array = Ferry.REACHES[key]
		var end: Vector2 = trip[2]
		if x > minf(trip[1], end.x) - 251 and x < maxf(trip[1], end.x) + 251:
			return true
	for light in FLIGHTS.get(key, []):
		if absf(x - light[0]) < 179:
			return true
	return false


static func dress(wing) -> void:
	if not FLIGHTS.has(wing.route.id):
		return
	var field := new()
	field.name = "PaperLights"
	field.z_index = -1
	field._rider = wing.rider
	field.process_physics_priority = wing.rider.process_physics_priority + 1
	wing.add_child(field)
	if wing.route.id == "lantern_tarn":
		field._lake = ShaderMaterial.new()
		field._lake.shader = preload("res://scripts/effects/LakeLight.gdshader")
		field._flame = float(GameManager.has_story_flag(LAKE))
		field._lake.set_shader_parameter("flame", field._flame)
		wing.sky.material = field._lake
	for pair in FLIGHTS[wing.route.id]:
		var point: Vector2 = Land.foot(wing.ground, pair[0]) + Vector2.UP * pair[1]
		field._points.append(point)
		field._up.append(-1.0)
		var lamp := Paper.new()
		lamp.position = point
		field._paper.append(lamp)
		field.add_child(lamp)
	Ferry.moor(wing, field)


func kit_hint() -> String:
	var x := to_local(_rider.global_position).x
	var fish := get_parent().get_node_or_null("LampFerry") as Ferry
	if fish and fish._hot() and absf(x - fish.position.x) < 495:
		return "照铃　乘灯鲤升起，再跳上桥"
	for i in _points.size():
		if _up[i] < 0 and absf(x - _points[i].x) < 925:
			return "照铃　刹车放起头顶的天灯"
	return ""


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var at := to_local(_rider.global_position)
	var live: bool = _rider.can_link_trail_action(_last, at)
	_last = at
	if not live:
		_updraft = 0.0
		return
	if _updraft > 0.0:
		_updraft = 0.0 if _rider.is_on_floor() else maxf(0.0, _updraft - dt)
		if _updraft > 0:
			_rider.ease_descent(630)
	if _lake and _flame < 1:
		_flame = move_toward(_flame, float(_lit) / _points.size(), dt * 0.74)
		_lake.set_shader_parameter("flame", _flame)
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
			# Brush the silk on either a short or a long hop. Staying on
			# the snow takes a deliberate cut through the red lashing.
			var knot := _knot(p)
			var tied := knot.y > p.y + 47
			var hop := not _rider.is_on_floor() and absf(close.x) < 52 and close.y > 0 \
					and at.y < maxf(p.y + 84, knot.y - 2)
			var cut := tied and Cut.cut_reaches(_rider, to_global(knot), Vector2(30, 24))
			if catch_light or cut or hop or (absf(close.x) < 64 and absf(close.y) < 60):
				if cut:
					get_parent().world.lesson.learned(CORD)
				_release(i)
			elif tied and absf(close.x) < 292 and _rider.is_on_floor() and absf(at.y - knot.y) < 114:
				get_parent().world.lesson.suggest(self, "attack", CORD)
			lamp.float_on(p, _clock + 1.2 * i, 1.0 if catch_light or cut else 0.0, 0.0)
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


func _knot(at: Vector2) -> Vector2:
	return Land.foot(get_parent().ground, at.x) + Vector2.UP * 42


func _release(i: int) -> void:
	_up[i] = 0
	_lit += 1
	var x := _points[i].x
	Patch.pack_drifts(get_parent(), x - 90, x + 1050)
	_rider.warm_runners()
	# The lantern takes some of the drop when lit on a downhill leap.
	# A later jump or a missed lantern gets no protection.
	if not _rider.is_on_floor():
		_updraft = 1.24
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
		SaveSystem.save_trail_mark(LAKE)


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
		var clear := smoothstep(38.0, 143.0, point.distance_to(to_local(_rider.global_position)))
		lamp.modulate.a = smoothstep(0, 0.45, t) * (1.0 - smoothstep(2.25, 3.5, t)) * clear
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
		var knot := _knot(_paper[i].position)
		if _up[i] < 0 and knot.y > end.y + 8:
			var cord := PackedVector2Array([end, end.lerp(knot, 0.47) + Vector2(4 * sin(_clock * 2.0), 0), knot])
			draw_polyline(cord, Color("#81302f"), 4.3, true)
			draw_polyline(cord, Color("#ffd86b"), 1.8, true)
			draw_line(knot, foot, Color("#7b2537"), 3.0, true)
			draw_line(knot, foot, Color("#ffc167"), 1.15, true)
			for side in [-1, 1]:
				var tip := knot + Vector2(29 * side, 12 + 5 * sin(_clock * 5 + i))
				var bow := PackedVector2Array([knot, knot + Vector2(13 * side, 4), tip])
				draw_polyline(bow, Color("#722135"), 7, true)
				draw_polyline(bow, Color("#ec502b"), 4, true)
				draw_circle(tip, 3.2, Color("#ffbf63"), true, -1, true)
			draw_circle(knot, 8, Color("#773227"), true, -1, true)
			draw_circle(knot, 5, Color("#ffe68b"), true, -1, true)
		for j in 9:
			var t := fposmod(_clock * 0.97 + j * 0.33, 1.0)
			var p := foot.lerp(end, t)
			p.x += (12 if _shine else 28) * sin(2.4 * j + t * 5.3)
			draw_circle(p, (3.2 if _shine else 1.9) * sin(PI * t), Color(1, 0.89, 0.48, heat), true, -1, true)
