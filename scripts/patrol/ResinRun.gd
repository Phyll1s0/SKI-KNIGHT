extends Node2D

# The first press has a full jar. The two further down the circuit use
# what the skier collected at the previous taps, without spending it.
const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Timber := preload("res://scripts/patrol/Timber.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Valve := preload("res://scripts/patrol/RimeValve.gd")
const PRESSES := {
	"amber_west": {"bed":[835,841, 1060,830, 1240,833, 1420,850], "end":3890, "supply":[]},
	"blue_pith": {"bed":[2520,740, 2790,690, 3060,684], "end":5940, "supply":["north_resin"]},
	"turn_apron": {"bed":[2670,611, 2890,604, 3100,639, 3290,694, 3450,740], "end":5980,
			"supply":["north_resin", "heart_oil", "sun_tree_tap"]},
}
const MISSING := {
	"north_resin":"背阴松坡的松脂", "heart_oil":"树心空井的树油", "sun_tree_tap":"向阳树脊的树蜡",
}
const RADIUS := 39.0
const WAX := "cedar_wax"

var _rider: CharacterBody2D
var _snow: PackedVector2Array
var _plate: PackedVector2Array
var _end: float
var _start: Vector2
var _spray: CPUParticles2D
var _lever: Sprite2D
var _wheel := Sprite2D.new()
var _banks: Array[Patch] = []
var _missing := ""
var _hinted := false
var _running := false


static func lay(room: Dictionary) -> void:
	if not PRESSES.has(room.id) or room.has("press"):
		return
	room.press = Land.shelf_at(room, Span.TIMBER, PRESSES[room.id].bed)
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	views.append(room.press[1] + Vector2.UP * 80)
	room.vistas = views


static func dress(wing) -> void:
	if not wing.route.has("press"):
		return
	var machine := new()
	machine._rider = wing.rider
	machine._plate = wing.route.press
	machine._snow = wing.ground
	wing.add_child(machine)
	machine._fit(PRESSES[wing.route.id])


static func needed(press: Dictionary) -> String:
	# The finished wax also works on a journey from before the separate taps.
	if not GameManager.has_story_flag(WAX):
		for supply in press.supply:
			if not GameManager.has_story_flag(supply):
				return MISSING[supply]
	return ""


static func lesson(room: String) -> String:
	if GameManager.has_story_flag(WAX):
		return "松脂蜡　向右滑过木台下方也能开路"
	var need := needed(PRESSES[room])
	return "压雪轮　还差" + need if not need.is_empty() else "压雪轮　跳到木台上，沿车辙下滑"


func _fit(press: Dictionary) -> void:
	_end = press.end
	_start = Land.foot(_snow, _plate[-1].x + 72)
	_missing = needed(press)
	for patch: Patch in _rider.snow_patches:
		var x := to_local(patch.global_position).x
		if patch.kind == Patch.POWDER and x > _start.x and x < _end and patch.touches(to_global(Land.foot(_snow, x))):
			_banks.append(patch)
	var post := _plate[1]
	_lever = Timber.plant(self, Timber.BRAKE, post, 93, -3)
	var jar := Goods.at(self, Goods.SAP, post + Vector2(-49, -1), 55, -2)
	Timber.plant(self, Timber.BUFFER, Land.foot(_snow, _end + 97), 77, -4)
	Valve._piece(_wheel, Valve.WHEEL, Vector2(310, 935), 83)
	_wheel.position = _start + Vector2.UP * RADIUS
	_wheel.z_index = -2
	add_child(_wheel)
	if not _missing.is_empty():
		jar.modulate = Color("#748698")
		_wheel.modulate = jar.modulate


func _physics_process(dt: float) -> void:
	if _running:
		_roll(dt)
		return
	if not is_instance_valid(_rider) or _rider._is_dead or _rider.is_traversing_depth() \
			or _rider.aboard_balloon or SceneManager.is_world_input_blocked() or not _rider.is_on_floor():
		return
	var toe := to_local(_rider.global_position) + Vector2.DOWN * 24
	if toe.x < _plate[0].x or toe.x > _plate[-1].x:
		return
	var high := absf(toe.y - Land.foot(_plate, toe.x).y) < 10.0
	var low := absf(toe.y - Land.foot(_snow, toe.x).y) < 10.0
	if not _missing.is_empty():
		if high:
			_hint("还差" + _missing + "。")
		return
	var wax := GameManager.has_story_flag(WAX)
	if not high and not (low and wax and _rider.velocity.x > 145):
		if low and _rider._brake_held:
			_hint("跳到木台上，让铜轮压出雪道。")
		return
	_running = true
	_lever.flip_h = true
	_rider.warm_runners()
	SoundManager.play_clasp()
	if not high:
		_hint("板底有了松脂蜡，滑过台下也能开路。")
	_throw_snow()


func _throw_snow() -> void:
	_spray = CPUParticles2D.new()
	_spray.amount = 30
	_spray.lifetime = 0.36
	_spray.direction = Vector2(-0.8, -1)
	_spray.spread = 31
	_spray.initial_velocity_min = 110
	_spray.initial_velocity_max = 235
	_spray.scale_amount_min = 2.0
	_spray.scale_amount_max = 6.0
	_spray.gravity = Vector2(0, 760)
	_spray.z_index = -1
	_spray.color_ramp = Gradient.new()
	_spray.color_ramp.colors = PackedColorArray([Color("#fff7db"), Color("#e4f5ff00")])
	_spray.position = _start
	add_child(_spray)


func _roll(dt: float) -> void:
	# A wound wheel spends the speed from the dip on the far bank.
	# It has no hitbox. Only powder crossed by the rim changes underfoot.
	var here := _wheel.position + Vector2.DOWN * RADIUS
	var speed := sqrt(maxf(210.0 * 210.0, 510.0 * 510.0 + 680.0 * (here.y - _start.y)))
	var next := Land.foot(_snow, minf(_end, here.x + speed * dt))
	_spray.position = next
	_wheel.rotation += here.distance_to(next) / RADIUS
	_wheel.position = next + Vector2.UP * RADIUS
	for strip in _banks:
		if strip.kind == Patch.POWDER and next.x >= to_local(strip.global_position).x - strip.half_width:
			strip.kind = Patch.TRACK
			strip.queue_redraw()
	if next.x >= _end:
		_spray.emitting = false
		set_physics_process(false)


func _hint(line: String) -> void:
	if _hinted:
		return
	_hinted = true
	var hud: Node = get_parent().world.get_node_or_null("HUD")
	if hud:
		hud.show_echo(line, "压雪轮")
