extends StaticBody2D

# A stroke at the amber core opens the nearest face. Each landing sends
# the fault up another level. The float lets a skier ride the spring
# through the whole seam without stopping to strike it.
const Rock := preload("res://scripts/effects/Quartz.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Blade := preload("res://scripts/systems/ChoirBrass.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Lesson := preload("res://scripts/ui/SlopeLesson.gd")
const STRIKE := "击开晶阶"
const CLIMB := "踏上晶阶"
const HALF := 113.0
const BEDS := {
	"cirque_bivouac": [5788, Vector2(5640, 833), Vector2(5572, 724)],
	"horsehead": [13798, Vector2(13942, 936), Vector2(14104, 823)],
	"standpipe": [9355, Vector2(9216, 1086), Vector2(9370, 962)],
	"vent_gorge": [15480, Vector2(15625, 956), Vector2(15451, 834)],
	"flame_basin": [9170, Vector2(9037, 1050), Vector2(9209, 937)],
	"bell_water": [10960, Vector2(11103, 1007), Vector2(11278, 907)]
}
const GALLERIES := {"flame_basin": "standpipe", "bell_water": "vent_gorge"}
var lesson: Lesson
var _rider: CharacterBody2D
var _site: String
var _foot: Vector2
var _core: Rock
var _shell: Rock
var _faces: Array[CollisionShape2D] = []
var _stone: Array[Rock] = []
var _height := PackedFloat32Array()
var _time := 0.0
var _open := 0
var _burst := 0.0
var _jet := Vector2.ZERO
var _spring := false


static func cirque(host: Node2D, rider: CharacterBody2D, snow: PackedVector2Array) -> void:
	_fit(host, rider, snow, "cirque_bivouac")


static func dress(wing) -> void:
	var key: String = wing.route.id
	if not BEDS.has(key):
		return
	if GALLERIES.has(key) and not GameManager.has_story_flag("quartz_" + GALLERIES[key]):
		return
	_fit(wing, wing.rider, wing.ground, key)


static func _fit(host: Node2D, rider: CharacterBody2D, snow: PackedVector2Array, key: String) -> void:
	var steps := new()
	steps._rider = rider
	steps._site = key
	if key == "cirque_bivouac":
		steps.lesson = Lesson.new()
		host.get_parent().add_child(steps.lesson)
	else:
		steps.lesson = host.world.lesson
	steps.name = "QuartzStair"
	steps.process_physics_priority = rider.process_physics_priority + 1
	steps.add_to_group("growing_ice")
	steps.z_index = -1
	host.add_child(steps)
	steps._bed(snow)


func _bed(snow: PackedVector2Array) -> void:
	var plan: Array = BEDS[_site]
	_foot = Land.foot(snow, plan[0])
	var dir := signf(plan[1].x - _foot.x)
	var bright := GALLERIES.has(_site)
	var known := bright or GameManager.has_story_flag("quartz_" + _site)
	var width := 581.0
	match _site:
		"cirque_bivouac": width = 439
		"horsehead": width = 382
		"vent_gorge": width = 464
		"bell_water": width = 483
	var foot := _foot + Vector2(-34 * dir, 105)
	_shell = Rock.mineral(self, Rock.SHELL, foot, width, -5)
	_shell.flip_h = dir < 0
	if _site == "vent_gorge":
		_shell.flip_v = true
		_shell.position.y = 1054
		preload("res://scripts/patrol/GlassRun.gd").drips(self,
				PackedVector2Array([Vector2(15250, 711), Vector2(15450, 711)]), snow, 15290, 15410)
	_shell.self_modulate = Color("#fdd5a2") if bright else Color("#b5cded")
	for i in [-1, 1]:
		var root := Land.foot(snow, _foot.x + i * (415 if i == dir else 329))
		var shaft := Rock.mineral(self, Rock.AMETHYST, root + Vector2.DOWN * 29, 210 if i == dir else 279, -4)
		shaft.flip_h = i > 0
		shaft.self_modulate = Color("#ffbe83") if bright else Color("#989bd7")
	_core = Rock.mineral(self, Rock.SUN, _foot + Vector2.DOWN * 9, 106, 0)
	for i in range(1, plan.size()):
		var at: Vector2 = plan[i]
		var slab := RectangleShape2D.new()
		slab.size = Vector2(2 * HALF, 11)
		var face := CollisionShape2D.new()
		face.shape = slab
		face.position = at + Vector2.DOWN * 5.5
		face.one_way_collision = true
		face.one_way_collision_margin = 3
		face.disabled = not known
		add_child(face)
		_faces.append(face)
		var crystal := Rock.mineral(self, Rock.ICE, at, HALF * 2 + 8, -1)
		crystal.flip_h = i > 1
		crystal.self_modulate = Color("#ffd2a6") if bright else Color.WHITE
		_stone.append(crystal)
		_height.append(1.0 if known else 0.0)
		crystal.shine(0, 0.5, _height[-1])
	if bright:
		var gallery = get_parent()
		gallery.lamps.append(_core)
		gallery.lamps.append(_stone.back())
		preload("res://scripts/systems/PassLantern.gd").spill(self, _foot + Vector2.UP * 104,
				Vector2(629, 490), Color("#ffbb68"), 0.85, -7, -2)
	if known:
		_open = _faces.size()


func survey_crossing(paper, id: String) -> void:
	for i in _faces.size():
		var point := _stone[i].global_position
		paper.add_ice_span(id, _faces[i], point - Vector2(HALF, 0), point + Vector2(HALF, 0))


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	if absf(foot.x - _foot.x) > 1430 or absf(foot.y - _foot.y) > 880:
		return
	if not _rider.can_take_trail_action():
		return
	_time = fposmod(_time + dt, 100.0)
	_burst = maxf(0, _burst - dt)
	_teach(foot)
	if _open == 0:
		_strike(foot)
	elif _open < _stone.size() and not _faces[_open - 1].disabled:
		var landing := _stone[_open - 1].position
		if _spring or (_rider.is_on_floor() and absf(foot.y - landing.y) < 3 and absf(foot.x - landing.x) < HALF + 3):
			_start(landing)
	_grow(dt, foot)
	var power := 0.46 + 0.33 * sin(_time * 3.8)
	_shell.shine(_time, power + _burst if _open else power * 0.41)
	_core.shine(_time, 0.43 + power if _open == 0 else 0.52)
	queue_redraw()


func _teach(foot: Vector2) -> void:
	if _open == _stone.size() or not _rider.is_on_floor():
		return
	var gap := _foot - foot
	if absf(gap.y) > 78.0 or (absf(gap.x) > 119.0 and gap.x * _rider.velocity.x <= 0):
		return
	if _open == 0 and absf(gap.x) < 325:
		lesson.suggest(self, "attack", STRIKE)
	elif _open == 1 and absf(gap.x) < 220:
		lesson.suggest(self, "jump", CLIMB)


func _strike(foot: Vector2) -> void:
	var contact := foot - _foot
	var float_on: bool = Gifts.active(Gifts.FLOAT_RING) and _rider.is_on_floor() and absf(contact.x) < 133 \
			and absf(contact.y) < 57 and absf(_rider.velocity.x) > 130
	var target := to_global(_foot + Vector2.UP * 42)
	if float_on or Blade.cut_reaches(_rider, target, Vector2(36, 35)):
		_spring = float_on
		_start(_foot)


func _start(at: Vector2) -> void:
	_burst = 0.72
	_jet = at
	_open += 1
	if _open == 1:
		lesson.learned(STRIKE)
		SoundManager.play_ice_strike()
	else:
		SoundManager.play_ice_crack()
	if _open == _faces.size():
		if not _spring:
			lesson.learned(CLIMB)
		GameManager.set_story_flag("quartz_" + _site)
		SaveSystem.save()


func _grow(dt: float, foot: Vector2) -> void:
	for i in _open:
		var face := _faces[i]
		_height[i] = minf(1, _height[i] + dt * 2.92)
		_stone[i].shine(_time, 0.36 + 0.64 * _burst, _height[i])
		if not face.disabled or _height[i] < 0.32:
			continue
		# Wait if the skier is inside the forming lip. A solid contact
		# should only happen on the way down from above the new edge.
		var d := foot - _stone[i].position
		if absf(d.x) > HALF + 16 or d.y < -2 or d.y > 66:
			face.disabled = false


func _draw() -> void:
	var heart := _foot + Vector2.UP * 38
	var glow := 0.46 + 0.23 * sin(4 * _time)
	Wash.glow(self, heart, Vector2(108, 104), Color(1, 0.62, 0.12, glow if not _open else 0.32))
	if _burst > 0:
		var target := _stone[_open - 1].position
		for i in 43:
			var t := clampf(1.74 * (0.72 - _burst) - (i % 6) * 0.042, 0, 1)
			var p := _jet.lerp(target, t)
			p += Vector2(48 * sin(i), -64 - (i % 9) * 11) * sin(t * PI)
			var edge := Vector2.from_angle(_time * 5 + i) * (3 + i % 7)
			var color := Color("#ffe1a7") if i % 3 == 0 else Color("#acffff")
			var wing := edge.orthogonal() * 0.33
			draw_colored_polygon(PackedVector2Array([p + edge, p - wing, p - edge * 0.46, p + wing]),
					Color(color, sin(t * PI)))
	if _open < _stone.size():
		var start := heart if not _open else _stone[_open - 1].position
		var end := _stone[_open].position
		for i in 9:
			var t := fposmod(_time * 0.82 + i * 0.112, 1)
			var p := start.lerp(end, t) + Vector2(9 * sin(i + _time), -47) * sin(PI * t)
			draw_circle(p, 1.8, Color(1, 0.91, 0.59, sin(t * PI)), true, -1, true)
