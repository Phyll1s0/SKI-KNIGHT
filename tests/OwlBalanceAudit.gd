extends "res://tests/RidgeRide.gd"

const Scale := preload("res://scripts/patrol/OwlBalance.gd")
const Rig := preload("res://scripts/systems/ClapperRig.gd")
const Survey := preload("res://scripts/ui/TerrainSurvey.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	var original := SaveSystem.capture_progress().duplicate(true)
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	SkillManager.unlock(SkillManager.Skill.CARVING)
	GameManager.set_story_flag(Gifts.WHEEL.part)
	GameManager.set_story_flag(Gifts.WHEEL.service)
	await _press("bare")
	EquipmentManager.equip(Gifts.WHEEL.slot)
	for mode in ["early", "back", "catch"]:
		await _press(mode)
	await _sweep()
	await _locked()
	SaveSystem.apply_progress(original, true)
	await _load_hill("MoonTraverse")
	await _arrive("east_eye", 14910)
	_expect(_map.active.get_node("OwlBalance")._top.disabled, "no borrowed weight before the mine")
	await _leave_hill()
	await _sword()
	for job in Scale.Cast.CASTS:
		GameManager.set_story_flag(job[1])
	await _load_hill("ChimeFault")
	await _fly("stop_box", 318, 322)
	await _fly("drawbar", 145, 170)
	await _fly("spare_axle", 234, 286)
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("MoonTraverse")
	await _fly("crossbeam", 275, 319)
	await _fly("east_eye", 227, 190)
	await _fly("eastern_halo", 280, 274)
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("MoonTraverse")
	await _arrive("east_eye", 14883)
	var scale: Scale = _map.active.get_node("OwlBalance")
	_expect(scale._taken and not scale._art._quill.visible and scale._angle == 0, "only the feather survives reload")
	await _leave_hill()
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("OWL_BALANCE_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _hammer(x: int) -> Rig:
	for device in _map.active.activities:
		if device.kind == "hammer" and absf(device.pos.x - x) <= 2:
			return device.obj
	return null


func _meet(rig: Rig, mode: String) -> void:
	_rider.face_passage_exit(mode != "back")
	if mode == "early":
		Input.action_press("brake")
	var previous := 0.0
	var press := -1
	for tick in 90:
		var reach := _rider.global_position.x - rig.head().x
		if press < 0 and reach < 132 and reach > 43 and reach < previous:
			press = tick
			Input.action_press("brake")
		previous = reach
		await _frames(1)
		if not rig.swinging() or (press > 0 and tick > press + 19):
			break
	_expect(press >= 0, mode + " meet an incoming stroke")
	_release()


func _press(mode: String) -> void:
	await _load_hill("ChimeFault")
	await _arrive("stop_box", 7122)
	await _frames(3)
	var rig := _hammer(7020)
	var balance: Scale = _map.active.get_node("OwlBalance")
	var sheet := Survey.new()
	_map.survey_routes(sheet)
	var before := sheet.floor_runs("stop_box").size()
	_expect(balance._top.disabled, "no invisible wings")
	await _meet(rig, mode)
	_expect(rig.swinging() == (mode != "catch"), mode + " catch only a loose head on a new press")
	if mode == "catch":
		_expect(_rider.hp == GameManager.player_max_hp and _rider.edge_speed > 0, "turn impact into one banked edge")
		await _frames(45)
		_expect(sheet.floor_runs("stop_box").size() == before + 1, "spread one pair of wings")
	await _leave_hill()


func _sweep() -> void:
	# On this downslope the corner of the rotating strike surface can
	# meet the helmet before the centre reaches the rider's height.
	await _load_hill("ChimeFault")
	await _arrive("spare_axle", 16375 - 1180)
	await _frames(3)
	var rig := _hammer(16375)
	_rider.face_passage_exit(false)
	Input.action_press("move_right")
	for tick in 215:
		if rig.head().x - _rider.global_position.x < 116:
			Input.action_press("brake")
		await _frames(1)
		if not rig.swinging():
			break
	_expect(not rig.swinging() and _rider.hp == GameManager.player_max_hp, "return an oblique blow")
	await _leave_hill()


func _locked() -> void:
	await _load_hill("IceCave")
	for name in ["Bass", "Treble"]:
		var rig: Rig = _map.get_node("Counterpoise/" + name)
		_rider.travel_rescue_passage(rig.global_position + Vector2(102, 235))
		await _frames(11)
		await _meet(rig, "trial")
		_expect(rig.swinging() and not GameManager.has_story_flag(rig.latch), "guard cannot win " + name)
		GameManager.heal(999)
	await _leave_hill()


func _sword() -> void:
	await _load_hill("ChimeFault")
	await _arrive("stop_box", 7122)
	var rig := _hammer(7020)
	_rider.face_passage_exit(true)
	for tick in 76:
		if _rider.global_position.x - rig.head().x < 150:
			Input.action_press("attack")
		await _frames(1)
		if not rig.swinging():
			break
	_release()
	await _frames(46)
	var scale: Scale = _map.active.get_node("OwlBalance")
	_expect(not rig.swinging() and not scale._top.disabled, "the ordinary blade opens the scale")
	await _leave_hill()


func _fly(key: String, weight: int, launch: int) -> void:
	var plan: Array = Scale.SCALES[key]
	var at: Vector2 = plan[0]
	var way: int = plan[2]
	await _arrive(key, at.x - weight * way)
	var scale: Scale = _map.active.get_node("OwlBalance")
	_expect(scale._awake and not scale._taken, key + " opens with a casting or the matching quill")
	if not scale._awake:
		return
	var sheet := Survey.new()
	_map.survey_routes(sheet)
	var rows := sheet.floor_runs(key)
	var count := rows.size()
	var end: Vector2 = rows[-1][1]
	Input.action_press("brake")
	Input.action_press("jump")
	await _frames(100)
	Input.action_release("jump")
	_expect(scale._aboard and scale._angle * way < -0.13, key + " push down on the entry wing")
	rows = sheet.floor_runs(key)
	_expect(rows.size() == count and (end.y - rows[-1][1].y) * way > 41, key + " chart follows the turning tip")
	Input.action_release("brake")
	Input.action_press("move_right" if way > 0 else "move_left")
	for tick in 246:
		await get_tree().physics_frame
		if (_foot().x - at.x) * way > launch:
			break
	Input.action_press("jump")
	await _frames(2)
	_expect(scale._flying, key + " take off from the high wing")
	await _land()
	var road: PackedVector2Array
	if not _room.owl_run.is_empty():
		road = _room.owl_run[0]
	else:
		for deck in _room.decks:
			if _on(deck.surface):
				road = deck.surface
	_expect(not road.is_empty() and _on(road), key + " land beyond the scale " + str(_foot()))
	_expect(_rider.hp == GameManager.player_max_hp, key + " no landing damage")
	_expect(scale._taken and GameManager.has_story_flag(scale._seal()), key + " quill")
	await _frames(14)
