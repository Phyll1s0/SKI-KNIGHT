extends "res://scripts/systems/InteractionTarget.gd"

# A pair of paper lights heats the silk. Call the fish with a deliberate
# press. Its back is a moving, one-way floor and either bank is fair game.
const Carp := preload("res://scripts/effects/CarpLamp.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
# Fish order at the village moorings. Start on the lower snow, end at
# the cut in the viaduct, under the old gallery or beside the hare race.
const REACHES := {
	"lantern_mile": [1, 5576, Vector2(5576, 778)],
	"reed_house": [2, 19354, Vector2(19125, 993)],
	"lantern_tarn": [0, 17760, Vector2(18232, 845)],
}
const FLAGS := ["lamp_carp_moon", "lamp_carp_sun", "lamp_carp_plum"]
const HALF := 127.0
const CUE := "起跳上桥"
var _rider: CharacterBody2D
var _flight: Node2D
var _carp := Carp.new()
var _rail := AnimatableBody2D.new()
var _top := CollisionShape2D.new()
var _id := 0
var _journey := Vector2.ZERO
var _start := Vector2.ZERO
var _berths: Array[PackedVector2Array] = []
var _won := false
var _aboard := false
var _rising := false
var _left := 0.0
var _time := 0.0
var _clock := 0.0
var _last := Vector2.INF
var _flash := 0.0
var _back := false
var _anchored := true
var _return := 0.0
var _from := Vector2.ZERO


static func moor(wing, paper: Node2D) -> void:
	if not REACHES.has(wing.route.id):
		return
	var plan: Array = REACHES[wing.route.id]
	var cradle := new()
	cradle.name = "LampFerry"
	cradle._rider = wing.rider
	cradle._flight = paper
	cradle._id = plan[0]
	cradle._won = GameManager.has_story_flag(FLAGS[plan[0]])
	cradle.position = Land.foot(wing.ground, plan[1]) + Vector2.UP * 30
	cradle._journey = plan[2] - cradle.position
	for deck in wing.route.decks:
		var edge: PackedVector2Array = deck.surface
		if edge[0].x < plan[2].x + 384 and edge[-1].x > plan[2].x - 384:
			cradle._berths.append(edge)
	cradle.process_physics_priority = wing.rider.process_physics_priority + 2
	wing.add_child(cradle)


func _init() -> void:
	var hint := Label.new()
	hint.name = "PromptLabel"
	hint.text = "乘灯鲤"
	add_child(hint)
	collision_layer = 0
	collision_mask = 0
	z_index = -1
	var shape := RectangleShape2D.new()
	shape.size = Vector2(HALF * 2, 12)
	_top.shape = shape
	_top.one_way_collision = true
	_top.one_way_collision_margin = 6
	_top.position.y = 6
	_top.disabled = true
	_rail.add_child(_top)
	add_child(_rail)
	add_child(_carp)
	hide()


func _ready() -> void:
	_carp.cut(_id, HALF * 2, true)
	_carp.scale = Vector2(0.68, 0.49)


func _hot() -> bool:
	return _won or _flight._lit >= 2 or (_flight._lit >= 1 and Gifts.active(Gifts.LAMP))


func can_focus() -> bool:
	return not _rising and _return < 0.22 and is_instance_valid(_rider) and _rider.is_on_floor() and _rider.can_take_trail_action() \
			and _hot() and within_reach(_rider, 118)


func use_focused() -> void:
	if not can_focus():
		return
	_rider.velocity.x = 0
	_rider.hold_at_station()
	_start = to_local(_rider.global_position) + Vector2.DOWN * 29
	_rail.position = _start
	_top.set_deferred("disabled", false)
	_rising = true
	_anchored = true
	_return = 0.0
	_aboard = false
	_back = false
	_time = 0
	SoundManager.play_page()


func survey_crossing(paper, id: String) -> void:
	paper.add_rocker(id, _top, HALF)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_link_trail_action(_last, foot)
	_last = foot
	if not live or absf(foot.x) > 1440:
		if _rising:
			_dock()
		_return = 0.0
		hide()
		return
	# The lens is checked on boarding. Removing it in flight must not
	# leave an invisible, stationary floor suspended above the valley.
	visible = _rising or _return > 0 or _hot()
	if not visible:
		return
	_clock = fposmod(_clock + dt, TAU)
	_flash = maxf(0, _flash - dt)
	if _rising:
		_sail(dt, foot)
	var lift := smoothstep(0.0, 0.18, _time)
	var resting := Vector2(0, 3 * sin(_clock * 2))
	_carp.position = resting.lerp(_rail.position, lift)
	if _return > 0:
		_return = maxf(0.0, _return - dt / 0.82)
		lift = smoothstep(0.0, 1.0, _return)
		_carp.position = resting.lerp(_from, lift) + Vector2(53, -64) * sin(lift * PI)
	_carp.scale = Vector2(0.68, 0.49).lerp(Vector2(1.0, 0.76), lift)
	_carp.swim(dt, 0.55 + 0.45 * lift, _flash)


func _sail(dt: float, foot: Vector2) -> void:
	var gap := foot - _rail.position
	var on := _rider.is_on_floor() and absf(gap.x) < HALF + 12 and absf(gap.y) < 10
	if on:
		_aboard = true
		_back = false
		_left = 0.0
		# A key held since boarding is an aim, not a request to walk off
		# the moment the fish stops. Let go and push again to step off.
		if _time > 1.18:
			get_parent().world.lesson.suggest(self, "jump", CUE)
			if absf(Input.get_axis("move_left", "move_right")) < 0.28:
				_anchored = false
		if _anchored:
			_rider.velocity.x = clampf(-gap.x * 4, -245, 245)
	elif _aboard and _rider.snow_takeoff:
		get_parent().world.lesson.learned(CUE)
		_aboard = false
		_back = true
		var side := Input.get_axis("move_left", "move_right")
		if absf(side) > 0.3 and _time > 0.86:
			# Clear the gallery at the reed house even on a short tap.
			var rise: float = _rider.jump_force - (104 if _id == 2 else 0)
			_rider.launch_from_sling(Vector2(signf(side) * 347, rise))
		_flash = 0.72
	elif _time > 0.24:
		_aboard = false
		_back = true
	if _back:
		_left += dt
		if not _rider.is_on_floor():
			_rider.ease_descent(490)
		elif not on:
			_bank(foot + position)
			_dock()
			return
		if _left > 3.0:
			_dock()
			return
	else:
		if _time < 1.2 and _time + dt >= 1.2:
			_flash = 0.85
		_time = minf(_time + dt, 1.4)
		var t := smoothstep(0.0, 1.4, _time)
		_rail.position = _start.lerp(_journey, t) + Vector2.UP * (64 * sin(t * PI) if _id == 0 else 0.0)


func _bank(at: Vector2) -> void:
	for edge in _berths:
		if at.x < edge[0].x - 6 or at.x > edge[-1].x + 6 or absf(Land.foot(edge, at.x).y - at.y) > 11:
			continue
		_flash = 1.0
		_rider.warm_runners()
		SoundManager.play_clasp()
		if not _won:
			_won = true
			GameManager.set_story_flag(FLAGS[_id])
			SaveSystem.save_trail_mark(FLAGS[_id])
		return


func _dock() -> void:
	_from = _carp.position
	_return = 1.0
	_top.set_deferred("disabled", true)
	_rising = false
	_aboard = false
	_time = 0
	_left = 0.0
