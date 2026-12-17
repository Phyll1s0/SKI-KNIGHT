extends Node2D

# X is shared with the court. Y is relative to the ski surface.
signal cast(origin: Vector2, direction: Vector2, speed: float, damage: int)

const Hall := preload("res://scripts/systems/KeeperChamber.gd")
const Change := preload("res://scripts/enemies/WhiteNightChange.gd")
const ICE := preload("res://assets/generated/effects/white_night_heart.webp")
const SKY := preload("res://assets/generated/backgrounds/white_night_maw.webp")
const SEED := Rect2(116,4,370,614)
const SHELL := Rect2(635,0,591,615)
const SURGE := Rect2(0,730,624,414)
const FANG := Rect2(645,624,587,630)
const CENTER := Hall.BOUNDS.position.x + Hall.BOUNDS.size.x*0.5
const BED := Hall.THRESHOLD.y
const SHEAR_TIME := 0.82
const DROP_TIME := 0.33
const WAVE_SPEED := 824.0
const WAVE_HEIGHT := 102.0
const AIM_HEIGHT := 33.0
const HIGH_EDGE := 164.0
const BREAKER_HEIGHT := 84.0
const FACETS := 2
const SPLIT_TIME := 0.23
enum Mode { FORM, RISE, CORNICE, AVALANCHE, DRAW, VOLLEY, RETURN, OPEN, REVERSE }

var mode := Mode.FORM
var time := 0.0
var duration := 1.0
var shell := FACETS
var max_shell := FACETS
var anchor := Vector2.ZERO
var _rider: CharacterBody2D
var _sky := Sprite2D.new()
var _wind := ShaderMaterial.new()
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _age := 0.0
var _charge := 0.0
var _impact := 0.0
var _pressure := 0.0
var _bond := 1.0
var _block := 0.0
var _splinter := 0.0
var _crack := Vector2.ZERO
var _left_edge := 0
var _round := 0
var _seal := 0
var _high := false
var _breakers: Array[Vector2] = []
var _late := false
var _wave := false
var _wind_dir := 1.0
var _hazard_x := 0.0
var _hit := false
var _crossing := false
var _thrown := 0
var _next := 0.0


func _ready() -> void:
	top_level = true
	position = Vector2(0, BED)
	z_index = -1
	texture_filter = TEXTURE_FILTER_LINEAR
	_sky.texture = SKY
	_sky.z_index = -2
	_sky.scale = Vector2(1856, Hall.BED+42) / SKY.get_size()
	_sky.position = Vector2(CENTER,-(Hall.BED+42)*0.5)
	_wind.shader = preload("res://scripts/effects/WhiteNightMaw.gdshader")
	_sky.material = _wind
	_sky.modulate.a = 0.0
	add_child(_sky)


func form(rider: CharacterBody2D, origin: Vector2) -> void:
	_rider = rider
	_from = to_local(origin) + Change.BELL_OFFSET
	anchor = _from
	_to = Vector2(CENTER,-320)


func reveal(seconds: float) -> void:
	# The broken tower is drawn at this anchor first. Its pieces vanish
	# into the same point from which the encased heart emerges.
	time = seconds
	_age = seconds-Change.AWAKEN
	var return_to_play := smoothstep(Change.RETURN_START,Change.AWAKEN,seconds)
	var height := lerpf(820.0, Hall.BED+42, return_to_play)
	_sky.scale.y = height / SKY.get_height()
	_sky.position.y = -height*0.5
	_sky.modulate.a = smoothstep(1.68,3.22,seconds)
	anchor = _from.lerp(Vector2(CENTER,Change.EYE.y),smoothstep(0.31,2.68,seconds)).lerp(_to,return_to_play)
	_pressure = smoothstep(3.40,Change.BREAKTHROUGH,seconds)*(1.0-return_to_play)
	_draw_wind()
	if seconds >= Change.AWAKEN:
		_rise()


func _enter(next: Mode, seconds: float) -> void:
	mode = next
	time = 0.0
	duration = seconds
	_from = anchor
	_hit = false


func _lane() -> float:
	var x := _rider.global_position.x
	var span := 435.0 if _wave else 390.0
	# Never pick the outside shoulder if that would pin the rider to a wall.
	if _crossing:
		var reverse := x + _wind_dir*362
		if absf(reverse-CENTER)<720:
			return reverse
	return x + (span if x <= CENTER else -span)


func _rise() -> void:
	_crossing = false
	_wave = _round%2 == 0
	_round += 1
	_wind_dir = -1.0 if _rider.global_position.x <= CENTER else 1.0
	_to = Vector2(_lane(),-302)
	_enter(Mode.RISE,0.76 if not _late else 0.58)


