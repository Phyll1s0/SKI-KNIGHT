extends CharacterBody2D

signal defeated

enum Move { TRACE, CARVE, BLADES, TALONS, SHIELD, HAMMER, LAST_EDGE }
enum State { REVEAL, TRACK, COIL, PASS, SET, TURN, VAULT, CAST, DROP, OPEN, BREAK, STORM, DEAD }

const Hall := preload("res://scripts/systems/KeeperChamber.gd")
const Figure := preload("res://scripts/enemies/WhiteNightFigure.gd")
const Weather := preload("res://scripts/enemies/WhiteNightWeather.gd")
const Shot := preload("res://scenes/enemies/IceBall.tscn")
const Tracks := preload("res://scripts/player/RiderVfx.gd")
const LEFT := Hall.BOUNDS.position.x + 79.0
const RIGHT := Hall.BOUNDS.end.x - 79.0
const BED := Hall.THRESHOLD.y
const CENTER := (LEFT+RIGHT)*0.5
const FROST := Color(0.78,0.97,1.0)
const LIMIT := [0,1320,660,0]
const SETS := [
	[Move.TRACE,Move.CARVE,Move.BLADES],
	[Move.TALONS,Move.SHIELD,Move.HAMMER,Move.BLADES],
	[Move.LAST_EDGE,Move.SHIELD,Move.TALONS,Move.BLADES,Move.HAMMER],
]
const ACTIONS := [SoundManager.Action.SWISH, SoundManager.Action.RUSH, SoundManager.Action.FROST,
	SoundManager.Action.SWISH, SoundManager.Action.BELL, SoundManager.Action.HEAVY, SoundManager.Action.BELL]
const WINDUP := [0.68,0.55,0.58,0.52,0.78,0.54,2.12]
const MAX_HP := 2160
const TOUCH := preload("res://scripts/systems/KeeperContact.gd")
var rider: CharacterBody2D
var hp := MAX_HP
var phase := 1
var state := State.REVEAL
var move := Move.TRACE
var counter_open := false
var side := 1.0
var time := 0.0
var duration := 0.0
var _is_dead := false
var _combat_grace_timer := 0.0
var _narrative_intro_active := true
var _figure := Figure.new()
var _weather := Weather.new()
var _cursor := 0
var _start := Vector2.ZERO
var _goal := 0.0
var _struck := false
var _step := 0
var _follow := false
var _throws := 0
var _cracks := 0
var _echoes: Array[Node2D] = []


func _ready() -> void:
	add_to_group("enemy")
	collision_layer = 4
	collision_mask = 0
	var core := CollisionShape2D.new()
	core.name = "CollisionShape2D"
	var box := RectangleShape2D.new()
	box.size = Vector2(66,116)
	core.shape = box
	core.position.y = -58
	add_child(core)
	TOUCH.install(self, Vector2(53,99), 36)
	add_child(_figure)
	_weather.top_level = true
	add_child(_weather)
	_figure.tint(1)
	_face()
	_change(State.REVEAL,2.35)
	_figure.modulate.a = 0.0
	_voice("无面的雪影压低板尖。雪面上，滑出与我一模一样的两道刃痕。")


func _voice(words: String) -> void:
	var hud = get_parent().get_node_or_null("HUD")
	if hud:
		hud.show_echo(words,"白夜回响")


func _change(next: State, length: float) -> void:
	state = next
	duration = length
	time = 0.0
	_start = position
	counter_open = next == State.OPEN or next == State.BREAK
	_narrative_intro_active = next == State.REVEAL or next == State.STORM
	_combat_grace_timer = length if _narrative_intro_active or next == State.BREAK else 0.0
	_struck = false


func _face() -> void:
	side = -1.0 if rider.position.x < position.x else 1.0


func _track() -> void:
	move = SETS[phase-1][_cursor % SETS[phase-1].size()]
	_cursor += 1
	_step = 0
	_follow = false
	_face()
	_change(State.TRACK,[0.0,0.70,0.58,0.34][phase])


func _coil(next: Move, linked := false) -> void:
	move = next
	_step = 0
	_follow = linked
	_cracks = 0
	_throws = 0
	_face()
	var seconds: float = WINDUP[move]
	if phase == 3 and move != Move.LAST_EDGE:
		seconds *= 0.89
	_change(State.COIL,seconds)
	SoundManager.play_enemy_action(self,ACTIONS[move])


