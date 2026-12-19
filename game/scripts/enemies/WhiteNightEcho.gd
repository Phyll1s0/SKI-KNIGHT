extends CharacterBody2D

signal defeated

enum Move { TRACE, CARVE, BLADES, TALONS, SHIELD, HAMMER, LAST_EDGE, REAP }
enum State { REVEAL, TRACK, COIL, PASS, SET, TURN, VAULT, CAST, DROP, OPEN, BREAK, STORM, TEMPEST, DEAD }

const Hall := preload("res://scripts/systems/KeeperChamber.gd")
const Figure := preload("res://scripts/enemies/WhiteNightFigure.gd")
const Weather := preload("res://scripts/enemies/WhiteNightWeather.gd")
const Tempest := preload("res://scripts/enemies/WhiteNightTempest.gd")
const Change := preload("res://scripts/enemies/WhiteNightChange.gd")
const Edge := preload("res://scripts/enemies/IceBall.gd")
const Shot := preload("res://scenes/enemies/IceBall.tscn")
const Tracks := preload("res://scripts/player/RiderVfx.gd")
const LEFT := Hall.BOUNDS.position.x + 79.0
const RIGHT := Hall.BOUNDS.end.x - 79.0
# The origin is both the sole of the hull and the endpoint of sword rays.
# Keep it just above the floor so neither the ray nor terrain recovery hits it.
const BED := Hall.THRESHOLD.y - 0.5
const CENTER := (LEFT+RIGHT)*0.5
const CORE_OFFSET := Vector2(0,-58)
const FROST := Color(0.78,0.97,1.0)
const LIMIT := [0,1610,820,0]
const SKATE := [Move.TRACE,Move.CARVE,Move.BLADES]
const LOCKS := [Move.TALONS,Move.REAP,Move.SHIELD,Move.BLADES,Move.LAST_EDGE]
const ACTIONS := [SoundManager.Action.SWISH, SoundManager.Action.RUSH, SoundManager.Action.FROST,
	SoundManager.Action.SWISH, SoundManager.Action.BELL, SoundManager.Action.HEAVY,
	SoundManager.Action.BELL, SoundManager.Action.SWISH]
const WINDUP := [0.56,0.47,0.49,0.46,0.68,0.48,1.82,0.62]
const OVERHEAD := 122.0
const MAX_HP := 2400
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
var tempest: Tempest
var changeover: Change
var _cursor := 0
var _relics: Array = []
var _linked_locks := false
var _phrase := 0
var _start := Vector2.ZERO
var _goal := 0.0
var _struck := false
var _step := 0
var _follow := false
var _throws := 0
var _cracks := 0
var _echoes: Array[Edge] = []


func _ready() -> void:
	add_to_group("enemy")
	collision_layer = 4
	collision_mask = 0
	var core := CollisionShape2D.new()
	core.name = "CollisionShape2D"
	var box := RectangleShape2D.new()
	box.size = Vector2(66,116)
	core.shape = box
	core.position = CORE_OFFSET
	add_child(core)
	TOUCH.install(self, Vector2(53,99), 49)
	add_child(_figure)
	_weather.top_level = true
	add_child(_weather)
	_face()
	_change(State.REVEAL,2.35)
	_figure.modulate.a = 0.0
	_voice("旧铃底下空无一人。两道板痕，却和我的一模一样。")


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
	if phase == 1:
		move = SKATE[_cursor % SKATE.size()]
	else:
		# Each relic leads once before the bell closes. Distance changes the order,
		# never the tell, and no amount of kiting can skip a relic.
		if _relics.is_empty():
			_phrase += 1
			_linked_locks = hp*2 <= LIMIT[1]+LIMIT[2]
			_relics = LOCKS.duplicate()
			if _linked_locks:
				_relics.erase(Move.REAP)
		var far := absf(position.x-rider.position.x) > 342
		var preferred := Move.BLADES if far else (Move.SHIELD if _linked_locks else Move.REAP)
		if _cursor > 0 and _relics.has(preferred):
			_relics.erase(preferred)
			move = preferred
		else:
			move = _relics.pop_front()
	_cursor += 1
	_step = 0
	_follow = false
	_face()
	_change(State.TRACK,0.48 if phase == 1 else 0.34)