func _reverse() -> void:
	_crossing = true
	_wave = _round%2 == 0
	_wind_dir = signf(_rider.global_position.x-anchor.x)
	_to = Vector2(_lane(),-322)
	_enter(Mode.REVERSE,0.62)
	SoundManager.play_enemy_action(get_parent(),SoundManager.Action.RUSH)


func _hazard() -> void:
	_hazard_x = anchor.x if _wave else _rider.global_position.x
	if _wave:
		_wind_dir = 1.0 if _rider.global_position.x > anchor.x else -1.0
	_enter(Mode.AVALANCHE if _wave else Mode.CORNICE, SHEAR_TIME + (1.18 if _wave else DROP_TIME+0.26))
	SoundManager.play_enemy_action(get_parent(),SoundManager.Action.RUSH if _wave else SoundManager.Action.FROST)


func _surge_x() -> float:
	return _hazard_x + _wind_dir * maxf(0.0,time-SHEAR_TIME)*WAVE_SPEED


func _tip_y() -> float:
	var fall := clampf((time-SHEAR_TIME)/DROP_TIME,0.0,1.0)
	return lerpf(-262.0,8.0,fall*fall)


func _strike(delta: float) -> void:
	var p := to_local(_rider.global_position)
	if _wave and not Input.is_action_pressed("brake"):
		_rider.velocity.x += _wind_dir * (384.0 if _late else 288.0) * delta
	if time < SHEAR_TIME or _hit:
		return
	var source := Vector2(_hazard_x,_tip_y())
	if _wave:
		source = Vector2(_surge_x(),-45)
		# The spray above and behind the rolling lip has no contact damage.
		if absf(p.x-source.x)>54 or p.y+24 < -(WAVE_HEIGHT-10):
			return
	elif absf(p.x-source.x) > 67 or p.y-21 > source.y or p.y+24 < source.y-183:
		return
	_hit = true
	_rider.take_damage(93 if _late else 87, to_global(source), "逆雪" if _wave else "悬冰", RiderImpact.HEAVY)


func _draw_back() -> void:
	# The body and the forming blade announce the next height. A miss never
	# changes it; breaking a facet always does, even across a reversal.
	_high = (_seal+max_shell-shell)%2 == 1
	_to = Vector2(_lane(), -HIGH_EDGE-19.0 if _high else -69.0)
	_enter(Mode.DRAW, 0.52 if _late else 0.64)
	SoundManager.play_combat_bell(false)


func _volley() -> void:
	_thrown = 0
	_next = 0.58 if _high or _crossing else 0.42
	_enter(Mode.VOLLEY,5.2)


func _shoot() -> void:
	var gap := _rider.global_position.x-anchor.x
	# No point-blank spawn. Cutting under the shell baits a relocation instead.
	if absf(gap) < 222:
		_enter(Mode.RETURN,1.14 if _thrown>0 else 0.24)
		return
	var sign_x := signf(gap)
	var speed := 776.0 if _late else 652.0
	var origin := Vector2(anchor.x + sign_x*58,-HIGH_EDGE if _high else -AIM_HEIGHT)
	if _high:
		_breakers.append(Vector2(origin.x,speed*sign_x))
	cast.emit(to_global(origin),Vector2(sign_x,0),speed,74 if _late else 65)
	_thrown += 1
	if _thrown == 3:
		_enter(Mode.RETURN,1.45)
		return
	# A long and two short bell strokes; mirror the spacing across the court.
	var short := _thrown == 1 if _crossing else _thrown == 2
	if _high:
		_next = time + (1.18 if short else 1.44)
	elif _late:
		_next = time + (0.72 if short else 1.19)
	else:
		_next = time + (0.87 if short else 1.17)


# Each high edge travels with a low lip of snow. The lip cannot be
# parried; it breaks up when the corresponding facet shatters.
func _roll(delta: float) -> void:
	var p := to_local(_rider.global_position)
	for i in range(_breakers.size()-1,-1,-1):
		var front := _breakers[i]
		front.x += front.y*delta
		if absf(p.x-front.x)<42 and p.y > -BREAKER_HEIGHT-15:
			_rider.take_damage(89 if _late else 78,to_global(Vector2(front.x,-34)),"卷雪",RiderImpact.HEAVY)
			_breakers.remove_at(i)
		elif absf(front.x-CENTER)>Hall.BOUNDS.size.x*0.5+85:
			_breakers.remove_at(i)
		else:
			_breakers[i] = front


