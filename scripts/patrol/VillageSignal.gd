extends Node2D

# On the return from Old Summit, carry the three addresses back to the
# signal flags. A lamp missed at a fast gate survives a detour or a reload.
const Wake := preload("res://scripts/patrol/WhaleWake.gd")
const RETURN := "跃起接灯"
const Beacon := preload("res://scripts/effects/BeaconGlass.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Sword := preload("res://scripts/systems/ChoirBrass.gd")
const Silk := preload("res://scripts/patrol/SilkRelay.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const RIDGE := [1096.0, 2460.0, 3460.0]
const RISE := [145.0, 39.0, 237.0]
const HELD := ["ridge_post", "ridge_forge", "ridge_cabin"]
const HOME := ["lit_post", "lit_forge", "lit_cabin"]

var _lights: Array[Beacon] = []
var _ports := PackedVector2Array()
var _lit: Array[bool] = []
var _packed: Array[bool] = []
var _rider: CharacterBody2D
var _sky := false
var _hinted := false
var _pace := false
var _side := 1
var _ferry := false


static func frame(room: Dictionary, gates: PackedVector2Array) -> void:
	var sights := PackedVector2Array()
	for i in [0, 2]:
		sights.append(Land.foot(room.ground, RIDGE[i]) + Vector2.UP * (RISE[i] + 41))
	# On the steep second gate hold both the roof and the ski tips.
	for foot in gates:
		sights.append(foot + Beacon.FACING + Vector2.UP * 113)
	room.vistas = sights


static func dress(wing) -> void:
	if wing.route.id != "flag_fall":
		return
	var run := new()
	run.name = "VillageSignal"
	run.z_index = -2
	run._rider = wing.rider
	run.process_physics_priority = wing.rider.process_physics_priority + 2
	wing.add_child(run)
	run._rig(wing)


static func total() -> int:
	var count := 0
	for stamp in HOME:
		count += int(GameManager.has_story_flag(stamp))
	return count


func _rig(wing) -> void:
	_sky = GameManager.has_story_flag(Silk.WIN)
	for post in wing.activities:
		if post.kind == "flag":
			post.beacon = _greet.bind(_ports.size())
			_ports.append(post.pos)
		elif post.kind == "star":
			# The first lamp has the same high line and speed bonus.
			post.obj.hide()
	var east := GameManager.has_story_flag(Wake.memory("lens_cell"))
	var west := GameManager.has_story_flag(Wake.memory("mercury_bowl"))
	_ferry = east or west
	var fins := [east, east and west, west]
	for i in 3:
		var lamp := Beacon.new()
		add_child(lamp)
		_lights.append(lamp)
		_lit.append(GameManager.has_story_flag(HOME[i]))
		_packed.append(GameManager.has_story_flag(HELD[i]) or _lit[i])
		var hook: Vector2 = Land.foot(wing.ground, RIDGE[i]) + Vector2.UP * RISE[i]
		lamp.hang(wing.ground, i, hook, _ports[i], _sky, _packed[i], _lit[i])
		if fins[i]:
			lamp.lend_fin(wing.ground)
	_pose(0.0, to_local(_rider.global_position) + Vector2.DOWN * 24, false)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var playing: bool = _rider.can_take_trail_action()
	if absf(_rider.velocity.x) > 35:
		_side = signi(roundi(_rider.velocity.x))
	_pose(dt, foot, playing)
	if not playing:
		return
	# The final lamp is on a steep runout. Its draft breaks the fall
	# before the return to the low flags, even on a late jump.
	var glide := foot.x > 3230 and foot.x < 4590 and _packed.has(true)
	if not _rider.is_on_floor() and (glide or (_ferry and foot.x > 3490 and foot.x < 6690)):
		_rider.ease_descent(568.0)
	for i in 3:
		if _lit[i]:
			continue
		if not _packed[i]:
			if _lights[i].returned():
				var dx := _lights[i].pick.x - foot.x
				var run_up := clampf(absf(_rider.velocity.x) * 0.61, 89, 330)
				if _rider.is_on_floor() and (absf(dx) < 76 or (absf(dx) < run_up and dx * _side > 0)):
					get_parent().world.lesson.suggest(self, "jump", RETURN)
			if absf(foot.x - _lights[i].pick.x) < 177:
				_reach(i, foot)
		elif absf(foot.x - _ports[i].x) < 181:
			if not _rider.is_on_floor() and Gifts.active(Gifts.FLAG) and \
					Sword.cut_reaches(_rider, to_global(_ports[i] + Vector2.UP * 72), Vector2(33, 47)):
				_rider._parcel_moves.find_foothold()
				_greet(i)
		if not _hinted and foot.x > 395 and foot.x < 715 and not _packed[0]:
			_hinted = true
			_tip("跃起接灯，滑过同号的旗。")
		if not _pace and foot.x > _ports[i].x + 94 and foot.x < _ports[i].x + 176 and _packed[i] and not _lit[i]:
			_pace = true
			_tip("等旗变蓝，再滑过去。")


func _pose(dt: float, foot: Vector2, playing: bool) -> void:
	var seat := 0
	var lit := playing and Input.is_action_pressed("brake") and Gifts.active(Gifts.LAMP)
	for i in 3:
		var delta := absf(RIDGE[i] - foot.x)
		var draw := 0.0
		if lit and delta < 243.0:
			draw = 1.0
		elif _sky and delta < 320.0:
			# The birds bring a high lantern closer, then lift it with
			# the rail as the rider rises.
			var palm := foot.y - 41
			draw = 0.59 * smoothstep(-15, 145, palm - _lights[i].rest_y())
		_lights[i].ride(dt, foot, _side, seat, draw)
		if not _lit[i] and _packed[i]:
			seat += 1


func _reach(i: int, foot: Vector2) -> void:
	var bulb := _lights[i].pick
	var point := to_global(bulb)
	var slice := Sword.cut_reaches(_rider, point, Vector2(28, 31))
	var span := Vector2(87, 69) if _sky else Vector2(60, 59)
	if _lights[i].returned():
		if _rider.is_on_floor() and not slice:
			return
		span = Vector2(101, 76)
	# The runners can brush the hook on the way over. The gap to
	# the tassel is measured from the hands when jumping from below.
	var gap := foot - Vector2(0, 41) - bulb
	if not slice and (absf(gap.x) > span.x or gap.y > span.y or gap.y < -span.y - 21):
		return
	if slice and not _rider.is_on_floor():
		_rider._parcel_moves.find_foothold()
	elif not slice:
		_rider.reach_for_keepsake(point)
	if _lights[i].returned():
		get_parent().world.lesson.learned(RETURN)
		_settle(i, foot)
	_lights[i].take()
	_packed[i] = true
	SoundManager.play_clasp()
	GameManager.set_story_flag(HELD[i])
	SaveSystem.save()


# Over the falling bank a normal jump can sail over the next two
# posts. A running catch curls back towards the snow before this one.
# Braking or a second jump still lets the player break away.
func _settle(i: int, foot: Vector2) -> void:
	if _rider.velocity.x < 195.0 or _rider.is_on_floor() or _rider._brake_held:
		return
	var landing := Land.foot(get_parent().ground, _ports[i].x - 149.0) - foot
	var time := maxf(landing.x / 476.0, 0.31 + maxf(0, landing.y) / 548.0)
	_rider.velocity.x = minf(_rider.velocity.x, landing.x / time)
	_rider.velocity.y = landing.y / time - _rider.gravity * time * 0.5


func _greet(i: int) -> void:
	if _lit[i] or not _packed[i] or not _rider.can_take_trail_action():
		return
	_lit[i] = true
	_lights[i].deliver()
	GameManager.set_story_flag(HOME[i])
	SaveSystem.save()
	SoundManager.play_home_bell(i > 0)
	if total() == 3:
		_rider.warm_runners()
		_tip("外环祭室　群灯升起")


func _tip(message: String) -> void:
	if not TrailOptions.values.input_hints:
		return
	var hud: Node = get_parent().world.get_node_or_null("HUD")
	if hud:
		hud.show_echo(message)
