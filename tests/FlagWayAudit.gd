extends "res://tests/RidgeRide.gd"

const Run := preload("res://scripts/systems/FlagRun.gd")
const Line := preload("res://scripts/systems/SkyStrand.gd")
const Route := preload("res://scripts/systems/MountainRoute.gd")
const CROSSED := "rescue_flag_run_crossed"
var _runway: Run
var _camp: Vector2


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	TrailOptions.values.input_hints = false
	EquipmentManager.ensure_departure_goggles()
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	GameManager.set_story_flag("boss1_defeated")
	await _load_hill("BlizzardHighlands")
	_runway = _map.get_node("FlagRun")
	_camp = GameManager.respawn_position
	await _stand(0, 154)
	await _glide(0, 64, 0)
	await _glide(2, 110, 185)
	await _glide(6, 44, 525)
	await _glide(7, 88, 395)
	await _leave()
	await _stand(4, 198)
	var pipes := _runway.way.organ
	_expect(InteractionFocus.focused == pipes and _goal().title == "风管", "the low road calls a kite")
	_press_interact()
	await _frames(12)
	_expect(pipes.line.ready_to_fly() and not GameManager.has_story_flag(Line.SUN)
			and not pipes.can_focus(), "borrowing the second kite never claims the ring")
	await _stand(0, 154)
	await _leave()
	await _retry(2)
	await _ride(2, false)
	_expect(not GameManager.has_story_flag(Line.SUN) and not _runway.way.lines[5].ready_to_fly(),
			"a low flight leaves the second spool tied")
	await _retry(5)
	await _leave()
	await _ride(2, true)
	_expect(GameManager.has_story_flag(Line.SUN) and _runway.way.lines[5].ready_to_fly(),
			"the abbey sun is also earnable here")
	await _ride(5, false)
	await _retry(6)
	await _leave()
	_expect(not GameManager.has_story_flag(CROSSED), "no failed approach crosses the valley")
	await _ride(2, false)
	await _ride(5, true)
	_expect(GameManager.has_story_flag(CROSSED) and _map.get_node("RunBypass").visible
			and not _map.get_node("CourtMouth").locked(), "land, then open the return and the court")
	_expect(not GameManager.has_story_flag(GameManager.GUIDE_COMPASS)
			and GameManager.respawn_position == _camp, "no remote prize or camp")
	await _leave_hill()
	for issue in failures: push_error(issue)
	if failures.is_empty(): print("FLAG_WAY_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _here() -> Vector2:
	return _runway.to_local(_rider.global_position + BOOTS)


func _goal() -> Dictionary:
	return Route.current(_map, _rider.global_position, GameManager.current_room_id)


func _stand(i: int, offset: float) -> void:
	_release()
	Input.action_press("brake")
	var d: Vector3 = _runway.course[i]
	var y := d.y
	if _runway._moving(i):
		y = _runway.get_node("Saddle%d" % i).position.y - 10
	else:
		y += _runway.get_node("Landing%d" % i).surface_y(offset)
	_rider.travel_rescue_passage(_runway.to_global(Vector2(d.x + offset, y - 29)))
	_map._refresh_room_membership()
	await _frames(17)
	_release()
	_expect(_rider.is_on_floor(), "stand on bank " + str(i))


func _glide(i: int, back: int, speed: int) -> void:
	var d: Vector3 = _runway.course[i]
	await _stand(i, d.z - back)
	var next: Vector3 = _runway.course[i + 1]
	var label := "bank " + str(i)
	_expect(_goal().at.x >= _runway.position.x + next.x, label + " marks the next real deck")
	_rider.velocity.x = speed
	Input.action_press("move_right")
	Input.action_press("jump")
	await _frames(12)
	await _land()
	Input.action_press("brake")
	await _frames(37)
	_release()
	_expect(_rider.is_on_floor() and _here().x > next.x - 10 and _here().x < next.x + next.z,
			label + " accepts a standing or fast jump")


func _leave() -> void:
	await _stand(0, 145)
	_press_interact()
	await _frames(77)
	_expect(not _runway._inside and _runway.way.last == -1, "the markers are local to this crossing")
	_press_interact()
	await _frames(77)
	_expect(_runway._started and _runway.way.last < 0, "enter at the first flag")


func _retry(i: int) -> void:
	var d: Vector3 = _runway.course[i]
	await _stand(i, d.z - 32)
	var lamp = _runway.way.stations[i]
	_expect(lamp.lit and _runway.way.last == i, "stand to light " + str(i))
	_rider.velocity.x = 135
	Input.action_press("move_right")
	await _frames(11)
	_release()
	var lost := false
	for j in 151:
		await _frames(1)
		if _rider.is_traversing_depth(): lost = true
		if lost and _rider.is_on_floor() and not _rider.is_traversing_depth(): break
	_expect(lost and _rider.global_position.distance_to(lamp.global_position) < 60 and _runway._started,
			"walk off the lip and recover at lamp " + str(i))
	_expect(_camp == GameManager.respawn_position and not GameManager.has_story_flag(CROSSED),
			"lighting a lamp never writes the camp or clears the pass")


func _ride(i: int, trim: bool) -> void:
	var d: Vector3 = _runway.course[i]
	var line: Line = _runway.way.lines[i]
	await _stand(i, line._spool.x - d.x - 31)
	_expect(_goal().title == "纸龙线轴", "the live spool offers an alternative")
	Input.action_press("jump")
	Input.action_press("move_right")
	var caught := false
	var lit := false
	var hp := GameManager.player_hp
	for j in 550:
		await _frames(1)
		if line._held:
			if not caught:
				_expect(_goal().action == "brake", "the sun only needs the brake after takeoff")
			caught = true
			if trim: Input.action_press("brake")
			lit = lit or line._hit
		elif caught or j > 90:
			break
	_release()
	Input.action_press("brake")
	await _land()
	var index := 5 if i == 2 else (9 if trim else 6)
	var target: Vector3 = _runway.course[index]
	_expect(caught and lit == trim and _rider.is_on_floor() and GameManager.player_hp == hp
			and _here().x >= target.x and _here().x < target.x + target.z,
			"wind and brake choose a real landing on " + str(index) + " at " + str(_here()))
