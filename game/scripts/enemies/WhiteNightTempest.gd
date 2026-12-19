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
const FALL_END := SHEAR_TIME + DROP_TIME + 0.26
const WAVE_SPEED := 824.0
const WAVE_HEIGHT := 102.0
const BACKWASH_SPEED := 910.0
const BACKWASH_SPAN := 360.0
const AIM_HEIGHT := 33.0
const HIGH_EDGE := 164.0
const BREAKER_HEIGHT := 84.0
const FACETS := 2
const SPLIT_TIME := 0.23
const THAW_TIME := 2.40
enum Mode { FORM, RISE, CORNICE, AVALANCHE, DRAW, DRIFT, VOLLEY, RETURN, OPEN, REVERSE, THAW }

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
var _chip := AudioStreamPlayer.new()
var _ripple := -1.0
var _force := 0.0
var _side := 1.0
var _glow := ShaderMaterial.new()
var _left_edge := 0
var _round := 0
var _seal := 0
var _high := false
var _breakers: Array[Vector2] = []
var _crest := Vector2.ZERO # Fixed takeoff X and direction of the next low breaker.
var _late := false
var _refreezing := false
var _wave := false
var _wind_dir := 1.0
var _hazard_x := 0.0
var _backwash := false
var _backwash_origin := 0.0
var _backwash_dir := 1.0
var _backwash_at := 0.0
var _backwash_hit := false
var _fall_x := 0.0
var _teeth := PackedFloat32Array()
var _fall_age := FALL_END
var _fall_hit := false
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
	_chip.bus = &"Combat"
	_chip.stream = Change.CHIP
	_chip.volume_db = -13.0
	if OS.has_feature("web"):
		_chip.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE
	add_child(_chip)
	var light := Sprite2D.new()
	light.texture = SKY
	light.scale = Vector2(1856, 800) / SKY.get_size()
	light.position = Vector2(CENTER,-200)
	_glow.shader = preload("res://scripts/effects/WhiteNightWake.gdshader")
	light.material = _glow
	light.z_index = -1
	add_child(light)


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


func _lane(crossfire := false) -> float:
	var x := _rider.global_position.x
	var span := 435.0 if _wave else 390.0
	# Allow one carve off the old track without cancelling the incoming edge.
	if crossfire:
		span = 494.0
	# Never pick the outside shoulder if that would pin the rider to a wall.
	if _crossing:
		var reverse := x + _wind_dir*(span if crossfire else 362.0)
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
	_hazard_x = anchor.x
	if not _wave or _late or _round > 1:
		_hang_ice()
	if _wave:
		_wind_dir = 1.0 if _rider.global_position.x > anchor.x else -1.0
	_backwash = _wave and (_late or _round > 1)
	_backwash_hit = false
	if _backwash:
		# Commit both banks before the player jumps. Leave the wall-side exit free.
		var x := _rider.global_position.x
		_backwash_dir = _return_side(x, _wind_dir, BACKWASH_SPAN)
		_backwash_origin = x - _backwash_dir * BACKWASH_SPAN
		_backwash_at = SHEAR_TIME + (0.76 if _crossing else 0.94)
	_enter(Mode.AVALANCHE if _wave else Mode.CORNICE,
			_backwash_at + 0.95 if _backwash else (SHEAR_TIME + 1.18 if _wave else FALL_END))
	SoundManager.play_enemy_action(get_parent(),SoundManager.Action.RUSH if _wave else SoundManager.Action.FROST)


func _return_side(x: float, incoming: float, span: float) -> float:
	return -incoming if absf(x + incoming * span - CENTER) <= 760.0 else incoming


func _backwash_x() -> float:
	return _backwash_origin + _backwash_dir * maxf(0.0, time-_backwash_at) * BACKWASH_SPEED


func _roll_back() -> void:
	if not _backwash or time < _backwash_at or _backwash_hit:
		return
	var p := to_local(_rider.global_position)
	var x := _backwash_x()
	if absf(p.x-x) <= 52 and p.y+24 >= -BREAKER_HEIGHT:
		_backwash_hit = true
		_rider.take_damage(65 if _late else 59, to_global(Vector2(x,-34)), "卷雪", RiderImpact.HEAVY)