func advance(delta: float, enraged: bool, blade_in_flight: bool) -> void:
	_late = enraged
	if not _breakers.is_empty():
		_roll(delta)
	_age += delta
	time = minf(duration,time+delta)
	_impact = maxf(0.0,_impact-delta*5.6)
	_block = maxf(0.0,_block-delta*4.5)
	_splinter = maxf(0.0,_splinter-delta*2.8)
	_charge = 0.0
	var t := time/duration
	match mode:
		Mode.RISE, Mode.DRAW, Mode.REVERSE:
			anchor = _from.lerp(_to,smoothstep(0,1,t))
			anchor.y -= sin(t*PI)*64
			if t >= 1.0:
				if mode != Mode.DRAW:
					_hazard()
				else:
					_volley()
		Mode.CORNICE,Mode.AVALANCHE:
			_charge = smoothstep(0.0,SHEAR_TIME,time)
			if time >= SHEAR_TIME and time-delta < SHEAR_TIME:
				SoundManager.play_ice_strike()
			_strike(delta)
			if t >= 1.0:
				if _wave and _late and not _crossing:
					_wave = false
					_hazard()
				else:
					_draw_back()
		Mode.VOLLEY:
			_charge = smoothstep(_next-0.36,_next,time)
			if time >= _next:
				_shoot()
		Mode.RETURN:
			# Recovery is a minimum. A skier can retreat to the far wall
			# after the last cast and still meet the blade there.
			if t >= 1.0 and not blade_in_flight:
				_rise()
		Mode.OPEN:
			anchor = _from.lerp(_to,smoothstep(0.0,0.46,time))
			anchor.y += 5.0*sin(_age*5)
			if t >= 1.0:
				_seal += 1
				max_shell = FACETS+1 if _late else FACETS
				shell = max_shell
				_left_edge = 0
				_rise()
	_bond = move_toward(_bond, 0.0 if mode == Mode.OPEN else 1.0, delta*3.4)
	_pressure = lerpf(_pressure, minf(1.0,_charge + _impact*0.4), 1.0-exp(-delta*7.0))
	_draw_wind()


func _draw_wind() -> void:
	var eye := (anchor - _sky.position) / (_sky.scale*SKY.get_size()) + Vector2(0.5,0.5)
	_wind.set_shader_parameter("heart",eye)
	_wind.set_shader_parameter("bond",_bond*(0.72+0.24*_pressure))
	_wind.set_shader_parameter("breath",_age)
	_wind.set_shader_parameter("strain",_pressure)
	_wind.set_shader_parameter("gust",_wind_dir if mode == Mode.AVALANCHE else 0.0)
	queue_redraw()


func return_edge(from_left: bool) -> bool:
	if mode not in [Mode.VOLLEY,Mode.RETURN] or shell <= 0:
		return false
	_crack = _shard(0 if from_left else shell-1)
	if from_left:
		_left_edge += 1
	_splinter = 1.0
	_block = 0.0
	shell -= 1
	_impact = 1.0
	_breakers.clear()
	# The returning blade already supplies the impact. Ring only on exposure.
	if shell == 0:
		var gap := _rider.global_position.x - anchor.x
		_to = Vector2(anchor.x+signf(gap)*maxf(0,absf(gap)-296),-66)
		_enter(Mode.OPEN, 2.10 if not _late else 1.82)
	elif max_shell > FACETS and shell == FACETS:
		_reverse()
	else:
		_draw_back()
	return true


func deflect() -> void:
	if _block > 0.0:
		return
	_block = 1.0
	SoundManager.play_enemy_action(get_parent(), SoundManager.Action.HEAVY)


func exposed() -> bool:
	return mode == Mode.OPEN and time >= SPLIT_TIME


func hit() -> void:
	_impact = 1.0


func fade() -> void:
	var thaw := create_tween()
	thaw.tween_property(self,"modulate:a",0.0,0.74)


func _paint(region: Rect2, at: Vector2, size: Vector2, angle := 0.0, color := Color.WHITE, sign_x := 1.0) -> void:
	draw_set_transform(at,angle,Vector2(sign_x,1))
	draw_texture_rect_region(ICE,Rect2(-size*0.5,size),region,color)


func _shard(index: int) -> Vector2:
	var angle := (float(index+_left_edge)-0.5*(max_shell-1))*0.61 + sin(_age*3.6)*0.065
	return anchor+Vector2.UP.rotated(angle)*(101+_charge*12)


