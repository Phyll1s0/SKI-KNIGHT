extends Node2D

# A pair of skids points along the ice. A closing print stays on the
# committed landing, even when the keeper passes above it.
enum Mark { CLAW, RUN, LEAP }
const POWDER := preload("res://assets/generated/effects/alpine_tells.webp")
const SPRAY := Rect2(28,566,477,385)
const RIME := preload("res://assets/generated/effects/ice_crack_burst_effect.png")
const HOLLOW := Color("#233c5a")
const FIRE := Color("#f18656")
const LIGHT := Color("#ffe6ab")

var mark: Mark
var _width := 0.0
var _reach := 0.0
var _charge := 0.0
var _flight := 0.0

func _ready() -> void:
	top_level = true
	z_index = 1
	hide()

func _warn(kind: Mark, at: Vector2, progress: float) -> void:
	# Commit the print at the first tell, before any last step on the ice.
	if kind != Mark.LEAP or not visible or mark != Mark.LEAP:
		global_position = at
	if not visible:
		SoundManager.play_boss_telegraph()
		show()
	mark = kind
	_charge = clampf(progress,0.0,1.0)
	_flight = 0.0
	queue_redraw()

func show_run(sole: Vector2, destination: float, progress: float) -> void:
	_warn(Mark.RUN,sole,progress)
	_reach = destination - sole.x

func show_print(at: Vector2, half_width: float, progress: float, leap: bool) -> void:
	_warn(Mark.LEAP if leap else Mark.CLAW,at,progress)
	_width = half_width

func follow(sole: Vector2, t: float) -> void:
	if not visible: return
	_flight = clampf(t,0.0,1.0)
	_charge = 1.0
	if mark == Mark.RUN:
		_reach -= sole.x - global_position.x
		global_position = sole
	queue_redraw()

func hide_warning() -> void:
	hide()

func _draw() -> void:
	match mark:
		Mark.RUN: _skid()
		Mark.LEAP: _landing()
		Mark.CLAW: _rake()

func _skid() -> void:
	var length := absf(_reach)
	var strength := smoothstep(0.0,0.85,_charge)
	var front := length * lerpf(0.12,1.0,strength)
	var alpha := 1.0 - smoothstep(0.3,0.8,_flight)
	draw_set_transform(Vector2.ZERO,0,Vector2(signf(_reach),1))
	if length > 25.0 and alpha > 0.0:
		for side in [-1,1]:
			var start := Vector2(22,side * 3)
			var tip := Vector2(length,side * 1.2)
			draw_line(start,tip,Color(HOLLOW,0.75*alpha),3.8,true)
			draw_line(start,tip,Color(FIRE,0.85*alpha),1.8,true)
			draw_line(start,start.lerp(tip,strength),Color(LIGHT,alpha),1.0,true)
		draw_texture_rect_region(POWDER,Rect2(front-52,-24,56,28),SPRAY,Color(1.0,0.9,0.78,alpha))
	if _flight > 0.0:
		var throw_back := sin(PI*_flight)
		draw_texture_rect_region(POWDER,Rect2(-44-75*throw_back,-9-39*throw_back,55+75*throw_back,15+39*throw_back),
			SPRAY,Color(0.82,0.95,1.0,throw_back))
	draw_set_transform(Vector2.ZERO)

func _landing() -> void:
	var depth := smoothstep(0.0,1.0,_charge)
	var descent := smoothstep(0.42,0.93,_flight)
	var radius := _width * lerpf(1.27,1.0,depth)
	var glow := 0.38 + 0.40*depth + 0.22*descent
	var height := 14.0 + 15.0*descent
	draw_texture_rect(RIME,Rect2(-radius*1.55,-height*0.65,radius*3.1,height),false,Color(1,0.86,0.75,glow))
	draw_set_transform(Vector2.ZERO,0,Vector2(1,0.23))
	var sweep := PI * lerpf(0.48,1.0,depth)
	for side in [0.0,PI]:
		draw_arc(Vector2.ZERO,radius,side-sweep*0.5,side+sweep*0.5,24,Color(HOLLOW,0.9),16,true)
		draw_arc(Vector2.ZERO,radius,side-sweep*0.5,side+sweep*0.5,24,FIRE.lerp(LIGHT,descent),7,true)
	draw_set_transform(Vector2.ZERO)
	for side in [-1,1]:
		draw_set_transform(Vector2(side*radius,0),0,Vector2(-side,1))
		draw_texture_rect_region(POWDER,Rect2(-19,-height,22,height+3),SPRAY,Color(1,0.9,0.7,glow))
	draw_set_transform(Vector2.ZERO)

func _rake() -> void:
	for i in 3:
		var tip := Vector2(_width*(0.72-i*0.05),i*3-5)
		var root := Vector2(-_width,tip.y+1)
		draw_line(root,tip,Color(HOLLOW,0.90),3.1,true)
		draw_line(root,root.lerp(tip,_charge),FIRE.lerp(LIGHT,_charge),1.4,true)
