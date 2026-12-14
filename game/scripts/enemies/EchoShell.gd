extends "res://scripts/enemies/AlpinePatrol.gd"

enum Beat { LISTEN, RAISE, FIRST, RING, SECOND, RECOVER }
const SOLES := [Vector2(257,427),Vector2(264,427),Vector2(285,429),
	Vector2(253,438),Vector2(269,437),Vector2(263,436),
	Vector2(271,434),Vector2(266,439),Vector2(260,434),
	Vector2(265,441),Vector2(253,445),Vector2(256,438),
	Vector2(277,432),Vector2(267,432),Vector2(274,432),
	Vector2(267,433),Vector2(260,435),Vector2(269,435)]
const REACH := 211.0
const RAISE_TIME := 0.57
const ANSWER := 0.46
const PULSE := 0.56
var state := Beat.LISTEN
var waves: Array[PackedVector2Array] = []
var crest := 0.0

func _enter(next: Beat) -> void:
	state = next
	age = 0.0
	waves.clear()
	if next in [Beat.FIRST, Beat.SECOND]:
		struck = false
		crest = 0.0
		SoundManager.play_enemy_action(self, SoundManager.Action.HEAVY)
		_trace_floor()

# Keep one independent profile per side. Never bridge a pit, jump to an
# overhead platform, or draw a warning on snow the pulse cannot reach.
func _trace_floor() -> void:
	var foot := _floor_below(global_position, 70.0)
	if foot.is_empty(): return
	for side in [-1, 1]:
		waves.append(_snow_line(foot.position, side, 24))

func _pulse() -> void:
	crest = REACH * (age / PULSE)
	# The last shards dissolve without a lingering invisible hit.
	if struck or age >= 0.50:
		return
	for wave in waves:
		if crest > (wave.size()-1) * 9.0:
			continue
		var d := rider.global_position - _on_line(wave, crest)
		if absf(d.x) < 28 and d.y <= 5 and d.y > -58:
			_hit("鸣晶甲 · 初震" if state == Beat.FIRST else "鸣晶甲 · 回震", RiderImpact.HEAVY)

func _act(dt: float) -> void:
	velocity = Vector2(0, velocity.y + 1000.0 * dt)
	move_and_slide()
	if state not in [Beat.LISTEN, Beat.RECOVER] and (not is_on_floor() or not _has_target(345)):
		_enter(Beat.RECOVER)
	match state:
		Beat.LISTEN:
			if age > 0.61 and is_on_floor() and _has_target(201) \
					and absf(rider.global_position.y - global_position.y) < 94:
				_face_rider()
				_enter(Beat.RAISE)
		Beat.RAISE:
			if age >= RAISE_TIME: _enter(Beat.FIRST)
		Beat.FIRST, Beat.SECOND:
			_pulse()
			if age >= PULSE:
				_enter(Beat.RING if state == Beat.FIRST else Beat.RECOVER)
		Beat.RING:
			if age >= ANSWER: _enter(Beat.SECOND)
		Beat.RECOVER:
			if age >= 1.15: _enter(Beat.LISTEN)

# Keep the near crest readable when a jump lifts the cave lamp away from the snow.
func light_origin() -> Vector2:
	if waves.size() < 2: return global_position
	var side := 0 if rider.global_position.x < global_position.x else 1
	return _on_line(waves[side], crest) + Vector2.UP * 18

func light_strength() -> float:
	if _is_dead: return 0.0
	match state:
		Beat.RAISE: return 0.82 * smoothstep(0.0, 0.23, age)
		Beat.FIRST, Beat.SECOND:
			return 0.82 * (1.0 - smoothstep(0.46, PULSE, age))
		Beat.RING: return 0.82 * smoothstep(0.0, 0.13, age)
	return 0.0

func _on_hit() -> void:
	if state == Beat.RING:
		_enter(Beat.RECOVER)

func take_posture_damage(_amount: int, _from := Vector2.ZERO) -> bool:
	if not _is_dead and state in [Beat.RAISE, Beat.RING]:
		_enter(Beat.RECOVER)
		return true
	return false

func _pose(dt: float) -> void:
	var frame := motion.frame_at([0,0,0,12,12,0],clock,1.72,true)
	var load := sin(clock * 3.5) * 0.018
	var lean := 0.0
	match state:
		Beat.RAISE:
			frame = motion.frame_at([12,1,6,13,7,2,14,14,14],age,RAISE_TIME)
			lean = -0.10 * smoothstep(0.15, RAISE_TIME, age)
		Beat.FIRST, Beat.SECOND:
			frame = motion.frame_at([15,10,3,3,9,9,12,1],age,PULSE)
			load = 0.13 * (1.0 - smoothstep(0, 0.22, age))
			lean = 0.06
		Beat.RING:
			frame = motion.frame_at([1,6,13,16,7,4,4],age,ANSWER)
			lean = -0.09
		Beat.RECOVER:
			frame = motion.frame_at([12,8,17,17,17,17,8,5,11,12,0],age,1.15)
			load = 0.05 * (1.0 - smoothstep(0, 0.95, age))
	_plant(frame, SOLES[frame], 0.206, dt, lean, load)
	if state == Beat.RING:
		sprite.self_modulate = Color(1.22, 1.08, 1.54)

func _draw() -> void:
	if _is_dead or waves.is_empty(): return
	var hue := Color("#ffb5c6") if state == Beat.FIRST else Color("#bcbaff")
	for wave in waves:
		if wave.size() < 2 or crest > (wave.size()-1) * 9.0: continue
		for i in range(4, -1, -1):
			var back := crest - i * 12.0
			if back < 0: continue
			var at := to_local(_on_line(wave, back))
			var size := Vector2(61 - i * 8, 44 - i * 6)
			var fade := (1.0 - i * 0.19) * (1.0 - smoothstep(0.47, PULSE, age))
			var ground := _on_line(wave, back + 5) - _on_line(wave, back - 5)
			var slope := atan2(ground.y * signf(ground.x), absf(ground.x))
			draw_set_transform(at, slope, Vector2(signf(ground.x),1))
			_effect(Tell.GEODE if i == 0 else Tell.SHARDS, Rect2(Vector2(-size.x/2, 3 - size.y), size), Color(hue, fade))
