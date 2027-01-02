extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Water := preload("res://scripts/patrol/SkimmingWater.gd")
const Shoal := preload("res://scripts/effects/TroutPool.gd")
const Link := preload("res://scripts/patrol/SpringLink.gd")
const JUMP := "跟金鳟起跳"
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")

# The spring, its current, and the banks you can reach from it.
# Where the old weir or ferry already occupies the lip the fish stay below.
const PASSES := {
	"rime_tail": [1590, 1, [1800,656, 2070,623, 2360,640, 2630,684, 2900,712]],
	"horsehead": [10030, 1, [10258,738, 10540,720, 10830,645, 10995,618]],
	"boot_point": [7020, 1,
		[7290,733, 7520,698, 7700,743, 7880,784], [8190,802, 8420,794, 8640,834, 8860,904]],
	"vent_gorge": [6510, 1, [6720,723, 6980,696, 7210,641, 7440,651, 7740,766]],
	"rime_flume": [16460, 1, [16690,905, 16980,875, 17260,813, 17590,782, 17900,861]],
	"skiff_hold": [9450, -1, [8580,1042, 8820,988, 9030,975, 9230,999]],
	"standpipe": [4000, -1, [2320,644, 2650,618, 3010,662, 3360,721, 3620,745, 3800,766]],
	"amber_watch": [4140, 1, [4360,729, 4710,719, 5050,690, 5310,725, 5670,870]],
	"loop_pool": [22660, 1,
		[22910,915, 23330,895, 23550,936], [23830,931, 24100,895, 24500,836, 24870,839]],
}
const UNDER := {
	"narrows": 2310, "high_tide": 6390, "moor_line": 8910,
	"pendulum": 15330, "spill_ice": 7060, "head_gate": 6240,
}

var _rider: CharacterBody2D
var _bed: PackedVector2Array
var _roof: PackedVector2Array
var _pool := Shoal.new()
var _marker: Vector2
var _way := 1
var _rim := Vector2.INF
var _leaving := false
var _current := INF
var _previous := Vector2.INF
var _lit := false
var _first := false
var _skip: Water
var _link: Link


static func lay(room: Dictionary) -> void:
	if not PASSES.has(room.id) or room.has("trout"):
		return
	var course: Array = PASSES[room.id]
	var shelves: Array[PackedVector2Array] = []
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	for i in range(2, course.size()):
		var bank := Land.shelf_at(room, Span.ICEBOW if i == 2 else Span.ICE, course[i])
		shelves.append(bank)
		views.append(bank[0])
		views.append(bank[bank.size() / 2] + Vector2.UP * 79)
		views.append(bank[-1])
	if room.id == "rime_tail":
		# Bring the rescued fish back down before the red door. The old
		# landing led beyond it to a different, optional part of the canal.
		var former := PackedVector2Array([Vector2(2660,686)])
		Land.append_grade(former, PackedVector2Array([
			Vector2(2660,686), Vector2(2900,657), Vector2(3260,677), Vector2(3570,760), Vector2(3910,845)]))
		room.decks.back().former_surface = former
		var return_lip := Land.shelf_at(room, Span.ICE, [
			3380,742, 3500,749, 3610,771, 3700,796])
		views.append(return_lip[0])
		views.append(return_lip[-1])
	elif room.id == "standpipe":
		var out := Land.shelf_at(room, Span.ICE, [
			619,827, 864,762, 1150,687, 1420,641, 1680,659])
		views.append(out[1])
		views.append(out[-1])
	room.trout = shelves
	room.vistas = views


static func dress(wing) -> void:
	var key: String = wing.route.id
	if not UNDER.has(key) and not PASSES.has(key):
		return
	var run := new()
	run.name = "CharRun"
	run._rider = wing.rider
	run._bed = wing.ground
	run.z_index = -1
	wing.add_child(run)
	if UNDER.has(key):
		run._place(UNDER[key])
		preload("res://scripts/patrol/Upstream.gd").join_pool(run, key)
	else:
		run._way = PASSES[key][1]
		run._roof = wing.route.trout[-1]
		if wing.route.trout.size() > 1:
			run._skip = Water.stretch(wing, wing.route.trout[0][-1], run._roof[0])
		run._place(PASSES[key][0])


