extends "res://scripts/enemies/AlpinePatrol.gd"

# A flanking melee attacker. Only the front of the moving wing cuts.
enum Beat { WATCH, FLANK, FOLD, CUT, LOW, RETURN }
const PIVOTS := [Vector2(190,320), Vector2(188,319), Vector2(198,270),
	Vector2(195,295), Vector2(216,262), Vector2(186,280),
	Vector2(202,271), Vector2(212,261), Vector2(205,284),
	Vector2(196,244), Vector2(191,199), Vector2(167,247),
	Vector2(188,320), Vector2(181,320), Vector2(194,271),
	Vector2(194,229), Vector2(186,231), Vector2(154,258)]
# The breast stays over the collision centre as the wrists fold on the upstroke.
const FLAP := [12, 0, 17, 1, 13, 6, 7, 14, 2, 15, 16, 7, 6, 13, 17]
const FOLD_TIME := 0.43
const CUT_TIME := 0.27
const REST_TIME := 1.02
const JADE := Color("#82f4d4")
@export var approach_range := 260.0
@export var reads_speed := false
var state := Beat.WATCH
var start: Vector2
var entry: Vector2
var perch: Vector2
var cut_end: Vector2
var finish: Vector2
var skim: Vector2
@onready var home := global_position

func _enter(next: Beat) -> void:
	# Retrace only the segments we actually flew, even on an interrupted flank.
	if next == Beat.FLANK:
		entry = global_position
	if next == Beat.LOW or (next == Beat.RETURN and state != Beat.LOW):
		cut_end = global_position
		if state == Beat.FLANK:
			perch = global_position
	state = next
	start = global_position
	age = 0.0
	if next == Beat.LOW:
		var hit := _floor_below(start, 178)
		skim = start if hit.is_empty() else Vector2(start.x, hit.position.y - 37)

func _fly(to: Vector2) -> bool:
	return move_and_collide(to - global_position) == null

func _flank() -> void:
	var to := rider.global_position - home
	# At the summit a skier can stop at the kit below the ice. A fast
	# run, however, will cross the whole apron before the wings fold.
	var advance := maxf(0.0, -signf(to.x) * rider.velocity.x)
	var lead_in := minf(136.0, advance * 0.82) if reads_speed and rider.is_on_floor() else 0.0
	if absf(to.x) > approach_range + lead_in or to.y < -32.0 or to.y > 235.0: return
	_face_rider()
	# Settle on the near side, never fly through the player to start a cut.
	var incoming := maxf(-face * rider.velocity.x, 0.0)
	var lead := minf(incoming * 0.64, 303.0 if reads_speed else 116.0)
	var near_side := rider.global_position - Vector2(face * (94.0 + lead), 70)
	if lead > 36.0:
		var surface := _floor_below(Vector2(near_side.x, home.y - 24.0), 270.0)
		if not surface.is_empty():
			near_side.y = minf(near_side.y, surface.position.y - 94.0)
	perch = Vector2(near_side.x, clampf(near_side.y, home.y - 40, home.y + 100))
	struck = false
	_enter(Beat.FLANK)

func _lock_cut() -> void:
	# Don't commit an early approach against someone who stopped on the
	# shoulder. Once the wings fold, the mark can never change again.
	var offset := rider.global_position.x - home.x
	if reads_speed and absf(offset) > approach_range and rider.is_on_floor() \
			and -signf(offset) * rider.velocity.x < 55.0:
		_enter(Beat.RETURN)
		return
	_face_rider()
	var mark := rider.global_position
	# The summit variant reads a downhill run once. Braking after the fold baits a miss.
	if reads_speed and rider.is_on_floor() and -face * rider.velocity.x > 55.0:
		var lead_x := mark.x + clampf(rider.velocity.x * 0.56, -208.0, 208.0)
		var ground := _floor_below(Vector2(lead_x, global_position.y - 10), 178)
		if not ground.is_empty():
			mark = ground.position + Vector2.UP * 25.0
	# A jumping skier can draw the sweep high. No retarget after folding.
	var x := clampf((mark.x - global_position.x) * face - 17.0, 12.0, 173.0)
	finish = global_position + Vector2(face * x, clampf(mark.y - global_position.y - 13, -75, 102))
	_enter(Beat.FOLD)

