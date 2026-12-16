extends Node2D

const Hall := preload("res://scripts/systems/KeeperChamber.gd")
const FORMS := preload("res://assets/generated/effects/white_night_forms.webp")
const TALON := Rect2(22,41,586,505)
const WALL := Rect2(693,1,560,619)
const SPIRE := Rect2(14,645,589,608)
const DRAFT := Rect2(712,630,480,622)
const FLUES := [410.0,1310.0]
const RANGE := Hall.BOUNDS.size.x
var _time := 0.0
var _gust := 0.0
var _age := -1.0
var _center := 0.0
var _speed := 0.0
var _struck := false
var _hard := false
var _intensity := 0.0


func _ready() -> void:
	z_index = -1
	position = Vector2(Hall.BOUNDS.position.x,Hall.THRESHOLD.y)
	texture_filter = TEXTURE_FILTER_LINEAR


func fracture(x: float, hard: bool) -> void:
	_center = x - position.x
	_age = 0.0
	_speed = 740.0 if hard else 590.0
	_struck = false
	SoundManager.play_ice_crack()


func calm() -> void:
	_age = -1
	_time = 0.0
	_intensity = 0.0
	queue_redraw()


# One moving front in both directions. Its painted leading shard and its
# contact test use the same time and radius, even on low render rates.
func advance(delta: float, rider: CharacterBody2D, phase: int) -> void:
	if phase < 2:
		return
	_hard = phase == 3
	_time += delta
	_intensity = minf(_time * 1.7, 1.0)
	_gust = sin(_time * (1.64 if _hard else 1.04))
	var p := to_local(rider.global_position)
	var braking := Input.is_action_pressed("brake")
	if not braking:
		rider.velocity.x += _gust * (310 if _hard else 210) * delta
		if p.y > -155 and rider.velocity.y < -110 and Input.is_action_pressed("jump"):
			for x in FLUES:
				if absf(p.x-x) < 71:
					rider.velocity.y = minf(rider.velocity.y, -592.0)
	if _age >= 0:
		_age += delta
		var gap := absf(p.x - _center)
		if not _struck and p.y > -89 and absf(gap - _age*_speed) < 31:
			_struck = true
			rider.take_damage(60 if _hard else 49, to_global(Vector2(_center, 0)), "落锤冰棘", RiderImpact.HEAVY)
		if _age*_speed > maxf(_center, RANGE-_center)+165:
			_age = -1
	queue_redraw()


func _draw() -> void:
	if _intensity <= 0:
		return
	for x in FLUES:
		for i in 2:
			var turn := fmod(_time * 1.08 + float(i)*0.5, 1.0)
			var opacity := _intensity * 0.66 * sin(turn * PI)
			var dx := sin(_time*3.0 + i*PI)*7.0 + 13.0*_gust
			draw_texture_rect_region(FORMS,Rect2(x-79+dx,-206-40*turn,158,224),DRAFT,Color(0.74,0.96,1.0,opacity))
			draw_texture_rect_region(BossAttackTelegraph.POWDER,Rect2(x-45+dx,-16-26*turn,90,24+12*turn),
					BossAttackTelegraph.SPRAY,Color(0.76,0.9,1.0,opacity*0.8))
	if _age < 0:
		return
	for sign_x: float in [-1.0,1.0]:
		for i in 4:
			var x := _age*_speed - 36*i
			if x < 0 or _center + sign_x*x < 12 or _center + sign_x*x > RANGE-12:
				continue
			var h := 93.0 - float(i)*17
			draw_set_transform(Vector2(_center + sign_x*x, 4),0,Vector2(sign_x,1))
			draw_texture_rect_region(FORMS,Rect2(-43,-h,86,h),SPIRE,Color(1,1,1,1.0-0.22*i))
	draw_set_transform(Vector2.ZERO)
