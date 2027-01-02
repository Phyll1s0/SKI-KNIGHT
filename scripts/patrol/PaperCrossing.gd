extends Node2D

# A paper bird hangs from a pull under the second arch. Cutting it lets
# the flock unfold beyond both lips. The little wind sash from the photo
# climb ties their backs to the stone, turning the jumps into a ski run.
const Land := preload("res://scripts/patrol/Relief.gd")
const Blade := preload("res://scripts/systems/ChoirBrass.gd")
const Floor := preload("res://scripts/patrol/SilkFloor.gd")
const Flock := preload("res://scripts/effects/PaperFlock.gd")
const OPEN := "fold_paper_cranes"
const TIE := "afterlight_wind"
const CUT := "放纸鹤"
const FLY := "借风上桥"
const HOOK := 9360.0
const REACH := 236.0
const WINGS := [
	[Vector2(7440, 652), Vector2(8150, 701)],
	[Vector2(10595, 658), Vector2(11380, 605)],
	[Vector2(11540, 530), Vector2(12505, 578)],
]
var _rider: CharacterBody2D
var _tops: Array[CollisionShape2D] = []
var _flock := Flock.new()
var _last := Vector2.INF
var _home: Vector2
var _last_floor := false
var _beat := 0.0
var _kite := false
var _lip := 0
var _air := false
var _open := false
var _tied := false
var _dirty := false
var _unfold := 0.0


static func lay(room: Dictionary) -> void:
	if room.id != "fold_closet":
		return
	var roof: PackedVector2Array = room.sections[2].bridge
	var rows := []
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	for pair in WINGS:
		rows.append({"surface":PackedVector2Array(pair), "key":OPEN})
		views.append(pair[0].lerp(pair[1], 0.5))
	for pair in [[WINGS[0][1], roof[0]], [roof[-1], WINGS[1][0]], [WINGS[1][1], WINGS[2][0]]]:
		rows.append({"surface":PackedVector2Array(pair), "key":OPEN, "tie":TIE})
	room.ribbons = rows
	room.vistas = views


static func dress(wing) -> void:
	if wing.route.id != "fold_closet":
		return
	var nest := new()
	nest.name = "PaperCrossing"
	nest._rider = wing.rider
	nest.process_physics_priority = wing.rider.process_physics_priority + 3
	nest.z_index = -2
	wing.add_child(nest)
	nest._mount(wing)


func _mount(wing) -> void:
	var data: Array = wing.route.ribbons
	_home = Land.foot(wing.ground, HOOK)
	_tops = Floor.mount(self, data)
	_open = not _tops[0].disabled
	_tied = not _tops[-1].disabled
	_unfold = 1.0 if _open else 0.0
	add_child(_flock)
	_flock.hang(_home, Land.foot(wing.route.sections[2].bridge, HOOK), data)
	_flock.fly(0, _unfold, _tied, false)
	GameManager.story_flag_changed.connect(_turn)


func _turn(key: String, _value: bool) -> void:
	if key == OPEN or key.begins_with(TIE):
		_dirty = true


func _refresh() -> void:
	_dirty = false
	var data: Array = get_parent().route.ribbons
	_open = Floor.taut(data[0])
	_tied = Floor.taut(data[-1])
	if not _open:
		_unfold = 0.0
	for i in _tops.size():
		_tops[i].disabled = not Floor.taut(data[i]) or _unfold < 1.0
	Floor.support(get_parent(), _tops)


func survey_crossing(paper, id: String) -> void:
	for top in _tops:
		paper.add_ice(id, top)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	if _dirty:
		_refresh()
	if _open and _unfold < 1.0:
		_unfold = minf(1.0, _unfold + dt * 1.5)
		if _unfold == 1:
			_refresh()
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	visible = foot.x > 5550 and foot.x < 14100
	if not visible or not _rider.can_link_trail_action(_last, foot):
		_beat = 0
		_air = false
		_last_floor = false
		_kite = false
		_lip = 0
	else:
		_move(foot, dt)
	_last = foot
	if visible:
		_flock.fly(dt, _unfold, _tied, _air)


func _move(foot: Vector2, dt: float) -> void:
	var wing = get_parent()
	var lesson = wing.world.lesson
	var floor_now := _rider.is_on_floor()
	var dx := foot.x - HOOK
	var under := floor_now and absf(dx) <= REACH \
			and absf(foot.y - Land.foot(wing.ground, foot.x).y) < 10
	if not _open and absf(dx) < 360:
		var point := to_global(_home + Vector2.UP * 42)
		if Blade.cut_reaches(_rider, point, Vector2(46, 28)):
			GameManager.set_story_flag(OPEN)
			_refresh()
			SaveSystem.save_trail_mark(OPEN)
			lesson.learned(CUT)
			SoundManager.play_clasp()
		elif floor_now and foot.y > _home.y - 82 and dx * _rider._facing < 0:
			lesson.suggest(self, "attack", CUT)
	if floor_now:
		_beat = 0.0
		_air = false
		_last_floor = under
		var perch := Floor.which(_tops, to_global(foot))
		var bridge := _on_bridge(foot)
		_kite = perch >= 0 or bridge
		_lip = 0
		if _kite and _open and not _tied:
			var rail: PackedVector2Array = wing.route.sections[2].bridge if bridge else wing.route.ribbons[perch].surface
			if foot.x <= rail[0].x + REACH and perch != 0:
				_lip = -1
			elif foot.x >= rail[-1].x - REACH and perch != 2:
				_lip = 1
		if _open and under:
			lesson.suggest(self, "jump", FLY)
		return
	if _rider.snow_takeoff and _last_floor:
		_beat = 0.14
	elif _rider.snow_takeoff and _lip and Input.get_axis("move_left", "move_right") * _lip > 0.1:
		# The unfolded tip catches a running jump. The short tap still
		# has to be aimed across the gap, even with the wind at our back.
		var pace := clampf(_rider.velocity.x * _lip, 433, 542)
		_rider.launch_from_sling(Vector2(pace * _lip, -621))
	_lip = 0
	_last_floor = false
	if _beat > 0:
		_beat -= dt
		if _open and _rider.velocity.y < 0:
			_air = true
			_beat = 0.0
			var arch: PackedVector2Array = wing.route.sections[2].bridge
			var lift := maxf(96, foot.y - Land.foot(arch, foot.x).y + 78)
			_rider.launch_from_sling(Vector2(_rider.velocity.x, -sqrt(2.0 * _rider.gravity * lift)))
			lesson.learned(FLY)
			SoundManager.play_pipe(3)
	if _air and _rider.velocity.y < 75:
		# A late takeoff in the westbound trough can otherwise sail past
		# the far edge. Steering resumes as the wings start to descend.
		_rider.velocity.x = clampf(_rider.velocity.x, -338, 338)
	if _air or _kite:
		_rider.ease_descent(578)


func _on_bridge(foot: Vector2) -> bool:
	var roof: PackedVector2Array = get_parent().route.sections[2].bridge
	# At speed the centre of the boots can already be beyond the
	# edge while the back of the capsule is still on it.
	var seat := clampf(foot.x, roof[0].x, roof[-1].x)
	return absf(foot.x - seat) <= 11 and absf(foot.y - Land.foot(roof, seat).y) < 12
