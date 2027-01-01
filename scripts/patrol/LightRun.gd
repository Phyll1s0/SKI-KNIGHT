extends Node2D

# The original arch still carries both roads. The light belongs to the
# photographed move, so skiing under a projection cannot complete it.
const Album := preload("res://scripts/systems/RidgeAlbum.gd")
const Lantern := preload("res://scripts/effects/MagicLantern.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const STANDS := [1720.0, 2475.0, 3230.0]
const MOVES := ["滑过光带。", "从桥面起跳。", "在光带里挥剑。"]
const RETURN := "按住刹车起跳，借光上桥。"

var _actor: CharacterBody2D
var _bridge: PackedVector2Array
var _ground: PackedVector2Array
var _lights: Array[Lantern] = []
var _last := Vector2.INF
var _leaping := false
var _lift := -1
var _cushion := 0.0
var _rest := 0.0
var _shown := {}


static func lay(room: Dictionary) -> void:
	if room.id != "crossbeam":
		return
	room.light_run = room.sections[0].bridge
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	for x in STANDS:
		views.append(Land.foot(room.light_run, x) + Vector2.UP * 211)
	room.vistas = views


static func dress(wing) -> void:
	if not wing.route.has("light_run") or StoryLogManager.ridge_album.pictures.is_empty():
		return
	var run := new()
	run.name = "LightRun"
	run.process_physics_priority = wing.rider.process_physics_priority + 1
	run._actor = wing.rider
	run._bridge = wing.route.light_run
	run._ground = wing.ground
	run.z_index = -2
	wing.add_child(run)
	for i in STANDS.size():
		run._project(i, StoryLogManager.ridge_album.pictures.get(Album.STOPS[i], {}))


func _project(i: int, pose: Dictionary) -> void:
	var x: float = STANDS[i]
	var light := Lantern.new()
	add_child(light)
	_lights.append(light)
	light.position = Land.foot(_bridge, x)
	var width := 216.0 if pose.get("friend", false) or Gifts.active(Gifts.LAMP) else 174.0
	var base := Land.foot(_bridge, x - 191)
	var grade := (Land.foot(_bridge, base.x + 43) - Land.foot(_bridge, base.x - 43)).angle()
	var strip := PackedVector2Array()
	for j in 17:
		strip.append(Land.foot(_bridge, x + width * (j / 8.0 - 1.0)) - light.position)
	var move := Lantern.GLIDE
	if pose.get("air", false):
		move = Lantern.LEAP
	elif pose.get("cut", false):
		move = Lantern.SWING
	light.mount(base - light.position, grade, Land.foot(_ground, x) - light.position,
			strip, width, move, pose, GameManager.has_story_flag(Album.REELS[i]))


func _physics_process(dt: float) -> void:
	var foot := to_local(_actor.global_position) + Vector2.DOWN * 24
	var live: bool = _actor.can_take_trail_action() and _last.distance_to(foot) < 126.0
	_last = foot
	if not live or _actor.is_on_floor():
		_leaping = false
		_lift = -1
		_cushion = 0.0
	if foot.x > STANDS[-1] + 1400:
		return
	var height := Land.foot(_bridge, foot.x).y - foot.y
	var shelf := foot.x > _bridge[0].x and foot.x < _bridge[-1].x
	if live and _actor.snow_takeoff and shelf and absf(height) < 23:
		_leaping = true
	var lamp := Gifts.active(Gifts.LAMP)
	var hint := ""
	for i in _lights.size():
		var light := _lights[i]
		var offset := foot - light.position
		var won := GameManager.has_story_flag(Album.REELS[i])
		light.turn(dt, offset, won, lamp)
		if not live or not light._slide or absf(offset.x) > light._reach:
			continue
		if absf(foot.y - Land.foot(_ground, foot.x).y) < 24:
			hint = RETURN
			# The brake works as a signal here. The middle beam is
			# over ice, where a returning skier may lack edge grip.
			if _actor.snow_takeoff and Input.is_action_pressed("brake") and Input.is_action_pressed("jump"):
				_launch(i, height)
		elif not won and shelf:
			if _matches(light._move, height, lamp):
				_flash(i)
			elif absf(height) < 16:
				hint = MOVES[light._move]
	if live and _cushion > 0.0:
		_float(dt, foot)
	_hint(dt, hint)


func _matches(move: int, height: float, lamp: bool) -> bool:
	match move:
		Lantern.GLIDE:
			return _actor.is_on_floor() and absf(height) < 14.0 and (absf(_actor.velocity.x) > 107 \
					or (lamp and _actor._brake_held))
		Lantern.LEAP:
			return _leaping and height > 25 and height < 318
		Lantern.SWING:
			return height > -14 and height < 145 and _lift < 0 \
					and _actor._is_attacking and _actor.attack_area.monitoring
	return false


func _flash(i: int) -> void:
	GameManager.set_story_flag(Album.REELS[i])
	_lights[i].strike()
	SaveSystem.save_ridge_album()
	SoundManager.play_home_bell(Album.lit())
	if Album.lit():
		var hud: Node = get_parent().world.get_node_or_null("HUD")
		if hud:
			hud.show_echo("%s，雪橇亮了。" % get_parent().book.routes.wane_dock.name)


func _launch(i: int, height: float) -> void:
	_lift = i
	_actor._wind_foot = Vector2.INF
	_actor.trail_imprint.take_wind(_actor)
	_actor.velocity.y = -sqrt(2 * _actor.gravity * (86 - height))
	_cushion = 2.4
	SoundManager.play_clasp()


func _float(dt: float, foot: Vector2) -> void:
	_cushion -= dt
	_actor.ease_descent(589)
	if _actor.velocity.y < 0 and _actor._brake_held and absf(Input.get_axis("move_left", "move_right")) < 0.2:
		var vx: float = (STANDS[_lift] - foot.x) * 3.4
		_actor.velocity.x = move_toward(_actor.velocity.x, vx, 3600 * dt)


func _hint(dt: float, hint: String) -> void:
	if hint.is_empty() or _shown.has(hint) or not TrailOptions.values.input_hints \
			or not _actor.is_on_floor() or absf(_actor.velocity.x) > 44:
		_rest = 0
		return
	_rest += dt
	if _rest > 0.70:
		var hud: Node = get_parent().world.get_node_or_null("HUD")
		if hud:
			hud.show_echo(hint)
		_shown[hint] = true
