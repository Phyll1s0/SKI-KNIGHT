extends Node2D

# One clock, in seconds from the hit that ended the previous form. The camera,
# the weather and both musical cues follow physics, including menu pauses.
const Hall := preload("res://scripts/systems/KeeperChamber.gd")
const Phrase := preload("res://scripts/systems/ScorePlayer.gd")
const PEAL := preload("res://assets/sounds/music/white_night_peal.ogg")
const INHALE := preload("res://assets/sounds/music/white_night_inhale.ogg")
const FAULT := preload("res://assets/sounds/music/white_night_fault.ogg")
const CHIP := preload("res://assets/sounds/music/white_night_facet.ogg")
const FACE := preload("res://assets/generated/backgrounds/white_night_summit.webp")
const SPLIT := preload("res://scripts/effects/WhiteNightFault.gdshader")
const SHAFTS := preload("res://scripts/effects/WhiteNightLight.gdshader")
const DEBRIS := preload("res://assets/generated/effects/white_night_debris.webp")
const STONES := [Rect2(24,77,584,520), Rect2(651,85,583,501), Rect2(12,750,602,375)]
const CHAIN := Rect2(643,744,586,350)
const GATHER := 3.5
const AWAKEN := 6.0
const STRIKE := 2.5
const BREAKTHROUGH := 4.5
const RETURN_START := 5.08
const BELL_OFFSET := Vector2(0,-87)
const EYE := Vector2(0,-390)
const BELLS := [0.5, 1.5, 1.875]
const MID := Vector2(Hall.BOUNDS.position.x + Hall.BOUNDS.size.x * 0.5, Hall.THRESHOLD.y)

var mountain := false
var age := 0.0
var _played := false
var _origin: Vector2
var _rider: Node2D
var _framing := Camera2D.new()
var _chase: Camera2D
var _start: Vector2
var _gauge: Control
var _snow: GPUParticles2D
var _flakes: Color
var _ink: Color
var _fault: ShaderMaterial
var _light := ShaderMaterial.new()
var _phrases: Array[Phrase] = []


static func prepare_audio() -> void:
	# Decode on entry to the rift, not between the last hit and the first
	# drum. A browser's audio clock keeps running through a blocking decode.
	if OS.has_feature("web"):
		for cue in [PEAL, INHALE, FAULT, CHIP, SoundManager.DAYBREAK]:
			if not AudioServer.is_stream_registered_as_sample(cue):
				AudioServer.register_stream_as_sample(cue)


func begin(stage: int, origin: Vector2, rider: Node2D) -> void:
	# Defer achievements just as during the spoken handover.
	add_to_group("story_echo")
	top_level = true
	position = MID
	z_index = -1
	texture_filter = TEXTURE_FILTER_LINEAR
	mountain = stage == 3
	_origin = origin - MID
	_rider = rider
	_chase = rider.get_node_or_null("Camera2D")
	if _chase and _chase.is_current():
		_start = _chase.get_screen_center_position()
		_framing.position = _start - MID
		_framing.zoom = _chase.zoom
		add_child(_framing)
		_framing.make_current()
	else:
		_framing.free()
	_gauge = rider.get_parent().get_node_or_null("HUD/TrailGauge")
	if _gauge:
		_ink = _gauge.modulate
	if mountain:
		_snow = rider.get_parent().get_node_or_null("HUD/SnowParticles")
		if _snow:
			_flakes = _snow.modulate
		var ridge := Sprite2D.new()
		ridge.texture = FACE
		ridge.scale = Vector2(1856, 820) / FACE.get_size()
		ridge.position = Vector2(0,-410)
		ridge.z_index = -1
		_fault = ShaderMaterial.new()
		_fault.shader = SPLIT
		ridge.material = _fault
		add_child(ridge)
		_cue(FAULT, "Trail", -4.0)
	var reflection := Sprite2D.new()
	reflection.texture = FACE
	reflection.scale = Vector2(1856,1080) / FACE.get_size()
	reflection.position = Vector2(0,-280)
	_light.shader = SHAFTS
	reflection.material = _light
	add_child(reflection)
	_cue(INHALE if mountain else PEAL, "Score", -7.5)
	advance(0.0)
	if is_instance_valid(_framing):
		_framing.force_update_scroll()


func _cue(audio: AudioStreamOggVorbis, channel: StringName, level: float) -> void:
	var player := Phrase.new()
	player.stream = audio
	player.bus = channel
	player.volume_db = level
	if OS.has_feature("web"):
		player.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		_phrases.append(player)
	add_child(player)
	player.start_together()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED,NOTIFICATION_UNPAUSED]:
		for part in _phrases:
			part.hold(what == NOTIFICATION_PAUSED,age)