static func first_sight(world: Node2D, rider: CharacterBody2D, bed: PackedVector2Array) -> void:
	var run := new()
	run._rider = rider
	run._bed = bed
	run._first = true
	run.name = "CampShoal"
	var pan := world.get_node("Weighhouse/CatchBed")
	run._rim = Land.foot(pan.global_transform * pan.profile, 1396)
	world.add_child(run)
	run._place(952)


func _place(x: float) -> void:
	process_physics_priority = _rider.process_physics_priority + 1
	_marker = Land.foot(_bed, x)
	add_child(_pool)
	_pool.channel(_bed, _marker, _way, 910 if _first else 986)
	if _roof.is_empty():
		return
	var seat := lerpf(_roof[0].x, _roof[-1].x, 0.63 if _way == 1 else 0.37)
	_rim = Land.foot(_roof, seat)
	var ring := Goods.at(self, Goods.BUOY, _rim + Vector2.DOWN * 6, 82, 0)
	_link = Link.tie(get_parent(), self, ring)



# Show the fish on the low approach, its tether on the ice, then the
# red door alone. The lower route stays open for the whole crossing.
func crossing(here: Vector2) -> Dictionary:
	if not _link or get_parent().route.id != "rime_tail": return {}
	var foot := to_local(here)
	if _link._age >= 0: return {}
	var delta := foot.x - _marker.x
	if delta >= -821 and delta <= 173 and absf(foot.y - Land.foot(_bed, foot.x).y) < 9:
		return {"at":to_global(_marker), "title":"金鳟", "kind":"char", "action":"jump",
				"tip":"跟金鳟向右跳上冰台。割开浮圈上的绳子，水流会送你到分流塔门前。"}
	if foot.x >= _roof[0].x - 45 and foot.x <= _rim.x + 74 and foot.y < Land.foot(_roof, foot.x).y + 12:
		return {"at":to_global(_rim), "title":"困住金鳟的浮圈", "kind":"buoy", "action":"attack",
				"tip":"对着浮圈的绳结挥剑，顺着水桥向右滑到底。救出的金鳟会在涨潮时来帮忙。"}
	return {}


func kit_hint() -> String:
	var at := to_local(_rider.global_position)
	if _link and _rim.distance_to(at) < 625:
		return "踏水　挥剑放出圈里的金鳟，顺水过桥"
	if absf(at.x - _marker.x) < 795:
		if not _first and get_parent().route.id == "high_tide" and GameManager.has_story_flag(Link.MARK):
			return "踏水　救过的金鳟会送你上两岸"
		if _link:
			return "踏水　跟着金鳟起跳，上桥找浮圈"
	return ""


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_link_trail_action(_previous, foot)
	_previous = foot
	var x := (foot.x - _marker.x) * _way
	visible = x >= -1550 and x <= 2560 and absf(foot.y - _marker.y) < 958
	if not visible or not live:
		_leaving = false
		_current = INF
		if _link:
			_link.interrupt(foot)
		if _skip and _skip.visible:
			_skip.open(false)
		return
	if _first:
		_camp(dt, foot, x)
		return
	_pool.pass_under(dt, x, 308 if not _roof.is_empty() else 168, 618)
	if _roof.is_empty():
		return
	if _skip and _skip.visible and ((foot.y > _marker.y - 55 and _rider.velocity.y >= 0) or x < -150):
		_skip.open(false)
	if _link:
		_link.flow(dt, foot, _roof, _rim, _rider.is_on_floor() and is_finite(_current))
	if _rider.is_on_floor():
		_current = INF
		var low := absf(foot.y - Land.foot(_bed, foot.x).y) < 8
		# A skier who jumps the instant the fish appears must reach
		# the first ice lip even at the foot of the approach.
		_leaving = low and x >= -190 and x <= 173
		if _leaving and _rider.velocity.x * _way >= -30:
			if get_parent().route.id == "rime_tail":
				get_parent().world.lesson.fork(self, "jump", "跟金鳟向右跳上冰台")
			else:
				get_parent().world.lesson.suggest(self, "jump", JUMP)
		if not _lit and absf(foot.x - _rim.x) < 75 and absf(foot.y - Land.foot(_roof, foot.x).y) < 10:
			_lit = true
			_rider.warm_runners()
			SoundManager.play_clasp()
	elif _leaving:
		_leaving = false
		_crest(foot)
	elif is_finite(_current):
		_surf()
	queue_redraw()


