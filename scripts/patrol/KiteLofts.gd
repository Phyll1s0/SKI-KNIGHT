extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Spans := preload("res://scripts/systems/TrailUnderpass.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Wake := preload("res://scripts/patrol/TrailWake.gd")
const Art := preload("res://scripts/patrol/SpurLandmark.gd")

# Leave both spring approaches and the entire broken arch open. The reel is
# on the inside edge of each loft, looking back across the gap.
const LOFTS := {
	"sky_stair": [
		[Vector2(5010, 304), Vector2(5220, 283), Vector2(5400, 271), Vector2(5550, 282)],
	],
	"paper_wing": [
		[Vector2(4880, 454), Vector2(5120, 415), Vector2(5340, 417), Vector2(5590, 441)],
		[Vector2(6460, 444), Vector2(6690, 429), Vector2(6910, 442), Vector2(7150, 485)],
	],
}

var _rider: CharacterBody2D
var _lips: Array[Wake] = []
var _lofts: Array[PackedVector2Array] = []
var _reels := PackedVector2Array()
var _kite: Sprite2D
var _rest: Vector2
var _spring := 0.0
var _flying := false
var _takeoff_side := 0.0
var _clock := 0.0


static func lay(room: Dictionary) -> void:
	if not LOFTS.has(room.id):
		return
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	for points in LOFTS[room.id]:
		var bed := PackedVector2Array(points)
		room.decks.append({"surface": bed, "tile": Spans.MASONRY, "fold": true})
		views.append(bed[1])
	room.vistas = views


static func weave(book) -> void:
	var pass_run: Dictionary = book.routes.paper_wing
	var stair: Dictionary = book.routes.sky_stair
	book.instrument_pass(pass_run, Land.foot(PackedVector2Array(LOFTS.paper_wing[1]), 6850),
			stair, Land.foot(PackedVector2Array(LOFTS.sky_stair[0]), 5160), "kite_span", Art.KITE)


static func dress(wing) -> void:
	if not LOFTS.has(wing.route.id):
		return
	var rig := new()
	rig.name = "KiteLofts"
	rig._rider = wing.rider
	rig.process_physics_priority = wing.rider.process_physics_priority + 2
	rig.z_index = -2
	var arch: PackedVector2Array = wing.route.sections[1].bridge
	rig._rest = (arch[2] + arch[3]) * 0.5 + Vector2.UP * 175
	for action in wing.activities:
		if action.kind == "spring" and absf(action.pos.x - rig._rest.x) < 300:
			rig._lips.append(action.obj)
	for points in LOFTS[wing.route.id]:
		var bed := PackedVector2Array(points)
		rig._lofts.append(bed)
		var west := bed[0].x < rig._rest.x
		var x := bed[-1].x - 67 if west else bed[0].x + 67
		var reel := Art.plant(rig, bed, x, Art.DRUM)
		rig._reels.append(reel.position + Vector2.UP * 39)
	rig._kite = Goods.at(rig, Goods.FLIER, rig._rest, 105)
	rig._kite.offset = Vector2(15, 44)
	wing.add_child(rig)


func _on_loft(foot: Vector2) -> bool:
	for bed in _lofts:
		if foot.x < bed[0].x - 8 or foot.x > bed[-1].x + 8:
			continue
		if absf(Land.foot(bed, foot.x).y - foot.y) < 4:
			return true
	return false


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	if absf(foot.x - _rest.x) > 2300 or absf(foot.y - _rest.y) > 780:
		_flying = false
		_takeoff_side = 0
		_spring = 0.0
		return
	var axis := Input.get_axis("move_left", "move_right")
	var held := Input.is_action_pressed("jump")
	if _rider._is_dead or _rider.is_traversing_depth() or _rider._hurt_control_timer > 0 or _rider._stagger_timer > 0:
		_spring = 0.0
		_flying = false
		_takeoff_side = 0
	elif _rider.is_on_floor():
		_spring = 0.0
		_flying = _on_loft(foot)
		var bank := signf(foot.x - _rest.x) if _flying else 0.0
		if _lofts.size() == 2 and _takeoff_side * bank < 0 and not GameManager.has_story_flag("kite_span"):
			GameManager.set_story_flag("kite_span")
			SaveSystem.save()
			SoundManager.play_pipe(2)
		_takeoff_side = bank
	elif _flying:
		_glide(foot, axis, held, dt)
	elif not held or _rider._brake_held or _rider._double_jump_used:
		_spring = 0.0
	else:
		# Read the actual wind lip after its support and roof tests. A jump
		# from the valley, even directly under the kite, cannot arm a turn.
		for lip in _lips:
			if lip._caught and (lip.way > 0 or _lofts.size() == 2):
				_spring = lip.way
		if axis * _spring < -0.5 and absf(foot.x - _rest.x) < 162 and absf(foot.y - _rest.y) < 64:
			_tack(foot)
	_trim(foot, dt)


func _tack(foot: Vector2) -> void:
	var bed := _lofts[0 if _spring > 0 else 1]
	var target := Land.foot(bed, (bed[0].x + bed[-1].x) * 0.5)
	# A short pull leaves room to brake even on the narrow west step.
	var pull := clampf(absf(foot.x - target.x) * 0.71, 360, 530)
	var lift := sqrt(2.0 * _rider.gravity * (foot.y - target.y + 54.0))
	_rider.velocity = Vector2(-_spring * minf(pull, _rider.trail_speed()), -lift)
	_flying = true


func _glide(foot: Vector2, axis: float, held: bool, dt: float) -> void:
	var towing: bool = held and not _rider._brake_held and axis * _rider.velocity.x > 0
	if towing and _spring == 0:
		var speed := minf(540, _rider.trail_speed())
		if absf(_rider.velocity.x) < speed:
			_rider.velocity.x = move_toward(_rider.velocity.x, signf(axis) * speed, 1100 * dt)
	# At the single reel, the returning eastbound line runs down to the
	# old arch. Only the paired reels carry a level flight both ways.
	var across := _lofts.size() == 2 or axis < 0
	var limit := 68.0 if towing and across and absf(foot.x - _rest.x) < 675 else 430.0
	if _rider.velocity.y > limit:
		_rider.velocity.y = limit
		# Landing damage measures distance, not speed. Only the descent
		# actually supported by the silk stops accumulating free fall.
		_rider._airborne_peak_y = maxf(_rider._airborne_peak_y,
				_rider.global_position.y - limit * limit / (2.0 * _rider.gravity))


func _trim(foot: Vector2, dt: float) -> void:
	_clock = fposmod(_clock + dt * 2.8, TAU)
	var sway := sin(_clock)
	var way := signf(_rider.velocity.x) if _flying else -_spring
	var goal := _rest + Vector2(sway * 16, cos(_clock * 2) * 8)
	if _flying:
		var high := 1.0 - smoothstep(110, 235, foot.y)
		goal = foot + Vector2(way * (47 + high * 78), -134 + high * 79 + sway * 6)
	_kite.position = _kite.position.lerp(goal, minf(1.0, dt * 13))
	_kite.rotation = 0.12 * sway + 0.39 * way
	_kite.flip_h = way > 0
	_kite.offset.x = -15 if _kite.flip_h else 15
	_kite.modulate = Color(1.35, 1.22, 1.04) if _flying or _spring != 0 else Color.WHITE
	queue_redraw()


func _draw() -> void:
	for reel in _reels:
		var cord := PackedVector2Array()
		var sag := 4.0 if _flying or _spring != 0 else 44.0
		for i in 9:
			var t := i / 8.0
			cord.append(reel.lerp(_kite.position, t) + Vector2.DOWN * (4 * t * (1 - t) * sag))
		draw_polyline(cord, Color("#99432f"), 1.7, true)
	if _flying and is_instance_valid(_rider):
		draw_line(_kite.position, to_local(_rider.global_position), Color("#ffda86"), 2.0, true)
