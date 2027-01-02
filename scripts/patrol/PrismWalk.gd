extends Node2D

# Refractions of the three windows land at different heights. A single
# light always forms the lowest step, even if the crane was lit first.
const Hall := preload("res://scripts/patrol/AbbeyGlass.gd")
const Trestle := preload("res://scripts/effects/GlassTrestle.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Floor := preload("res://scripts/patrol/SilkFloor.gd")
const CUE := ["跳上彩光", "向左折回", "向右上桥"]
const RETURN := "向左借光"
const BASE := -1
const LOW := 0
const HIGH := 1
const CREST := 2
const NONE := -2
var _rider: CharacterBody2D
var _bed: PackedVector2Array
var _rails: Array[PackedVector2Array] = []
var _steps: Array[CollisionShape2D] = []
var _beams: Array[Trestle] = []
var _viaduct: PackedVector2Array
var _order: Array[int] = []
var _foot := Vector2.INF
var _level := NONE
var _reach := NONE
var _wave := 0.0
var _draft := false
var _charge := 0.0


static func lay(room: Dictionary) -> void:
	if room.id != "kite_run":
		return
	var gap: PackedVector2Array = room.sections[1].bridge
	var stairs := [
		[Vector2(5170,1152),Vector2(6210,1178)],
		[Vector2(5090,1026),Vector2(5835,1039)],
		[gap[2],gap[3]],
	]
	room.ribbons = []
	for i in 3:
		room.ribbons.append({"surface":PackedVector2Array(stairs[i]), "group":Hall.LIT,"required":i+1})
	room.vistas.append(gap[2].lerp(gap[3],0.5) + Vector2.UP * 74)


static func dress(wing) -> void:
	if wing.route.id != "kite_run":
		return
	var walk := new()
	walk.name = "PrismWalk"
	walk._rider = wing.rider
	walk._bed = wing.ground
	walk._viaduct = wing.route.sections[1].bridge
	walk.z_index = -2
	walk.process_physics_priority = wing.rider.process_physics_priority + 3
	wing.add_child(walk)
	walk._steps = Floor.mount(walk, wing.route.ribbons)
	for i in 3:
		var rail: PackedVector2Array = wing.route.ribbons[i].surface
		walk._rails.append(rail)
		var beam := Trestle.new()
		walk.add_child(beam)
		beam.build(rail, [0.77, 0.5, 0.5][i])
		walk._beams.append(beam)
	walk._refresh()
	GameManager.story_flag_changed.connect(walk._window)


func _window(key: String, _value: bool) -> void:
	if key in Hall.LIT:
		_refresh()


func _refresh() -> void:
	_order.clear()
	for i in 3:
		if GameManager.has_story_flag(Hall.LIT[i]):
			_order.append(i)
	for i in 3:
		var solid := i < _order.size()
		_steps[i].disabled = not solid
		_beams[i].visible = solid
		if solid:
			_beams[i].tint(_order[i])
	_level = NONE
	_reach = NONE
	Floor.support(get_parent(), _steps)
	queue_redraw()


func survey_crossing(paper, id: String) -> void:
	for step in _steps:
		paper.add_ice(id, step)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var moving: bool = _rider.can_link_trail_action(_foot, foot)
	var last := _foot
	_foot = foot
	if not moving or foot.x < 3440 or foot.x > 7720:
		_reach = NONE
		_level = NONE
		_draft = false
		_charge = 0.0
		return
	_wave = fposmod(_wave + dt, TAU * 4)
	_charge = maxf(0, _charge - dt)
	if _rider.is_on_floor():
		_level = Floor.which(_steps, to_global(foot))
		if _level == _reach and _level >= LOW and absf(Input.get_axis("move_left","move_right")) < 0.18:
			_rider.velocity.x = clampf(_rider.velocity.x, -96, 96)
		# Keep the fall through the original broken viaduct forgiving
		# even without any window lit. The sheltered road stays on snow.
		_draft = foot.y < 1068 and foot.x >= 4540 and foot.x < 6930 \
				and Land.foot(_bed, foot.x).y - foot.y > 30
		if _level == CREST and _reach == CREST:
			_rider.warm_runners()
			SoundManager.play_home_bell(true)
			_charge = 1.0
		_reach = NONE
		var next := _follow(foot)
		if next != NONE:
			get_parent().world.lesson.suggest(self, "jump", _cue(next, foot))
	else:
		if _rider.snow_takeoff and not _rider._is_attacking:
			_leap(last)
		_level = NONE
		if _draft:
			_rider.ease_descent(446.0)
	for i in _order.size():
		_beams[i].stroke(dt, to_global(foot) if _level == i else Vector2.INF, _charge)
	queue_redraw()


func _cue(next: int, at: Vector2) -> String:
	return RETURN if next == LOW and at.x > 5750 else CUE[next]


func _follow(at: Vector2) -> int:
	if _level == BASE and not _steps[LOW].disabled and at.x >= 5040 and at.x <= 6510 \
			and absf(Land.foot(_bed, at.x).y - at.y) < 10:
		# From the far bank, send the light back under the arch only
		# when the skier chooses to turn. Never take over a downhill jump.
		if at.x <= 5750 or Input.get_axis("move_left","move_right") < -0.2:
			return LOW
	if _level == LOW and not _steps[HIGH].disabled and at.x >= 5380:
		return HIGH
	if _level == HIGH and not _steps[CREST].disabled and at.x <= 5660:
		return CREST
	return NONE


func _leap(last: Vector2) -> void:
	# Read the grounded ski. At full speed the first airborne sample
	# can already be twelve pixels above a descending face.
	var next := _follow(last)
	var steer := Input.get_axis("move_left", "move_right")
	var way := -1 if next == HIGH or (next == LOW and last.x > 5750) else 1
	if next == NONE or (next != LOW and way * steer < 0.2) or way * steer < -0.16:
		return
	var goal := _rails[CREST][0].lerp(_rails[CREST][1], 0.5)
	var margin := 38.0
	if next == LOW:
		goal = Land.foot(_rails[LOW], clampf(_foot.x + way * 393, 5640, 5960))
		margin = 75.0
	elif next == HIGH:
		goal = Land.foot(_rails[HIGH], clampf(_foot.x - 325, 5210, 5470))
		margin = 55.0
	var gravity: float = _rider.gravity
	var lift := sqrt(2.0 * gravity * maxf(58, _foot.y - goal.y + margin))
	var time := (lift + sqrt(2.0 * gravity * margin)) / gravity
	var run := clampf(way * (goal.x - _foot.x) / time, 211.0, 670.0)
	_rider.launch_from_sling(Vector2(way * run, -lift))
	_rider.trail_imprint.take_wind(_rider)
	_draft = true
	_reach = next
	get_parent().world.lesson.learned(_cue(next, last))
	SoundManager.play_clasp()


func _draw() -> void:
	for i in _order.size():
		if i < CREST:
			_hang(i)
	if not _steps[CREST].disabled:
		return
	var center := _rails[CREST][0].lerp(_rails[CREST][1],0.5)
	for j in 24:
		var t := fposmod(_wave * 0.63 + j * 0.13, 1)
		var point := center + Vector2(156 * sin(j * 2.97 + t), 295 - 326 * t)
		draw_line(point, point + Vector2(sin(t * 7) * 3, -17), Color(0.77,0.95,1,0.43 * sin(PI*t)), 2.1, true)


func _hang(i: int) -> void:
	var rail := _rails[i]
	for side in 2:
		var toe := rail[side].move_toward(rail[1-side], 10)
		toe.y += 16
		var anchor := Land.foot(_viaduct, toe.x)
		if anchor.x > _viaduct[2].x and anchor.x < _viaduct[3].x and _steps[CREST].disabled:
			anchor = _viaduct[2].lerp(_viaduct[1],0.06)
		if i == LOW and side == 0 and not _steps[HIGH].disabled:
			anchor = Land.foot(_rails[HIGH], toe.x)
		anchor.y += 18
		draw_line(anchor, toe, Color("#392e39"), 4.7, true)
		draw_line(anchor, toe, Color("#ca9f62"), 1.65, true)
		for p in [anchor, toe]:
			draw_circle(p, 7, Color("#422930"), true, -1, true)
			draw_circle(p, 4.5, Color("#ffcf76"), true, -1, true)
