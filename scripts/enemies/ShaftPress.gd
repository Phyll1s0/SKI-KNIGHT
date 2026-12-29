extends "res://scripts/enemies/AlpinePatrol.gd"

# The press hangs over one deck: another trail under that deck never triggers it.
enum Beat { IDLE, CRANK, DROP, IMPACT, JAM, WINCH }
const SHOES := [Vector2(262,428),Vector2(256,469),Vector2(256,427),
	Vector2(262,486),Vector2(252,486),Vector2(250,485),
	Vector2(260,461),Vector2(257,483),Vector2(250,468),
	Vector2(245,478),Vector2(251,495),Vector2(259,492),
	Vector2(263,450),Vector2(255,444),Vector2(245,460),
	Vector2(264,484),Vector2(257,466),Vector2(244,474)]
# Ring centres vary as the spring compresses. Keep the hoist attached to
# the brass ring, not to the edge of a 512 px animation cell.
const RINGS := [Vector2(267,55),Vector2(260,60),Vector2(261,99),
	Vector2(264,61),Vector2(254,175),Vector2(249,181),
	Vector2(259,58),Vector2(255,59),Vector2(248,100),
	Vector2(261,130),Vector2(256,60),Vector2(255,172),
	Vector2(266,60),Vector2(257,72),Vector2(245,57),
	Vector2(266,56),Vector2(257,122),Vector2(245,78)]
const RISE := 0.77
const CHARGE := 0.49
const PLUNGE := 0.24
const WARN := Color("#ffbe63")
@export_range(0.0, 0.35, 0.01) var approach_lead := 0.0
@export var vault_echo := false
var _banks: Array[PackedVector2Array] = []
var _ratchet: AudioStreamPlayer2D
const WAVE_TIME := 0.57
var state := Beat.IDLE
var dock := Vector2.ZERO
var deck := Vector2.INF
var lift := Vector2.ZERO
var platform_y := 0.0
var bank := 0.0
var pulley := Vector2.INF
var anchored := false
var ring := Vector2.ZERO

func _ready() -> void:
	dock = global_position
	lift = dock
	_ratchet = AudioStreamPlayer2D.new()
	_ratchet.stream = preload("res://assets/audio/foundry_ratchet.wav")
	_ratchet.volume_db = -17.0
	_ratchet.bus = "Combat"
	_ratchet.max_distance = 540.0
	add_child(_ratchet)
	super._ready()

func light_strength() -> float:
	if _is_dead: return 0.0
	match state:
		Beat.IDLE: return 0.0
		Beat.CRANK: return 0.98 * smoothstep(0.0, 0.1, age)
		Beat.WINCH: return 0.98 * (1.0 - smoothstep(0.0, RISE, age))
	return 0.98

func light_origin() -> Vector2:
	return global_position if not deck.is_finite() else global_position.lerp(deck,0.47)

func _enter(next: Beat) -> void:
	state = next
	age = 0.0
	if state == Beat.CRANK:
		_ratchet.pitch_scale = 1.0
		_ratchet.play()
	if state == Beat.DROP: SoundManager.play_enemy_action(self,SoundManager.Action.RUSH)
	if state == Beat.IMPACT: SoundManager.play_enemy_action(self,SoundManager.Action.HEAVY)
	if state == Beat.WINCH:
		_ratchet.stop()
		if global_position.y > dock.y:
			_ratchet.pitch_scale = 0.72
			_ratchet.play(0.24)
		lift = global_position

func _blinded() -> bool:
	var map := get_parent()
	return map.has_method("blocks_turret_sight") and map.blocks_turret_sight(global_position)

