extends CharacterBody2D

# Two independent clocks: the body conducts, the hanging weights keep
# swinging even after the hands have pulled back. A sword can cut the beat.
signal silenced

const Brass := preload("res://scripts/systems/ChoirBrass.gd")
const Spark := preload("res://scripts/effects/SteelContact.gd")
const ART := preload("res://assets/generated/animation/furnace_conductor.webp")
const WON := "cast_conductor_silenced"
const MAX_HP := 720
const BOTTOM := 648.0
const HOME := 1282.0
enum Beat { LISTEN, HAUL, SWING, WIND, ROLL, REEL, COIL, CROSS, OPEN, RECOVER }
var rider: CharacterBody2D
var beat := Beat.LISTEN
var age := 0.0
var hp := MAX_HP
var _is_dead := false
var _clock := 0.0
var _face := -1
var _turned := -1.0
var _sprite := Sprite2D.new()
var _arms: Array[Node2D] = []
var _gears: Array[Sprite2D] = []
var _disc: Sprite2D
var _start := Vector2.ZERO
var _rim := Vector2.ZERO
var _glint := 0.0
var _wound := 0.0
var _pattern := 0
var _double := false
var _reached := false
var _tempo := 1.0
var _from_pose := 0.0
var _traverse := Vector2.ZERO
var _pose := 0.0

func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	add_to_group("enemy")
	var hull := CollisionShape2D.new()
	hull.name = "CollisionShape2D"
	var core := CapsuleShape2D.new()
	core.radius = 49
	core.height = 147
	hull.shape = core
	add_child(hull)
	_sprite.texture = ART
	_sprite.name = "Sprite2D"
	_sprite.hframes = 12
	_sprite.vframes = 5
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sprite.offset.y = -107
	add_child(_sprite)
	for i in 2:
		var arm := Node2D.new()
		arm.name = "Hammer%d" % i
		add_child(arm)
		arm.draw.connect(_rope.bind(arm))
		Brass.piece(arm,Brass.STRIKER,Vector2(0,171),102,Vector2(0.5,0.10))
		_arms.append(arm)
		_gears.append(Brass.piece(self,Brass.WHEEL,Vector2.ZERO,67))
	_disc = Brass.piece(self,Brass.WHEEL,Vector2.ZERO,84)
	reset()

func reset() -> void:
	position = Vector2(HOME,BOTTOM-91)
	hp = MAX_HP
	_face = -1
	_turned = -1
	velocity = Vector2.ZERO
	_pattern = 0
	_pose = 0
	_clock = 0
	_wound = 0
	_glint = 0
	_disc.hide()
	_hide_arms()
	_enter(Beat.LISTEN)
	_body(0.0)

func _rope(arm: Node2D) -> void:
	for x in [-4,4]:
		arm.draw_line(Vector2(x,0),Vector2(x,174),Color("#241e1e"),6.0,true)
		arm.draw_line(Vector2(x,0),Vector2(x,174),Color("#977146"),3.4,true)
		arm.draw_line(Vector2(x-1,0),Vector2(x-1,174),Color("#e3c58d"),1.1,true)

func _enter(next: Beat) -> void:
	_from_pose = _pose
	beat = next
	age = 0.0
	_reached = false
	match next:
		Beat.HAUL, Beat.WIND, Beat.COIL:
			_double = hp <= MAX_HP/2
			_tempo = 1.08 if _double else 1.0
			_pattern += 1
			SoundManager.play_enemy_action(self,SoundManager.Action.BELL)
		Beat.CROSS:
			_traverse = Vector2(position.x,clampf(position.x+_face*558.0,260,1510))
			SoundManager.play_enemy_action(self,SoundManager.Action.RUSH)
		Beat.SWING,Beat.ROLL:
			SoundManager.play_enemy_action(self,SoundManager.Action.RUSH)
		Beat.OPEN:
			velocity.x = -_face*95.0
			SoundManager.play_home_bell(false)