func _coil(next: Move, linked := false) -> void:
	move = next
	_step = 0
	_follow = linked
	_cracks = 0
	_throws = 0
	_face()
	_change(State.COIL,WINDUP[move] + (0.22 if linked and move == Move.TRACE else 0.0))
	SoundManager.play_enemy_action(self,ACTIONS[move])


# Sample the skid once. At no point during a pass is the end adjusted to
# catch a player who reversed, jumped or carved after the blade was raised.
func _pass() -> void:
	# Finish the return cut beside a clean landing, not on its exact centre.
	var extra := 164.0 if move == Move.CARVE else 186.0
	var speed := 1340.0
	match move:
		Move.REAP:
			extra = 234.0 if _step == 0 else 112.0
			speed = 1050.0 if _step == 0 else 1330.0
		Move.TALONS:
			extra = 87.0
			speed = 1440.0 if _step == 2 and _linked_locks else 1210.0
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
		if phase == 2:
			_weather.suspend_hammer(rider.position.x)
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
	if move == Move.REAP and _step == 0:
		_face()
		_change(State.SET,0.49)
		_combat_grace_timer = duration
	elif move == Move.TRACE or move == Move.CARVE or (move == Move.TALONS and _step < 2):
		Tracks.snow_plume(get_parent(),global_position,0.86,false,-side,0,true,true)
		_face()
		var pause := 0.40 if move == Move.TRACE else 0.26
		if move == Move.TALONS:
			# The hammer remembers the first crossing, never the landing after it.
			if _linked_locks and _step == 0:
				_weather.suspend_hammer(rider.position.x)
			pause = 0.31 if _phrase == 1 else (0.24 if _step == 0 else 0.51)
		_change(State.SET,pause)
		SoundManager.play_enemy_action(self,SoundManager.Action.SWISH)
	else:
		_open()


func _open() -> void:
	if _linked_locks and move == Move.SHIELD:
		# In the second half the shield carries the claw overhead. The mallet
		# only drops after the low return, not directly behind the shield.
		_coil(Move.REAP,true)
		return
	if _linked_locks and move == Move.REAP:
		_coil(Move.HAMMER,true)
		return
	if not _follow:
		if phase == 1 and move == Move.CARVE and _cursor % 2 == 0:
			_coil(Move.TRACE,true)
			return
		if phase == 2 and move == Move.SHIELD:
			_coil(Move.HAMMER,true)
			return
	var rest := 0.80 if phase == 1 else 0.61
	if move == Move.HAMMER:
		rest = Weather.SECOND_FALL + 0.38
	_change(State.OPEN,1.30 if move == Move.LAST_EDGE else rest)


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
	if move == Move.REAP:
		if _step == 0:
			position.y = BED-OVERHEAD+13.0*sin(PI*t)
		_swing(126,112,66,"掠空折爪" if _step == 0 else "回身扫雪")
	elif move == Move.TALONS:
		position.y = BED-23.0*sin(t*PI)
		_swing(139 if _linked_locks and _step == 2 else 115,82,65,"霜爪")
	elif move == Move.SHIELD:
		_swing(107,193,64,"逆风盾浪")
	elif move == Move.LAST_EDGE:
		_swing(143,128,68,"白夜合锋")
	else:
		_swing(94,83,58,"切雪")
	if t >= 1.0:
		if move != Move.REAP or _step > 0:
			position.y = BED
		_after_pass()