func _open_eye() -> void:
	var reveal_core := smoothstep(3.96,4.52,time)
	if reveal_core <= 0:
		return
	var cleave := smoothstep(4.35,Change.BREAKTHROUGH+0.10,time)*(1.0-smoothstep(4.92,5.52,time))
	var seal := smoothstep(4.99,Change.AWAKEN,time)
	var span := Vector2(152,154) * lerpf(1.18+reveal_core*1.42,1.0,seal)
	var opacity := Color(1,1,1,reveal_core)
	_paint(SEED,anchor,Vector2(84,131)*span.y/154.0,0,opacity)
	# Cut the painted shell along its jagged seam. No second, targetable
	# core is spawned, and the two halves meet exactly before play resumes.
	for side: float in [-1,1]:
		var rim := PackedVector2Array([Vector2(side*0.5,-0.5)])
		for i in 21:
			var y := float(i)/20.0-0.5
			rim.append(Vector2(0.018*sin(56*y)+0.011*cos(83*y),y))
		rim.append(Vector2(side*0.5,0.5))
		var uv := PackedVector2Array()
		for i in rim.size():
			uv.append((SHELL.get_center()+rim[i]*SHELL.size)/ICE.get_size())
			rim[i] *= span
		draw_set_transform(anchor+Vector2(side*span.x*0.199*cleave,0),side*cleave*0.085)
		draw_polygon(rim,PackedColorArray([opacity]),uv,ICE)
	for i in shell:
		var shard := _shard(i)
		var point := anchor+(shard-anchor).rotated((1-i*2)*0.92*(1.0-seal))*(2.95-1.95*seal)
		_paint(FANG,point,Vector2(33,53)*(2.24-1.24*seal),(point-anchor).angle()-PI/2,Color(1,1,1,seal))
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	if mode == Mode.FORM:
		_open_eye()
		return
	if mode == Mode.CORNICE:
		var shake := sin(time*47.0) * _charge * 2.5
		var point := Vector2(_hazard_x+shake,_tip_y()-94)
		var tint := Color.WHITE
		tint.a = smoothstep(0.0,0.23,time) * (1.0-smoothstep(SHEAR_TIME+DROP_TIME,duration,time))
		_paint(FANG,point,Vector2(152,191),0,tint)
		if time < SHEAR_TIME:
			# Snow shaken loose from the cornice is the only warning on the snow.
			for i in 9:
				var flake := Vector2(_hazard_x+sin(i*16.0)*54, -264+fposmod(time*480+i*35,263))
				_paint(FANG,flake,Vector2(7,11),i*4+time*7,Color(1.0,1.0,1.0,0.75))
	if mode == Mode.AVALANCHE:
		var h := WAVE_HEIGHT * (0.22+0.78*smoothstep(0.0,SHEAR_TIME,time))
		var edge := Color.WHITE
		edge.a = 1.0-smoothstep(duration-0.12,duration,time)
		_paint(SURGE,Vector2(_surge_x()-_wind_dir*39, -h*0.43), Vector2(233,h*1.1),0,edge,_wind_dir)
	var aperture := smoothstep(0,SPLIT_TIME,time) if mode == Mode.OPEN else 0.0
	if mode == Mode.OPEN:
		aperture -= 0.43*smoothstep(duration-0.29,duration,time)
	var size := 1.0 + 0.024*sin(_age*5.6) + _impact*0.12 + _charge*0.065
	var spin := 0.05*sin(_age*4) + 0.1*_impact
	var white := Color.WHITE * (1.04+_impact*0.65+_charge*0.35)
	white.a = 1
	var core := Vector2(anchor.x,minf(anchor.y,-64*size))
	_paint(SEED,core,Vector2(84,131)*size,spin,white)
	if aperture < 1.0:
		var ice := white.lerp(Color(0.5,0.78,1.0),_block)
		ice.a = 1.0-aperture
		var shake := sin(_block*TAU*2.0)*_block*4.0
		var shell_size := Vector2(152,154)*size*(1.0+0.48*aperture)
		var centre := Vector2(anchor.x+shake,minf(anchor.y,-0.5*shell_size.y))
		_paint(SHELL,centre,shell_size,-spin,ice)
	# Each piece of the floating crown breaks off when a returned blade lands.
	for i in shell:
		var shard := _shard(i)
		_paint(FANG,shard,Vector2(33,53),(shard-anchor).angle()-PI/2,white)
	if _splinter > 0.0:
		var age := 1.0-_splinter
		for i in 7:
			var drift := Vector2.UP.rotated((i-3)*0.47)*(67.0+i%3*18)*age
			drift.y += 93*age*age
			_paint(FANG,_crack+drift,Vector2(12,24)*_splinter,i+age*7,Color.WHITE)
	for front in _breakers:
		var direction := signf(front.y)
		_paint(SURGE,Vector2(front.x-direction*31,-BREAKER_HEIGHT*0.45),
				Vector2(174,BREAKER_HEIGHT),0,Color.WHITE,direction)
	if mode == Mode.VOLLEY:
		var sign_x := signf(_rider.global_position.x-anchor.x)
		var origin := Vector2(anchor.x+sign_x*65,-HIGH_EDGE if _high else -AIM_HEIGHT)
		if _high:
			var h := BREAKER_HEIGHT*(0.25+0.75*_charge)
			_paint(SURGE,Vector2(anchor.x+sign_x*27,-h*0.45),Vector2(174,h),0,white,sign_x)
		_paint(SEED,origin,Vector2(15,44)*_charge,PI*0.5,white)
	draw_set_transform(Vector2.ZERO)