func downbeat() -> float:
	return BREAKTHROUGH if mountain else STRIKE


func take_downbeat() -> bool:
	if _played or age < downbeat():
		return false
	_played = true
	return true


func score_gain() -> float:
	return 1.0 - smoothstep(0, 0.14, age) + smoothstep(downbeat(), downbeat()+0.055, age)


func snow_trim_db() -> float:
	# A last hit in midair often lands right on the first low tremor. Keep
	# the skis audible but let the whole mountainside take the foreground.
	if not mountain:
		return -12.0 * (1.0 - smoothstep(STRIKE, GATHER, age))
	var hold := smoothstep(3.58, 4.24, age) * (1.0 - smoothstep(BREAKTHROUGH, 4.88, age))
	return -14.0 * (1.0 - smoothstep(BREAKTHROUGH, AWAKEN, age)) - 7.0 * hold


func _pulse(at: float, decay: float) -> float:
	var u := age - at
	return 0.0 if u < 0.0 else exp(-u * decay)


func advance(seconds: float) -> void:
	age = seconds
	var strength := 0.0
	var hue := Vector3(0.68,0.47,1.0)
	var source := to_local(get_parent().global_position) + BELL_OFFSET
	if mountain:
		_fault.set_shader_parameter("age",age)
		source = EYE
		var open := smoothstep(4.32,4.58,age)*(1.0-smoothstep(4.92,5.48,age))
		hue = Vector3(0.29,0.77,1.0).lerp(Vector3(1.0,0.68,0.25),open)
		strength = 0.39*smoothstep(2.4,3.58,age)*(1.0-smoothstep(3.57,4.22,age))
		strength += 0.85*open + 1.05*_pulse(BREAKTHROUGH,6.5)
		if is_instance_valid(_snow):
			_snow.modulate.a = _flakes.a * (1.0-smoothstep(0.0,0.58,age)+smoothstep(5.15,AWAKEN,age))
	else:
		for beat in BELLS:
			strength += 0.83*_pulse(beat,4.8)
		strength += 1.24*_pulse(STRIKE,5.3)
	_light.set_shader_parameter("hue",hue)
	_light.set_shader_parameter("source",source)
	_light.set_shader_parameter("strength",strength)
	_light.set_shader_parameter("age",age)
	if is_instance_valid(_gauge):
		var end := AWAKEN if mountain else GATHER
		_gauge.modulate.a = _ink.a * (1.0-smoothstep(0,0.3,age)+smoothstep(end-0.46,end,age))
	if is_instance_valid(_framing):
		_frame()
	queue_redraw()


func _frame() -> void:
	# Never animate the rider's own camera or loosen its collision-room limits.
	# Rejoin its live target, not the place where the last blow landed.
	var half := get_viewport_rect().size / (_chase.zoom * 2.0)
	var follow := _chase.global_position.clamp(Hall.BOUNDS.position+half,Hall.BOUNDS.end-half) + _chase.offset
	var back := smoothstep(RETURN_START,AWAKEN,age) if mountain else smoothstep(2.59,GATHER,age)
	var widen := smoothstep(0.46,2.98,age) if mountain else smoothstep(0.43,1.54,age)
	var framing := smoothstep(0,0.48,age) * (1.0-back)
	var focus := Vector2(clampf(_origin.x,-244,244),-173).lerp(Vector2(0,-298 if mountain else -180),widen)
	var zoom := lerpf(1.10,0.73 if mountain else 0.895,widen)
	var shake := 0.0
	if mountain:
		shake = 3.1*_pulse(0.14,6) + 3.5*_pulse(1.42,5) + 4.6*_pulse(2.47,4)
		shake += 2.8*_pulse(3.3,4) + 10.0*_pulse(BREAKTHROUGH,6.5)
	else:
		for beat in BELLS:
			shake += 2.4*_pulse(beat,10)
		shake += 5.6*_pulse(STRIKE,9)
	focus += Vector2(sin(age*45)*0.48, sin(age*61)) * shake
	_framing.zoom = _chase.zoom.lerp(Vector2.ONE*zoom,framing)
	var centre := _start.lerp(follow,back).lerp(MID+focus,framing)
	var span := get_viewport_rect().size.x*0.5/_framing.zoom.x
	var margin := span-86.0
	centre.x = clampf(centre.x,_rider.global_position.x-margin,_rider.global_position.x+margin)
	centre.x = clampf(centre.x,MID.x-913+span,MID.x+913-span)
	_framing.global_position = centre


func finish() -> void:
	_restore()
	queue_free()


