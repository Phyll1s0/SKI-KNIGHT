extends Node2D

# The top crystal used to be a one-way return to the moraine. A second
# stroke now calls the animal out of the ribs. Stay on its back to ski
# the valley or jump off in time to take the wind between the two spurs.
const Stair := preload("res://scripts/patrol/QuartzStair.gd")
const Animal := preload("res://scripts/effects/IceReptile.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Light := preload("res://scripts/effects/ReflectedLight.gd")
const CALL := "唤醒冰鱼"
const LEAP := "跃入风井"
const MARK := "cirque_ichthyosaur"
enum { BERTH, SWIM, SHAFT, GLIDE }
var _rider: CharacterBody2D
var _stair: Stair
var _animal := Animal.new()
var _bones: ShaderMaterial
var _bank := PackedVector2Array()
var _launch: Vector2
var _chimney := 0.0
var _previous := Vector2.INF
var _mode := BERTH
var _time := 0.0
var _lit := 0.0
var _age := 0.0
var _pressed := false
var _turn := 1.0
var _swirl := 0.0
var _dive := 0.0
var _splash: Vector2


static func wake(site: Node2D, rider: CharacterBody2D, skeleton: Sprite2D) -> void:
	var run := new()
	run.name = "FossilRun"
	run._rider = rider
	run._stair = site.get_node("QuartzStair")
	run._launch = run._stair._stone.back().position
	run._bank = PackedVector2Array(site.VALLEY)
	run._chimney = site.get_node("Chimney").position.x
	run._bones = skeleton.material
	run._bones.set_shader_parameter("fossil", true)
	run.z_index = -1
	run.process_physics_priority = rider.process_physics_priority + 2
	site.add_child(run)
	run.add_child(run._animal)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_link_trail_action(_previous, foot)
	_previous = foot
	if not live or absf(foot.x - _chimney) > 2060 or absf(foot.y - _launch.y) > 1000:
		_mode = BERTH
		_pressed = false
		_animal.hide()
		_dive = 0.0
		_swirl = 0
		queue_redraw()
		return
	_time = fposmod(_time + dt, 80.0)
	_age += dt
	_swirl = maxf(0.0, _swirl - dt)
	match _mode:
		BERTH: _wait_for_blade(foot, dt)
		SWIM: _swim(foot, dt)
		SHAFT: _climb(foot, dt)
		GLIDE: _land(foot)
	if _dive > 0:
		_dive = maxf(0.0, _dive - dt * 1.93)
		var t := 1 - _dive
		var at := _splash + Vector2(245 * t, 64 * t + 141 * t * t)
		_animal.swim(at, _time, 0.56 * t, 264, smoothstep(0, 0.43, _dive))
	if _animal.visible:
		# Let the belly and then the tail disappear under the real piste.
		var x := _animal.position.x
		_animal.waterline(to_global(Land.foot(_bank, x - 120)), to_global(Land.foot(_bank, x + 89)))
	var glint := _stair._burst
	if _mode != BERTH:
		glint = maxf(0.0, 0.85 - _age * 0.43)
	_lit = move_toward(_lit, maxf(glint, 0.15 * _stair._open), dt * 5)
	_bones.set_shader_parameter("echo", Vector2(_lit, 1.02 - glint))
	queue_redraw()


func _wait_for_blade(foot: Vector2, dt: float) -> void:
	if _stair._open != 2:
		return
	var gap := foot - _launch
	var perched := _rider.is_on_floor() and absf(gap.y) < 7 and absf(gap.x) <= Stair.HALF + 6
	var near := 1 - smoothstep(97, 248, gap.length())
	var glimmer := 0.17 + 0.15 * sin(_time * 4.0)
	var crest := _launch + Vector2(105, -39 + 6 * cos(_time * 4.0))
	_animal.swim(crest, _time, -0.06, 117, near * (0.64 + glimmer))
	if not perched:
		return
	_stair.lesson.suggest(self, "attack", CALL)
	if not (_rider._is_attacking and _rider.attack_area.monitoring):
		return
	_stair.lesson.learned(CALL)
	_mode = SWIM
	_age = 0
	_pressed = false
	_turn = 1.0
	_rider.face_passage_exit(false)
	_rider.launch_from_sling(Vector2(351, -195 - _rider.gravity * dt))
	SoundManager.play_ice_strike()


func _swim(foot: Vector2, dt: float) -> void:
	if _rider.is_on_floor() or _age > 3.5:
		_mode = BERTH
		_animal.hide()
		return
	var gap := _chimney - foot.x
	var speed := lerpf(364, 567, smoothstep(0, 0.39, _age))
	if gap > -125:
		if not _pressed:
			_stair.lesson.suggest(self, "jump", LEAP)
		if Input.is_action_just_pressed("jump"):
			_pressed = true
			_swirl = 1.52
			_stair.lesson.learned(LEAP)
			SoundManager.play_clasp()
	if _pressed and gap < 182:
		_mode = SHAFT
		_swirl = 1.24
		_dive = 1
		_splash = foot
		_climb(foot, dt)
		return
	# Dive under the bottom of the actual wind volume if the rider
	# stays on. The low crossing rejoins the piste beyond the shaft.
	var x := foot.x + dt * speed
	var valley := Land.foot(_bank, x).y
	var crossing := lerpf(688.0, valley - 23, smoothstep(_chimney - 631, _chimney - 80, x))
	if _pressed:
		crossing -= 84.0 * smoothstep(_chimney - 561, _chimney - 176, x)
	var level := lerpf(_launch.y, crossing, smoothstep(0.0, 0.32, _age))
	var lift := clampf((level - foot.y) / dt, -294, 535)
	if gap < -129 or _rider._brake_started:
		_mode = BERTH
		_dive = 1
		_splash = foot
		_rider.ease_descent(275)
		return
	_rider.velocity = Vector2(speed, lift - _rider.gravity * dt)
	# The animal carries the descent. Never charge a free fall from its
	# first crest when dismounting onto the snow, even on a late brake.
	_rider.ease_descent(343)
	_animal.swim(foot, _time, clampf(lift * 0.00041, -0.1, 0.18), 264, smoothstep(0, 0.17, _age))


func _climb(foot: Vector2, dt: float) -> void:
	var steer := Input.get_axis("move_left", "move_right")
	if absf(steer) > 0.3:
		_turn = signf(steer)
	var dx := _chimney - foot.x
	if _rider.is_on_floor() or _age > 4.8:
		_mode = BERTH
		return
	if foot.y > 364:
		_rider.launch_from_sling(Vector2(clampf(dx * 6.5, -390, 595), -537 - dt * _rider.gravity))
		return
	_mode = GLIDE
	_rider.launch_from_sling(Vector2(298 * _turn, -348))
	SoundManager.play_player_jump()


func _land(foot: Vector2) -> void:
	if not _rider.is_on_floor():
		_rider.ease_descent(482)
		return
	_mode = BERTH
	if absf(foot.x - _chimney) > 562 or absf(foot.y - 375.0) > 48:
		return
	if is_zero_approx(Input.get_axis("move_left", "move_right")):
		_rider.hold_at_station()
	if not GameManager.has_story_flag(MARK):
		GameManager.set_story_flag(MARK)
		SaveSystem.save_trail_mark(MARK)
		SoundManager.play_home_bell(false)


func _draw() -> void:
	if _animal.visible:
		Light.glow(self, _animal.position, Vector2(170, 70), Color(0.38, 0.98, 1, 0.38 * _animal.modulate.a))
	if _dive > 0.0:
		for i in 23:
			var age := 1.0 - _dive
			var at := _splash + Vector2((117 + 6 * i) * age + 48 * sin(i), 25 + age * (193 * age - 95 - (i % 7) * 23))
			var streak := Vector2(-9 - i % 6, 7 * cos(3.0 * age + i))
			draw_line(at, at + streak, Color(0.82, 0.98, 1.0, 0.74 * _dive), 1.65, true)
	if _mode != SWIM and _swirl <= 0:
		return
	for i in 27:
		var t := fposmod(_time * 0.59 + i * 0.113, 1.0)
		var at := Vector2(_chimney + 38 * sin(t * 14 + i), 947 - 554 * t)
		var light := sin(t * PI) * minf(1.0, _swirl * 2.3 if _swirl > 0 else _age * 2.0)
		draw_line(at, at + Vector2(4 * cos(t * 14 + i), -11), Color(1, 0.88, 0.42, light), 2.0, true)
