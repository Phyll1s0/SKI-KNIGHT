extends Node2D

const Figure := preload("res://scripts/enemies/WhiteNightFigure.gd")
const Hall := preload("res://scripts/systems/KeeperChamber.gd")
const FORMS := preload("res://assets/generated/effects/white_night_forms.webp")
const TALON := Rect2(22,41,586,505)
const SPIRE := Rect2(14,645,589,608)
const DRAFT := Rect2(712,630,480,622)
const FLUES := [410.0,1310.0]
const RANGE := Hall.BOUNDS.size.x
const SPEED := 740.0
const SECOND_FALL := 1.04

class Fracture:
	var x: float
	var age: float
	var struck := false

	func _init(origin: float, delay: float) -> void:
		x = origin
		age = -delay

var _waves: Array[Fracture] = []
var _time := 0.0
var _gust := 0.0
var _intensity := 0.0


func _ready() -> void:
	z_index = -1
	position = Vector2(Hall.BOUNDS.position.x,Hall.THRESHOLD.y)
	texture_filter = TEXTURE_FILTER_LINEAR


func suspend_hammer(target: float) -> void:
	_waves.append(Fracture.new(target-position.x,SECOND_FALL))


func fracture(x: float, target: float) -> void:
	_waves.append(Fracture.new(x-position.x,0))
	suspend_hammer(target)
	SoundManager.play_ice_strike()


func calm() -> void:
	_waves.clear()
	_time = 0.0
	_intensity = 0.0
	queue_redraw()


func advance(delta: float, rider: CharacterBody2D) -> void:
	_time += delta
	_intensity = minf(_time * 1.7, 1.0)
	_gust = sin(_time * 1.04)
	var p := to_local(rider.global_position)
	var braking := Input.is_action_pressed("brake")
	if not braking:
		rider.velocity.x += _gust * 210 * delta
		if p.y > -155 and rider.velocity.y < -110 and Input.is_action_pressed("jump"):
			for x in FLUES:
				if absf(p.x-x) < 71:
					rider.velocity.y = minf(rider.velocity.y, -592.0)
	# The returning mallet is already committed to the rider's old tracks.
	for i in range(_waves.size()-1,-1,-1):
		var wave := _waves[i]
		var falling := wave.age < 0
		wave.age += delta
		var gap := absf(p.x-wave.x)
		if falling:
			if wave.age >= -0.27 and not wave.struck and gap < 58 and absf(p.y-_head(wave.age)) < 72:
				wave.struck = true
				rider.take_damage(65, to_global(Vector2(wave.x,0)), "回声落锤", RiderImpact.HEAVY)
			if wave.age < 0:
				continue
			SoundManager.play_ice_strike()
		if not wave.struck and p.y > -89 and absf(gap-wave.age*SPEED) < 31:
			wave.struck = true
			rider.take_damage(49, to_global(Vector2(wave.x,0)), "落锤冰棘", RiderImpact.HEAVY)
		if wave.age*SPEED > maxf(wave.x,RANGE-wave.x)+165:
			_waves.remove_at(i)
	queue_redraw()


func _head(age: float) -> float:
	var drop := clampf(1.0+age/0.29,0.0,1.0)
	return lerpf(-302.0,-52.0,drop*drop)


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
	for wave in _waves:
		if wave.age < 0:
			var charge := smoothstep(-SECOND_FALL,-0.34,wave.age)
			draw_set_transform(Vector2(wave.x,_head(wave.age)),0.42*(charge-1))
			draw_texture_rect_region(Figure.RELICS,Rect2(-61,-68,122,136),Figure.MALLET,
					Color(0.79,0.89,1.0,0.22+charge*0.77))
			draw_set_transform(Vector2.ZERO)
			draw_texture_rect_region(BossAttackTelegraph.POWDER,Rect2(wave.x-72,-35,144,42),
					BossAttackTelegraph.SPRAY,Color(0.74,0.94,1,0.34+charge*0.56))
		else:
			_draw_front(wave)


func _draw_front(wave: Fracture) -> void:
	for sign_x: float in [-1.0,1.0]:
		for i in 4:
			var x := wave.age*SPEED - 36*i
			if x < 0 or wave.x + sign_x*x < 12 or wave.x + sign_x*x > RANGE-12:
				continue
			var h := 93.0 - float(i)*17
			draw_set_transform(Vector2(wave.x + sign_x*x, 4),0,Vector2(sign_x,1))
			draw_texture_rect_region(FORMS,Rect2(-43,-h,86,h),SPIRE,Color(1,1,1,1.0-0.22*i))
	draw_set_transform(Vector2.ZERO)
