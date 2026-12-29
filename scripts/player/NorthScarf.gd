extends Node2D

const Art := preload("res://scripts/systems/Heirloom.gd")
const Fate := preload("res://scripts/systems/SummitFate.gd")
const HEM := [Vector2(1010,810), Vector2(1105,812), Vector2(1159,1146), Vector2(986,1174)]
const STRIPS := 14
var collar: Vector2
var _tick := 0.0
var _air := 0.0
var _speed := 0.0
var _from: Vector2
var _passing := 0.0
const PASS_TIME := 0.52

static func icon() -> AtlasTexture:
	var wrap := AtlasTexture.new()
	wrap.atlas = Art.SHEET
	wrap.region = Art.SCARF
	wrap.filter_clip = true
	return wrap


func _ready() -> void:
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func receive(from: Vector2, wind: float) -> void:
	_from = from
	_air = wind
	_passing = PASS_TIME
	# Stay behind both figures until the trailing end clears the mentor.
	z_as_relative = false
	z_index = -3


func _process(delta: float) -> void:
	var image := get_parent() as Sprite2D
	var skier := image.get_parent() as CharacterBody2D
	var flow := smoothstep(20,570,absf(skier.velocity.x))
	_speed = lerpf(_speed,flow,1.0-exp(-7.2*delta))
	var wind := (1.0 if image.flip_h else -1.0) * 0.65 - clampf(skier.velocity.x/640,-1,1)*0.35
	if _passing > 0.0:
		_passing = maxf(0.0,_passing-delta)
		if _passing == 0.0:
			z_as_relative = true
			z_index = 0
	_air = move_toward(_air,wind,delta*(3.5 if _passing > 0.0 else 9.0))
	_tick = fmod(_tick + delta * (4.0 + _speed*9.0), TAU)
	queue_redraw()


static func _fold(t: float, tick: float, air: float, speed: float) -> Vector2:
	var reach := lerpf(108,199,speed)
	var drop := lerpf(71,4,speed)
	var crest := sin(tick - t*6.7) * (6.0+speed*10.0)
	return Vector2(reach*air*t, (drop + crest)*t + sin(t*PI)*9)


func _draw() -> void:
	var image := get_parent() as Sprite2D
	var anchor := image.get_rect().position + collar + Vector2(-12,0)
	if image.flip_h: anchor.x = -anchor.x
	if _passing > 0.0:
		var t := smoothstep(0.0,PASS_TIME,_passing)
		# Dip through the offered hand before settling behind the collar.
		anchor += (to_local(_from)-anchor).limit_length(200.0)*t + Vector2.DOWN*25.0*sin(t*PI)
	paint_hem(self,anchor,_tick,_air,_speed)


static func paint_hem(canvas: Node2D, anchor: Vector2, tick: float, air: float, speed: float) -> void:
	var size := Art.SHEET.get_size()
	# Take the embroidered end from the actual scarf hanging in the doorway.
	var top := Vector2.ZERO
	var bottom := Vector2.ZERO
	var left := Vector2.ZERO
	var right := Vector2.ZERO
	for i in STRIPS + 1:
		var t := float(i)/STRIPS
		var p := anchor + _fold(t,tick,air,speed)
		var normal := (_fold(t+0.01,tick,air,speed)-_fold(t-0.01,tick,air,speed)).normalized().orthogonal()
		var half := normal * lerpf(7.0,15.5,t)
		var u := HEM[0].lerp(HEM[3],t) / size
		var v := HEM[1].lerp(HEM[2],t) / size
		if i > 0:
			canvas.draw_primitive(PackedVector2Array([top,bottom,p+half,p-half]),
				PackedColorArray([Color.WHITE,Color.WHITE,Color.WHITE,Color.WHITE]),
				PackedVector2Array([left,right,v,u]),Art.SHEET)
		top = p-half
		bottom = p+half
		left = u
		right = v