func _surge_x() -> float:
	return _hazard_x + _wind_dir * maxf(0.0,time-SHEAR_TIME)*WAVE_SPEED


# A cornice keeps its own clock across draw and release. It never follows
# a dodge, nor does contact with the crest consume the falling tooth.
func _hang_ice() -> void:
	_fall_x = _rider.global_position.x
	_teeth = PackedFloat32Array([_fall_x])
	if _late:
		# Leave a 186 px lane between fixed teeth, always towards open ground.
		_teeth.append(_fall_x + (320.0 if _fall_x < CENTER else -320.0))
	_fall_age = 0.0
	_fall_hit = false


func _tip_y() -> float:
	var fall := clampf((_fall_age-SHEAR_TIME)/DROP_TIME,0.0,1.0)
	return lerpf(-262.0,8.0,fall*fall)


func _drop_ice(delta: float) -> void:
	var before := _fall_age
	_fall_age += delta
	if _fall_age < SHEAR_TIME or _fall_hit or _fall_age > SHEAR_TIME + DROP_TIME:
		return
	if before < SHEAR_TIME:
		SoundManager.play_ice_strike()
	var p := to_local(_rider.global_position)
	var tip := _tip_y()
	if p.y-21 > tip or p.y+24 < tip-183:
		return
	for x in _teeth:
		if absf(p.x-x) <= 67:
			_fall_hit = true
			_rider.take_damage(68 if _late else 62, to_global(Vector2(x, tip)), "悬冰", RiderImpact.HEAVY)
			break


func _strike(delta: float) -> void:
	if not Input.is_action_pressed("brake"):
		_rider.velocity.x += _wind_dir * (384.0 if _late else 288.0) * delta
	if time < SHEAR_TIME or _hit:
		return
	var p := to_local(_rider.global_position)
	var source := Vector2(_surge_x(),-45)
	if absf(p.x-source.x)>54 or p.y+24 < -(WAVE_HEIGHT-10):
		return
	_hit = true
	_rider.take_damage(68 if _late else 62, to_global(source), "逆雪", RiderImpact.HEAVY)


func _draw_back() -> void:
	# The body and the forming blade announce the next height. A miss never
	# changes it; breaking a facet always does, even across a reversal.
	_high = (_seal+max_shell-shell)%2 == 1
	if _high or _late:
		_hang_ice()
	_to = Vector2(_lane(_high or _late), -HIGH_EDGE-19.0 if _high else -69.0)
	_enter(Mode.DRAW, 0.52 if _late else 0.64)
	SoundManager.play_combat_bell(false)


func _volley() -> void:
	_thrown = 0
	_crest = Vector2.ZERO
	_next = 0.58 if _high or _crossing else 0.42
	if _late:
		_next = (0.74 if _crossing else 0.48) if _high else (0.62 if _crossing else 0.39)
	_enter(Mode.VOLLEY,5.2)


func _prime_crest() -> void:
	var x := _rider.global_position.x
	var gap := x-anchor.x
	if absf(gap) < 222:
		return
	var incoming := signf(gap)
	var span := absf(gap)-58
	var front := _return_side(x, incoming, span) if _late and _crossing else incoming
	_crest = Vector2(x - front * span, front)


