extends "res://tests/RidgeRide.gd"

const Route := preload("res://scripts/systems/MountainRoute.gd")
const Advice := preload("res://scripts/systems/HighlandGuide.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	TrailOptions.values.input_hints = false
	EquipmentManager.ensure_departure_goggles()
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	GameManager.set_story_flag("boss1_defeated")
	await _load_hill("BlizzardHighlands")
	await _hill()
	await _east()
	await _return()
	await _leave_hill()
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("WIND_ENTRY_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _goal() -> Dictionary:
	return Route.current(_map, _rider.global_position, GameManager.current_room_id)


func _start_on(at: Vector2) -> void:
	_release()
	GameManager.heal(999)
	Input.action_press("brake")
	_rider.travel_rescue_passage(at + Vector2.UP * 32)
	_map._refresh_room_membership()
	await _frames(22)
	_release()
	_expect(_rider.is_on_floor(), "stand on " + str(at))


func _hill() -> void:
	var crest := _map.get_node("HighCorridor")
	await _start_on(crest.to_global(Land.foot(crest.profile, 355)))
	_expect(_goal().at.x > 9500, "stay on the watchtower roof route")
	var seal := _map.get_node("FrontcourtShortcutSeal")
	await _start_on(seal.position)
	_expect(InteractionFocus.focused == seal, "the shortcut is still usable")
	_press_interact()
	await _frames(19)
	var talk = _map.get_node("HUD").dialogue
	_expect(talk.actor == seal and "冰刃" in talk.line.text, "explain the skill gate")
	_press_interact()
	await _frames(21)
	_expect(talk.actor == seal and "风袋" in talk.line.text, "the other way goes up")
	_press_interact()
	await _frames(18)
	var draft := _map.get_node(Advice.WEST)
	var stem: Node2D = draft.get_node("WindSilk")
	var bench: Vector2 = draft.survey_draft()[0]
	_expect(_goal().at == bench and bench.distance_to(stem.global_position) < 55, "the map points to the sock")
	await _ski(_rider, stem.global_position.x)
	_expect(not seal.can_focus() and "起跳" in InteractionFocus.caption.text, "a jump, not a seal, at the sock")
	Input.action_press("jump")
	await _frames(3)
	_release()
	Input.action_press("brake")
	await _frames(55)
	_release()
	_expect(_rider.is_on_floor() and absf(_rider.position.y - 836) < 5, "brake out on the same side")
	await _ski(_rider, 2630)
	Input.action_press("move_right")
	for i in 134:
		if _rider.position.x >= bench.x - 53: break
		await _frames(1)
	_expect(_rider.is_on_floor() and _rider.velocity.x > 190, "arrive from the uphill runout")
	await _hop_toward("move_right", 3)
	Input.action_press("move_right")
	await _land()
	_expect(_rider.is_on_floor() and _rider.position.y < 300 and _goal().at.x > 9500, "ride past the camp")


func _east() -> void:
	var floor_ := _map.get_node("SurveyLake/FloorLake/Col")
	var draft := _map.get_node(Advice.EAST)
	await _start_on(Land.foot(floor_.polygon, 9582))
	_expect(_goal().at == draft.survey_draft()[0], "target the second sock")
	Input.action_press("move_right")
	await _frames(82)
	_release()
	_expect(draft.overlaps_body(_rider) and "起跳" in InteractionFocus.caption.text, "run up to the windbreak")
	var hp := GameManager.player_hp
	await _hop_toward("move_left", 4)
	Input.action_press("move_left")
	await _land()
	_expect(_rider.is_on_floor() and _rider.position.y < 500 and _goal().key == "RunMouth"
			and GameManager.player_hp == hp, "land at the pennant, not on the frozen lake")


func _return() -> void:
	GameManager.set_story_flag(Advice.CROSSED)
	await _start_on(Vector2(3440, 736))
	var x: float = _map.get_node(Advice.WEST).global_position.x
	_expect(_goal().at.x == x and "左" in _goal().tip, "recover from the lower floor east of the launch")
	var crest := _map.get_node("LeeCrest")
	await _start_on(crest.to_global(Land.foot(crest.profile, 1280)))
	_expect(_goal().key == "RunBypass", "a crossed run opens the upper wooden door")
	GameManager.set_story_flag(Advice.WON)
	_expect(_goal().key == "PortalToIceCave", "a win points to the mountain pass")
	await _start_on(Vector2(3510, 690))
	_expect(_goal().at.x == x, "reach the portal through the draft, not the ceiling")