func _cast_beat(index: int) -> float:
	if phase == 1:
		return 0.09 + index * 0.56
	# The midpoint is syncopated; never compress the last return into the landing.
	return [0.09, 0.63, 1.48][index] if _phrase % 2 else [0.09, 0.94, 1.48][index]


func _aim() -> void:
	var origin := position + Vector2(side*28,-59)
	var aim := rider.position-origin
	if absf(aim.x)<absf(aim.y)*0.58:
		aim.x = side*absf(aim.y)*0.58
	_shoot(origin,aim,520.0 if phase == 1 else 588.0,47 if phase == 1 else 56)


func _shoot(origin: Vector2, aim: Vector2, speed: float, damage: int) -> void:
	var shot := Shot.instantiate() as Edge
	shot.name = "FrostEdge"
	shot.damage = damage
	shot.speed = speed
	shot.lifetime = 3.4
	shot.position = origin
	get_parent().add_child(shot)
	shot.init(aim)
	shot.as_frost_edge(FROST if phase == 3 else Figure.TINTS[phase-1].lightened(0.48), phase == 3)
	shot.reply = RiderImpact.Reply.RETURN if phase == 3 else RiderImpact.Reply.LIFT
	_echoes = _echoes.filter(is_instance_valid)
	_echoes.append(shot)
	SoundManager.play_skill_iceblade()


func _clear_blades() -> void:
	for blade in _echoes:
		if is_instance_valid(blade):
			blade.queue_free()
	_echoes.clear()


func _awaiting_return() -> bool:
	for blade in _echoes:
		if not is_instance_valid(blade) or blade.is_queued_for_deletion():
			continue
		if blade.returned or Hall.BOUNDS.grow(35).has_point(blade.global_position):
			return true
	return false