func _shoot() -> void:
	var gap := _rider.global_position.x-anchor.x
	# No point-blank spawn. Cutting under the shell baits a relocation instead.
	if absf(gap) < 222:
		# Keep the same stroke, height and remaining shots. Drift towards the
		# open side, then let the blade visibly form before releasing it.
		var x := _rider.global_position.x
		# Even an 850px/s pursuit leaves over 222px after the drift and windup.
		_to = Vector2(x + (740.0 if x <= CENTER else -740.0), anchor.y)
		_crest = Vector2.ZERO
		_enter(Mode.DRIFT,0.25)
		return
	var sign_x := signf(gap)
	var speed := 652.0
	if _late:
		speed = 836.0 if (_thrown + shell) % 2 == 0 else 752.0
	var origin := Vector2(anchor.x + sign_x*58,-HIGH_EDGE if _high else -AIM_HEIGHT)
	if _high:
		# In the last crown the low crest can arrive from behind the skier.
		# It crosses the committed track with the high blade, not the new position.
		if _crest.y == 0:
			_prime_crest()
		_breakers.append(Vector2(_crest.x,speed*_crest.y))
		_crest = Vector2.ZERO
	cast.emit(to_global(origin),Vector2(sign_x,0),speed,61 if _late else 55)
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
			_rider.take_damage(65 if _late else 59,to_global(Vector2(front.x,-34)),"卷雪",RiderImpact.HEAVY)
			_breakers.remove_at(i)
		elif absf(front.x-CENTER)>Hall.BOUNDS.size.x*0.5+85:
			_breakers.remove_at(i)
		else:
			_breakers[i] = front


func advance(delta: float, enraged: bool, blade_in_flight: bool) -> void:
	_late = enraged
	if _fall_age < FALL_END:
		_drop_ice(delta)
	if not _breakers.is_empty():
		_roll(delta)
	_age += delta
	if _ripple >= 0.0:
		_ripple += delta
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
			if mode == Mode.AVALANCHE:
				if time >= SHEAR_TIME and time-delta < SHEAR_TIME and _fall_age >= FALL_END:
					SoundManager.play_ice_strike()
				_strike(delta)
				if _backwash and time >= _backwash_at and time - delta < _backwash_at:
					SoundManager.play_enemy_action(get_parent(), SoundManager.Action.RUSH)
				_roll_back()
			if t >= 1.0:
				_draw_back()
		Mode.DRIFT:
			anchor = _from.lerp(_to,smoothstep(0,1,t))
			anchor.y -= sin(t*PI)*72.0
			if t >= 1.0:
				_enter(Mode.VOLLEY,5.2)
				_next = 0.32
		Mode.VOLLEY:
			_charge = smoothstep(_next-0.36,_next,time)
			if _high and _charge > 0 and _crest.y == 0:
				_prime_crest()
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
				max_shell = _fresh_crown()
				shell = max_shell
				_left_edge = 0
				_rise()
	_bond = move_toward(_bond, 0.0 if mode == Mode.OPEN else 1.0, delta*3.4)
	_pressure = lerpf(_pressure, minf(1.0,_charge + _impact*0.4), 1.0-exp(-delta*7.0))
	_draw_wind()


func _fresh_crown() -> int:
	return FACETS+1 if _late else FACETS


func _closing() -> float:
	# Accelerate into the seal. Leave a sliver of gold until the last hit.
	var t := clampf(1.0-(duration-time)/0.26,0.0,1.0)
	return t*t*(2.0-t)


func _draw_wind() -> void:
	var eye := (anchor - _sky.position) / (_sky.scale*SKY.get_size()) + Vector2(0.5,0.5)
	_wind.set_shader_parameter("heart",eye)
	_wind.set_shader_parameter("bond",_bond*(0.72+0.24*_pressure))
	_wind.set_shader_parameter("breath",_age)
	_wind.set_shader_parameter("strain",_pressure)
	_wind.set_shader_parameter("gust",_wind_dir if mode == Mode.AVALANCHE else 0.0)
	if mode != Mode.FORM:
		var opening := 1.0-_closing() if mode == Mode.OPEN else 0.0
		var dawn := mode == Mode.THAW
		var pulse := 0.0 if _ripple < 0 else _force * (1.0-smoothstep(0.0,0.80,_ripple))
		_wind.set_shader_parameter("pulse",pulse)
		_wind.set_shader_parameter("elapsed",maxf(0,_ripple))
		_wind.set_shader_parameter("fury",1.0 if _late else 0.0)
		_wind.set_shader_parameter("clearing",time if dawn else 0.0)
		_glow.set_shader_parameter("source",anchor-Vector2(CENTER,0))
		_glow.set_shader_parameter("air",_age)
		_glow.set_shader_parameter("warmth",float(dawn)+opening*smoothstep(0.04,SPLIT_TIME,time))
		_glow.set_shader_parameter("drift",time if dawn else 0.0)
		_glow.set_shader_parameter("strength",0.15*_pressure + pulse*0.66 + 0.40*opening)
	queue_redraw()


