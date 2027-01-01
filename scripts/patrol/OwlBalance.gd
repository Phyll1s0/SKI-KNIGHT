extends Node2D

# Lift a loose clapper, plant a ski on one end of the scale, and run
# across to its raised tip. The lower road never depends on the scale.
const Owl := preload("res://scripts/effects/ClockOwl.gd")
const Mill := preload("res://scripts/patrol/SawWheel.gd")
const Cast := preload("res://scripts/patrol/BellCasting.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Tile := preload("res://scripts/systems/TrailUnderpass.gd")
const Lamp := preload("res://scripts/systems/PassLantern.gd")
const TILT := 0.15
const ROOSTS := {
	"stop_box": ["哑管暗箱", "星桥配平道"],
	"drawbar": ["拔销口", "东目镜"],
	"spare_axle": ["斜井尾", "东晕雪径"],
}

# Fulcrum, loose hammer (or the quill carried here), takeoff, upper road.
# Two of the scales land directly on an existing station's bridge.
const SCALES := {
	"stop_box": [Vector2(7900, 816), 7020, 1,
			[8415,686, 8700,657, 9075,612, 9460,662, 9840,734, 10160,806]],
	"drawbar": [Vector2(4585, 850), 5425, -1,
			[3510,681, 3750,663, 4100,723],
			[2040,733, 2280,670, 2540,625, 2860,609, 3115,638]],
	"spare_axle": [Vector2(7540, 812), 6864, 1],
	"crossbeam": [Vector2(6900, 816), "stop_box", 1],
	"east_eye": [Vector2(14910, 811), "drawbar", -1,
			[13485,705, 13680,610, 14040,565, 14250,625, 14400,658]],
	"eastern_halo": [Vector2(17380, 800), "spare_axle", -1,
			[15180,607, 15600,485, 16070,460, 16430,490, 16650,558, 16840,638]],
}

var _rider: CharacterBody2D
var _axle := AnimatableBody2D.new()
var _top := CollisionShape2D.new()
var _art := Owl.new()
var _lamp: PointLight2D
var _way: int
var _plume: Vector2
var _mine: bool
var _awake := false
var _open := 0.0
var _angle := 0.0
var _load := 0
var _hold := 0.0
var _aboard := false
var _flying := false
var _winch := false
var _taken := false
var _hint := false


static func lay(room: Dictionary) -> void:
	if not SCALES.has(room.id) or room.has("owl_run"):
		return
	var plan: Array = SCALES[room.id]
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	var high: Array[PackedVector2Array] = []
	views.append(plan[0] + Vector2(0, -336))
	views.append(plan[0] + Vector2(486 * plan[2], -230))
	for i in range(3, plan.size()):
		var rail := Land.shelf_at(room, Tile.FOUNDRY if room.chapter == 4 else Tile.MOON, plan[i])
		high.append(rail)
		views.append(rail[0])
		views.append(rail[-1])
	room.owl_run = high
	room.vistas = views


static func dress(wing) -> void:
	if not wing.route.has("owl_run"):
		return
	var perch := new()
	perch.name = "OwlBalance"
	perch._rider = wing.rider
	perch.z_index = -3
	perch.process_physics_priority = wing.rider.process_physics_priority + 1
	wing.add_child(perch)
	perch._fit(wing, SCALES[wing.route.id])


func _fit(wing, plan: Array) -> void:
	position = plan[0]
	_way = plan[2]
	_plume = Vector2(492 * _way, -207)
	_mine = wing.route.chapter == 4
	_taken = GameManager.has_story_flag(_seal())
	_winch = GameManager.has_story_flag(Mill.GEAR)
	if _mine:
		for device in wing.activities:
			if device.kind == "hammer" and absf(device.pos.x - plan[1]) < 2:
				device.obj.hoisted.connect(_wake)
		_awake = _taken or Cast.complete()
	else:
		_awake = _taken or GameManager.has_story_flag("owl_quill_" + plan[1])
	_axle.name = "Wing"
	var board := RectangleShape2D.new()
	board.size = Vector2(2 * Owl.TIPS, 14)
	_top.shape = board
	_top.position.y = 7
	_top.one_way_collision = true
	_top.one_way_collision_margin = 5
	_top.disabled = not _awake
	_axle.add_child(_top)
	add_child(_art)
	add_child(_axle)
	var foot := Land.foot(wing.ground, position.x) - position
	_art.build(_axle, foot, _plume, _taken)
	_lamp = Lamp.spill(self, Vector2.UP * 34, Vector2(442, 375), Lamp.AMBER, 0.4, -5, -1)
	var mark := Marker2D.new()
	mark.position = foot
	add_child(mark)
	wing.lamps.append(mark)
	_open = 1 if _awake else 0
	_art.pose(0, _open, 0)


func survey_crossing(paper, id: String) -> void:
	paper.add_rocker(id, _top, Owl.TIPS)


func _seal() -> String:
	return "owl_quill_" + get_parent().route.id


func _wake() -> void:
	if not _awake:
		_awake = true
		_hint = false
		SoundManager.play_clasp()


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	if absf(foot.x) > 1660 and _hold == 0 and _angle == 0 and (_open == 1 or not _awake):
		_aboard = false
		_flying = false
		return
	var live: bool = _rider.can_take_trail_action()
	if not _mine and not _awake and live and absf(foot.x) < 523 and absf(foot.y) < 174 \
			and Gifts.active(Gifts.WHEEL) and _rider._brake_started:
		_wake()
	if _awake and _open < 1:
		_open = minf(1, _open + dt * 1.6)
		if _open == 1:
			_top.set_deferred("disabled", false)
	_lamp.energy = 0.27 + 0.46 * _open + 0.36 * absf(_angle / TILT)
	var contact := _axle.to_local(to_global(foot))
	var on_top := live and not _top.disabled and _rider.is_on_floor() and absf(contact.x) < Owl.TIPS + 9 \
			and absf(contact.y) < 9
	_tip(dt, on_top, contact)
	_depart(live, contact)
	_aboard = on_top
	if _flying:
		_rider.ease_descent(521)
		if not _taken and absf(foot.x - _plume.x) <= 81 and absf(foot.y - 26 - _plume.y) <= 81:
			_reward()
	if live and not _hint and not _taken and absf(foot.x) < 410 and absf(_rider.velocity.x) < 41 \
			and TrailOptions.values.input_hints and _rider.is_on_floor():
		_explain()
	_art.pose(dt, _open, -_angle / TILT)


func _tip(dt: float, on_top: bool, contact: Vector2) -> void:
	if on_top and _rider._brake_held and absf(contact.x) > 120:
		var side := int(signf(contact.x))
		if _load != side:
			SoundManager.play_clasp()
			_load = side
		_hold = 5.1 if _winch else 3.95
	elif _hold > 0:
		_hold = maxf(0.0, _hold - dt)
		if _hold == 0:
			_load = 0
	var before := _angle
	_angle = move_toward(_angle, TILT * _load, dt * (0.66 if _winch else 0.42))
	if before != _angle:
		_axle.rotation = _angle
		if _angle == -TILT * _way:
			SoundManager.play_home_bell(false)


func _depart(live: bool, contact: Vector2) -> void:
	if not live or _rider.is_on_floor():
		_flying = false
		return
	if not _aboard or _rider.velocity.y > -454 or not Input.is_action_pressed("jump"):
		return
	if -_way * _angle < TILT * 0.66 or contact.x * _way < 138:
		return
	if Input.get_axis("move_left", "move_right") * _way < 0.12:
		return
	_flying = true
	_rider.velocity.x = _way * maxf(_way * _rider.velocity.x, 513)
	_rider._wind_foot = Vector2.INF
	_rider.trail_imprint.take_wind(_rider)


func _reward() -> void:
	_taken = true
	_art.collect()
	GameManager.set_story_flag(_seal())
	_rider.warm_runners()
	if _mine:
		var hud: Node = get_parent().world.get_node_or_null("HUD")
		if hud:
			hud.show_echo("带去" + ROOSTS[get_parent().route.id][1] + "，唤醒另一只铜枭。", "铜羽")
	SoundManager.play_home_bell(true)
	SaveSystem.save()


func _explain() -> void:
	var hud: Node = get_parent().world.get_node_or_null("HUD")
	if not hud:
		return
	_hint = true
	if _awake:
		hud.show_echo("在左翼刹住，滑到右翼起跳。" if _way > 0 else "在右翼刹住，滑到左翼起跳。")
	elif _mine:
		hud.show_echo("收起附近的摆锤，铜枭就会展翅。")
	else:
		var key: String = SCALES[get_parent().route.id][1]
		hud.show_echo("到" + ROOSTS[key][0] + "取一枚铜羽。")