func _physics_process(delta: float) -> void:
	if _is_dead:
		if tempest.advance_thaw(delta):
			queue_free()
		return
	if not is_instance_valid(rider) or rider.get("_is_dead"):
		return
	if state == State.TEMPEST:
		var waiting := tempest.mode == Tempest.Mode.RETURN
		var was_exposed := tempest.exposed()
		tempest.advance(delta,hp*2 <= LIMIT[2],waiting and _awaiting_return())
		if waiting and tempest.mode == Tempest.Mode.RISE:
			_clear_blades()
		position = tempest.to_global(tempest.anchor) - CORE_OFFSET
		var volley := tempest.mode in [Tempest.Mode.VOLLEY,Tempest.Mode.RETURN]
		_combat_grace_timer = 0.0 if volley else 1.0
		var core_visible := tempest.exposed()
		if was_exposed != core_visible:
			counter_open = core_visible
			if core_visible:
				SoundManager.play_combat_bell(true)
		return
	time = minf(time+delta,duration)
	if state == State.STORM:
		# 120 BPM. Correct floating-point residue on exact sixteenths only:
		# 270 ticks must reach the 4.5 s downbeat, not fall one tick short.
		var beat := snappedf(time,0.125)
		if is_equal_approx(beat,time):
			time = beat
	var t := time/duration
	_combat_grace_timer = maxf(0.0,_combat_grace_timer-delta)
	if phase == 2 and state != State.STORM:
		_weather.advance(delta,rider)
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
				# The bell lands at centre, possibly on top of the skier.
				# Contact resumes on the first pass, never in its windup.
				if phase == 2 and _cursor == 1:
					_combat_grace_timer = duration
		State.COIL:
			if move == Move.REAP:
				position.y = BED-OVERHEAD*smoothstep(0.0,0.76,t)
			if move == Move.LAST_EDGE and _throws == 0 and t >= 0.17:
				_throws = 1
				_aim()
			if t >= 1.0:
				_release()
		State.PASS:
			_travel(t)
		State.SET:
			if move == Move.REAP:
				position.y = lerpf(_start.y,BED,smoothstep(0.28,0.98,t))
			if t >= 1.0:
				if move in [Move.TALONS,Move.REAP]:
					_step += 1
					_pass()
				else:
					# A short run against the wall also needs a shorter follow-through.
					var reach := 104.0 if move == Move.TRACE else 64.0
					var stride := clampf((rider.position.x-position.x)*side-80.0,0,reach)
					_goal = clampf(position.x + side*stride,LEFT,RIGHT)
					SoundManager.play_enemy_action(self,SoundManager.Action.SWISH)
					_change(State.TURN,0.41)
		State.TURN:
			position.x = lerpf(_start.x,_goal,smoothstep(0.02,0.66,t))
			if t > 0.14 and t < 0.7:
				_swing(129,102,64,"回锋")
			if t >= 1.0:
				_open()
		State.VAULT:
			# Vault clear of the rider before crossing them in a corner.
			var launch := 0.34 if move == Move.BLADES and (_goal-_start.x)*side > 0 else 0.0
			position.x = lerpf(_start.x,_goal,smoothstep(launch,1.0,t))
			var lift := 258.0 if move == Move.HAMMER else 136.0
			position.y = BED - lift * sin(t*PI*0.5)
			if t >= 1.0:
				_face()
				_throws = 0
				_change(State.DROP if move == Move.HAMMER else State.CAST,
						0.27 if move == Move.HAMMER else (2.12 if phase == 2 else 1.84))
		State.CAST:
			position.y = _start.y - 4*sin(TAU*t)
			if _throws < 3 and time >= _cast_beat(_throws):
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
					_weather.fracture(position.x,rider.position.x)
				_open()
		State.OPEN, State.BREAK:
			if state == State.BREAK:
				position.x = lerpf(_start.x,_goal,smoothstep(0.0,0.39,time))
			position.y = lerpf(_start.y,BED,smoothstep(0,0.32,time))
			if t >= 1.0:
				_track()
		State.STORM:
			changeover.advance(time)
			if phase == 2:
				position = _start.lerp(Vector2(CENTER,BED), smoothstep(0.29,2.45,time))
				position.y -= 147.0*smoothstep(0.26,1.55,time)*(1.0-smoothstep(2.28,3.26,time))
				if t >= 1.0:
					_finish_change()
					_track()
					_combat_grace_timer = duration
			else:
				tempest.reveal(time)
				position = tempest.to_global(tempest.anchor) - Change.BELL_OFFSET
				if t >= 1.0:
					_finish_change()
					_figure.hide()
					position = tempest.to_global(tempest.anchor) - CORE_OFFSET
					_change(State.TEMPEST,1.0)
					_combat_grace_timer = 1.0
					return
	_pose(delta)
	queue_redraw()


func _turn_phase() -> void:
	phase += 1
	_cursor = 0
	_clear_blades()
	_weather.calm()
	_change(State.STORM,Change.GATHER if phase == 2 else Change.AWAKEN)
	if phase == 3:
		tempest = Tempest.new()
		add_child(tempest)
		tempest.form(rider,position)
		tempest.cast.connect(_shoot)
		_weather.hide()
	changeover = Change.new()
	add_child(changeover)
	changeover.begin(phase,position,rider)


func mountain_awake() -> bool:
	return phase == 3 and (not changeover or time >= Change.BREAKTHROUGH)


func _finish_change() -> void:
	changeover.finish()
	changeover = null


func has_solid_body() -> bool:
	return not _is_dead and not _narrative_intro_active


# A closed shell ignores every normal damage channel. Only an edge launched in
# this volley and physically returned to our collider can remove one plate.
func catch_return(blade: Edge) -> bool:
	if state != State.TEMPEST or not is_instance_valid(blade) or not _echoes.has(blade) \
			or not blade.returned or blade.is_queued_for_deletion():
		return false
	if not tempest.return_edge(blade.global_position.x < global_position.x):
		return false
	_echoes.erase(blade)
	# A second returning shot from this lane must not break the next facet.
	_combat_grace_timer = tempest.duration
	_clear_blades()
	return true