func _act(_dt: float) -> void:
	var gap := rider.global_position-dock
	match state:
		Beat.IDLE:
			global_position = dock+Vector2.DOWN*3*sin(clock*2.35)
			if not deck.is_finite():
				var ice := _floor_below(dock,258)
				if ice.is_empty(): return
				deck = ice.position
				var rope := PhysicsRayQueryParameters2D.create(dock,dock+Vector2.UP*720,1,[get_rid()])
				var ceiling := get_world_2d().direct_space_state.intersect_ray(rope)
				anchored = not ceiling.is_empty()
				pulley = ceiling.get("position",rope.to)
				# The vertical support distance of a circle grows on a grade.
				var normal: Vector2 = ice.normal
				bank = Vector2.UP.angle_to(normal)
				platform_y = deck.y - (body.shape.get_rect().end.y + 0.3) / -normal.y
				if vault_echo:
					for side in [-1, 1]:
						_banks.append(_snow_line(deck, side, 19))
			# A ridge press can hear approaching skis sooner. It never moves
			# its strike or shortens the crank after the warning has begun.
			var lead := clampf(-signf(gap.x) * rider.velocity.x * approach_lead, 0.0, 76.0)
			if absf(gap.x)<173+lead and gap.y>0 and _has_target(296+lead) and not _blinded():
				struck = false
				_enter(Beat.CRANK)
		Beat.CRANK:
			global_position.y = dock.y-11*smoothstep(0,CHARGE,age)
			if _blinded() or not _has_target(373): _enter(Beat.WINCH)
			elif age >= CHARGE: _enter(Beat.DROP)
		Beat.DROP:
			var t := minf(1.0,age/PLUNGE)
			global_position.y = lerpf(dock.y-11,platform_y,t*t)
			var d := rider.global_position-global_position
			if absf(d.x)<38 and absf(d.y)<40: _hit("悬锤机 · 落锤",RiderImpact.HEAVY)
			if t >= 1: _enter(Beat.IMPACT)
		Beat.IMPACT:
			var d := rider.global_position-deck
			if absf(d.x)<73 and d.y >= -47 and d.y < 12:
				_hit("悬锤机 · 震雪",RiderImpact.HEAVY)
			if age >= 0.16: _enter(Beat.JAM)
		Beat.JAM:
			if vault_echo and age < WAVE_TIME and not struck:
				for path in _banks:
					var crest := _crest(path)
					if not crest.is_finite(): continue
					var gap_to_ice := rider.global_position - crest
					if absf(gap_to_ice.x) < 18 and gap_to_ice.y >= -49 and gap_to_ice.y < 8:
						_hit("悬锤机 · 冰涌", RiderImpact.HEAVY)
			if age >= 1.22: _enter(Beat.WINCH)
		Beat.WINCH:
			global_position = lift.lerp(dock,smoothstep(0,RISE,age))
			if age >= RISE: _enter(Beat.IDLE)

# Damage and drawing use the same path. Never carry the wave over an edge.
func _crest(path: PackedVector2Array) -> Vector2:
	var distance := lerpf(60.0, 171.0, age / WAVE_TIME)
	if distance > (path.size() - 1) * 9.0: return Vector2.INF
	return _on_line(path, distance)

func _pose(dt: float) -> void:
	var frame := motion.frame_at([0,6,12,13,12,6],clock,2.25,true)
	match state:
		Beat.CRANK: frame = motion.frame_at([6,13,8,2,9,16,9,2],age,CHARGE)
		Beat.DROP: frame = motion.frame_at([2,14,15,10,3],age,PLUNGE)
		Beat.IMPACT: frame = motion.frame_at([3,10,16,11,4],age,0.16)
		Beat.JAM: frame = motion.frame_at([4,11,5,5,5,11,5,5,4,16],age,1.22)
		Beat.WINCH: frame = motion.frame_at([16,9,8,13,17,1,7,7,1,6,0],age,RISE)
	var pivot: Vector2 = SHOES[frame] - Vector2(0,body.shape.get_rect().end.y/0.186)
	_hover_pose(frame,pivot,0.186,0,dt)
	var seated := smoothstep(dock.y,platform_y,global_position.y) if deck.is_finite() else 0.0
	sprite.rotation = bank * seated
	# Spring rebound changes the head height, not the shoe's contact patch.
	var rebound := 0.05 * sin(age * 35) * exp(-age * 10) if state == Beat.JAM else 0.0
	rebound -= absf(_flinch) * 0.28
	sprite.scale.y *= 1.0 + rebound
	sprite.position = (Vector2.UP * body.shape.get_rect().end.y * rebound).rotated(sprite.rotation)
	# Sprite2D's transform already includes its drawing scale.
	ring = sprite.transform * (RINGS[frame] - pivot)

