extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Blade := preload("res://scripts/systems/ChoirBrass.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const TOWER := "tower_sail_released"
const FRAY := "fray_sail_released"
const REEL := "storm_kite_returned"

# There are two moorings. The loose sail above the weft also fills the
# neighbouring hall. Completing the original weaving job works in either
# order and takes the return route back to the wind tower.
const STATIONS := {
	"weather_tower": [5080, 1, TOWER],
	"fray_cliff": [19120, 1, FRAY],
	"knot_row": [8170, 1, FRAY],
	"storm_walk": [18730, -1, TOWER],
}

var _rider: CharacterBody2D
var _ground: PackedVector2Array
var _wheel: Sprite2D
var _stake: Sprite2D
var _knot: Vector2
var _way: int
var _key: String
var _flag: String
var _open := false
var _clock := 0.0
var _shown := false
var _balcony: PackedVector2Array
var _kite: Sprite2D
var _post := Vector2.ZERO


static func lay(room: Dictionary) -> void:
	if not STATIONS.has(room.id) or room.has("wind_run"):
		return
	var runs: Array[PackedVector2Array] = []
	match room.id:
		"weather_tower":
			# Take off uphill, make a second push from the first flat
			# shoulder, and come down above the second beacon.
			runs.append(Land.shelf_at(room, Span.MASONRY, [
				5260,675, 5590,629, 5940,570, 6160,569]))
			runs.append(Land.shelf_at(room, Span.LATTICE, [
				6360,554, 6620,552, 6960,613, 7300,741]))
		"fray_cliff":
			# The raised tongue spans the first patch of powder. Jump off
			# the last joint over the second or let it break the fall.
			runs.append(Land.shelf_at(room, Span.LATTICE, [
				19280,711, 19600,685, 20100,682, 20400,699, 20850,774, 21010,792]))
			runs.append(Land.shelf_at(room, Span.MASONRY, [
				21260,847, 21540,872, 21930,881, 22160,852]))
		"knot_row":
			# A low catcher under the loom keeps a missed jump above the
			# bottom of the valley without covering the two ground lamps.
			runs.append(Land.shelf_at(room, Span.TIMBER, [
				8680,832, 8960,867, 9260,852, 9510,791, 9900,739, 10160,751, 10440,830]))
			runs.append(Land.shelf_at(room, Span.LATTICE, [
				8410,651, 8630,625, 9080,615, 9390,615]))
		"storm_walk":
			# The westbound leap clears the patrol. Tack on the descent
			# to come back east onto the little balcony above the wheel.
			runs.append(Land.shelf_at(room, Span.MASONRY, [
				15930,818, 16310,778, 16850,805, 17420,857, 17940,862, 18320,852]))
			runs.append(Land.shelf_at(room, Span.LATTICE, [
				18455,803, 18780,774, 19110,703, 19440,736]))
	room.wind_run = runs
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	for bed in runs:
		views.append(bed[bed.size() / 2] + Vector2.UP * 34)
	room.vistas = views


static func dress(wing) -> void:
	if not wing.route.has("wind_run"):
		return
	var rig := new()
	rig._key = wing.route.id
	var spec: Array = STATIONS[rig._key]
	rig._way = spec[1]
	rig._flag = spec[2]
	rig._rider = wing.rider
	rig._ground = wing.ground
	rig.position = Land.foot(wing.ground, spec[0])
	rig.process_physics_priority = wing.rider.process_physics_priority + 1
	rig.z_index = -2
	wing.add_child(rig)


func _ready() -> void:
	var frame := Goods.at(self, Goods.SAIL, Vector2.DOWN * 5, 97 if _key == "storm_walk" else 119)
	_wheel = frame.get_node("Rotor")
	var foot := Land.foot(_ground, position.x - _way * 98) - position
	_stake = Goods.at(self, Goods.REEL, foot + Vector2.DOWN * 4, 54, 1)
	_knot = foot + Vector2.UP * 42
	if _key == "storm_walk":
		_balcony = get_parent().route.wind_run[1]
		_post = Land.foot(_balcony, 19000) - position
		Goods.at(self, Goods.SPOOL, _post, 48)
		_kite = Goods.at(self, Goods.FLIER, _post + Vector2.UP * 24, 74)
	elif _key == "weather_tower" and GameManager.has_story_flag(REEL):
		Goods.at(self, Goods.FLIER, Vector2(35, -126), 68)
	GameManager.story_flag_changed.connect(_refresh)
	_refresh()


func _refresh(_changed := "", _value := false) -> void:
	_open = GameManager.has_story_flag(_flag) or GameManager.has_story_flag(Gifts.WARP)
	_stake.visible = not _open
	_wheel.modulate = Color.WHITE if _open else Color("#ada5ac")
	queue_redraw()


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider) or _rider._is_dead or _rider.is_traversing_depth() \
			or _rider.aboard_balloon or SceneManager.is_world_input_blocked() \
			or _rider._hurt_control_timer > 0 or _rider._stagger_timer > 0:
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	if absf(foot.x) > 1180:
		return
	_clock += dt
	if _kite:
		_tether(foot)
	queue_redraw()
	if not _open:
		if Blade.cut_reaches(_rider, to_global(_knot), Vector2(15, 22)):
			GameManager.set_story_flag(_flag)
			SoundManager.play_clasp()
			SaveSystem.save()
		elif not _shown and absf(foot.x) < 575 and absf(foot.y) < 160:
			_shown = true
			var hud: Node = get_parent().world.get_node_or_null("HUD")
			if hud:
				hud.show_echo("挥剑斩开红绳，在风轮旁起跳。")
		return
	_wheel.rotation += _way * 2.1 * dt
	# Only lift a fresh, directed push on the snow below. Never pull a
	# passing skier, a brake jump, or a jump off the return balcony.
	var launch: Vector2 = _rider._wind_foot
	if not launch.is_finite() or _rider.is_on_floor() or _rider._double_jump_used \
			or _rider.velocity.y > _rider.jump_force or _way * _rider.velocity.x < 0 \
			or Input.get_axis("move_left", "move_right") * _way <= 0:
		return
	var bed := to_local(launch) + position
	if absf(bed.x - position.x) > 155 or absf(bed.y - Land.foot(_ground, bed.x).y) > 6:
		return
	_rider._wind_foot = Vector2.INF
	_rider.velocity.x = _way * maxf(394, absf(_rider.velocity.x))
	_rider.velocity.y = _rider.jump_force * 1.32
	_wheel.rotation += _way * 0.6
	_rider.trail_imprint.take_wind(_rider)