func register_player_melee_hit(flow: float) -> bool:
	if not has_solid_body() or state != State.COIL or move != Move.LAST_EDGE:
		return false
	_cracks += 3 if flow >= SnowOathManager.get_snowflow_tier_two_ratio() else 1
	return _shatter() if _cracks >= 3 else false


func blocks_blade() -> bool:
	return state == State.TEMPEST and tempest.shell > 0


func blade_reply() -> int:
	if phase == 3:
		return RiderImpact.Reply.REBOUND if blocks_blade() else RiderImpact.Reply.DRIVE
	return RiderImpact.Reply.LOW_CUT if phase == 1 else RiderImpact.Reply.LIFT


func take_posture_damage(amount: int, _point: Vector2) -> bool:
	if amount < 1 or not has_solid_body() or state not in [State.COIL,State.SET,State.CAST]:
		return false
	if phase == 2 and move != Move.LAST_EDGE:
		return false
	return _shatter()


func returned_frost() -> void:
	if phase == 3 or not has_solid_body() or state == State.BREAK:
		return
	if phase == 2:
		if move == Move.BLADES and state in [State.CAST,State.DROP,State.OPEN]:
			_cracks += 1
			if _cracks < 2:
				return
		elif move != Move.LAST_EDGE or state != State.COIL:
			return
	_shatter()


func _shatter() -> bool:
	var gap := rider.position.x-position.x
	_goal = position.x + signf(gap)*maxf(0,absf(gap)-176)
	var window := 1.10 if phase == 2 else 1.76
	_change(State.BREAK,2.10 if move == Move.LAST_EDGE else window)
	if phase == 2:
		_weather.calm()
	_clear_blades()
	return true


func take_damage(amount: int, from: Vector2 = Vector2.ZERO) -> bool:
	if not has_solid_body() or amount <= 0:
		return false
	if phase == 3 and not tempest.exposed():
		if blocks_blade():
			tempest.deflect()
		return false
	var answer := counter_open
	if answer:
		counter_open = false
		GameManager.on_boss_hit()
	var dealt := amount
	if phase == 3:
		tempest.hit()
		dealt = ceili(amount*1.52)
	else:
		_figure.hit(from.x < position.x)
		# Every clean hit counts. The first reply gets the ringing bell;
		# subsequent cuts meet the returning frost, then the closed guard.
		if answer:
			dealt = ceili(amount * (1.66 if state == State.BREAK else 1.30))
		else:
			var recovering := state in [State.OPEN, State.BREAK]
			dealt = maxi(1, roundi(amount * (0.68 if recovering else 0.36)))
	# No single strike (including an arriving ice blade) can erase a phase.
	hp = maxi(hp-dealt,LIMIT[phase])
	if phase == 3 and tempest.max_shell == Tempest.FACETS and hp * 2 <= LIMIT[2]:
		# A fully tempered rush earns the three-facet crown immediately.
		hp = LIMIT[2] >> 1
		tempest.refreeze()
	if hp == 0:
		_die()
	elif hp == LIMIT[phase]:
		_turn_phase()
	return answer


func _die() -> void:
	_is_dead = true
	_clear_blades()
	_weather.calm()
	_change(State.DEAD,Tempest.THAW_TIME)
	tempest.thaw()
	defeated.emit()