func _draw() -> void:
	if _is_dead: return
	if pulley.is_finite():
		var pin := to_local(pulley)
		draw_line(pin,ring,Color("#171f29"),5.2,true)
		draw_line(pin,ring,Color("#785e43"),2.8,true)
		draw_line(pin+Vector2.LEFT,ring+Vector2.LEFT,Color("#d2bb95"),0.9,true)
		if anchored:
			const Rig := preload("res://scripts/systems/TrailEdges.gd")
			draw_texture_rect_region(Rig.SHEET, Rect2(pin - Vector2(14, 12), Vector2(28, 24)), Rig.PULLEY)
		# A fixed bearing on the cable, not a second weight riding the hammer.
		if vault_echo:
			var hub := to_local(dock) + Vector2.UP * 106
			if hub.y > pin.y + 24:
				var spin := (global_position.y - dock.y) / 16.0
				draw_set_transform(hub, spin)
				draw_texture_rect_region(preload("res://assets/generated/foregrounds/astral_hoist.webp"),
					Rect2(-19,-19,38,38), Rect2(640,63,574,574), Color("#b8cfdd"))
				draw_set_transform(Vector2.ZERO)
		draw_arc(ring+Vector2.UP*2,4,0,TAU,10,Color("#362d27"),2.5,true)
		draw_arc(ring+Vector2.UP*2,3,PI,1.9*PI,7,Color("#ffc581"),1.3,true)
	if state == Beat.WINCH and lift.y > dock.y and age < 0.48:
		var t := age / 0.48
		for side in [-1, 1]:
			draw_set_transform(to_local(deck), bank, Vector2(side, 1))
			_effect(Tell.SPRAY, Rect2(10 + t*24, -22 - 29*t, 55, 35), Color(0.66,0.88,1,0.85*(1-t)))
		draw_set_transform(Vector2.ZERO)
	if vault_echo and state == Beat.JAM and age < WAVE_TIME:
		for path in _banks:
			var crest := _crest(path)
			if not crest.is_finite(): continue
			draw_set_transform(to_local(crest), bank)
			_effect(Tell.SHARDS, Rect2(-21,-35,42,39), Color("#bdf4ff"))
		draw_set_transform(Vector2.ZERO)
	if state in [Beat.CRANK,Beat.DROP]:
		var t := smoothstep(0,CHARGE,age) if state == Beat.CRANK else 1.0
		draw_set_transform(to_local(deck),bank,Vector2(1,0.21))
		_effect(Tell.SEAL,Rect2(-73,-73,146,146),Color(WARN,0.45+t*0.53))
		draw_set_transform(to_local(deck),bank)
		for side in [-1,1]:
			_effect(Tell.SHARDS,Rect2(side*66-15,-25*t,30,25*t+2),WARN)
	if state == Beat.IMPACT or (state == Beat.JAM and age < 0.30):
		var elapsed := age if state == Beat.IMPACT else 0.16 + age
		draw_set_transform(to_local(deck), bank)
		for i in 12:
			var vx := (94.0 + (i * 53) % 179) * (-1 if i % 2 else 1)
			var vy := -85.0 - (i * 37) % 128
			var chip := Vector2(vx * (elapsed + 0.09), elapsed * (vy + 430 * elapsed))
			if chip.y < 0:
				draw_line(chip, chip + Vector2(vx, vy + 860*elapsed)*0.024,
					Color(1.0, 0.76, 0.41, 1.0 - elapsed/0.46), 1.8, true)
	if state == Beat.IMPACT or (state == Beat.JAM and age < 0.18):
		draw_set_transform(to_local(deck),bank)
		_effect(Tell.SHARDS,Rect2(-79,-55,158,61),Color(1,1,1,1 if state == Beat.IMPACT else 1-age/0.18))
