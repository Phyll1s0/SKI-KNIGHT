extends Node2D

# Three different gestures on the same unbroken downhill run. Each
# lights its own pane, in any order, and adds a step on the way home.
const Glass := preload("res://scripts/effects/RoseLight.gd")
const Blade := preload("res://scripts/systems/ChoirBrass.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Motif := preload("res://scripts/patrol/TrailMotif.gd")
const Twins := preload("res://scripts/patrol/TwinSails.gd")
const AT := [18520, 20045, 22055]
const LIT := ["window_stag", "window_char", "window_crane"]
const TECHNIQUE := ["attack", "jump", "brake"]
const CUE := ["挥剑敲铃", "跳过金环", "刹车引风"]
var _rider: CharacterBody2D
var _panes: Array[Glass] = []
var _bed: PackedVector2Array
var _last := Vector2.INF
var _jumped := false
var _braking := false
var _breeze := 0.0
var _sent := [false, false, false]


static func lay(room: Dictionary) -> void:
	if room.id != "slack_hall":
		return
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	for x in AT:
		views.append(Land.foot(room.ground, x) + Vector2.UP * 384)
	room.vistas = views


static func dress(wing) -> void:
	if wing.route.id != "slack_hall":
		return
	var hall := new()
	hall.name = "AbbeyGlass"
	hall._rider = wing.rider
	hall._bed = wing.ground
	hall.z_index = -2
	hall.process_physics_priority = wing.rider.process_physics_priority + 2
	wing.add_child(hall)
	for i in AT.size():
		var pane := Glass.new()
		pane.position = Land.foot(wing.ground, AT[i])
		hall.add_child(pane)
		pane.hang(i, GameManager.has_story_flag(LIT[i]), wing.ground)
		hall._panes.append(pane)


func _gift(i: int) -> bool:
	if Motif.recalled(i):
		return true
	match i:
		Glass.STAG:
			return Gifts.active(Gifts.LAMP)
		Glass.FISH:
			return Gifts.active(Gifts.FLOAT_RING) or GameManager.has_story_flag("trout_released")
	return Gifts.active(Gifts.KITE) or Twins.joined("weather_tower")


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_link_trail_action(_last, foot)
	_last = foot
	if _rider.is_on_floor() or not live:
		_jumped = false
	elif _rider.snow_takeoff:
		_jumped = true
	if not live:
		_breeze = 0.0
		_braking = false
	else:
		_braking = _rider._brake_started or (_braking and _rider._brake_held)
	if _breeze > 0.0:
		_breeze -= dt
		if not _rider._brake_held:
			_rider.warm_runners()
			_breeze = 0.0
	if foot.x < AT[0] - 1550:
		return
	for pane in _panes:
		var i := pane.kind
		var distance := absf(foot.x - AT[i])
		if distance > 720:
			_sent[i] = false
		if distance > 1440:
			continue
		var helped := _gift(i)
		var lit := GameManager.has_story_flag(LIT[i])
		var focus := 1.0 - smoothstep(160.0, 485.0, distance)
		pane.shine(dt, lit, focus, float(helped))
		if not live or distance > 526 or _sent[i]:
			continue
		var preview := 128.0 + 0.20 * absf(_rider.velocity.x)
		if i == Glass.FISH:
			preview = 192.0 + 0.40 * absf(_rider.velocity.x)
		elif i == Glass.CRANE and helped:
			preview += 86.0
		if not lit and distance < preview:
			get_parent().world.lesson.suggest(self, TECHNIQUE[i], CUE[i])
		if _touch(pane, foot, helped):
			_light(pane)


func _touch(pane: Glass, foot: Vector2, helped: bool) -> bool:
	var reach := absf(foot.x - pane.position.x)
	match pane.kind:
		Glass.STAG:
			# With the forest light the brass ring around the clapper
			# carries a glancing cut. The blade still has to be live.
			var margin := Vector2(65,55) if helped else Vector2(28,35)
			return Blade.cut_reaches(_rider, pane.to_global(pane.grip), margin) \
					or Blade.cut_reaches(_rider, pane.to_global(pane.cord), Vector2(22,32))
		Glass.FISH:
			var lift := Land.foot(_bed, foot.x).y - foot.y
			var middle := foot - Vector2.DOWN * 40
			var ring := pane.position + pane.grip
			return _jumped and lift > 17 and reach < (113 if helped else 74) \
					and absf(middle.y - ring.y) < (124 if helped else 90)
		Glass.CRANE:
			return _rider.is_on_floor() and _braking and reach < (247 if helped else 166)
	return false


func _light(pane: Glass) -> void:
	var i := pane.kind
	_sent[i] = true
	pane.answer(_rider._facing)
	get_parent().world.lesson.learned(CUE[i])
	if i == Glass.CRANE:
		_breeze = 1.65
	else:
		_rider.warm_runners()
	if not GameManager.has_story_flag(LIT[i]):
		GameManager.set_story_flag(LIT[i])
		SaveSystem.save_trail_mark(LIT[i])
	SoundManager.play_home_bell(i == Glass.CRANE)
