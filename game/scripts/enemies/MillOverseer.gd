extends "res://scripts/enemies/PassElite.gd"

const SOLES := [Vector2(248,468),Vector2(256,469),Vector2(254,469),
	Vector2(249,468),Vector2(256,468),Vector2(254,468),
	Vector2(256,473),Vector2(236,473),Vector2(237,476),
	Vector2(236,482),Vector2(240,482),Vector2(236,483),
	Vector2(273,469),Vector2(254,468),Vector2(247,469),
	Vector2(269,469),Vector2(251,468),Vector2(242,470),
	Vector2(261,462),Vector2(271,463),Vector2(271,462),
	Vector2(273,464),Vector2(275,464),Vector2(266,464)]
const COPPER := Color("#ffae63")
var back := PackedVector2Array()

func _prepare() -> void:
	back = _snow_line(foot,-face,43)

func _pulse() -> float:
	return (age - 0.11)*484.0

func _strike(_dt: float) -> void:
	if age <= 0.13:
		_danger(foot+Vector2.UP*32,Vector2(67,42),"水轮监工 · 炉心")
	for line in [trail,back]:
		_crest(line,_pulse(),39,"水轮监工 · 裂冰")
		if enraged: _crest(line,_pulse()-196.0,31,"水轮监工 · 余震")
	if enraged and age >= 0.5 and chain == 0:
		chain = 1
		SoundManager.play_enemy_action(self,SoundManager.Action.HEAVY)

func _weight() -> float:
	if state == Beat.COMMIT:
		var release := age - 0.50 if enraged and age >= 0.50 else age
		return 0.12 * (1.0-smoothstep(0.06,0.32,release)) + 0.025 * sin(age * 12)
	return super._weight()

func _pose(dt: float) -> void:
	var frame := _swing([12,2,13,14,3,15,15,3,16],[21,5,21,17,20,22,23,0])
	var tilt := -0.095 if frame in [3,15] else 0.05
	if state == Beat.COMMIT:
		# Compress a second time only when there really is an aftershock.
		if enraged and age < 0.50:
			frame = motion.frame_at([4,18,19,20,13,14,16],age,0.50)
		else:
			var t := age - 0.50 if enraged else age
			frame = motion.frame_at([4,18,19,20,17,5,21],t,active-0.50 if enraged else active)
		tilt = 0.04 + 0.06 * cos(age*TAU/0.50) * (1.0-smoothstep(0.50,active,age))
	_stand(frame,SOLES,0.386,dt,tilt)

func _draw() -> void:
	if _is_dead: return
	if state == Beat.TELL:
		var t := smoothstep(0,warning,age)
		_warning_at(foot,64,COPPER,t)
		if enraged: _warning_at(foot,88,Color("#fb7953"),t)
	elif state == Beat.COMMIT:
		for line in [trail,back]:
			_spray(line,_pulse(),48,COPPER)
			if enraged: _spray(line,_pulse()-196.0,39,Color("#ff8861"))
		if age < 0.31:
			draw_set_transform(to_local(foot))
			_effect(Tell.SHARDS,Rect2(-75,-83,150,91),Color(COPPER,1-age/0.31))
