extends Node2D

# One anchor per drawing: midpoint between the bindings, on the lower ski edge.
const SKATER := preload("res://assets/generated/animation/white_night_skater.webp")
const RELICS := preload("res://assets/generated/animation/white_night_relics.webp")
const DRAWINGS := [
	Rect2(6,8,422,408), Rect2(450,67,412,350), Rect2(891,116,427,300), Rect2(1334,20,432,395),
	Rect2(3,446,421,406), Rect2(443,490,447,361), Rect2(894,444,431,357), Rect2(1336,482,430,375)]
const FEET := [Vector2(226,400), Vector2(655,391), Vector2(1112,389), Vector2(1585,399),
	Vector2(231,823), Vector2(613,822), Vector2(1144,767), Vector2(1560,826)]
const BELL := Rect2(23,0,576,622)
const CLAW := Rect2(633,72,618,512)
const BUCKLER := Rect2(73,635,506,616)
const MALLET := Rect2(673,632,559,620)
const TINTS := [Color("#79dfff"),Color("#cdbbff")]
enum Part { BELL, CLAW, BUCKLER, MALLET }

var _cloth := ShaderMaterial.new()
var _ski := Sprite2D.new()
var _clock := 0.0
var _frame := -1
var _phase := 1
var _flash := 0.0
var _kick := 0.0
var _assembly := 0.0
var _leader := Part.BELL
var _force := 0.0
var _lean := 0.0
var _limbs := [Vector2(46,-60),Vector2(-53,-88),Vector2(-44,-48)]


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR
	_ski.texture = SKATER
	_ski.region_enabled = true
	_cloth.shader = preload("res://scripts/effects/WhiteNightSkin.gdshader")
	_ski.material = _cloth
	add_child(_ski)
	_drawing(0)


func _drawing(index: int) -> void:
	if _frame == index:
		return
	_frame = index
	var region: Rect2 = DRAWINGS[index]
	_ski.region_rect = region
	_ski.offset = region.get_center() - FEET[index]
	var atlas := SKATER.get_size()
	_cloth.set_shader_parameter("cell", Vector4(region.position.x / atlas.x, region.position.y / atlas.y,
		region.size.x / atlas.x, region.size.y / atlas.y))


func hit(from_left: bool) -> void:
	_flash = 0.13
	_kick = 1.0 if from_left else -1.0


func ride(frame: int, side: float, delta: float, lean: float, charge: float, in_air: bool) -> void:
	_clock += delta
	_flash = maxf(0,_flash-delta)
	var hit_ratio := _flash / 0.13
	_drawing(frame)
	_cloth.set_shader_parameter("impact",hit_ratio)
	_cloth.set_shader_parameter("charge",charge)
	_cloth.set_shader_parameter("gust",_clock*12)
	# Keep one continuous centre of mass across the lean, check and slash cels.
	var bank := sin(4.5*_clock) * 0.014
	var bend := 1.0 + bank - 0.085*charge
	var size := Vector2(side*0.425,0.425*bend)
	var angle := lean * side + 0.09 * _kick * hit_ratio
	var recoil := Vector2(_kick*hit_ratio*6,0)
	if in_air:
		var pivot := Vector2(0,-62)
		_ski.transform = Transform2D(angle,pivot-pivot.rotated(angle)+recoil).scaled_local(size)
	else:
		# Lean above the bindings. Rotating the whole sprite buries the ski tails.
		_ski.transform = Transform2D(Vector2(size.x,0),Vector2.DOWN.rotated(angle)*size.y,recoil)


# The bell comes loose from the skis. The three outer pieces have inertia;
# which one swings forward is the tell for the next attack.
func assemble(stage: int, side: float, delta: float, lead: Part, power: float, tilt: float, formation := 1.0) -> void:
	_phase = stage
	_clock += delta
	_flash = maxf(0,_flash-delta)
	_assembly = formation
	_ski.visible = stage == 2 and formation < 0.55
	if _ski.visible:
		_ski.modulate.a = 1.0 - smoothstep(0.0,0.55,formation)
		var rise := Vector2.UP*38*formation
		_ski.transform = Transform2D(-0.6*side*formation,rise).scaled_local(Vector2(side,1)*0.425)
	_leader = lead
	_force = power
	_lean = tilt
	var facing := side * (1.0 - 0.12*power)
	var targets := [Vector2(54,-68),Vector2(-52,-97),Vector2(-50,-50)]
	match lead:
		Part.CLAW:
			targets[0] = Vector2(55+37*power, -61-20*power)
		Part.BUCKLER:
			targets[0] = Vector2(-46,-84)
			targets[1] = Vector2(51+19*power,-86-8*power)
		Part.MALLET:
			targets[2] = Vector2(48,-65-105*power)
	for i in 3:
		var point: Vector2 = targets[i]
		point.x *= facing
		point.y += sin(_clock*3.7+i*2.1)*7
		_limbs[i] = _limbs[i].lerp(point, 1.0-exp(-delta*16))
	queue_redraw()


func _part(rect: Rect2, at: Vector2, span: float, tilt: float, facing: float, light: float) -> void:
	var size := rect.size * (span / rect.size.y)
	draw_set_transform(at,tilt,Vector2(facing,1))
	var tint := Color.WHITE * (light + _flash*6)
	tint.a = smoothstep(0.0,0.44,_assembly)
	draw_texture_rect_region(RELICS,Rect2(-size*0.5,size),rect,tint)


func _draw() -> void:
	if _phase == 1 or _assembly <= 0:
		return
	var outward := (1.0-_assembly)*1.9
	var center := Vector2(_kick*_flash*52,-87+sin(_clock*3.4)*4)
	var lead := int(_leader)-1
	for i in 3:
		if i != lead:
			_limb(i,center,outward,false)
	_part(BELL, center, 155, _lean+sin(_clock*2.2)*0.052, 1.0, 1.05)
	if lead >= 0:
		_limb(lead,center,outward,true)
	draw_set_transform(Vector2.ZERO)


func _limb(i: int, center: Vector2, outward: float, leading: bool) -> void:
	var point: Vector2 = _limbs[i]
	var direction := 1.0 if point.x >= 0 else -1.0
	var pulse := _force if leading else 0.0
	var h: float = [64,86,81][i] + [28,94,46][i]*pulse
	_part([CLAW,BUCKLER,MALLET][i],point+(point-center)*outward, h,
		0.12*sin(_clock*4+i)+outward*direction,direction,1.1+pulse*0.5 if leading else 0.66)