# Any real approach to the balcony counts, including a double jump.
# The spool pays once. On a later visit the kite is already in the air.
func _tether(foot: Vector2) -> void:
	if GameManager.has_story_flag(REEL):
		_kite.position = _post + Vector2(75 + 19 * sin(_clock), -137 + 9 * cos(_clock * 2))
		_kite.rotation = -0.3 + 0.12 * sin(_clock * 2.5)
	elif _rider.is_on_floor() and absf(foot.x - _post.x) < 62 \
			and absf(foot.y + position.y - Land.foot(_balcony, foot.x + position.x).y) < 9:
		GameManager.set_story_flag(REEL)
		GameManager.award_keeper_gold(15, get_parent(), to_global(_post + Vector2.UP * 44))
		SoundManager.play_home_bell(true)
		SaveSystem.save()


func _draw() -> void:
	if _kite and GameManager.has_story_flag(REEL):
		var start := _post + Vector2.UP * 33
		var end := _kite.position + Vector2.UP * 23
		draw_polyline(PackedVector2Array([start, start.lerp(end, 0.5) + Vector2(10, 9), end]),
				Color("#fed694"), 1.6, true)
	if not _open:
		var rope := PackedVector2Array([Vector2(0, -89), _knot + Vector2(_way * 42, -6), _knot])
		draw_polyline(rope, Color("#593444"), 5, true)
		draw_polyline(rope, Color("#fb8352"), 2.8, true)
		draw_circle(_knot, 12 + 2 * sin(4 * _clock), Color("#ffd1696b"))
		draw_circle(_knot, 7, Color("#da3d27"))
		draw_arc(_knot, 7, 0, TAU, 16, Color("#ffde8a"), 2.0, true)
		return
	for i in 12:
		var t := fmod(_clock * 0.78 + 0.23 * i, 1.0)
		var at := Vector2(_way * (t * 120 - 68 + 41 * sin(i * 4.0 + t * 5)), -23 - t * 168)
		var tail := Vector2(_way * (-6 - 8 * cos(i * 4.0 + t * 5)), 18)
		draw_line(at + tail, at, Color(0.79, 0.95, 1.0, 0.68 * sin(t * PI)), 2.0, true)
