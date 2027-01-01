extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Water := preload("res://scripts/patrol/SkimmingWater.gd")
const Shoal := preload("res://scripts/effects/TroutPool.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")

# The spring, its current, and the banks you can reach from it.
# Where the old weir or ferry already occupies the lip the fish stay below.
const PASSES := {
	"rime_tail": [2440, 1, [2660,686, 2900,657, 3260,677, 3570,760, 3910,845]],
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
var _lit := false
var _first := false
var _skip: Water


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
	world.add_child(run)
	run._place(552)


func _place(x: float) -> void:
	process_physics_priority = _rider.process_physics_priority + 1
	_marker = Land.foot(_bed, x)
	add_child(_pool)
	_pool.channel(_bed, _marker, _way, 545 if _first else 986)
	if _roof.is_empty():
		return
	var seat := lerpf(_roof[0].x, _roof[-1].x, 0.63 if _way == 1 else 0.37)
	_rim = Land.foot(_roof, seat)
	Goods.at(self, Goods.BUOY, _rim, 82, 0)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider) or SceneManager.is_world_input_blocked():
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var x := (foot.x - _marker.x) * _way
	visible = x >= -1550 and x <= 2560 and absf(foot.y - _marker.y) < 958
	if not visible or _rider.is_traversing_depth() or _rider._is_dead or _rider.aboard_balloon:
		_leaving = false
		if _skip and _skip.visible:
			_skip.open(false)
		return
	_pool.pass_under(dt, x, 308 if not _roof.is_empty() else 168, 618, _first)
	if _roof.is_empty():
		return
	if _skip and _skip.visible and ((foot.y > _marker.y - 55 and _rider.velocity.y >= 0) or x < -150):
		_skip.open(false)
	if _rider.is_on_floor():
		_leaving = x >= -156 and x <= 148 and absf(foot.y - Land.foot(_bed, foot.x).y) < 8
		if not _lit and absf(foot.x - _rim.x) < 75 and absf(foot.y - Land.foot(_roof, foot.x).y) < 10:
			_lit = true
			_rider.warm_runners()
			SoundManager.play_clasp()
	elif _leaving:
		_leaving = false
		_crest()
	queue_redraw()


func _crest() -> void:
	var direction := Input.get_axis("move_left", "move_right") * _way
	if _rider.velocity.y > -485 or _rider._double_jump_used or not Input.is_action_pressed("jump") \
			or direction < 0 or _rider.velocity.x * _way < -30 or _rider._stagger_timer > 0:
		return
	var ring := Gifts.active(Gifts.FLOAT_RING)
	if _skip:
		_skip.open(ring)
	_rider.velocity.x = _way * maxf(_rider.velocity.x * _way, 516.0 if ring else 417.0)
	_rider.velocity.y = minf(_rider.velocity.y, -684.0)
	_rider._wind_foot = Vector2.INF
	_rider.trail_imprint.take_wind(_rider)
	_pool.spray()
	SoundManager.play_landing_snow(0.82)


func _draw() -> void:
	if _lit:
		Wash.glow(self, _rim + Vector2.UP * 46, Vector2(83, 85), Color(1, 0.63, 0.17, 0.58))