# Sample the skid once. At no point during a pass is the end adjusted to
# catch a player who reversed, jumped or carved after the blade was raised.
func _pass() -> void:
	var extra := 164.0 if move == Move.CARVE else 102.0
	var speed := 1340.0
	match move:
		Move.TALONS:
			extra = 87.0
			speed = 1210.0
		Move.SHIELD:
			extra = 210.0
			speed = 850.0
		Move.LAST_EDGE:
			extra = 258.0
			speed = 2030.0
	var lead := clampf(rider.velocity.x*0.14,-76,76) if move == Move.TRACE else 0.0
	var gap := (rider.position.x+lead-position.x)*side
	_goal = clampf(position.x+side*maxf(192,gap+extra),LEFT,RIGHT)
	var distance := absf(_goal-position.x)
	_change(State.PASS,maxf(0.24, distance/speed))
	SoundManager.play_enemy_action(self,SoundManager.Action.RUSH)


func _release() -> void:
	if move == Move.BLADES:
		# Give the return a clear line. At a wall, vault across instead.
		var room := (position.x-LEFT) if side > 0 else (RIGHT-position.x)
		_goal = clampf(position.x-side*370,LEFT,RIGHT)
		if room < 296 and absf(position.x-rider.position.x) < 305:
			_goal = clampf(rider.position.x+side*389,LEFT,RIGHT)
		_change(State.VAULT,0.61)
	elif move == Move.HAMMER:
		_goal = clampf(rider.position.x,LEFT,RIGHT)
		_change(State.VAULT,0.73)
	else:
		_pass()


func _after_pass() -> void:
	if move == Move.TRACE or move == Move.CARVE or (move == Move.TALONS and _step < 2):
		Tracks.snow_plume(get_parent(),global_position,0.86,false,-side,0,true,true)
		_face()
		_change(State.SET,0.48 if move == Move.TRACE else (0.30 if move == Move.CARVE else 0.36))
		SoundManager.play_brake_snow()
	else:
		_open()


func _open() -> void:
	if phase == 3 and not _follow:
		match move:
			Move.SHIELD:
				_coil(Move.HAMMER,true)
				return
			Move.TALONS:
				_coil(Move.CARVE,true)
				return
			Move.HAMMER:
				_coil(Move.LAST_EDGE,true)
				return
	var rest := 1.0 if phase == 1 else (0.83 if phase == 2 else 0.64)
	if move == Move.LAST_EDGE:
		rest = 1.48
	_change(State.OPEN,rest)


func _swing(reach: float, height: float, amount: int, label: String) -> void:
	if _struck:
		return
	var p := rider.position-position
	if p.x*side < -22 or p.x*side > reach or p.y < -height or p.y > 10:
		return
	_struck = true
	rider.take_damage(amount,position,label,RiderImpact.HEAVY)


func _travel(t: float) -> void:
	position.x = lerpf(_start.x,_goal,t*(1.35-0.35*t))
	if move == Move.TALONS:
		position.y = BED-23.0*sin(t*PI)
		_swing(115,82,51 if phase < 3 else 60,"霜爪")
	elif move == Move.SHIELD:
		_swing(107,193,54 if phase < 3 else 64,"逆风盾浪")
	elif move == Move.LAST_EDGE:
		_swing(143,128,87,"白夜合锋")
	else:
		_swing(94,83,46 if phase < 3 else 58,"切雪")
	if t >= 1.0:
		position.y = BED
		_after_pass()


func _aim() -> void:
	var shot = Shot.instantiate()
	shot.name = "FrostEdge"
	shot.damage = 36 if phase < 3 else 49
	shot.speed = 468 if phase < 3 else 596
	shot.lifetime = 3.4
	shot.position = position + Vector2(side*28,-59)
	var aim: Vector2 = rider.position-shot.position
	# Leave a parry angle even if the knight slides just below the boards.
	if absf(aim.x)<absf(aim.y)*0.58:
		aim.x = side*absf(aim.y)*0.58
	get_parent().add_child(shot)
	shot.init(aim)
	shot.as_frost_edge(Figure.TINTS[phase-1].lightened(0.48))
	_echoes = _echoes.filter(is_instance_valid)
	_echoes.append(shot)
	SoundManager.play_skill_iceblade()


func _clear_blades() -> void:
	for blade in _echoes:
		if is_instance_valid(blade):
			blade.queue_free()
	_echoes.clear()

