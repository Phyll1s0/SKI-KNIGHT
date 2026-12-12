extends "res://scripts/enemies/AlpinePatrol.gd"

enum Beat { LISTEN, RAISE, FIRST, RING, SECOND, RECOVER }
const SOLES := [Vector2(257,427),Vector2(264,427),Vector2(285,429),
	Vector2(253,438),Vector2(269,437),Vector2(263,436)]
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
		var here: Vector2 = foot.position
		var samples := PackedVector2Array([here])
		for i in 24:
			var ahead := here + Vector2(side * 9, -13)
			var hit := _floor_below(ahead, 26)
			if hit.is_empty() or absf(hit.position.y-here.y) > 10.0:
				break
			var path := PhysicsRayQueryParameters2D.create(here + Vector2.UP * 8, hit.position + Vector2.UP * 8, 1)
			if not get_world_2d().direct_space_state.intersect_ray(path).is_empty():
				break
			here = hit.position
			samples.append(here)
		waves.append(samples)

func _at(sample: PackedVector2Array, distance: float) -> Vector2:
	var u := clampf(distance / 9.0, 0.0, sample.size() - 1)
	var start := floori(u)
	return sample[start].lerp(sample[mini(start+1, sample.size()-1)], u-start)

func _pulse() -> void:
	crest = REACH * (age / PULSE)
	# The last shards dissolve without a lingering invisible hit.
	if struck or age >= 0.50:
		return
	for wave in waves:
		if crest > (wave.size()-1) * 9.0:
			continue
		var d := rider.global_position - _at(wave, crest)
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
	return _at(waves[side], crest) + Vector2.UP * 18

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

func take_posture_damage(_amount: int, _from := Vector2.ZERO) -> void:
	if not _is_dead and state in [Beat.RAISE, Beat.RING]:
		_enter(Beat.RECOVER)

func _pose(dt: float) -> void:
	var frame := 0
	var load := sin(clock * 3.5) * 0.018
	var lean := 0.0
	match state:
		Beat.RAISE:
			frame = 1 if age < 0.24 else 2
			lean = -0.10 * smoothstep(0.15, RAISE_TIME, age)
		Beat.FIRST, Beat.SECOND:
			frame = 3
			load = 0.13 * (1.0 - smoothstep(0, 0.22, age))
			lean = 0.06
		Beat.RING:
			frame = 1 if age < 0.13 else 4
			lean = -0.09
		Beat.RECOVER:
			frame = 5 if age < 0.92 else 0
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
			var at := to_local(_at(wave, back))
			var size := Vector2(61 - i * 8, 44 - i * 6)
			var fade := (1.0 - i * 0.19) * (1.0 - smoothstep(0.47, PULSE, age))
			var ground := _at(wave, back + 5) - _at(wave, back - 5)
			var slope := atan2(ground.y * signf(ground.x), absf(ground.x))
			draw_set_transform(at, slope, Vector2(signf(ground.x),1))
			_effect(Tell.GEODE if i == 0 else Tell.SHARDS, Rect2(Vector2(-size.x/2, 3 - size.y), size), Color(hue, fade))
