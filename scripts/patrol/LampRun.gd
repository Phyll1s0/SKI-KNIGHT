extends Node2D

# Each pair of blue post lamps still warms the low road. A skier may
# carry the spark from either end, through the hanging brass and back to snow.
const Lamp := preload("res://scripts/systems/PassLantern.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
# Section, then horizontal fraction between the two posts and height above the bed.
const LINES := {
	"east_bearings": [0, [0.51, 157]],                  # Level tunnel
	"gear_fall": [5, [0.27, 154]],                     # Shoulder above the fall
	"blue_log": [1, [0.51, 175]],                      # Dip below the copper store
	"flame_basin": [4, [0.29, 143], [0.71, 143]],      # Double crest
}
const REACH := Vector2(73, 54)
var stops := PackedVector2Array()
var _rider: CharacterBody2D
var _lamps: Array[Sprite2D] = []
var _direction := 0
var _next := 0
var _glint := 0.0
var _flag: String
var _complete := false
var _last := Vector2.INF


static func mount(hill: Node2D, section: int, left: Vector2, right: Vector2) -> void:
	var line: Array = LINES.get(hill.route.id, [])
	if line.is_empty() or section != line[0]:
		return
	var run := new()
	run.name = "LampRun"
	run.z_index = -2
	run._rider = hill.rider
	run._flag = "pit_lit_" + hill.route.id
	run._complete = GameManager.has_story_flag(run._flag)
	hill.add_child(run)
	run.stops.append(left + Vector2.UP * 24)
	for i in range(1, line.size()):
		var x := lerpf(left.x, right.x, line[i][0])
		var at: Vector2 = Land.foot(hill.ground, x) + Vector2.UP * line[i][1]
		run.stops.append(at)
		var brass := Sprite2D.new()
		Lamp.fit(brass, Lamp.PENDANT, 93, Vector2(158, 0))
		brass.position = at - Lamp.glass(brass) * brass.scale
		var tint := ShaderMaterial.new()
		tint.shader = preload("res://scripts/effects/LanternGlass.gdshader")
		tint.set_shader_parameter("burning", run._complete)
		brass.material = tint
		run.add_child(brass)
		run._lamps.append(brass)
		hill.lamps.append(brass)
		Lamp.spill(brass, Lamp.glass(brass), Vector2(186, 205), Lamp.AMBER, 0.64 if run._complete else 0.12)
	run.stops.append(right + Vector2.UP * 24)


static func extra_light() -> Vector2:
	var lit := 0
	for room: String in LINES:
		if GameManager.has_story_flag("pit_lit_" + room):
			lit += 1
	return Vector2(14, 8) * lit


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var at := to_local(_rider.global_position)
	var moved := _last.distance_squared_to(at) > 150.0 * 150.0
	_last = at
	if _rider._is_dead or _rider.is_traversing_depth() or _rider.aboard_balloon or moved \
			or at.x < stops[0].x - 150 or at.x > stops[-1].x + 150:
		_reset()
		return
	if _rider.is_on_floor():
		for end in [0, stops.size() - 1]:
			if not _near(at, stops[end]):
				continue
			if _direction and _next == end:
				_finish()
				return
			# Missing a pendant never forces a trip out of the room.
			# At either post the skier can turn around and try again.
			var inward := 1 if end == 0 else -1
			if _direction != inward:
				_reset()
				if _rider.velocity.x * inward > 0:
					_direction = inward
					_next = end + inward
					_glint = 0
			break
	if not _direction:
		return
	_glint = fposmod(_glint + dt * 0.84, 1.0)
	queue_redraw()
	if _next == 0 or _next == stops.size() - 1:
		return
	if _near(at, stops[_next]) and not _rider.is_on_floor():
		var brass := _lamps[_next - 1]
		brass.rotation = 0.32 * _direction
		brass.create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT).tween_property(brass, "rotation", 0, 0.85)
		brass.material.set_shader_parameter("burning", true)
		brass.get_node("ReflectedLight").energy = 0.64
		SoundManager.play_pipe(_next if _direction > 0 else stops.size() - _next - 1)
		_next += _direction


func _near(at: Vector2, aim: Vector2) -> bool:
	var gap := (at - aim).abs()
	return gap.x <= REACH.x and gap.y <= REACH.y


func _reset() -> void:
	if not _direction:
		return
	_direction = 0
	if not _complete:
		for brass in _lamps:
			brass.material.set_shader_parameter("burning", false)
			brass.get_node("ReflectedLight").energy = 0.12
	queue_redraw()


func _finish() -> void:
	_direction = 0
	queue_redraw()
	_rider.warm_runners()
	SoundManager.play_home_bell(true)
	if _complete:
		return
	_complete = true
	GameManager.set_story_flag(_flag)
	GameManager.award_keeper_gold(6 * _lamps.size(), get_parent(), _rider.global_position + Vector2.UP * 38)
	get_parent().world.get_node("HUD").show_echo("井下的灯照得更远了。", "接火")
	SaveSystem.save()


func _draw() -> void:
	for brass in _lamps:
		var hook := brass.position
		draw_line(hook, hook + Vector2.UP * 492, Color("#2b2a37"), 3.0, true)
		draw_line(hook, hook + Vector2.UP * 492, Color("#a78458"), 1.0, true)
	if _direction == 0:
		return
	var aim := stops[_next]
	var origin := stops[_next - _direction]
	if _next in [0, stops.size() - 1]:
		aim.y -= 25.0
	if _next - _direction in [0, stops.size() - 1]:
		origin.y -= 25.0
	for i in 5:
		var u := fposmod(_glint - 0.018 * i, 1.0)
		var point := origin.lerp(aim, u) + Vector2.UP * sin(PI * u) * 44.0
		draw_circle(point, 4.0 - i * 0.53, Color(Lamp.AMBER, 0.95 - 0.17 * i))
	draw_arc(aim, 28 + 8 * _glint, 0, TAU, 40, Color(Lamp.AMBER, 0.68 * (1 - _glint)), 1.7, true)
