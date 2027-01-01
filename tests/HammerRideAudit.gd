extends "res://tests/RidgeRide.gd"

const Ride := preload("res://scripts/patrol/HammerRide.gd")
const Pass := preload("res://scripts/patrol/PassBook.gd")
const Survey := preload("res://scripts/ui/TerrainSurvey.gd")
const Gifts := Ride.Gifts
var _wheel: Ride


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	var original := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("ChimeFault")
	await _release_hammer()
	await _board()
	await _cross(1, false)
	_expect(GameManager.has_story_flag(Ride.SONG[0]) and not GameManager.has_story_flag(Ride.WIN),
			"the crest alone does not cool the channel")
	await _restart()
	_expect(_wheel._art._lit == [true, false] and _slush(), "save the first note by itself")
	await _board()
	await _cross(2, false)
	_expect(GameManager.has_story_flag(Ride.WIN) and not _slush(), "ring the second bell on a later trip")
	await _restart()
	_expect(_wheel._art._lit == [true, true] and not _slush(), "the channel stays cool")
	await _leave_hill()
	SaveSystem.apply_progress(original, true)
	for mark in [Ride.JOB, Gifts.WHEEL.part, Gifts.WHEEL.service]:
		GameManager.set_story_flag(mark)
	EquipmentManager.equip(Gifts.WHEEL.slot)
	await _load_hill("ChimeFault")
	await _board()
	await _cross(3, true)
	_expect(not GameManager.has_story_flag(Ride.WIN), "a low hop cannot reach both bells")
	await _leave_hill()
	SaveSystem.apply_progress(original, true)
	GameManager.set_story_flag(Ride.JOB)
	GameManager.set_story_flag(Ride.Flower.WIN)
	await _load_hill("ChimeFault")
	await _board()
	await _late()
	await _leave_hill()
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("HAMMER_RIDE_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _restart() -> void:
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("ChimeFault")
	await _arrive("sun_tapper", 14721)
	_wheel = _map.active.get_node("HammerRide")


func _slush() -> bool:
	for bank in _rider.snow_patches:
		if bank.get_parent() == _map.active and bank.kind == Ride.Patch.SLUSH and bank.position.x > Ride.WEST:
			return true
	return false


func _release_hammer() -> void:
	await _arrive("sun_tapper", 14661)
	_wheel = _map.active.get_node("HammerRide")
	var sheet := Survey.new()
	_map.survey_routes(sheet)
	var cold := sheet.floor_runs("sun_tapper").size()
	_expect(_wheel._plate.disabled and _slush(), "closed wheel before the hammer")
	var job: Dictionary = _room.stops.filter(func(site): return site.flag == Ride.JOB)[0]
	var stop := Pass.stop_seat(_room, job).origin
	await _on_snow(Pass.support(_room, job.place), stop.x - 59)
	Input.action_press("brake")
	for item in job.requires:
		GameManager.set_story_flag(item)
	await _frames(8)
	_press_interact()
	await _frames(16)
	_expect(GameManager.has_story_flag(Ride.JOB) and _wheel._plate.disabled, "power travels after the stroke")
	await _frames(19)
	_expect(_wheel._art._spark.visible, "see which wheel woke up")
	await _frames(39)
	_expect(not _wheel._plate.disabled and sheet.floor_runs("sun_tapper").size() == cold + 1,
			"the new step appears on the map")


func _board() -> void:
	await _arrive("sun_tapper", 14670)
	_wheel = _map.active.get_node("HammerRide")
	Input.action_press("brake")
	Input.action_press("jump")
	await _frames(1)
	Input.action_release("brake")
	Input.action_press("move_right")
	await _land()
	Input.action_press("brake")
	await _frames(19)
	_expect(_wheel._seat, "board from the left shoulder")


func _cross(notes: int, short: bool) -> void:
	var played := 0
	for tick in 1400:
		if _wheel._seat and not Input.is_action_pressed("jump"):
			for i in 2:
				var bit := 1 << i
				if (notes & bit) and not (played & bit) and _wheel._taps[i].x - _foot().x < 116:
					played |= bit
					Input.action_press("jump")
					await _frames(1 if short else 43)
					Input.action_release("jump")
		if _wheel._roll >= Ride.EAST - 1:
			break
		await get_tree().physics_frame
	await _frames(69)
	_expect(played == notes and _wheel._seat and _wheel._roll == Ride.EAST,
			"keep the rider through both slopes and wait at the exit")
	_expect(_rider.hp == GameManager.player_max_hp, "no fall through the wheel")


func _late() -> void:
	for i in 2:
		for tick in 540:
			await get_tree().physics_frame
			if _wheel._stop == i:
				break
		_expect(_wheel._stop == i and absf(_foot().x - _wheel._taps[i].x) < 15, "stop below the bell")
		await _frames(19)
		Input.action_press("jump")
		await _frames(56)
		Input.action_release("jump")
		_expect(GameManager.has_story_flag(Ride.SONG[i]), "a late note with the copper lotus")
	for tick in 356:
		await get_tree().physics_frame
		if _wheel._roll == Ride.EAST:
			break
	Input.action_press("move_left")
	await _frames(6)
	Input.action_release("move_left")
	_expect(_wheel._returning and GameManager.has_story_flag(Ride.WIN), "request a ride down")
	await _frames(687)
	_expect(_wheel._seat and _wheel._roll == Ride.WEST, "stand still at the foot of the anvil")
