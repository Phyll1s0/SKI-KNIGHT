extends Node2D
class_name BossAttackTelegraph

# These cues belong to the actor. Destination, reach and aim stay in combat logic.
const POWDER := preload("res://assets/generated/effects/alpine_tells.webp")
const SPRAY := Rect2(28, 566, 477, 385)
const FLAKE := preload("res://assets/generated/animation/hoarfrost_pulse.webp")
enum Cue { LOAD, CAST, WAKE, SEAL }

var boss_audio := true
var warning_pitch := 1.0
var _cue := Cue.LOAD
var _phase := 0.0
var _size := 1.0
var _direction := 1.0

func _ready() -> void:
	z_index = 1
	hide()

func _pose(cue: Cue, anchor: Vector2, progress: float, size: float) -> void:
	if not visible and boss_audio and cue != Cue.WAKE:
		SoundManager.play_boss_telegraph(warning_pitch)
	_cue = cue
	position = anchor
	_phase = clampf(progress, 0.0, 1.0)
	_size = size
	show()
	queue_redraw()

func gather(foot: Vector2, progress: float, size := 1.0) -> void:
	_pose(Cue.LOAD, foot, progress, size)

func cast(hand: Vector2, progress: float) -> void:
	_pose(Cue.CAST, hand, progress, 1.0)

func seal(hand: Vector2, progress: float) -> void:
	_pose(Cue.SEAL, hand, progress, 1.0)

func wake(foot: Vector2, direction: float, progress: float) -> void:
	_direction = direction
	_pose(Cue.WAKE, foot, progress, 1.0)

func hide_warning() -> void:
	hide()

func _draw() -> void:
	match _cue:
		Cue.SEAL:
			const Press := preload("res://scripts/effects/KeeperImprint.gd")
			var size := 7.0+14.0*smoothstep(0,0.62,_phase)-6.0*smoothstep(0.82,1.0,_phase)
			draw_set_transform(Vector2.ZERO,1.78*_phase)
			draw_texture_rect_region(Press.ART,Rect2(-size,-size,2*size,2*size),
					Press.PATCH[Press.Kind.LOCK],Color(1.2,1.2,1.1,smoothstep(0,0.22,_phase)))
		Cue.CAST:
			var cell := FLAKE.get_size() / Vector2(3, 2)
			var key := mini(5, floori(_phase * 6.0))
			var src := Rect2(Vector2(key % 3, floori(key / 3.0)) * cell, cell)
			var radius := 10.0 + 9.0 * smoothstep(0.1, 0.9, _phase)
			draw_texture_rect_region(FLAKE, Rect2(-radius, -radius, 2 * radius, 2 * radius),
				src, Color(1.25, 1.12, 1.0, 0.4 + 0.6 * _phase))
		Cue.LOAD:
			var lift := smoothstep(0.12, 0.95, _phase)
			var opacity := 0.58 * sin(lift * PI * 0.78)
			for side in [-1, 1]:
				draw_set_transform(Vector2.ZERO, 0, Vector2(side, 1) * _size)
				draw_texture_rect_region(POWDER, Rect2(3 + 7 * lift, -4 - 11 * lift, 22, 6 + 11 * lift),
					SPRAY, Color(0.9, 0.97, 1.0, opacity))
		Cue.WAKE:
			var trail := sin(PI * _phase)
			draw_set_transform(Vector2.ZERO, 0, Vector2(_direction, 1))
			draw_texture_rect_region(POWDER, Rect2(-40 - 47 * trail, -9 - 25 * trail, 40 + 47 * trail, 12 + 25 * trail),
				SPRAY, Color(0.82, 0.95, 1.0, trail * 0.8))
