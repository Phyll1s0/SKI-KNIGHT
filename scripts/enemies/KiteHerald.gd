extends "res://scripts/enemies/AlpinePatrol.gd"

# The sail presses the strip directly underneath it. An edged ski holds
# against the gust; an aligned vane spills it and grounds the kite instead.
enum Beat { FLOAT, REEF, OPEN, GUST, SLACK, LIFT }
const PIVOTS := [Vector2(205,292), Vector2(174,292), Vector2(174,292),
	Vector2(169,290), Vector2(127,288), Vector2(171,289),
	Vector2(203,288),Vector2(171,287),Vector2(174,287),
	Vector2(200,260),Vector2(141,264),Vector2(173,257),
	Vector2(205,289),Vector2(176,289),Vector2(167,289),
	Vector2(182,283),Vector2(160,283),Vector2(165,283)]
const WIDTH := 70.0
const VEIL := Color("#ffd393")
const TAIL := Color("#81fada")
var state := Beat.FLOAT
var floor_point := Vector2.ZERO
var origin := Vector2.ZERO
var caught := false
var trimmed := false
@onready var home := global_position

func _enter(next: Beat) -> void:
	state = next
	age = 0
	origin = global_position

func sheltered(at: Vector2) -> bool:
	var map := get_parent()
	return map.has_method("blocks_turret_sight") and map.blocks_turret_sight(at)

func _act(_dt: float) -> void:
	if state in [Beat.REEF, Beat.OPEN, Beat.GUST] and not _has_target(394):
		_enter(Beat.LIFT)
	match state:
		Beat.FLOAT:
			var hover := Vector2(9 * sin(clock * 2.1), 6 * sin(clock * 3.1))
			move_and_collide(home + hover * smoothstep(0, 0.5, age) - global_position)
			if age < 0.5 or not _has_target(307) or rider.global_position.y < home.y - 18:
				return
			if sheltered(rider.global_position): return
			var snow := _floor_below(home, 193)
			if snow.is_empty(): return
			floor_point = snow.position
			caught = false
			struck = false
			_face_rider()
			trimmed = GameManager.has_story_flag("highland_wind_vane_calibrated")
			_enter(Beat.REEF)
		Beat.REEF:
			var pull := home + Vector2(-face * 9, -15)
			move_and_collide(origin.lerp(pull, smoothstep(0, 0.39, age)) - global_position)
			if age >= 0.42: _enter(Beat.OPEN)
		Beat.OPEN:
			if age >= 0.22:
				_enter(Beat.GUST)
				SoundManager.play_enemy_action(self, SoundManager.Action.SWISH)
		Beat.GUST:
			var gap := rider.global_position - floor_point
			if not trimmed and not struck and absf(gap.x) <= WIDTH and absf(gap.y + 66) <= 98:
				if rider.is_on_floor() and Input.is_action_pressed("brake") and absf(rider.velocity.x) < 110:
					caught = true
				elif not caught:
					_hit("绛风鸢 · 压风")
			if caught or age >= (0.19 if trimmed else 0.39):
				_enter(Beat.SLACK)
		Beat.SLACK:
			var hang := floor_point + Vector2.UP * 42
			move_and_collide(origin.lerp(hang, smoothstep(0, 0.28, age)) - global_position)
			if age > (1.35 if caught or trimmed else 0.83):
				_enter(Beat.LIFT)
		Beat.LIFT:
			move_and_collide(origin.lerp(home, smoothstep(0, 0.65, age)) - global_position)
			if age > 0.65: _enter(Beat.FLOAT)

func allows_patrol_contact() -> bool:
	# Landing the sail is the reward for bracing, not a second, unavoidable hit.
	if (caught or trimmed) and state in [Beat.SLACK, Beat.LIFT]: return false
	return super.allows_patrol_contact()

func register_player_melee_hit(_flow: float) -> bool:
	if state in [Beat.REEF, Beat.OPEN]:
		caught = true
		_enter(Beat.SLACK)
		return true
	return false

func _pose(dt: float) -> void:
	var frame := motion.frame_at([12,0,13,1,14,15,7,16,6,17,6,0],clock,1.02,true)
	var roll := sin(clock * 4.0) * 0.06
	match state:
		Beat.REEF:
			frame = motion.frame_at([0,12,8,2,2,8],age,0.42)
			roll = 0.22
		Beat.OPEN:
			frame = motion.frame_at([12,13,9,3],age,0.22)
		Beat.GUST:
			frame = motion.frame_at([15,3,10,4,4,16],age,0.36)
			roll = 0.6 if trimmed else -0.55
		Beat.SLACK:
			var rest := 1.35 if caught or trimmed else 0.83
			frame = motion.frame_at([16,17,11,5,11,5,5,11,17,11,5],age,rest)
			roll = -0.26 + 0.18 * sin(age * 11) * exp(-age * 1.5)
		Beat.LIFT: frame = motion.frame_at([5,11,17,6,16,7,15,14,13,0],age,0.65)
	var tint := TAIL if trimmed and state in [Beat.OPEN, Beat.GUST] else Color.WHITE
	_hover_pose(frame, PIVOTS[frame], 0.192, face * roll, dt, tint)

func _draw() -> void:
	if _is_dead or state not in [Beat.REEF, Beat.OPEN, Beat.GUST]: return
	var at := to_local(floor_point)
	if state == Beat.GUST:
		var t := clampf(age / (0.19 if trimmed else 0.39), 0, 1)
		var end := Vector2(0,-108) if trimmed else at
		for side in [-1,1]:
			draw_set_transform(end * t, 0, Vector2(side, -1 if trimmed else 1))
			_effect(Tell.SPRAY, Rect2(-6,-60,86,72), Color(TAIL if trimmed else VEIL,1.0-0.65*t))
	elif not trimmed:
		for side in [-1,1]:
			var x: float = side * WIDTH
			_effect(Tell.SPRAY, Rect2(at + Vector2(x - 19,-18), Vector2(38,22)), Color(VEIL, 0.85))