func _restore() -> void:
	if is_instance_valid(_snow):
		_snow.modulate = _flakes
	if is_instance_valid(_gauge):
		_gauge.modulate = _ink
	if is_instance_valid(_chase) and _chase.is_inside_tree() and is_instance_valid(_framing) and _framing.is_current():
		_chase.make_current()
		_chase.reset_smoothing()
		_chase.force_update_scroll()


func _exit_tree() -> void:
	_restore()


func _draw() -> void:
	var length := AWAKEN if mountain else GATHER
	var cover := smoothstep(0,0.67,age)*(1.0-smoothstep(length-0.85,length,age))
	var shade := Color(0.012,0.042,0.09,cover*(0.78 if mountain else 0.4))
	var rim := Color(shade,shade.a*0.31)
	draw_polygon(PackedVector2Array([Vector2(-944,0),Vector2(944,0),Vector2(944,215),Vector2(-944,215)]),
		PackedColorArray([rim,rim,shade,shade]))
	if mountain:
		_updraft()
		_release()
		_scour(0,age-BREAKTHROUGH,1.0)
		if TrailOptions.values.snow:
			_drift()
	else:
		_scour(_origin.x,age-0.25,0.59)
		_scour(0,age-STRIKE,0.81)
	draw_set_transform(Vector2.ZERO)


func _scour(x: float, t: float, force: float) -> void:
	if not TrailOptions.values.snow or t < 0 or t > 1.18:
		return
	for side: float in [-1,1]:
		for i in 6:
			var u := clampf((t-i*0.046)*1.18,0,1)
			var h := (41+18*i) * sin(u*PI)*force
			var dx := (1.0-pow(1.0-u,2)) * (1080-96*i)*force
			draw_set_transform(Vector2(x+side*dx,0),0,Vector2(side,1))
			draw_texture_rect_region(BossAttackTelegraph.POWDER,Rect2(-244*force,-h,296*force,h+3),
				BossAttackTelegraph.SPRAY,Color(0.84,0.93,1,sin(PI*u)*0.61))


func _stone(i: int, point: Vector2, angle: float, span: float, tint: Color) -> void:
	var piece: Rect2 = STONES[i % 3]
	var size := piece.size * (span/piece.size.x)
	draw_set_transform(point,angle,Vector2(-1 if i%2 else 1,1))
	draw_texture_rect_region(DEBRIS,Rect2(-size*0.5,size),piece,tint)


# Each chip comes from the same spot on every render rate. Never consume
# gameplay RNG for a cinematic or re-emit a burst when unpausing.
func _updraft() -> void:
	if age > 4.37:
		return
	for i in 36:
		var u := clampf((age-0.54-float(i*47%123)/86.0)/(2.13+0.084*(i%4)),0,1)
		if u <= 0 or u >= 1:
			continue
		var side := 1.0 if i%2 else -1.0
		var x := side*(154+i*97%702)
		var pull := smoothstep(0.40,1.0,u)
		var drift := sin(PI*u)
		var point := Vector2(x*(1.0-pull),EYE.y*u-(i*89%318)*drift*u)
		point.x += side*drift*(i%5-2)*52
		var size := (10+i*7%34)*(2.15 if i%9==0 else 1.0)*(1.0-pull*0.95)
		var alpha := smoothstep(0,0.11,u)*(1.0-smoothstep(0.86,1.0,u))
		_stone(i,point,side*(i*0.7+u*3.6),size,Color(0.68,0.84,0.97,alpha))


func _drift() -> void:
	for i in 108:
		var u := (age-0.31-float(i*77%251)*0.011) / 1.52
		if u < 0.0 or u > 1.0:
			continue
		var dx := float(i*291%1667)-835
		var w := smoothstep(0.0,1.0,u)
		var point := Vector2(dx*(1.0-w),-385*w-sin(PI*u)*(i*59%231))
		var span := (3.0+i%7)*sin(u*PI)
		_stone(1,point,atan2(-385.0,-dx)+0.79,span,Color(0.71,0.9,1,0.82))


func _release() -> void:
	for i in 30:
		var u := (age-BREAKTHROUGH-(i%7)*0.034)/(0.72+0.039*(i%10))
		if u <= 0 or u >= 1:
			continue
		var side := 1.0 if i%2 else -1.0
		var front := i%5==0
		var x := (154.0+u*(1080 if front else 690))*side
		var y := -470.0+i*79%290-u*(i*101%540)+u*u*431
		var span := (14+i*37%39)*(1.0+u*(3.9 if front else 0.34))
		var tint := Color(0.45,0.53,0.68) if front else Color(0.79,0.92,1)
		tint.a = smoothstep(0,0.09,u)*(1.0-smoothstep(0.53,1,u))
		_stone(i,Vector2(x,y),side*(i*1.13+u*5.2),span,tint)