func _physics_process(dt: float) -> void:
	if _is_dead or not is_instance_valid(rider) or rider._is_dead or rider.is_traversing_depth(): return
	var gap := rider.global_position - global_position
	if absf(gap.y)>620: return
	_clock += dt
	age += dt
	_glint = maxf(0.0,_glint-dt)
	var dist := absf(gap.x)
	var dir := 1 if gap.x>0 else -1
	var slide := 0.0
	match beat:
		Beat.LISTEN:
			_face = dir
			if age > 0.46:
				var slide_to := 218.0 if _pattern%2 == 1 else 364.0
				slide = dir*clampf((dist-slide_to)*3.1,-205.0,465.0)
				var cornered := position.x > 1465 if dir<0 else position.x < 305
				if cornered and dist<165 and age>0.64 and _pattern>0:
					_enter(Beat.COIL)
				elif age > 0.94 and (absf(dist-slide_to)<82 or age>1.65):
					_enter(Beat.WIND if dist>285 or (_pattern%3==2 and dist>135) else Beat.HAUL)
		Beat.HAUL,Beat.SWING:
			if beat == Beat.HAUL:
				slide = -_face*116.0 if dist<151 else _face*clampf((dist-181)*2.8,0.0,154.0)
			_conduct()
		Beat.WIND,Beat.ROLL,Beat.REEL:
			if beat == Beat.WIND: slide = -_face*103.0
			_roll()
		Beat.COIL,Beat.CROSS:
			_cross()
		Beat.OPEN:
			if age >= 1.40: _enter(Beat.RECOVER)
		Beat.RECOVER:
			if age >= 0.41: _enter(Beat.LISTEN)
	if _is_dead: return
	velocity.x = move_toward(velocity.x,slide,dt*1380)
	position.x = clampf(position.x+velocity.x*dt,260,1510)
	_body(dt)


# A pinned armour unit braces behind the wheel, shows its rim, then skates
# through. Only the exposed brass rim can stop the committed pass.
func _cross() -> void:
	var winding := beat == Beat.COIL
	var t := minf(1.0,age/(0.71 if winding else 0.81))
	var k := smoothstep(0.0,1.0,t)
	_disc.show()
	if winding:
		_pose = lerpf(_from_pose,16.0,k)
		_disc.position = Vector2(_face*lerpf(27.0,83.0,k),-36+78*k)
		_disc.modulate.a = k
		_disc.rotation = _face*7.0*k
		if t>=1: _enter(Beat.CROSS)
		return
	position.x = lerpf(_traverse.x,_traverse.y,k)
	_pose = 16.0+29.0*smoothstep(0,0.76,t)
	_disc.position.y = lerpf(42,0,smoothstep(0.72,1.0,t))
	_disc.rotation = _face*(7.0+13*k)
	_disc.modulate.a = 1.0-smoothstep(0.76,1.0,t)
	if t<0.86 and _deflect(_disc.global_position,Vector2(28,31)): return
	if t<0.86 and rider.global_position.distance_to(_disc.global_position)<54.0:
		_strike(41,_disc.global_position)
	if t>=1.0:
		_disc.hide()
		_enter(Beat.RECOVER)

func _conduct() -> void:
	var raising := beat == Beat.HAUL
	var t := age*_tempo
	if raising:
		_pose = lerpf(_from_pose,28.0,smoothstep(0,0.79,t))
		if t >= 0.79: _enter(Beat.SWING)
	else:
		_pose = 28.0+17.0*smoothstep(0.0,0.49,t)
	for i in (2 if _double else 1):
		var arm := _arms[i]
		var wheel := _gears[i]
		var u := -1.0 if raising else (t-i*0.44)/0.71
		var line := clampf(position.x+_face*(204.0+i*112.0),114.0,1654.0)
		var anchor := Vector2(line,BOTTOM-269.0)-position
		wheel.position = anchor
		arm.position = anchor
		var pull := smoothstep(0.0,0.72,t) if raising else 1.0-smoothstep(0.96,1.31,u)
		arm.visible = pull > 0.0
		wheel.visible = arm.visible
		arm.modulate.a = minf(1,pull*2.0)
		wheel.modulate.a = arm.modulate.a
		arm.scale.y = 0.18+pull*0.82
		arm.rotation = _face*(1.09-2.18*smoothstep(0.0,1.0,u))
		wheel.rotation = arm.rotation*1.8
		if u<0.0 or u>1.0: continue
		var point := arm.to_global(Vector2.DOWN*222)
		if _deflect(point,Vector2(19,34)): return
		var d := arm.to_local(rider.global_position)-Vector2.DOWN*222
		if absf(d.x)<35 and absf(d.y)<58:
			_strike(44,point)
	queue_redraw()
	if not raising and t >= (1.40 if _double else 0.96):
		_hide_arms()
		_enter(Beat.RECOVER)

