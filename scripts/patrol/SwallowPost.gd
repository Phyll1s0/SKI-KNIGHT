extends Node2D

const Flock := preload("res://scripts/effects/PostFlock.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Timber := preload("res://scripts/patrol/Timber.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")

# First follow the birds, then jump the open yard, then double back on the wind.
const STAGES := {
	"fir_line": [1660, 2450,
		[1885,864, 2185,846, 2500,862, 2700,873, 3180,849, 3620,861]],
	"post_yard": [6140, 7640,
		[6370,803, 6770,763, 6980,763, 7080,748],
		[7350,766, 7530,752, 7680,766, 7970,810, 8300,824, 8570,887]],
	"wind_fir": [18110, 18220,
		[18375,759, 18730,714, 18910,707, 19200,752, 19510,817, 19750,843],
		[17910,758, 18175,659, 18450,613, 18680,601, 18880,615]],
}
var _rider: CharacterBody2D
var _birds: Flock
var _start: Vector2
var _seat: Vector2
var _rail: PackedVector2Array
var _flag := ""
var _letter: Sprite2D
var _clock := 0.0
var _launch := 0.0
var _flew := false
var _lead := 0.0
var _departure := ""
var _turn := 0.0
var _returns := false


static func lay(room: Dictionary) -> void:
	if not STAGES.has(room.id) or room.has("roost"):
		return
	var plan: Array = STAGES[room.id]
	var roofs: Array[PackedVector2Array] = []
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	for i in range(2, plan.size()):
		var roof := Land.shelf_at(room, Span.POST if i == 2 else Span.TIMBER, plan[i])
		roofs.append(roof)
		views.append(roof[0])
		views.append(roof[-1])
	views.append(Land.foot(roofs[-1], plan[1]) + Vector2.UP * 146)
	room.roost = roofs
	room.vistas = views


static func stamps() -> int:
	var count := 0
	for key in STAGES:
		if GameManager.has_story_flag("post_swallow_" + key):
			count += 1
	return count


static func dress(wing) -> void:
	if wing.route.id == "white_mail" and stamps() > 0:
		send_home(wing, wing.rider, wing.route.outgoing)
	if not wing.route.has("roost"):
		return
	var post := new()
	post._rider = wing.rider
	post._flag = "post_swallow_" + wing.route.id
	post._rail = wing.route.roost[-1]
	post._returns = wing.route.id == "wind_fir"
	wing.add_child(post)
	var plan: Array = STAGES[wing.route.id]
	post._mount(Land.foot(wing.ground, plan[0]), Land.foot(post._rail, plan[1]))
	if wing.route.id == "post_yard":
		Timber.plant(post, Timber.LANTERN, wing.route.roost[0][-1], 79)


static func departure(world: Node2D) -> void:
	var post := new()
	post._rider = world.get_node("Player")
	world.add_child(post)
	post._mount(Vector2(647, 652), Vector2(1220, 561))


static func send_home(host: Node2D, rider: CharacterBody2D, sled: Vector2) -> void:
	var post := new()
	post._rider = rider
	host.add_child(post)
	post._mount(sled + Vector2(42, -29), sled + Vector2(636, -236), stamps())


func _mount(low: Vector2, high: Vector2, returning := 0) -> void:
	_start = low
	_seat = high
	process_physics_priority = _rider.process_physics_priority + 1
	_birds = Flock.perch(self, returning if returning else 5, 1.15)
	if returning:
		_birds.perched = returning
	else:
		Goods.at(self, Goods.BOX, low + Vector2.DOWN * 3, 51, -2)
	if not _flag.is_empty():
		preload("res://scripts/patrol/PostBox.gd").fit(self, low, get_parent().route.id)
		Patch.place(self, _rider, _rail, high.x, 526, Patch.TRACK)
		Timber.plant(self, Timber.RACK, high, 96)
		_letter = Goods.at(self, Goods.LETTERS, high - Vector2(10, 45), 49, -1)
		_letter.visible = not GameManager.has_story_flag(_flag)
	_birds.wheel(0, low + Vector2.UP * 54, 0)
	_departure = "flight_" + _flag if not _flag.is_empty() else "flight_out_%d" % returning
	_birds.visible = not GameManager.has_story_flag(_departure)
	if not _flag.is_empty() and GameManager.has_story_flag(_flag):
		_birds.hide()


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var here := to_local(_rider.global_position)
	var dx := here.x - _start.x
	visible = dx > -1200 and here.x < _seat.x + 1600 and absf(here.y - _start.y) < 980
	if not visible or _rider.is_traversing_depth() or _rider._is_dead or _rider.aboard_balloon:
		if _flew:
			_birds.hide()
		return
	if SceneManager.is_world_input_blocked():
		return
	_clock += dt
	if _birds.visible:
		_fly(dt, here.x, dx)
	if _flag.is_empty():
		return
	if _rider.is_on_floor():
		if _letter.visible and dx > -702 and dx < -105 and _rider.velocity.x > 0:
			get_parent().world.lesson.fork(self, "jump", "信箱旁起跳，上桥取信")
		_check_roof(here + Vector2.DOWN * 24)
	elif absf(dx) < 240 and _rider._wind_foot.is_finite():
		_ride_wake()


# Only the take-off depends on the skier. Once clear of the post, the birds
# keep flying even through a stop or turn. The wake and letter remain usable.
func _fly(dt: float, x: float, dx: float) -> void:
	if not _flew and dx >= -345 and dx < 100 and _rider.velocity.x > 64:
		_flew = true
		_lead = x
		# This is scenery. Let the next ordinary save remember it.
		GameManager.set_story_flag(_departure)
	if not _flew:
		_wave(dt, _start.x - 317)
		return
	_launch = minf(1.0, _launch + dt * 2.12)
	_lead = maxf(_lead + 414.0 * dt, x)
	_wave(dt, _lead)
	if _lead > _seat.x + 980:
		_birds.hide()


func _wave(dt: float, x: float) -> void:
	var from := _start + Vector2.UP * 54
	var over := _start + Vector2(677, -308) if _returns else _seat + Vector2.UP * 114
	var t := clampf((x - _start.x + 317) / (over.x - _start.x), 0, 1)
	var aim := from.lerp(over, t)
	aim.y -= (34 if _flag.is_empty() else 105) * sin(PI * t)
	var extra := maxf(x + 317 - over.x, 0)
	if _returns and _flew and (extra > 0 or _turn > 0):
		_turn = minf(1, _turn + dt * 0.94)
		aim = over.lerp(_seat + Vector2.UP * 103, smoothstep(0, 1, _turn))
		aim.y -= sin(_turn * PI) * 64
		aim += Vector2(-0.62, -0.46) * maxf(0, extra - 440.0)
	else:
		aim += Vector2(extra, -0.24 * extra)
		if _flag == "post_swallow_post_yard":
			aim.y -= 67 * sin(TAU * t) + 51 * smoothstep(0.47, 0.7, t) * (1.0 - smoothstep(0.83, 1, t))
	aim.y += 16 * sin(_clock * 2.8)
	var flight := smoothstep(0, 1, _launch)
	_birds.turning = 1.0 - 2.0 * smoothstep(0.04, 0.28, _turn)
	_birds.wheel(dt, from.lerp(aim, flight), flight, flight * lerpf(-0.45, 0.12, t))
	_birds.modulate.a = 1.0 - smoothstep(360.0, 980.0, x - _seat.x)


func _ride_wake() -> void:
	var foot := to_local(_rider._wind_foot)
	if absf(foot.x - _start.x) > 156 or _rider.velocity.y > -400 or _rider.velocity.x < 135 \
			or not Input.is_action_pressed("jump") or _rider._brake_held \
			or absf(foot.y - Land.foot(get_parent().ground, foot.x).y) > 5:
		return
	_rider._wind_foot = Vector2.INF
	_rider.velocity.y = minf(_rider.velocity.y, -680.0)
	_rider.velocity.x = maxf(_rider.velocity.x, 480.0)
	_rider.trail_imprint.take_wind(_rider)
	SoundManager.play_page()


func _check_roof(foot: Vector2) -> void:
	if not _letter.visible or absf(foot.x - _seat.x) > 68 or absf(foot.y - Land.foot(_rail, foot.x).y) > 8:
		return
	_letter.hide()
	GameManager.set_story_flag(_flag)
	_rider.warm_runners()
	SoundManager.play_clasp()
	SaveSystem.save()
	var hud: Node = get_parent().world.get_node_or_null("HUD") as Node
	if hud:
		hud.show_echo("带上信，去白信坡找收信人。" if stamps() < 3 else "三只纸燕都飞回了红橇。", "山邮")