func _rebound(point: Vector2, strength: float) -> void:
	# Ripples stay where the blade hit even if the next move crosses the court.
	_ripple = 0.0
	_force = strength
	_wind.set_shader_parameter("origin",(point-_sky.position)/(_sky.scale*SKY.get_size())+Vector2(0.5,0.5))


func return_edge(from_left: bool) -> bool:
	if mode not in [Mode.DRIFT,Mode.VOLLEY,Mode.RETURN] or shell <= 0:
		return false
	_crack = _shard(0 if from_left else shell-1)
	_side = -1.0 if from_left else 1.0
	if from_left:
		_left_edge += 1
	_splinter = 1.0
	_block = 0.0
	shell -= 1
	_impact = 1.0
	_breakers.clear()
	_fall_age = FALL_END
	_rebound(anchor,1.0 if shell == 0 else 0.62)
	_chip.pitch_scale = 0.87 + (max_shell-shell)*0.09
	if DisplayServer.get_name() != "headless":
		_chip.play()
	# The full bell is reserved for actual exposure.
	if shell == 0:
		_refreezing = false
		var gap := _rider.global_position.x - anchor.x
		_to = Vector2(anchor.x+signf(gap)*maxf(0,absf(gap)-176),-66)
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
	return mode == Mode.OPEN and time >= SPLIT_TIME and not _refreezing


func refreeze() -> void:
	_refreezing = true
	duration = minf(duration, time + 0.26)


func hit() -> void:
	_impact = 1.0
	_rebound(anchor,0.44)


func thaw() -> void:
	_enter(Mode.THAW,THAW_TIME)
	add_to_group("story_echo")
	_breakers.clear()
	_fall_age = FALL_END
	_rebound(anchor,1.0)
	_draw_wind()


func advance_thaw(delta: float) -> bool:
	time += delta
	_age += delta
	_ripple = time
	_pressure = 1.0-smoothstep(0.0,0.54,time)
	_bond = 0.0
	_draw_wind()
	return time + 0.000001 >= THAW_TIME


func _paint(region: Rect2, at: Vector2, size: Vector2, angle := 0.0, color := Color.WHITE, sign_x := 1.0) -> void:
	if region == SURGE:
		_bank(ICE, region, at, sign_x, Rect2(-size*0.5,size), color)
		return
	draw_set_transform(at,angle,Vector2(sign_x,1))
	draw_texture_rect_region(ICE,Rect2(-size*0.5,size),region,color)

# Crop the source as well as the destination, including mirrored waves.
func _bank(texture: Texture2D, source: Rect2, at: Vector2, facing: float, box: Rect2, tint: Color) -> void:
	var center := (CENTER - at.x) * facing
	var left := maxf(box.position.x, center - 848.0)
	var right := minf(box.end.x, center + 848.0)
	if right <= left: return
	var scale_x := source.size.x / box.size.x
	source.position.x += (left - box.position.x) * scale_x
	source.size.x = (right - left) * scale_x
	box.position.x = left
	box.size.x = right - left
	draw_set_transform(at, 0, Vector2(facing,1))
	draw_texture_rect_region(texture, box, source, tint)


func _shard(index: int) -> Vector2:
	var slot := float(index+_left_edge)-0.5*(max_shell-1)
	if mode == Mode.OPEN:
		slot = float(index)-0.5*(_fresh_crown()-1)
	var angle := slot*0.61 + sin(_age*3.6)*0.065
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
	_split_shell(anchor,span,opacity,cleave*0.199,cleave*0.085)
	for i in shell:
		var shard := _shard(i)
		var point := anchor+(shard-anchor).rotated((1-i*2)*0.92*(1.0-seal))*(2.95-1.95*seal)
		_paint(FANG,point,Vector2(33,53)*(2.24-1.24*seal),(point-anchor).angle()-PI/2,Color(1,1,1,seal))
	draw_set_transform(Vector2.ZERO)


