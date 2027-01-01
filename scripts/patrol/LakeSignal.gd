extends Node2D

# The long call and two short replies are the marks on the broken gauge.
# Land on the ice, then strike the frozen pendants at the two small crests.
# The ordinary valley remains open under a single one-way sheet of ice.
const Land := preload("res://scripts/patrol/Relief.gd")
const Brass := preload("res://scripts/systems/ChoirBrass.gd")
const Snow := preload("res://scripts/systems/SnowCrossing.gd")
const Carrier := preload("res://scripts/patrol/TideBalance.gd").Carrier
const Tide := preload("res://scripts/effects/TroutPool.gd")
const Whale := preload("res://scripts/effects/StarWhale.gd")
const Quartz := preload("res://scripts/effects/Quartz.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const HALF := 124.0
const TRACE := "highland_wind_trace"
const FORK := "foundry_return_chime"
const BEATS := [0.424, 0.655]
# Both approaches over the old strand head east. In the echo gallery
# and the dipping bowl the same ice leads west into the closing turn.
const SOUNDS := {
	"moor_line": [Vector2(18285, 825), Vector2(21490, 842), 515],
	"colour_pass": [Vector2(11145, 817), Vector2(14990, 822), 655],
	"undertone": [Vector2(14645, 858), Vector2(11075, 833), 625],
	"shadow_cup": [Vector2(14650, 1022), Vector2(10620, 718), 486],
}
var _rider: CharacterBody2D
var _key: String
var _way: int
var _ice: Carrier
var _whale := Whale.new()
var _calves: Array[Whale] = []
var _prisms: Array[Quartz] = []
var _posts: Array[Sprite2D] = []
var _answered: Array[bool] = [false, false]
var _shine: Array[float] = [0.0, 0.0]
var _clock := 0.0
var _delay := 0.0
var _travel := 0.0
var _speed := 0.0
var _step := 0.0
var _aboard := false
var _hauling := false
var _home := false
var _foam := 0.0
var _fall := 0.0
var _old_foot := Vector2.INF


static func _reply(key: String, index: int) -> String:
	return "underice_" + key + str(index)


static func complete(key: String) -> bool:
	return GameManager.has_story_flag(_reply(key, 0)) and GameManager.has_story_flag(_reply(key, 1))


static func _open(key: String) -> bool:
	match key:
		"undertone":
			return GameManager.has_story_flag(TRACE) or complete("moor_line") or complete("colour_pass")
		"shadow_cup":
			return preload("res://scripts/patrol/VesperLift.gd").complete() \
					or complete("undertone") or GameManager.has_story_flag(FORK) \
					or (complete("moor_line") and complete("colour_pass"))
	return true


static func _seat(plan: Array, t: float) -> Vector2:
	var place: Vector2 = plan[0].lerp(plan[1], t)
	place.y = lerpf(plan[0].y, plan[2], smoothstep(0.0, 0.31, t))
	for crest: float in BEATS:
		place.y -= 44 * (1 - smoothstep(0.0, 0.112, absf(crest - t)))
	place.y += (plan[1].y - plan[2]) * smoothstep(0.77, 1.0, t)
	return place


static func lay(room: Dictionary) -> void:
	if not SOUNDS.has(room.id) or room.has("whale_ice"):
		return
	room.whale_ice = true
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	for t in [0.0, 0.265, BEATS[0], BEATS[1], 0.79, 1.0]:
		views.append(_seat(SOUNDS[room.id], t) + Vector2.UP * 112)
	room.vistas = views


static func dress(wing) -> void:
	if not wing.route.has("whale_ice"):
		return
	var tide := new()
	tide.name = "LakeSignal"
	tide._key = wing.route.id
	tide._rider = wing.rider
	tide._way = int(signf(SOUNDS[tide._key][1].x - SOUNDS[tide._key][0].x))
	tide.process_physics_priority = wing.rider.process_physics_priority + 1
	tide.z_index = -1
	wing.add_child(tide)
	if _open(tide._key):
		tide._strand(wing)
	else:
		tide._whale.modulate = Color(0.68, 0.89, 1, 0.57)
		tide._whale.scale = Vector2(tide._way, 1) * 0.51
		tide.z_index = -9
		tide.add_child(tide._whale)


func _strand(wing) -> void:
	var plan: Array = SOUNDS[_key]
	_ice = Carrier.new()
	_ice.name = "Whaleback"
	# The bank overlays the submerged half of the flank. The same seam
	# that guides the trout keeps both landing grades legible.
	for end in [plan[0], plan[1]]:
		var water := Tide.inlet(self, wing.ground, end, 634, _way, 340.0)
		water.set_shader_parameter("rise", 0.52)
	_ice.z_index = -2
	for i in 25:
		_ice.travel.append(_seat(plan, i / 24.0))
	_ice.position = _ice.travel[0]
	Snow.install_deck(_ice, PackedVector2Array([Vector2.LEFT * HALF, Vector2.RIGHT * HALF]))
	wing.add_child(_ice)
	_whale.scale.x = _way
	_ice.add_child(_whale)
	_step = 492.0 / absf(plan[1].x - plan[0].x)
	for i in BEATS.size():
		_answered[i] = GameManager.has_story_flag(_reply(_key, i))
		var center := _seat(plan, BEATS[i]) + Vector2.UP * 35
		var chime := Brass.piece(self, Brass.CHIME, center, 72)
		var prism := Quartz.mineral(self, Quartz.SHELL, center + Vector2.DOWN * 38, 108, -1)
		prism.modulate = Color(0.8, 0.95, 1, 0.8)
		_posts.append(chime)
		_prisms.append(prism)
		var calf := Whale.new()
		calf.scale = Vector2(_way, 1) * (0.42 if i == 0 else 0.29)
		calf.modulate = Color(0.89, 0.94, 1, 0.86)
		calf.z_index = -6
		_calves.append(calf)
		add_child(calf)
	_paint(0.0)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var plan: Array = SOUNDS[_key]
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	if absf(foot.x - (plan[0].x + plan[1].x) * 0.5) > 3500 and not _hauling:
		_old_foot = Vector2.INF
		hide()
		return
	show()
	_clock += dt
	if not _ice:
		# A passing silhouette also marks the locked crossing on a first visit.
		var u := fposmod(_clock * 0.11, 1)
		_whale.position = _seat(plan, u) + Vector2(0, 96 * sin(_clock * 2.0))
		_whale.modulate.a = 0.57 * sin(u * PI)
		_whale.swim(_clock, 0.15 * sin(_clock), Whale.BREACH if u < 0.37 else Whale.COAST)
		return
	var live: bool = _rider.can_take_trail_action()
	var gap := foot - _ice.position
	var seated := live and _rider.is_on_floor() and absf(gap.x) < HALF + 12 and absf(gap.y) < 12
	if seated and not _hauling:
		_hauling = true
		_delay = 0.34
		_foam = 1.0
		SoundManager.play_home_bell(false)
	if live and not seated and (_aboard or _fall > 0) and not _rider.is_on_floor() \
			and foot.distance_to(_old_foot) < 128:
		_fall = 3.6 if _aboard else _fall - dt
		_rider.ease_descent(532)
	else:
		_fall = 0.0
	_old_foot = foot
	_aboard = seated
	if _hauling:
		_cross(dt, seated)
	if live and (_aboard or _fall > 0):
		_listen(foot)
	_paint(dt)
	queue_redraw()


func _cross(dt: float, seated: bool) -> void:
	if _delay > 0:
		_delay -= dt
		return
	if _travel >= 1 and not _home:
		_speed = 0
		if not seated:
			_home = true
			_delay = 0.73
		return
	if _home and _travel <= 0:
		_home = false
		_hauling = false
		_speed = 0
		return
	var remaining := _travel if _home else (1.0 - _travel)
	var cap := minf(1.0, sqrt(remaining / 0.035))
	_speed = move_toward(_speed, cap, dt * 2.5)
	_travel = clampf(_travel + dt * _step * _speed * (-1 if _home else 1), 0.0, 1.0)
	_ice.position = _seat(SOUNDS[_key], _travel)
	if _travel >= 1 and not _home:
		_delay = 0.62
		if seated:
			_rider.warm_runners()


func _listen(foot: Vector2) -> void:
	for i in BEATS.size():
		if _answered[i]:
			continue
		var center := _posts[i].position
		var reach := 184.0 if GameManager.has_story_flag(TRACE) else 104.0
		if absf(center.x - foot.x) > reach or absf(center.y - foot.y) > 112:
			continue
		# A suit carries the blow through the water on a braked ride.
		# The tuning fork answers a second pendant after a first strike.
		var resonance := _answered[1 - i] and GameManager.has_story_flag(FORK)
		var wash := _aboard and Input.is_action_pressed("brake") and Gifts.active(Gifts.FLOAT_RING)
		var swing := Brass.cut_reaches(_rider, to_global(center), Vector2(reach - 61, 48))
		if resonance or wash or swing:
			_answered[i] = true
			_shine[i] = 1.0
			_foam = 1.0
			SoundManager.play_home_bell(true)
			GameManager.set_story_flag(_reply(_key, i))
			SaveSystem.save()
			_tell()


func _tell() -> void:
	if not complete(_key):
		return
	var hud: Node = get_parent().world.get_node_or_null("HUD")
	if not hud:
		return
	if _key == "undertone":
		hud.show_echo("星芒斗的冰下也有了回声。", "井底回声廊")
	elif _key != "shadow_cup" and not complete("undertone"):
		hud.show_echo("井底回声廊里，远远地答了两声。", get_parent().route.name)


func _paint(dt: float) -> void:
	_foam = maxf(0, _foam - dt * 1.7)
	var slope := (_seat(SOUNDS[_key], minf(1, _travel + 0.012)).y - _ice.position.y) / 0.012
	var rise := clampf(slope * _step * _speed * (1 if _home else -1) / 356, -1, 1)
	_whale.carry(_clock, rise, _speed, HALF, _foam)
	for i in BEATS.size():
		_shine[i] = maxf(0, _shine[i] - dt * 1.23)
		var ring := _posts[i]
		ring.rotation = sin(_clock * 4.1 + i) * (0.08 + _shine[i] * 0.74)
		ring.visible = not _answered[i] or _shine[i] > 0
		ring.modulate.a = _shine[i] if _answered[i] else 1.0
		_prisms[i].shine(_clock, 0.62 + 0.32 * sin(6 * _clock), _shine[i] if _answered[i] else 1.0)
		var calf := _calves[i]
		calf.visible = _answered[i]
		if calf.visible:
			var beat := _clock * 2.3 + i * 2.04
			var fin := Vector2((-257 - i * 186 + 66 * sin(beat * 0.48)) * _way, -64 + 93 * sin(beat))
			calf.position = ring.position.lerp(_ice.position + fin, 1 - _shine[i])
			calf.swim(_clock, cos(beat) * 0.18, Whale.COAST if cos(beat) > -0.2 else Whale.BREACH)


func _draw() -> void:
	for i in _posts.size():
		var knot := _posts[i].position
		if not _answered[i]:
			var bob := Vector2(0, -53 + 4 * sin(_clock * 4.5))
			Whale.Light.star(self, knot + bob, 12, Whale.GOLD, _clock)
		elif _shine[i] > 0:
			var wave: float = 1 - _shine[i]
			draw_arc(knot, 32 + wave * 172, 0, TAU, 52, Color(Whale.SEA, _shine[i]), 3.2, true)
			for j in 14:
				var direction := Vector2.RIGHT.rotated(j * TAU / 14)
				Whale.Light.star(self, knot + direction * (32 + wave * (82 + 54 * cos(1.71 * j))),
						_shine[i] * 10, Whale.GOLD, _clock)
