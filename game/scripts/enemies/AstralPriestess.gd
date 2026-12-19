extends "res://scripts/enemies/PassElite.gd"

# A stationary luminous seal announces the blink; three starfalls close in
# toward the original position of the skier, never their new position.
const SOLES := [Vector2(223,473),Vector2(207,468),Vector2(220,476),
	Vector2(211,474),Vector2(221,471),Vector2(235,472),
	Vector2(231,479),Vector2(225,464),Vector2(232,470),
	Vector2(225,447),Vector2(229,467),Vector2(226,487),
	Vector2(234,477),Vector2(228,477),Vector2(232,409),
	Vector2(220,472),Vector2(203,471),Vector2(232,452),
	Vector2(238,464),Vector2(214,469),Vector2(211,469),
	Vector2(227,467),Vector2(214,461),Vector2(218,467)]
const SKY := Color("#aedfff")
const SUN := Color("#ffd987")
const SHIFT := 0.33
var gate := Vector2.INF
var stars := PackedVector2Array()
var arrived := false
var fading := false
const SWEEP := 0.67
const CLOSE := 1.09
var _cast_time := 0.0
var _banks: Array[PackedVector2Array] = []

func _ready() -> void:
	_cast_time = active
	super._ready()

func _sound() -> SoundManager.Action:
	return SoundManager.Action.FROST

func _prepare() -> void:
	stars.clear()
	_banks.clear()
	active = _cast_time
	arrived = false
	var d := absf(aim.x-origin.x)
	var direction := -face if d < 196 else face
	gate = _blink_site(direction,163 if d < 196 else 111,304)
	fading = gate.is_finite()
	var center := _floor_below(aim,180)
	if center.is_empty():
		_enter(Beat.RECOVER)
		return
	for side in [-1,1,0]:
		var hit := _floor_below(center.position+Vector2(side*124,-55),90)
		if not hit.is_empty(): stars.append(hit.position)
	if enraged:
		stars.reverse()
		# The low return starts at the two outer seals, never beyond a ledge.
		for side in [-1, 1]:
			var bank := _snow_line(center.position, side, 14)
			if bank.size() == 15:
				_banks.append(bank)
		if not _banks.is_empty():
			active = CLOSE + 0.16

func _sweep_distance() -> float:
	return 126.0 * (1.0 - smoothstep(SWEEP, CLOSE, age))

func _windup() -> void:
	if not gate.is_finite() or age < SHIFT: return
	arrived = _land_blink(gate)
	gate = Vector2.INF

func _release(i: int) -> float:
	return (0.0 if i == 0 else 0.37) if enraged else (0.0 if i < 2 else 0.38)

func _strike(_dt: float) -> void:
	if age >= 0.36 and chain == 0:
		SoundManager.play_enemy_action(self,SoundManager.Action.FROST)
		chain = 1
	if age >= SWEEP and age <= CLOSE:
		for bank in _banks:
			_crest(bank, _sweep_distance(), 31, "司曜巫女 · 月合")
	for i in stars.size():
		var t := age-_release(i)
		if t >= 0 and t <= 0.18:
			_danger(stars[i]+Vector2.UP*94,Vector2(45,102),"司曜巫女 · 合星")

func _pose(dt: float) -> void:
	var frame := _swing([12,2,13,14,14,13,12,15,3,3,16],[19,20,5,21,22,23,0])
	if state == Beat.COMMIT:
		if age < SWEEP or _banks.is_empty():
			frame = motion.frame_at([4,4,16,3,16,4,18,17],age,_cast_time)
		else:
			frame = motion.frame_at([17,13,14,15,16,4,18,19],age-SWEEP,active-SWEEP)
	_stand(frame,SOLES,0.396,dt)
	var drift := 13.0 + 4*sin(clock*3.4)
	if state == Beat.COMMIT:
		drift *= 1.0-smoothstep(active-0.17,active,age)
	elif state == Beat.RECOVER and _withdraw_from < 0:
		drift *= smoothstep(0.47,recovery,age)
	sprite.position.y -= drift
	if state == Beat.TELL and fading:
		sprite.position.y -= 28.0*(1-smoothstep(0.0,0.18,absf(age-SHIFT)))
		sprite.modulate.a = 0.10+0.9*smoothstep(0.0,0.18,absf(age-SHIFT))
	else:
		sprite.modulate.a = move_toward(sprite.modulate.a, 1.0, 8.0 * dt)

func _draw() -> void:
	if _is_dead or state not in [Beat.TELL,Beat.COMMIT]: return
	if state == Beat.TELL: _blink_glint(age/SHIFT,SKY)
	if state == Beat.COMMIT and age >= 0.37:
		for bank in _banks:
			if age < SWEEP:
				_warning_at(bank[-1], 23, SUN, smoothstep(0.37, SWEEP, age))
			else:
				var tint := Color(SUN, 1.0 - smoothstep(CLOSE, active, age))
				var point := _on_line(bank, _sweep_distance())
				draw_set_transform(to_local(point) + Vector2.UP * 18, (age - SWEEP) * 9.0)
				_effect(Tell.SEAL, Rect2(-32,-32,64,64), tint)
	for i in stars.size():
		var t := (age-warning if state == Beat.TELL else age)-_release(i)
		var color := SUN if _release(i)==0 else SKY
		var p := stars[i]
		if t < 0:
			var u := smoothstep(-0.8,0,t)
			_warning_at(p,44,Color(color,0.5+0.5*u),u)
			draw_set_transform(to_local(p)+Vector2.UP*(210-28*u),u*PI)
			_effect(Tell.SEAL,Rect2(-19,-19,38,38),color)
		elif t < 0.31:
			draw_set_transform(to_local(p))
			_effect(Tell.COLUMN,Rect2(-52,-200,104,208),Color(color,1-smoothstep(0.12,0.31,t)))