# The seam revealed at the summit is the one the rider can break.
func _split_shell(at: Vector2, span: Vector2, opacity: Color, gap: float, tilt: float, roll := 0.0) -> void:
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
		draw_set_transform(at+Vector2(side*span.x*gap,0),side*tilt+roll)
		draw_polygon(rim,PackedColorArray([opacity]),uv,ICE)


func _powder(x: float, direction: float, height: float, strength: float) -> void:
	if not TrailOptions.values.snow or strength <= 0:
		return
	_bank(BossAttackTelegraph.POWDER, BossAttackTelegraph.SPRAY, Vector2(x,0), direction,
			Rect2(-height*2.6,-height,height*2.8,height), Color(0.71,0.85,1.0,strength))


func _break_ice() -> void:
	var u := 1.0-_splinter
	for i in 9:
		var shard: Rect2 = Change.STONES[i%3]
		var drift := Vector2(_side*(38+26*(i%4)), -54-(i*47)%105)*u
		drift.y += 123*u*u
		var size := shard.size * ((14.0+4*(i%4))*_splinter/shard.size.x)
		draw_set_transform(_crack+drift,i+_side*u*5)
		draw_texture_rect_region(Change.DEBRIS,Rect2(-size*0.5,size),shard)


func _dissolve() -> void:
	var inhale := smoothstep(0.0,0.15,time)
	var burst := smoothstep(0.12,0.46,time)
	if burst < 1.0:
		var scale_up := Vector2(1.0-0.32*inhale+burst,1.0+0.36*burst)
		_paint(SEED,anchor+Vector2.UP*burst*55,Vector2(84,131)*scale_up,0,
				Color(1.8+burst,1.6+burst,1.18+burst,1.0-burst))
	# The gold veins turn into windblown motes. Keep the trail above the skis.
	for i in (34 if TrailOptions.values.snow else 9):
		var t := (time-0.12-float(i%6)*0.036)/(1.21+float(i%7)*0.13)
		if t <= 0.0 or t >= 1.0:
			continue
		var up := 1.0-pow(1.0-t,3)
		var flutter := sin(9.0*t+i*11.6)
		var x := sin(i*21.7)*(59.0+38*(i%6))*up + (71+24*flutter)*t
		var y := -(61+(i*17)%109)*up - t*t*(179+(i*57)%225)
		var point := anchor+Vector2(x,y)
		var glint := Color(1.94,1.46,0.82).lerp(Color(0.68,1.28,1.57),smoothstep(0.13,0.74,t))
		glint.a = (1.0-smoothstep(0.48,1.0,t))*smoothstep(0,0.11,t)
		var extent := (1.3-0.92*up)*(0.86+flutter*0.21)
		_paint(SEED,point,Vector2(14,25)*extent,i+t*3.6,glint)
	draw_set_transform(Vector2.ZERO)


func _draw_cornice(x: float) -> void:
	var shake := sin(_fall_age*47.0) * smoothstep(0.0,SHEAR_TIME,_fall_age) * 2.5
	var point := Vector2(x+shake,_tip_y()-94)
	var tint := Color.WHITE
	tint.a = smoothstep(0.0,0.23,_fall_age) * (1.0-smoothstep(SHEAR_TIME+DROP_TIME,FALL_END,_fall_age))
	_paint(FANG,point,Vector2(152,191),0,tint)
	var hit := clampf((_fall_age-SHEAR_TIME-DROP_TIME)/0.26,0.0,1.0)
	if hit > 0.0:
		for side: float in [-1,1]:
			_powder(x+side*hit*154,side,76.0-38*hit,sin(hit*PI)*0.79)
	if _fall_age < SHEAR_TIME:
		# Snow shaken loose from the cornice is the only warning on the snow.
		for i in 9:
			var flake := Vector2(x+sin(i*16.0)*54, -264+fposmod(_fall_age*480+i*35,263))
			_paint(FANG,flake,Vector2(7,11),i*4+_fall_age*7,Color(1.0,1.0,1.0,0.75))


