extends "res://scripts/enemies/PassElite.gd"

# A low ripple follows the upper bank. At half health its echo comes back.
const SOLES := [Vector2(270,473),Vector2(266,473),Vector2(268,473),
	Vector2(274,468),Vector2(295,468),Vector2(268,470),
	Vector2(273,477),Vector2(246,476),Vector2(239,476),
	Vector2(249,472),Vector2(231,475),Vector2(238,472),
	Vector2(261,473),Vector2(252,475),Vector2(236,475),
	Vector2(264,471),Vector2(282,470),Vector2(259,472),
	Vector2(301,456),Vector2(280,461),Vector2(277,460),
	Vector2(292,467),Vector2(285,467),Vector2(269,468)]
const GOLD := Color("#ffca77")

func _sound() -> SoundManager.Action:
	return SoundManager.Action.BELL

func _prepare() -> void:
	active = 1.08 if enraged else 0.62

func _front() -> float:
	var limit := minf(reach+15,(trail.size()-1)*9)
	if age <= 0.62: return limit * clampf((age-0.08)/0.54,0,1)
	return limit * (1-(age-0.62)/0.46)

func _strike(_dt: float) -> void:
	if age < 0.08: return
	if age >= 0.62 and chain == 0:
		chain = 1
		SoundManager.play_enemy_action(self,SoundManager.Action.BELL)
	_crest(trail,_front(),32,"铜铃驿卫 · 回音")

func _stride_frame() -> int:
	# Keep the hand bell on the same side throughout the step.
	return _stride([6,7,8,9,1,11])

func _pose(dt: float) -> void:
	var frame := _swing([0,12,13,15,2,14,14,2,15],[19,5,20,21,21,22,23,0])
	var tilt := -0.12
	if state == Beat.COMMIT:
		frame = motion.frame_at([3,16,4,18,19,20,21,20,19],age,0.62)
		tilt = 0.08 * sin(age * PI / 0.62)
		if enraged and age >= 0.40:
			# The bell swings back up before the echo starts travelling home.
			frame = motion.frame_at([21,22,3,16,4,18,19,20,19],age-0.40,0.68)
			tilt = 0.11 * sin((age-0.62)*PI/0.46)
	_stand(frame,SOLES,0.254,dt,tilt)

func _draw() -> void:
	if _is_dead: return
	if state == Beat.TELL:
		var t := smoothstep(0,warning,age)
		_warning_at(foot,36+t*13,GOLD,t)
		if enraged: _warning_at(trail[-1],26,GOLD,t)
	if state == Beat.COMMIT and age >= 0.08:
		_spray(trail,_front(),43,GOLD)
		_warning_at(_on_line(trail,_front()),26,Color(GOLD,0.65),0.4)