func _roll() -> void:
	var t := age*_tempo
	if beat == Beat.WIND:
		var k := smoothstep(0.0,0.73,t)
		_pose = _from_pose + (16.0-_from_pose)*k
		_disc.visible = true
		_disc.position = Vector2(_face*(78.0-32.0*k),-11.0)
		_disc.modulate.a = k
		_disc.rotation = _face*(1.0-k)*5.0
		if t >= 0.74:
			_start = _disc.global_position
			_rim = get_parent().to_global(Vector2(97.0 if _face<0 else 1676.0,BOTTOM-41.0))
			_enter(Beat.ROLL)
		return
	var travel := maxf(0.62,_start.distance_to(_rim)/730.0)
	var going := beat == Beat.ROLL
	var u := minf(1.0,t/travel)
	var target: Vector2 = global_position+Vector2(75.0*_face,-9.0)
	if going:
		var roll := _start.lerp(_rim,u)
		roll.y = lerpf(_start.y,_rim.y,smoothstep(0,0.17,t))
		_disc.global_position = roll
		_pose = 16.0+25.0*smoothstep(0.0,0.43,t)
	else:
		# Outbound runs on the snow; the first return clears a grounded rider.
		var clearance := 56.0 if _double else 104.0
		_disc.global_position = _rim.lerp(target,u)+Vector2.UP*sin(PI*u)*clearance
		_pose = 41.0+17.0*smoothstep(0.0,0.97,u)
		_disc.modulate.a = 1.0-smoothstep(0.77,1.0,u)
	_disc.rotation = _face*_disc.global_position.distance_to(_start)/42.0
	if _disc.modulate.a>0.65:
		if _deflect(_disc.global_position,Vector2(29,28)): return
		if _disc.global_position.distance_to(rider.global_position)<56:
			_strike(39,_disc.global_position)
	if u < 1: return
	if going:
		SoundManager.play_enemy_action(_disc,SoundManager.Action.HEAVY)
		_enter(Beat.REEL)
	else:
		_disc.hide()
		_enter(Beat.RECOVER)

func _strike(damage: int, point: Vector2) -> void:
	if _reached: return
	_reached = true
	rider.take_damage(damage,point,"铸钟师",RiderImpact.HEAVY)

func _deflect(point: Vector2, half: Vector2) -> bool:
	if not Brass.cut_reaches(rider,point,half): return false
	var flash := Spark.new()
	flash.direction = rider._strike_facing
	flash.weight = 1.55
	add_child(flash)
	flash.global_position = point
	_disc.hide()
	_hide_arms()
	_enter(Beat.OPEN)
	take_damage(48,rider.global_position)
	return true

func _hide_arms() -> void:
	for arm in _arms: arm.hide()
	for gear in _gears: gear.hide()
	queue_redraw()

func _draw() -> void:
	for arm in _arms:
		if not arm.visible: continue
		var pin := arm.position
		var peak := Vector2(pin.x,-position.y)
		draw_line(peak,pin,Color(0.12,0.11,0.12,arm.modulate.a),6.0,true)
		draw_line(peak,pin,Color(0.8,0.59,0.34,arm.modulate.a),2.0,true)


func _body(dt: float) -> void:
	var stunned := beat == Beat.OPEN
	if stunned: _pose = lerpf(_from_pose,50 if _from_pose>26 else 16,smoothstep(0,0.23,age))
	if beat == Beat.RECOVER:
		var goal := 59.0 if _from_pose > 30 else 0.0
		_pose = lerpf(_from_pose,goal,smoothstep(0.0,0.41,age))
	if beat == Beat.LISTEN: _pose = 1.0-cos(_clock*4.1)
	_turned = move_toward(_turned,float(_face),dt*10.0)
	_wound = move_toward(_wound,1.0 if stunned else 0.0,dt*5.3)
	position.y = BOTTOM-91.0 + sin(_clock*3.8)*4.0*(1.0-_wound) + 8.0*_wound
	_sprite.frame = clampi(roundi(_pose),0,59)
	_sprite.flip_h = _turned>0
	_sprite.scale = Vector2(0.91*lerpf(0.58,1.0,absf(_turned)),0.91-_wound*0.10)
	_sprite.rotation = -0.085*_face*_wound + velocity.x*0.00019
	_sprite.position = Vector2.DOWN*80
	_sprite.self_modulate = Color.WHITE.lerp(Color("#afc9db"),_wound)
	if _glint>0: _sprite.self_modulate = Color(1.87,1.56,1.28)

func take_damage(amount: int, _from := Vector2.ZERO) -> void:
	if _is_dead or not is_physics_processing(): return
	var armour := 1.5 if beat == Beat.OPEN else (0.85 if beat in [Beat.LISTEN,Beat.RECOVER] else 0.48)
	hp -= maxi(1,roundi(amount*armour))
	_glint = 0.082
	if hp>0: return
	_is_dead = true
	set_physics_process(false)
	set_deferred("collision_layer",0)
	_hide_arms()
	_disc.hide()
	SoundManager.play_enemy_die()
	GameManager.award_keeper_gold(53,get_parent(),global_position)
	GameManager.on_enemy_killed()
	GameManager.gain_exp(112)
	GameManager.set_story_flag(WON)
	SaveSystem.save()
	silenced.emit()
	var fade := create_tween().set_trans(Tween.TRANS_SINE)
	fade.tween_property(_sprite,"rotation",-_face*0.27,0.29)
	fade.parallel().tween_property(_sprite,"position:y",90.0,0.29)
	fade.tween_property(self,"modulate:a",0.0,0.40)
	fade.tween_callback(queue_free)
