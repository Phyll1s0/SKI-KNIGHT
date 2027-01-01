extends "res://tests/RidgeRide.gd"

const Line := preload("res://scripts/patrol/SpillChain.gd")
const Ice := preload("res://scripts/patrol/AfterimagePool.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	await _load_hill("ChimeFault")
	await _cross(-1, -1)
	await _cross(-1, 582, true)
	_expect(_tracks() == 0, "a drop in the fall leaves both wet banks intact")
	await _cross(-1, 635)
	_expect(_tracks() == 1, "first bell clears the central channel")
	await _reload()
	await _arrive("gear_fall", Line.AXLE.x)
	_expect(_tracks() == 1 and not GameManager.has_story_flag(Line.TONES[1]), "one bell after reload")
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	EquipmentManager.equip(EquipmentManager.Slot.SNOWBOARD)
	await _heat(false)
	GameManager.set_story_flag(Gifts.FLOAT_RING.part)
	GameManager.set_story_flag(Gifts.FLOAT_RING.service)
	EquipmentManager.equip(Gifts.FLOAT_RING.slot)
	await _cross(1, 376)
	_expect(_tracks() == 2, "the low catch rings the east bell")
	await _reload()
	await _arrive("gear_fall", Line.AXLE.x)
	_expect(_tracks() == 2, "return to both dry banks")
	await _heat(true)
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("SPILL_CHAIN_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _reload() -> void:
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("ChimeFault")


func _tracks() -> int:
	var count := 0
	for bank in _rider.snow_patches:
		if bank.get_parent() == _map.active and bank.kind == Patch.TRACK and bank.position.x > 21100:
			count += 1
	return count


func _cross(way: int, approach: int, drop := false) -> void:
	await _arrive("gear_fall", Line.AXLE.x - way * 1401)
	var line: Line = _map.active.get_node("SpillChain")
	Input.action_press("move_right" if way > 0 else "move_left")
	var hands := 0
	var jumped := false
	# Both wet banks slow an unassisted first pass through the channel.
	for tick in 540:
		await get_tree().physics_frame
		var x := (_foot().x - Line.AXLE.x) * way
		if x > 1220:
			break
		if approach > 0 and not jumped and x > -approach:
			jumped = true
			Input.action_press("jump")
		if line._bearing:
			hands += 1
			if drop and hands == 18:
				Input.action_release("jump")
	_release()
	_expect((hands > 0) == jumped and (not drop or hands == 18), "take and release the grip")
	var index := 1 if way > 0 else 0
	_expect(GameManager.has_story_flag(Line.TONES[index]) == (jumped and not drop), "only the far bell")
	_expect((_foot().x - Line.AXLE.x) * way > 1210 and _on(_room.ground),
		"return to snow, heading %d from %d at %s" % [way, approach, _foot()])
	_expect(GameManager.player_hp == GameManager.player_max_hp, "safe release")


func _heat(paired: bool) -> void:
	await _arrive("bell_water", 13000)
	var pool: Ice = _map.active.get_node("AfterimagePool")
	_expect(pool._chimes.paired == paired, "the mouths belong to the two banks")
	await _on_snow(pool.banks[1], pool.banks[1][0].x + 55)
	await _coast(Ice.HEARTH + 199)
	Input.action_press("brake")
	await _frames(132)
	_expect(pool._chimes._cool == paired and pool._ice.engaged == paired, "hold only a loaded crust")
	_expect(_on(_room.ground) != paired, "one mouth still drops to the water")
	Input.action_release("brake")
	await _frames(105)
	_expect(_on(_room.ground) and not pool._ice.engaged, "the heat returns after releasing the brake")
	Input.action_press("brake")
	await _frames(26)
	_expect(not pool._ice.engaged, "the low road cannot light the chimes from underneath")
	_release()