func _draw() -> void:
	if mode == Mode.FORM:
		_open_eye()
		return
	if mode == Mode.THAW:
		_dissolve()
		return
	if _fall_age < FALL_END:
		for x in _teeth:
			_draw_cornice(x)
	if mode == Mode.AVALANCHE:
		var h := WAVE_HEIGHT * (0.22+0.78*smoothstep(0.0,SHEAR_TIME,time))
		var edge := Color.WHITE
		edge.a = 1.0-smoothstep(duration-0.12,duration,time)
		_powder(_surge_x()-_wind_dir*42,_wind_dir,h*(0.87+0.11*sin(_age*18)),edge.a*_charge*0.71)
		_paint(SURGE,Vector2(_surge_x()-_wind_dir*39, -h*0.43), Vector2(233,h*1.1),0,edge,_wind_dir)
		if _backwash:
			var gather := smoothstep(_backwash_at-0.74, _backwash_at, time)
			var lip := Vector2(205, BREAKER_HEIGHT) * lerpf(0.32,1.0,gather)
			var x := _backwash_x()
			_powder(x, _backwash_dir, lip.y, gather*edge.a)
			_paint(SURGE,Vector2(x-_backwash_dir*lip.x*0.18,-lip.y*0.46),lip,0,
					Color(0.85,0.97,1.0,gather*edge.a),_backwash_dir)
	var size := 1.0 + 0.024*sin(_age*5.6) + _impact*0.12 + _charge*0.065
	var spin := 0.05*sin(_age*4) + 0.1*_impact
	var white := Color.WHITE * (1.04+_impact*0.65+_charge*0.35)
	white.a = 1
	var core := Vector2(anchor.x,minf(anchor.y,-64*size))
	_paint(SEED,core,Vector2(84,131)*size,spin,white)
	var closing := 0.0
	if mode == Mode.OPEN:
		var aperture := smoothstep(0,SPLIT_TIME,time)
		closing = _closing()
		if aperture < 1.0 or closing > 0.0:
			var gap := aperture*(1.0-closing)
			var rim := Vector2(anchor.x,minf(anchor.y,-77*size))+Vector2.UP*(14*sin(gap*PI))
			white.a = 1.0-aperture*aperture+closing
			_split_shell(rim,Vector2(152,154)*size,white,0.72*gap,0.52*gap,-spin*(1.0-gap))
	else:
		var ice := white.lerp(Color(0.5,0.78,1.0),_block)
		var shake := sin(_block*TAU*2.0)*_block*4.0-_side*sin(_splinter*TAU)*_splinter*11
		var shell_size := Vector2(152,154)*size
		var centre := Vector2(anchor.x+shake,minf(anchor.y,-0.5*shell_size.y))
		_paint(SHELL,centre,shell_size,-spin,ice)
	# Each piece of the floating crown breaks off when a returned blade lands.
	for i in (_fresh_crown() if closing > 0.0 else shell):
		var shard := _shard(i)
		if closing > 0.0:
			shard += (shard-anchor)*0.55*(1.0-closing)
		_paint(FANG,shard,Vector2(33,53),(shard-anchor).angle()-PI/2,white)
	if _splinter > 0.0:
		_break_ice()
	for front in _breakers:
		var direction := signf(front.y)
		_paint(SURGE,Vector2(front.x-direction*31,-BREAKER_HEIGHT*0.45),
				Vector2(174,BREAKER_HEIGHT),0,Color.WHITE,direction)
	if mode == Mode.VOLLEY:
		var sign_x := signf(_rider.global_position.x-anchor.x)
		var origin := Vector2(anchor.x+sign_x*65,-HIGH_EDGE if _high else -AIM_HEIGHT)
		if _high and _charge > 0 and _crest.y != 0:
			# Gather a small crest at the foot of the blade, not a second
			# flattened wave left on the floor after the real one moves off.
			var crest := Vector2(174,BREAKER_HEIGHT) * lerpf(0.42,1.0,_charge)
			_paint(SURGE,Vector2(_crest.x-_crest.y*31,-crest.y*0.45),crest,0,Color(white,_charge),_crest.y)
		_paint(SEED,origin,Vector2(15,44)*_charge,PI*0.5,white)
	draw_set_transform(Vector2.ZERO)