func _pose(delta: float) -> void:
	_figure.reveal_bell(counter_open,delta)
	var t := time/duration
	if state == State.STORM:
		_figure.turn(phase,side,delta,time)
		return
	var coil := smoothstep(0,0.9,t)
	if phase >= 2:
		var part := Figure.Part.BELL
		var force := 0.0
		if state == State.COIL:
			force = coil
		elif state in [State.PASS,State.SET]:
			force = 1.0
		elif state == State.VAULT:
			force = 1.0
		elif state == State.DROP:
			force = 1.0-t
		match move:
			Move.TALONS, Move.REAP: part = Figure.Part.CLAW
			Move.SHIELD: part = Figure.Part.BUCKLER
			Move.HAMMER: part = Figure.Part.MALLET
		var tilt := 0.28 if state == State.BREAK else -0.09*force
		if move == Move.TALONS and state == State.SET:
			tilt -= 0.31*sin(PI*t)
			force -= 0.32*sin(PI*t)
		if move == Move.BLADES and state == State.CAST and _throws < 3:
			force = smoothstep(0.0, 0.38, time - _cast_beat(_throws) + 0.38)
			tilt = -0.21*force
		if move == Move.REAP and state in [State.COIL,State.SET,State.PASS]:
			tilt = -0.34*force if _step == 0 else 0.18
			if state == State.SET:
				tilt = lerpf(-0.34,0.18,t)
		_figure.assemble(phase,side,delta,part,force,side*tilt)
		return
	var frame := 1
	var lean := 0.0
	var light := 0.0
	match state:
		State.REVEAL:
			frame = 0 if t<0.73 else 1
		State.TRACK:
			frame = 1 if t<0.7 else 2
		State.COIL:
			frame = 2 if t<0.44 else (3 if move == Move.CARVE else 4)
			light = coil
			lean = -0.12 * coil
		State.PASS:
			frame = 2 if move == Move.CARVE else 5
			light = 1-t
			lean = 0.05*sin(t*PI)
		State.SET:
			frame = 3 if t<0.55 else 4
			light = t
			lean = -0.13*sin(t*PI)
		State.TURN:
			frame = 4 if t<0.14 else 5
			lean = 0.05*sin(t*TAU)
		State.VAULT:
			frame = 6
			lean = -TAU * smoothstep(0,1,t)
		State.CAST:
			frame = 6 if fmod(time,0.56)>0.24 else 5
			light = 1.0-fmod(time,0.56)/0.56
		State.DROP:
			frame = 6 if t<0.78 else 2
			lean = 0.23*t
		State.OPEN:
			frame = 2 if time<0.23 else (1 if t<0.76 else 0)
		State.BREAK:
			frame = 7 if t<0.75 else 1
			lean = -0.09*(1-t)
	_figure.ride(frame,side,delta,lean,light,position.y<BED-4)


func _draw() -> void:
	if _is_dead or phase == 3:
		return
	draw_set_transform(Vector2.ZERO,0,Vector2(side,1.0))
	var t := time/duration
	if state in [State.PASS,State.TURN] and move != Move.SHIELD:
		var span := 196 if move == Move.LAST_EDGE else 158
		if move == Move.TALONS and _linked_locks and _step == 2:
			span = 182
		draw_texture_rect_region(Weather.FORMS,Rect2(-25,-116,span,117),Weather.TALON,
				Color(Figure.TINTS[phase-1].lightened(0.5),0.8*sin(PI*t)))
	if move == Move.LAST_EDGE and state == State.COIL:
		for i in range(_cracks,3):
			draw_texture_rect_region(Weather.FORMS,Rect2(-89+i*12,-142-i*10,99,96),Weather.TALON,
				Color(1.0,0.6+0.1*i,0.47,0.40+0.59*t))
	if phase == 2 and move == Move.BLADES and state in [State.CAST,State.DROP]:
		if state == State.CAST and _throws < 3:
			var charge := smoothstep(-0.38, 0, time - _cast_beat(_throws))
			draw_texture_rect_region(Tempest.ICE, Rect2(22,-68,38,18), Tempest.SEED, Color(FROST,charge))
		for i in range(_cracks,2):
			var y := -174.0+sin(time*7+i*PI)*4.0
			draw_texture_rect_region(Tempest.ICE,Rect2(-43+i*53,y,33,51),Tempest.FANG)
	draw_set_transform(Vector2.ZERO)