func _physics_process(delta: float) -> void:
	if _is_dead or not is_instance_valid(rider) or rider.get("_is_dead"):
		return
	time = minf(time+delta,duration)
	var t := time/duration
	_combat_grace_timer = maxf(0.0,_combat_grace_timer-delta)
	if not _narrative_intro_active:
		_weather.advance(delta,rider,phase)
	match state:
		State.REVEAL:
			_figure.modulate.a = smoothstep(0.0,0.53,t)
			if t >= 1.0:
				rider.receive_first_edge()
				_track()
		State.TRACK:
			var gap := rider.position.x-position.x
			if absf(gap) > 22.0:
				_face()
			# Read the edges of the skis. A reversal leaves the mirror facing away.
			var pace := clampf(absf(gap)-170,0,340)
			var echo := clampf(rider.velocity.x,-305,305)*0.30 if phase == 1 else 0.0
			position.x = clampf(position.x+(pace*side+echo)*delta,LEFT,RIGHT)
			if t >= 1.0:
				_coil(move)
		State.COIL:
			if move == Move.LAST_EDGE and _throws == 0 and t >= 0.17:
				_throws = 1
				_aim()
			if t >= 1.0:
				_release()
		State.PASS:
			_travel(t)
		State.SET:
			if t >= 1.0:
				if move == Move.TALONS:
					_step += 1
					_pass()
				else:
					_goal = clampf(position.x + side*(104 if move == Move.TRACE else 64),LEFT,RIGHT)
					SoundManager.play_enemy_action(self,SoundManager.Action.SWISH)
					_change(State.TURN,0.41)
		State.TURN:
			position.x = lerpf(_start.x,_goal,smoothstep(0.02,0.66,t))
			if t > 0.14 and t < 0.7:
				_swing(129,102,54 if phase < 3 else 67,"回锋")
			if t >= 1.0:
				_open()
		State.VAULT:
			position.x = lerpf(_start.x,_goal,smoothstep(0.0,1.0,t))
			var lift := 258.0 if move == Move.HAMMER else 136.0
			position.y = BED - lift * sin(t*PI*0.5)
			if t >= 1.0:
				_face()
				_throws = 0
				_change(State.DROP if move == Move.HAMMER else State.CAST,
						0.28 if move == Move.HAMMER else (1.99 if phase < 3 else 1.54))
		State.CAST:
			position.y = _start.y - 4*sin(TAU*t)
			if _throws < 3 and time >= 0.09 + _throws*(0.59 if phase < 3 else 0.41):
				_face()
				_aim()
				_throws += 1
			if t >= 1.0:
				_change(State.DROP,0.32)
		State.DROP:
			position.y = lerpf(_start.y,BED,t*t)
			if t >= 1.0:
				if move == Move.HAMMER:
					Tracks.snow_plume(get_parent(),global_position,1.0,true,side,0,false,true)
					_weather.fracture(position.x,phase == 3)
				_open()
		State.OPEN, State.BREAK:
			position.y = lerpf(_start.y,BED,smoothstep(0,0.32,time))
			if t >= 1.0:
				_track()
		State.STORM:
			position = _start.lerp(Vector2(CENTER,BED), smoothstep(0.0,0.58,t))
			position.y -= 54*sin(PI*t)
			if t >= 1.0:
				_track()
	_pose(delta)
	queue_redraw()


func _turn_phase() -> void:
	phase += 1
	_cursor = 0
	_clear_blades()
	_weather.calm()
	_figure.tint(phase)
	_change(State.STORM,2.76 if phase == 2 else 1.88)
	if phase == 2:
		_voice("裂口深处响起一长两短的空铃。十年前的狂风，顺着四道锁的旧痕一起卷了回来。")
		SoundManager.play_home_bell(false)
		var answer := create_tween()
		for beat in [0.83,0.29]:
			answer.tween_callback(SoundManager.play_home_bell.bind(true)).set_delay(beat)
	else:
		_voice("铃声忽然停了。它也压下板刃，等我先动。")
		SoundManager.play_ice_crack()


func has_solid_body() -> bool:
	return not _is_dead and not _narrative_intro_active


func register_player_melee_hit(flow: float) -> bool:
	if not has_solid_body() or state != State.COIL or move != Move.LAST_EDGE:
		return false
	_cracks += 3 if flow >= SnowOathManager.get_snowflow_tier_two_ratio() else 1
	return _shatter() if _cracks >= 3 else false


func take_posture_damage(amount: int, _point: Vector2) -> bool:
	if amount < 1 or not has_solid_body() or state not in [State.COIL,State.SET,State.CAST]:
		return false
	return _shatter()


func returned_frost() -> void:
	if has_solid_body() and state != State.BREAK:
		_shatter()


func _shatter() -> bool:
	SoundManager.play_ice_crack()
	_change(State.BREAK,2.48 if move == Move.LAST_EDGE else 1.76)
	_clear_blades()
	return true


func take_damage(amount: int, from: Vector2 = Vector2.ZERO) -> bool:
	if not has_solid_body() or amount <= 0:
		return false
	var answer := counter_open
	if answer:
		counter_open = false
		GameManager.on_boss_hit()
	_figure.hit(from.x < position.x)
	var direct := state in [State.TRACK,State.BREAK,State.OPEN,State.COIL,State.SET]
	var dealt := amount if direct else maxi(1, roundi(amount*0.55))
	if state == State.BREAK:
		dealt = ceili(dealt*1.42)
	# No single strike (including an arriving ice blade) can erase a phase.
	hp = maxi(hp-dealt,LIMIT[phase])
	if hp == 0:
		_die()
	elif hp == LIMIT[phase]:
		_turn_phase()
	return answer


