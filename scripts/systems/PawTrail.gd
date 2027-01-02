extends Node2D

# The old goggles remember how the keeper crossed these three places.
# A track can be followed at walking pace. Its leap is always a deliberate
# planted jump; racing through or travelling under it never moves a rider.
const Cat := preload("res://scripts/effects/StarLeopard.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
enum { ROOF, VIADUCT, GLACIER }
const RECORDS := ["lynx_rooftop", "lynx_catch", "lynx_escorted"]
const AMBER := Color("#ffbf4a")
const AZURE := Color("#8ffafa")

var _rider: CharacterBody2D
var _keeper := Cat.new()
var _place: int
var _road: Array[Dictionary] = []
var _marks: Array[Dictionary] = []
var _footsteps: Array[Vector2] = []
var _stride := 0.0
var _fade := 0.0
var _time := 0.0
var _run := 0
var _travel := 0.0
var _rest := 0.0
var _bank: Dictionary
var _pressure := 0.0
var _scent := -1
var _flurry := 0.0
var _air := 0.0
var _solid := false
var _hinted := false


static func first_snow(world: Node2D) -> void:
	var trail = _hang(world, world.get_node("Player"), ROOF)
	var yard: PackedVector2Array = world.get_node("GroundLeft/Shape").polygon.slice(0, -2)
	var roof: PackedVector2Array = world.get_node("Mountain")._roof_edge(true)
	var box = world.get_node("PlatformSecret")
	var lookout: PackedVector2Array = box.transform * box.profile
	trail._across(yard, 813, 1036)
	trail._leap(roof, 1215, 102)
	trail._across(roof, 1215, 1435)
	trail._leap(lookout, 1696, 78)
	trail._mark(roof, 1428, 75, lookout, 1681)


static func pass_snow(world: Node2D) -> void:
	var trail = _hang(world, world.get_node("Player"), VIADUCT)
	var shoulder := PackedVector2Array(world.strips[-1][2])
	var bridge := PackedVector2Array(world.strips[2][2])
	trail._across(shoulder, 2186, 2450)
	trail._leap(bridge, 2756, 67)
	trail._across(bridge, 2756, 3003)
	trail._mark(shoulder, 2445, 103, bridge, 2772)


static func basin(world: Node2D, rider: CharacterBody2D) -> void:
	var trail = _hang(world, rider, GLACIER)
	var west := PackedVector2Array(world.RIDGE_W)
	var middle := PackedVector2Array(world.RIDGE_M)
	var east := PackedVector2Array(world.RIDGE_E)
	trail._across(west, 4030, 4785)
	trail._leap(middle, 5264, 129)
	trail._across(middle, 5264, 6265)
	trail._leap(east, 6662, 131)
	trail._across(east, 6662, 6855)
	trail._mark(west, 4750, 134, middle, 5265)
	# The ice cat can pounce past 6100. Plant on the level runout,
	# clear of its return, with a little snow beyond the last print.
	trail._mark(middle, 6265, 77, east, 6680)


static func _hang(world: Node2D, rider: CharacterBody2D, place: int):
	var trail := new()
	trail.name = "PawTrail"
	trail._rider = rider
	trail._place = place
	trail.z_index = -1
	trail.process_physics_priority = rider.process_physics_priority + 1
	world.add_child(trail)
	trail.add_child(trail._keeper)
	trail.hide()
	return trail


func _across(rail: PackedVector2Array, start: float, stop: float) -> void:
	_road.append({"a":Land.foot(rail, start), "b":Land.foot(rail, stop), "rail":rail,
			"rise":0.0, "time":(stop - start) / 446.0})


func _leap(rail: PackedVector2Array, x: float, rise: float) -> void:
	var first: Vector2 = _road[-1].b
	var last := Land.foot(rail, x)
	var top := minf(first.y, last.y) - rise
	var duration := sqrt((first.y - top) / 736.0) + sqrt((last.y - top) / 736.0)
	_road.append({"a":first, "b":last, "rail":rail, "rise":184.0 * duration * duration, "time":duration})


func _mark(from: PackedVector2Array, at: float, radius: float, to: PackedVector2Array, x: float) -> void:
	_marks.append({"rail":from, "pin":Land.foot(from, at), "width":radius, "goal":Land.foot(to, x), "bank":to})


static func remembers() -> bool:
	return GameManager.has_story_flag(RECORDS[ROOF]) or GameManager.has_story_flag("hidden_cache_training_peak") \
			or GameManager.has_story_flag(StoryLogManager.LENS_FLAG)


# Offer the same tracks the skier can see through the goggles. Reading
# the map must not advance the animal, its pressure timer or a meeting.
func next_print(world_foot: Vector2) -> Dictionary:
	var foot := to_local(world_foot)
	if not _sees() or not _in_focus(foot): return {}
	var nearest := INF
	var mark := {}
	for step in _marks:
		var gap: Vector2 = step.pin - foot
		if absf(gap.x) > 896 or absf(gap.y) > 325 or gap.length() >= nearest: continue
		nearest = gap.length()
		var action := "在爪印上刹稳，再朝右长按跳跃。"
		if _place == ROOF:
			if foot.x < 1170 or foot.y > 628:
				action = "在石碑旁跳上屋顶，按住刹车停在爪印上，再向右长跳。"
			else:
				action += "落上木台，去找雪豹。"
		elif _place == VIADUCT:
			action += "跟着雪豹上断桥。"
		else:
			action += "沿冰脊追上雪豹，能恢复生命。"
		mark = {"at": to_global(step.pin), "tip":action}
	return mark


func _in_focus(foot: Vector2) -> bool:
	if foot.x < _road[0].a.x - 721 or foot.x > _road[-1].b.x + 613:
		return false
	match _place:
		ROOF:
			return _sees() and foot.y > 25 and foot.y < 781
		VIADUCT:
			return _sees() and remembers() and foot.y > 210 and foot.y < 931
		_:
			return GameManager.has_story_flag("boss1_defeated") and foot.y > 51 and foot.y < 574


func _sees() -> bool:
	return EquipmentManager.has_equipment(EquipmentManager.Slot.GOGGLES)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_take_trail_action()
	if live and _air > 0:
		_air = maxf(0.0, _air - dt)
		if _rider.is_on_floor():
			_air = 0
		else:
			_rider.ease_descent(496)
	elif not live:
		_air = 0
	if not _in_focus(foot) or not live:
		if visible:
			hide()
			_bank = {}
			_scent = -1
			_fade = 0.0
			_pressure = 0.0
			_footsteps.clear()
			_run = 0
			_travel = 0
			_rest = 0.0
		return
	_solid = _place == GLACIER
	show()
	_time += dt
	_flurry = maxf(0.0, _flurry - dt)
	_follow(foot, dt)
	_track(foot, dt)
	queue_redraw()


func _follow(foot: Vector2, dt: float) -> void:
	var face := 1
	var pace := Cat.LOOK
	var at: Vector2 = _road[-1].b
	var pitch := 0.0
	var finished := _run >= _road.size()
	if not finished:
		var stage: Dictionary = _road[_run]
		var start: Vector2 = stage.a
		var goal: Vector2 = stage.b
		if _travel > 0 or foot.x >= start.x - 227:
			var speed := clampf((foot.x - _keeper.position.x + 448) / 268, 0.72, 1.7)
			_travel = minf(1, _travel + dt * speed / stage.time)
		at = start.lerp(goal, _travel)
		if stage.rise > 0 and _travel > 0:
			at.y -= stage.rise * 4 * _travel * (1 - _travel)
			pitch = clampf(atan2(goal.y - start.y + 4 * stage.rise * (2 * _travel - 1), goal.x - start.x), -0.54, 0.46)
			pace = 6 if _travel < 0.24 else (0 if _travel < 0.78 else 1)
		elif stage.rise == 0:
			var rail: PackedVector2Array = stage.rail
			at = Land.foot(rail, at.x)
			var slope := Land.foot(rail, at.x + 18) - Land.foot(rail, at.x - 18)
			pitch = slope.angle()
			if _travel > 0 and _travel < 1:
				_stride = fposmod(_stride + absf(at.x - _keeper.position.x) / 24, 8)
				pace = int(_stride)
			elif sin(3.4 * _time) < -0.45:
				pace = Cat.NOSE
			if _footsteps.is_empty() or _footsteps[-1].distance_to(at) > 55:
				_footsteps.append(at)
				if _footsteps.size() > 12:
					_footsteps.pop_front()
		if _travel == 1 and foot.x >= goal.x - 283:
			_run += 1
			_travel = 0
	else:
		if foot.x >= at.x - 198:
			_rest += dt
		face = -1 if foot.x < at.x else 1
		pace = Cat.SIT if _rest < 0.64 else Cat.NOSE
	var nearby := smoothstep(_road[0].a.x - 626, _road[0].a.x - 382, foot.x)
	var target := nearby * (1 - smoothstep(0.8, 1.69, _rest))
	_fade = move_toward(_fade, target, dt * 3.0)
	_keeper.show_at(at, pace, face, pitch, _solid, _fade, _time)


func _track(foot: Vector2, dt: float) -> void:
	if not _rider.is_on_floor():
		if not _bank.is_empty() and _pressure > 0.1 and _rider.velocity.y < -451 and Input.is_action_pressed("jump"):
			_bound(foot)
		_bank = {}
		_pressure = 0
		return
	for i in _marks.size():
		var mark: Dictionary = _marks[i]
		var goal: Vector2 = mark.goal
		if absf(foot.x - goal.x) < 105 and absf(Land.foot(mark.bank, foot.x).y - foot.y) < 9:
			if i == _scent and i == _marks.size() - 1:
				_reunite()
			_scent = -1
		if _sees() and absf(mark.pin.x - foot.x) <= mark.width and absf(Land.foot(mark.rail, foot.x).y - foot.y) < 9:
			_bank = mark
			if _rider._brake_held:
				_pressure = minf(1, _pressure + dt)
				if _pressure > 0.68 and not _hinted and TrailOptions.values.input_hints:
					var hud: Node = _rider.get_parent().get_node_or_null("HUD")
					if hud:
						hud.show_echo("在爪印上刹住，朝前长按跳跃。")
					_hinted = true
				return
	_bank = {}
	_pressure = 0
	_scent = -1


func _bound(foot: Vector2) -> void:
	var goal: Vector2 = _bank.goal
	var dx := goal.x - foot.x
	if Input.get_axis("move_left", "move_right") * dx < -0.1:
		return
	var gravity: float = _rider.gravity
	var above := 64.0 if _place != GLACIER else 152.0
	var rise := maxf(0.0, foot.y - goal.y) + above
	var lift := sqrt(2 * gravity * rise)
	var duration := (lift + sqrt(2 * gravity * (rise + goal.y - foot.y))) / gravity
	_rider.velocity = Vector2(dx / duration, -lift)
	_rider._wind_foot = Vector2.INF
	_rider.trail_imprint.take_wind(_rider)
	_scent = _marks.find(_bank)
	_air = 2.3
	_flurry = 0.84
	SoundManager.play_clasp()


func _reunite() -> void:
	if GameManager.has_story_flag(RECORDS[_place]):
		return
	GameManager.set_story_flag(RECORDS[_place])
	if _place == GLACIER:
		GameManager.heal(25 if GameManager.has_story_flag(RECORDS[VIADUCT]) else 15)
	SoundManager.play_home_bell(false)
	SaveSystem.save()


func _draw() -> void:
	if _fade > 0:
		var star := _keeper.pendant()
		Wash.glow(self, star, Vector2(64, 60), Color(AMBER, 0.94 * _fade))
		draw_circle(star, 3.2, Color("#fff4bd", _fade))
		for j in _footsteps.size():
			_print(_footsteps[j], _fade * (0.3 + j * 0.032), 0.53, false)
		if not _solid:
			for j in 29:
				var t := fposmod(_time * 0.85 + j * 0.178, 1)
				var at := _keeper.position + Vector2(-150 * t + 51, 31 * sin(j * 9) - t * 89)
				draw_line(at, at + Vector2(-7 * t, 2), Color(AZURE, _fade * sin(t * PI)), 1.45, true)
	if not _sees():
		return
	for mark in _marks:
		var p: Vector2 = mark.pin
		for j in 3:
			var pos := Land.foot(mark.rail, p.x + (j - 1) * 48)
			_print(pos, 0.83 + 0.16 * sin(_time * 3 + j), 1.1 if j == 1 else 0.72, _bank == mark)
		if _pressure > 0 and mark == _bank:
			var ready := smoothstep(0, 0.2, _pressure)
			Wash.glow(self, p + Vector2.UP * 17, Vector2(112, 85), Color(AMBER, ready * 0.68))
			Wash.glow(self, mark.goal + Vector2.UP * 6, Vector2(149, 77), Color(AMBER, ready * 0.55))
	if _flurry > 0:
		var foot := to_local(_rider.global_position) + Vector2.DOWN * 26
		for j in 17:
			var t := fposmod(_time * 1.7 + j * 0.13, 1)
			var p := foot + Vector2(17 * sin(j * 3.98) - 92 * t, 28 * sin(j * 5) + 73 * t)
			draw_line(p, p + Vector2(-7, 3), Color(AZURE if j % 2 else AMBER, _flurry * sin(PI * t)), 2, true)


func _print(at: Vector2, fade: float, size: float, bright: bool) -> void:
	var tint := Color("#ffdf78" if bright else "#9feaff", fade)
	Wash.glow(self, at, Vector2(51, 42) * size, Color(tint, fade * 0.52))
	var pad := at + Vector2.UP * (4 * size)
	draw_circle(pad, 6 * size, Color("#255068", fade))
	draw_circle(pad, 4.4 * size, tint)
	for toe in 4:
		var tip := pad + Vector2.from_angle(-PI * 0.91 + toe * 0.84) * (10 * size)
		draw_circle(tip, 2.86 * size, Color("#255068", fade))
		draw_circle(tip, 1.95 * size, tint)