func spring_bank() -> Vector2:
	return _marker


func at_spring(foot: Vector2) -> bool:
	var x := foot.x - _marker.x
	return x >= -206 and x <= 356 and absf(foot.y - Land.foot(_bed, foot.x).y) < 9


# The first shoal stays under the glacier until the fire is lit.
# The shorter arc lets a quick tap clear the lip of the hanging pan.
func _camp(dt: float, foot: Vector2, x: float) -> void:
	var warm := GameManager.has_story_flag("glacier_melt_beacon_lit")
	var close := warm and x > -268 and x < 674 and foot.y > _marker.y - 120
	if close and not _lit:
		_pool.breach()
	_lit = close
	_pool.pass_under(dt, x, 278, 498, not warm)
	if not warm:
		if x > -17 and x < 238 and _rider.is_on_floor() and _rider.velocity.x > 0 \
				and absf(foot.y - Land.foot(_bed, foot.x).y) < 9:
			get_parent().get_node("HaulLesson").fork(self, "jump", "向右跳过蓝冰刺")
		_leaving = false
		_current = INF
		return
	if _rider.is_on_floor():
		_current = INF
		_leaving = at_spring(foot)
		if _leaving and _rider.velocity.x > -30:
			get_parent().get_node("HaulLesson").fork(self, "jump", "跟金鳟向右跳上秤盘")
	elif _leaving:
		_leaving = false
		if not _rider.snow_takeoff or _rider.velocity.y >= 0 or _rider.velocity.x < -30 \
				or Input.get_axis("move_left", "move_right") <= 0.1 or Input.is_action_pressed("brake"):
			return
		var gravity: float = _rider.gravity
		var climb := maxf(0, foot.y - _rim.y)
		var rise := sqrt(2 * gravity * (climb + 44))
		var air := (rise + sqrt(2 * gravity * 44)) / gravity
		_current = maxf(122, (_rim.x - foot.x) / air)
		_rider.launch_from_sling(Vector2(_current, -rise))
		_splash()
	elif is_finite(_current):
		_surf()


func _surf() -> void:
	if _rider._double_jump_used or Input.get_axis("move_left", "move_right") * _way < -0.1:
		_current = INF
	else:
		_rider.velocity.x = _way * minf(_current, _rider.velocity.x * _way)
		_rider.ease_descent(620)



func _crest(foot: Vector2) -> void:
	var direction := Input.get_axis("move_left", "move_right") * _way
	if not _rider.snow_takeoff or direction < 0 or _rider.velocity.x * _way < -30:
		return
	var ring := Gifts.active(Gifts.FLOAT_RING)
	if _skip:
		_skip.open(ring)
	# A quick tap and a held jump both leave on the fish's upstroke.
	# Preserve steering, but at full speed keep the landing short of
	# the life ring (or the first break if there are two ice lips).
	var first: PackedVector2Array = get_parent().route.trout[0]
	var lead := 258 if get_parent().route.id == "rime_tail" else 158
	var bank := Land.foot(first, first[-1].x - 148 if _skip else _rim.x - _way * lead)
	var gravity: float = _rider.gravity
	var high := maxf(0.0, foot.y - bank.y)
	var rise := maxf(684.0, sqrt(2 * gravity * (high + 26.0)))
	var air := (rise + sqrt(rise * rise - 2 * gravity * high)) / gravity
	_current = maxf(230, (bank.x - foot.x) * _way / air)
	var speed := maxf(_rider.velocity.x * _way, 516.0 if ring else 450.0)
	_rider.launch_from_sling(Vector2(_way * minf(speed, _current), -rise))
	if get_parent().route.id != "rime_tail":
		get_parent().world.lesson.learned(JUMP)
	_splash()


func _splash() -> void:
	_rider.trail_imprint.take_wind(_rider)
	_pool.spray()
	SoundManager.play_landing_snow(0.82)


func _draw() -> void:
	if _lit:
		Wash.glow(self, _rim + Vector2.UP * 46, Vector2(83, 85), Color(1, 0.63, 0.17, 0.58))