func _act(dt: float) -> void:
	if state in [Beat.FLANK, Beat.FOLD, Beat.CUT] and not _has_target(420):
		_enter(Beat.RETURN)
	match state:
		Beat.WATCH:
			if home.distance_squared_to(rider.global_position) > 860000.0: return
			var bob := Vector2(sin(clock * 1.65) * 26, sin(clock * 3.3) * 9)
			var watch := home + bob * smoothstep(0.0, 0.42, age)
			_fly(global_position.move_toward(watch, 105.0 * dt))
			if age >= 0.68 and _has_target(382 if reads_speed else 319):
				_flank()
		Beat.FLANK:
			if not _fly(start.lerp(perch, smoothstep(0, 0.36, age))):
				_enter(Beat.RETURN)
			elif age >= 0.36:
				_lock_cut()
		Beat.FOLD:
			if age >= FOLD_TIME:
				_enter(Beat.CUT)
				SoundManager.play_enemy_action(self, SoundManager.Action.SWISH)
		Beat.CUT:
			var t := smoothstep(0.0, CUT_TIME, age)
			if not _fly(start.lerp(finish, t)):
				_enter(Beat.LOW)
				return
			var gap := rider.global_position - global_position
			var ahead := gap.x * face
			if t > 0.16 and t < 0.94 and ahead >= -13 and ahead <= 58 and absf(gap.y - 12) < 33:
				_hit("剪翼隼 · 横掠")
			if age >= CUT_TIME:
				_enter(Beat.LOW)
		Beat.LOW:
			_fly(start.lerp(skim, smoothstep(0.0, 0.23, age)))
			if age >= REST_TIME: _enter(Beat.RETURN)
		Beat.RETURN:
			var to := start.lerp(cut_end, smoothstep(0.0, 0.23, age))
			to = to.lerp(perch, smoothstep(0.23, 0.55, age))
			to = to.lerp(entry, smoothstep(0.55, 0.98, age))
			to = to.lerp(home, smoothstep(0.98, 1.12, age))
			_fly(global_position.move_toward(to, 800.0 * dt))
			if age >= 1.12 and global_position.distance_to(home) < 3:
				_enter(Beat.WATCH)

func _on_hit() -> void:
	if state == Beat.FOLD:
		_enter(Beat.LOW)

func take_posture_damage(_amount: int, _source := Vector2.ZERO) -> bool:
	if not _is_dead and state in [Beat.FLANK, Beat.FOLD, Beat.CUT]:
		_enter(Beat.LOW)
		return true
	return false

func _pose(dt: float) -> void:
	var frame := motion.frame_at(FLAP, clock, 0.86, true)
	var pitch := 0.0
	var tint := Color.WHITE
	match state:
		Beat.FLANK:
			pitch = 0.14
			if age >= 0.24: frame = 13 if age < 0.30 else 6
		Beat.FOLD:
			frame = motion.frame_at([8, 8, 17, 3, 3, 3, 3], age, FOLD_TIME)
			pitch = -0.16 * smoothstep(0, FOLD_TIME, age)
			tint = Color.WHITE.lerp(Color(1.28, 1.55, 1.38), smoothstep(0.20, FOLD_TIME, age))
		Beat.CUT:
			frame = 9 if age < 0.065 else (4 if age < 0.17 else (10 if age < 0.235 else 5))
			pitch = 0.34 - age * 1.9
		Beat.LOW:
			frame = motion.frame_at([5, 5, 8, 5, 5, 8, 8, 17, 13, 17, 11], age, REST_TIME)
			pitch = 0.12 + 0.1 * sin(age * 13) * exp(-age * 2)
		Beat.RETURN:
			pitch = -0.28
			if age < 0.32: frame = motion.frame_at([11, 12, 17, 13, 6, 7], age, 0.32)
	_hover_pose(frame,PIVOTS[frame],0.232,face*pitch,dt,tint)

func _draw() -> void:
	if _is_dead: return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(face,1))
	if state == Beat.FOLD:
		var t := smoothstep(0.0, FOLD_TIME, age)
		var edge := Vector2(27, 3)
		for side in [-1, 1]:
			draw_line(edge + Vector2(side * (20 - 13*t), -side * (20 - 13*t)), edge, Color(JADE, t), 1.8, true)
		draw_circle(edge, 2.9 * t, Color.WHITE, true, -1, true)
	elif state == Beat.CUT:
		var t := clampf(age / CUT_TIME, 0, 1)
		var alpha := smoothstep(0, 0.19, t) * (1 - smoothstep(0.63, 1.0, t))
		draw_set_transform(Vector2.ZERO, face * lerpf(-0.53,0.68,t), Vector2(face,1))
		_effect(Tell.WING, Rect2(0,-29,62,89), Color(1.2,1.7,1.41,alpha))
