extends Node2D

# A rescue launch races on the ice beside the trail. The skier never
# leaves their own collision body. Reef at the blue lanterns with a tap
# of the brake, then let the canvas fill and jump through the rings.
const Land := preload("res://scripts/patrol/Relief.gd")
const Blade := preload("res://scripts/systems/ChoirBrass.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Cutter := preload("res://scripts/effects/IceCutter.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const RESCUE := "iceboat_rescue"
const TOW := "iceboat_haul_line"
const HITCH := preload("res://scripts/patrol/SkiffHitch.gd")
# Positive marks hang over the run. Negative marks skim the ice.
const COURSES := {
	"silt_mouth": [[22538, 24118, -23058, 23508]],
	"skiff_hold": [
		[1025, 4570, -1880, 2890, -3990],
		[15920, 10050, 14750, -14080, 13170, -11840, 10920],
	],
	"boot_point": [[14970, 18400, 15920, 17270, -17960]],
	"ice_pilot": [[12960, 15310, -13550, -14360, 15045]],
	"wane_dock": [[18600, 22650, 19410, -20100, 21560, 22405]],
}

var _rider: CharacterBody2D
var _bed: PackedVector2Array
var _ship := Cutter.new()
var _marks := PackedVector2Array()
var _lamps: Array[bool] = []
var _state := PackedInt32Array()
var _knot: Vector2
var _end: float
var _way: int
var _returning := false
var _moon := false
var _sailing := false
var _rest := 0.0
var _trim := 0.0
var _rings := 0
var _at := Vector2.INF
var _x := 0.0
var _clock := 0.0
var _wait := 0.0
var _courier := false
var _tied := false
var _casting := false
var _adrift := 0.0


static func lay(room: Dictionary) -> void:
	if not COURSES.has(room.id) or room.has("skiff"):
		return
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	for course: Array in COURSES[room.id]:
		var way := signi(course[1] - course[0])
		var count := ceili(absf(course[1] - course[0]) / 630.0)
		for i in count + 1:
			var x := lerpf(course[0], course[1], float(i) / count) + 205 * way
			views.append(Land.foot(room.ground, x) + Vector2.UP * 304)
	room.vistas = views
	room.skiff = true


static func dress(wing) -> void:
	var key: String = wing.route.id
	if not COURSES.has(key):
		return
	if key == "silt_mouth" and not GameManager.has_story_flag("rime_balanced"):
		return
	if key == "wane_dock" and not (GameManager.has_story_flag(RESCUE) or GameManager.has_story_flag("blue_harbour")):
		return
	for course: Array in COURSES[key]:
		var race := new()
		race._bed = wing.ground
		race._rider = wing.rider
		race._moon = key == "wane_dock"
		race._courier = key == "silt_mouth"
		race._way = signi(course[1] - course[0])
		race._returning = race._way < 0
		race.name = "SkiffHome" if race._returning else "SkiffRun"
		race.z_index = -1
		race.process_physics_priority = wing.rider.process_physics_priority + 2
		wing.add_child(race)
		race._moor(course)
		HITCH.fit(race)


func _moor(course: Array) -> void:
	_ship.z_index = -1
	add_child(_ship)
	_knot = Land.foot(_bed, course[0]) + Vector2.UP * 33
	_end = course[1]
	_x = course[0] + 205 * _way
	for i in range(2, course.size()):
		_marks.append(Land.foot(_bed, absf(course[i])))
		_lamps.append(course[i] < 0)
		_state.append(0)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var shift := _at.distance_squared_to(foot) > 150 * 150
	var linked: bool = _rider.can_link_trail_action(_at, foot)
	_at = foot
	var along := (foot.x - _knot.x) * _way
	visible = along > -1500 and (foot.x - _end) * _way < 1450 and absf(foot.y - _knot.y) < 1000
	var steer := Input.get_axis("move_left", "move_right") * _way
	var active: bool = visible and not shift and linked
	if _tied and (not active or steer < -0.08 or absf(along) > 158 or not _rider.is_on_floor()):
		_tied = false
	if _sailing and (not active or steer < -0.08 or along < -140):
		_cast_off()
	if not visible:
		if _casting:
			_reset_launch()
		_wait = 0
		return
	_clock = fposmod(_clock + dt, 120.0)
	if _sailing:
		_ski(foot, steer, dt)
	elif _casting:
		if shift:
			_reset_launch()
		else:
			_leave(dt)
	elif active:
		_board(foot, steer, dt)
	else:
		_wait = 0
	if not _casting:
		_ship.modulate.a = move_toward(_ship.modulate.a, 1.0, dt * 4.0)
	var trim := 0.17 if _trim > 0 else 1.0
	var height := trim if _sailing else (0.73 if _ready_to_go() else 0.44)
	var speed := absf(_rider.velocity.x) if _sailing else _adrift * 470
	_ship.set_sail(_bed, _x, _way, dt, height, speed, _rings, _moon)
	queue_redraw()


func _ready_to_go() -> bool:
	return not _returning or GameManager.has_story_flag("lost_buoy")


func _board(foot: Vector2, steer: float, dt: float) -> void:
	var gap := foot - _knot
	if absf(gap.x) > 330 or absf(gap.y - 33) > 116:
		_wait = 0
		return
	var close := absf(gap.x) < 95 and _rider.is_on_floor()
	_wait = _wait + dt if close and Input.is_action_pressed("brake") and steer > 0.1 else 0.0
	if not _ready_to_go() or steer < -0.08:
		return
	if not (_tied and steer > 0.1) and _wait < 0.21 and not Blade.cut_reaches(_rider, to_global(_knot), Vector2(30,26)):
		return
	_wait = 0
	_tied = false
	_sailing = true
	_trim = 0
	_rest = 0
	_state.fill(0)
	_rings = 0
	SoundManager.play_clasp()


func _ski(foot: Vector2, steer: float, dt: float) -> void:
	# This is a halyard, even where the boot edges have no grip yet.
	var brake := Input.is_action_pressed("brake")
	_trim = 0.73 if brake else maxf(0, _trim - dt)
	_rest = _rest + dt if steer <= 0.08 or brake else 0.0
	if _rest > 1.1:
		_cast_off()
		return
	_x = move_toward(_x, foot.x + _way * 205, 860 * dt)
	# Let the real brake, reverse and jump win. The line never pushes
	# the rider past a missed landing or into an unattended climb.
	if steer > 0.08 and not brake:
		var speed := 555.0 if _trim <= 0 else 403.0
		var forward := _rider.velocity.x * _way
		if forward >= -12 and forward < speed:
			_rider.velocity.x = _way * move_toward(forward, speed, dt * 1170)
		if not _rider.is_on_floor():
			_rider.ease_descent(512.0)
	_signals(foot)
	if _courier:
		for i in _marks.size():
			if _state[i] == 0 and _marks[i].x - foot.x < 494:
				get_parent().world.lesson.suggest(self, "brake" if _lamps[i] else "jump", "蓝灯点刹" if _lamps[i] else "跃起捞圈")
				break
	if (foot.x - _end) * _way >= 0:
		if _state.count(1) == _state.size():
			_rescue()
		_cast_off()


func _signals(foot: Vector2) -> void:
	for i in _marks.size():
		if _state[i] != 0:
			continue
		var gap := foot - _marks[i]
		if gap.x * _way > 139:
			_state[i] = -1
			continue
		if absf(gap.x) > 135:
			continue
		if _lamps[i]:
			if absf(gap.y) > 74 or (_trim <= 0 and not Gifts.active(Gifts.FLOAT_RING)):
				continue
		else:
			# A completed mailbag gives the rescue party a longer strap.
			var wide := GameManager.has_story_flag("rail_letter") or (_courier and GameManager.has_story_flag("post_ice_reply"))
			var reach := 113.0 if wide else 84.0
			if _rider.is_on_floor() or (gap + Vector2.DOWN * 105).length() > reach:
				continue
			_rings += 1
		_state[i] = 1
		SoundManager.play_pipe(0 if _lamps[i] else 1)


func _rescue() -> void:
	_rider.warm_runners()
	SoundManager.play_narrative_chime()
	if _courier:
		if not GameManager.has_story_flag(TOW):
			GameManager.set_story_flag(TOW)
			SaveSystem.save_trail_mark(TOW)
			var bell: Node = get_parent().world.get_node_or_null("HUD")
			if bell:
				bell.show_echo("运药斜井换上长索了。离绳环远一点也能跳上桥。", "还流槽")
		return
	if not _returning or GameManager.has_story_flag(RESCUE):
		return
	GameManager.set_story_flag(RESCUE)
	SaveSystem.save()
	var hud: Node = get_parent().world.get_node_or_null("HUD")
	if hud:
		hud.show_echo("船工在缺月渡也留了一条帆船。", "风帆库")


func _cast_off() -> void:
	_sailing = false
	_casting = true
	_adrift = 1.0
	_wait = 0


func _leave(dt: float) -> void:
	_adrift = maxf(0.0, _adrift - dt * 0.68)
	_x += _way * _adrift * 470.0 * dt
	_ship.modulate.a = smoothstep(0.0, 0.67, _adrift)
	if _adrift == 0:
		_reset_launch()


func _reset_launch() -> void:
	_ship.modulate.a = 0.0
	_x = _knot.x + _way * 205
	_state.fill(0)
	_rings = 0
	_adrift = 0.0
	_casting = false


func _draw() -> void:
	if _ready_to_go():
		for i in _marks.size():
			if absf(_marks[i].x - _at.x) < 1060:
				Cutter.signal_at(self, _marks[i], not _lamps[i], _clock, _state[i])
	if _casting or _ship.modulate.a < 0.3:
		return
	var ring := to_local(_rider.ski_binding()) if (_sailing or _tied) and is_instance_valid(_rider) else _knot
	var hook := _ship.transform * Cutter.HOOK
	var cord := PackedVector2Array()
	for i in 17:
		var t := i / 16.0
		cord.append(ring.lerp(hook, t) + Vector2.DOWN * t * (1 - t) * (31 if _sailing else 64))
	draw_polyline(cord, Color("412928"), 4.6, true)
	draw_polyline(cord, Color("ffbf5f"), 2.3, true)
	if _sailing or _tied:
		return
	var foot := _knot + Vector2.DOWN * 42
	draw_line(foot, _knot + Vector2.UP * 6, Color("824326"), 7, true)
	if _ready_to_go():
		Wash.glow(self, _knot, Vector2(73, 89), Color(1,0.65,0.27,0.64))
		draw_texture_rect_region(Cutter.PLATE, Rect2(_knot - Vector2.ONE * 17, Vector2.ONE * 34), Cutter.RING)