func _die() -> void:
	_is_dead = true
	_clear_blades()
	_weather.calm()
	_change(State.DEAD,1.0)
	_exhale()
	defeated.emit()
	var thaw := create_tween().set_parallel()
	thaw.tween_property(_figure,"modulate:a",0.0,0.94)
	thaw.tween_property(_figure,"position:y",-62.0,1.08)
	thaw.chain().tween_callback(queue_free)


func _exhale() -> void:
	var shards := CPUParticles2D.new()
	shards.position.y = -57
	shards.amount = 125
	shards.one_shot = true
	shards.explosiveness = 0.8
	shards.lifetime = 1.12
	shards.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	shards.emission_rect_extents = Vector2(36,59)
	shards.direction = Vector2.UP
	shards.spread = 84
	shards.initial_velocity_min = 36
	shards.initial_velocity_max = 294
	shards.gravity = Vector2(64,-30)
	shards.scale_amount_min = 1.0
	shards.scale_amount_max = 3.0
	shards.color = FROST
	add_child(shards)

func _pose(delta: float) -> void:
	var t := time/duration
	var air := position.y < BED - 4
	var trail := state in [State.PASS, State.TURN, State.DROP]
	var clip := "glide"
	var lean := 0.0
	var charge := 0.0
	match state:
		State.REVEAL:
			clip = "gather"
		State.TRACK:
			clip = "ski" if absf(rider.position.x - position.x) > 230 else "glide"
		State.COIL:
			clip = "brake"
			charge = smoothstep(0,1,t)
			lean = (-0.11 if move in [Move.TALONS, Move.HAMMER] else 0.09) * charge
		State.PASS:
			clip = "attack" if move not in [Move.SHIELD,Move.CARVE] else "ski"
			charge = 1-t
			lean = 0.13*sin(t*PI)
		State.SET:
			clip = "brake"
			lean = -0.16*sin(t*PI)
			charge = t
		State.TURN:
			clip = "attack"
			lean = 0.09*sin(t*TAU)
		State.VAULT:
			clip = "jump_again" if move == Move.BLADES else "jump_edge"
			lean = -TAU * smoothstep(0,1,t) if move == Move.BLADES else -0.12*sin(t*PI)
		State.CAST:
			clip = "attack"
			t = fmod(time,0.59 if phase < 3 else 0.41)/0.41
		State.DROP:
			clip = "fall"
			lean = 0.23*t
		State.OPEN:
			clip = "land" if time < 0.27 else "rise"
			t = time / 0.27 if time < 0.27 else (time-0.27)/(duration-0.27)
		State.BREAK:
			clip = "hurt" if t < 0.7 else "unbrace"
			t = maxf(0,(t-0.7)/0.3)
			lean = -0.14*(1-t)
		State.STORM:
			charge = sin(PI*t)
			clip = "gather"
	_figure.pose(clip,t,side,delta,lean,charge,air,trail)


func _draw() -> void:
	if _is_dead:
		return
	draw_set_transform(Vector2.ZERO,0,Vector2(side,1.0))
	var t := time/duration
	if move == Move.SHIELD and state in [State.COIL,State.PASS]:
		var h := 188.0 * (smoothstep(0,0.78,t) if state == State.COIL else 1.0)
		draw_texture_rect_region(Weather.FORMS, Rect2(-16,-h,142,h), Weather.WALL)
	if state in [State.PASS,State.TURN] and move != Move.SHIELD:
		var scale_x := 196 if move == Move.LAST_EDGE else 158
		draw_texture_rect_region(Weather.FORMS,Rect2(-25,-116,scale_x,117),Weather.TALON,
				Color(Figure.TINTS[phase-1].lightened(0.5),0.84 * sin(PI*t)))
	if move == Move.TALONS and state in [State.COIL,State.SET]:
		draw_texture_rect_region(Weather.FORMS,Rect2(14,-87,71,66),Weather.TALON,Color(FROST,t))
	if move == Move.HAMMER and state in [State.VAULT,State.DROP]:
		draw_texture_rect_region(Weather.FORMS,Rect2(-55,12,113,-95),Weather.SPIRE)
	if move == Move.LAST_EDGE and state == State.COIL:
		for i in range(_cracks,3):
			draw_texture_rect_region(Weather.FORMS,Rect2(-89+i*12,-142-i*10,99,96),Weather.TALON,
				Color(1.0,0.6+0.1*i,0.47,0.40+0.59*t))
	draw_set_transform(Vector2.ZERO)
