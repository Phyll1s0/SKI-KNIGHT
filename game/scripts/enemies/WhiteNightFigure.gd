extends Node2D

# One anchor per drawing: midpoint between the bindings, on the lower ski edge.
const SKATER := preload("res://assets/generated/animation/white_night_skater.webp")
const RELICS := preload("res://assets/generated/animation/white_night_relics.webp")
const Change := preload("res://scripts/enemies/WhiteNightChange.gd")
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
var _turn := -1.0
var _shed := Transform2D.IDENTITY
var _facing := 1.0
var _leader := Part.BELL
var _force := 0.0
var _lean := 0.0
var _opening := 0.0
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


func reveal_bell(exposed: bool, delta: float) -> void:
	_opening = move_toward(_opening,1.0 if exposed else 0.0,delta*(12.0 if exposed else 7.0))
	if _phase == 1:
		_cloth.set_shader_parameter("answer",_opening)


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
func assemble(stage: int, side: float, delta: float, lead: Part, power: float, tilt: float) -> void:
	_phase = stage
	_clock += delta
	_flash = maxf(0,_flash-delta)
	_turn = -1.0
	_ski.hide()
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
		# Let the claw, buckler and hammer fall away from the bronze bell.
		point += Vector2(signf(point.x)*26.0,24.0)*_opening
		point.x *= facing
		point.y += sin(_clock*3.7+i*2.1)*7
		_limbs[i] = _limbs[i].lerp(point, 1.0-exp(-delta*16))
	queue_redraw()


func turn(stage: int, side: float, delta: float, age: float) -> void:
	if stage == 2:
		if _turn < 0:
			_shed = _ski.transform
		assemble(stage,side,delta,Part.BELL,0,0)
		if age < 1.1:
			var lift := smoothstep(0.07,0.98,age)
			_ski.show()
			_ski.transform = Transform2D(-side*0.42*lift,Vector2(-side*26,14)*lift) * _shed
			_cloth.set_shader_parameter("impact", _flash/0.13)
			_cloth.set_shader_parameter("gust", _clock*12)
			_cloth.set_shader_parameter("shed",smoothstep(0.13,1.04,age))
	else:
		# Start the outward throw from the last actual shield / claw / hammer pose.
		_phase = stage
		_clock += delta
		_flash = maxf(0,_flash-delta)
		queue_redraw()
	_facing = side
	_turn = age


func _part(rect: Rect2, at: Vector2, span: float, tilt: float, facing: float, light: float,
		opacity := 1.0, atlas: Texture2D = RELICS) -> void:
	var size := rect.size * (span / rect.size.y)
	draw_set_transform(at,tilt,Vector2(facing,1))
	var tint := Color.WHITE * (light + _flash*6)
	if rect == BELL and _turn < 0.0:
		tint *= Color.WHITE.lerp(Color(1.72,1.31,0.72),_opening)
	tint.a = opacity
	draw_texture_rect_region(atlas,Rect2(-size*0.5,size),rect,tint)


func _draw() -> void:
	if _phase == 1:
		return
	var center := Change.BELL_OFFSET + Vector2(_kick*_flash*52, sin(_clock*3.4)*4)
	if _turn >= 0:
		if _phase == 2:
			_gather(center)
		else:
			_unbind(center)
		draw_set_transform(Vector2.ZERO)
		return
	var lead := int(_leader)-1
	for i in 3:
		if i != lead:
			_limb(i,false)
	_part(BELL, center, 155, _lean+sin(_clock*2.2)*0.052, 1.0, 1.05)
	if lead >= 0:
		_limb(lead,true)
	draw_set_transform(Vector2.ZERO)


const PARTS := [CLAW,BUCKLER,MALLET]
const SPANS := [64.0,86.0,81.0]
const REACH := [28.0,94.0,46.0]


func _limb(i: int, leading: bool) -> void:
	var point: Vector2 = _limbs[i]
	var direction := 1.0 if point.x >= 0 else -1.0
	var pulse := _force if leading else 0.0
	var h: float = SPANS[i] + REACH[i]*pulse
	_part(PARTS[i],point,h,0.12*sin(_clock*4+i),direction,1.1+pulse*0.5 if leading else 0.66)


func _chain(center: Vector2, point: Vector2, tension: float) -> void:
	if tension <= 0.0:
		return
	var span := center.distance_to(point)
	var count := maxi(1,ceili(span/42))
	var first := center
	for link in count:
		var u := float(link+1)/count
		var next := center.lerp(point,u)+Vector2.DOWN*span*0.19*sin(PI*u)*tension
		var width := first.distance_to(next)+10
		_part(Change.CHAIN,(first+next)*0.5,width*0.59,first.angle_to_point(next)+0.29,
			1,1.3,tension,Change.DEBRIS)
		first = next


func _gather(center: Vector2) -> void:
	var settle := smoothstep(Change.STRIKE,3.28,_turn)
	for i in 3:
		var strike: float = [Change.BELLS[1],Change.BELLS[2],Change.STRIKE][i]
		var fly := smoothstep(strike-0.89,strike,_turn)
		if fly <= 0:
			continue
		var hand: Vector2 = _limbs[i]
		var sign_x := signf(hand.x)
		var origin: Vector2 = [Vector2(272,72),Vector2(-311,104),Vector2(-94,-225)][i]
		origin.x *= _facing
		var out := hand + (hand-center)*(1.0-settle)*0.97
		var point := (center+origin).lerp(out,fly)
		point.y -= sin(fly*PI)*85
		var size: float = SPANS[i]*(1.0 + 0.46*fly*(1.0-settle))
		var twist := 0.12*sin(_clock*4+i) + (1.0-fly)*sign_x*3.85
		var strike_light := exp(-absf(_turn-strike)*9)
		_chain(center,point,smoothstep(0,0.25,fly)*(1.0-settle))
		_part(PARTS[i],point,size,twist,sign_x,lerpf(1.15,0.66,settle)+0.8*strike_light,smoothstep(0,0.23,fly))
	var scale_up := smoothstep(0.32,0.95,_turn)
	var arc := sin((_turn-0.5)*8.1)*0.42*(1.0-smoothstep(0.5,2.55,_turn))
	var size := lerpf(39,210,scale_up) - 55*settle
	_part(BELL,center+Vector2.UP*25*(1.0-scale_up),size,arc+sin(_clock*2.2)*0.052,1,
		1.05+0.65*exp(-absf(_turn-Change.STRIKE)*6),smoothstep(0.27,0.64,_turn))


func _unbind(center: Vector2) -> void:
	if _turn > 3.47:
		return
	for i in 3:
		var from: Vector2 = _limbs[i]
		var fling := smoothstep(0.12+i*0.08,1.06+i*0.14,_turn)
		var pull := smoothstep(1.28+i*0.26,2.54+i*0.34,_turn)
		var drift: Vector2 = [Vector2(285,-84),Vector2(-340,-46),Vector2(-196,118)][i]
		drift.x *= _facing
		var path := (from-center).lerp(drift,fling).rotated((0.42*fling+1.5*pull)*_facing)
		var point := center+path*(1.0-pull)
		var power := _force if i+1 == _leader else 0.0
		var span: float = (SPANS[i]+REACH[i]*power)*(1.0+0.52*fling)*(1.0-0.93*pull)
		_chain(center,point,smoothstep(0.0,0.21,fling)*(1.0-smoothstep(0.56,0.86,fling)))
		_part(PARTS[i],point,span,0.12*sin(_clock*4+i)+signf(drift.x)*(fling+pull)*3.4,
			signf(from.x),0.71+0.51*fling,1.0-smoothstep(0.77,1.0,pull))
	var snap := smoothstep(0.14,0.62,_turn)
	var shrink := smoothstep(1.35,2.66,_turn)
	var twist := _lean+sin(_clock*2.2)*0.052+_facing*(0.64*snap-1.9*shrink)
	_part(BELL,center,155*(1.0+0.23*snap)*(1.0-shrink),twist,1.0,
		1.05+1.2*shrink,1.0-smoothstep(0.5,0.98,shrink))
