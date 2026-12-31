extends "res://tests/RidgeRide.gd"

const Planks := preload("res://scripts/patrol/PineMedicine.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Rig := preload("res://scripts/patrol/WindRig.gd")
const FloatRun := preload("res://scripts/patrol/FloatRun.gd")
const Mail := preload("res://scripts/patrol/MailRelay.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	var start := SaveSystem.capture_progress().duplicate(true)
	await _gather()
	await _herbs(true)
	SaveSystem.apply_progress(start, true)
	await _herbs(false)
	SaveSystem.apply_progress(start, true)
	await _shared_sled()
	SaveSystem.apply_progress(start, true)
	await _water()
	await _gusts()
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("RELAY_TRAILS_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _carry(rail: PackedVector2Array, way: int) -> void:
	var start := _foot()
	Input.action_press("jump")
	Input.action_press("move_right" if way > 0 else "move_left")
	await _frames(2)
	await _land()
	_expect(_on(rail), _room.id + " missed from " + str(start) + " to " + str(_foot()))


func _gather() -> void:
	await _load_hill("ForestPost")
	var plain := await _powder()
	await _arrive("fir_line", 8900)
	_expect(not GameManager.has_story_flag("remedy_fir_line"), "keep the parcel above the passing skis")
	await _arrive("fir_line", 8030)
	await _jump(_room.dispensary[0], 1)
	await _coast(9740)
	_expect(Planks.next_stop() == "曲木围场", "the next missing medicine")
	await _arrive("white_mail", 21156)
	_expect(not GameManager.has_story_flag(EquipmentManager.PINE_WAX), "no early handoff")

	# Collect out of order, then return in another session. Both switches
	# must be rideable on the departure skis without the double jump.
	await _arrive("frost_hand", 13240)
	await _jump(_room.dispensary[0], 1)
	await _coast(15010, true)
	await _jump(_room.dispensary[1], -1)
	await _coast(14300, true)
	await _jump(_room.dispensary[2], 1)
	await _coast(17500)
	var saved := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(saved.story_flags.get("remedy_frost_hand", false) and saved.story_flags.get("remedy_fir_line", false),
			"both medicine bundles survive the return")
	await _leave_hill()
	SaveSystem.apply_progress(saved, true)
	await _load_hill("ForestPost")
	await _arrive("forage", 19140)
	await _jump(_room.dispensary[0], 1)
	await _coast(20920)
	await _carry(_room.dispensary[1], 1)
	await _coast(22070)
	await _carry(_room.dispensary[2], 1)
	await _coast(23950)
	_expect(Planks.waiting() and Mail.carried() == 0, "medicine alone can fill the sled")
	await _arrive("white_mail", 21156)
	saved = SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(saved.story_flags.get(EquipmentManager.PINE_WAX, false) and not Planks.waiting(),
			"one new move for the delivery")
	for leg in Mail.LEGS:
		_expect(not GameManager.has_story_flag("mail_sent_" + leg), "the satchels are a separate delivery")
	var waxed := await _powder()
	_expect(waxed > plain + 140.0 and waxed <= _rider.trail_speed() + 1, "carry speed without adding thrust")
	await _powder(true)
	await _arrive("white_mail", 3520)
	await _coast(3800)
	_expect(_rider.snow_contact.surface == Patch.POWDER and _rider.snow_contact._skim == 0.0,
			"no advantage for simply crossing the edge")
	await _leave_hill()


func _herbs(delivered: bool) -> void:
	await _load_hill("WindAbbey")
	await _arrive("wind_mill", 5700)
	var shelf: PackedVector2Array = _room.sections[1].bridge
	var rack = _map.active.marks.mill_herbs
	await _on_snow(shelf, rack.position.x)
	GameManager.take_damage(80)
	_rider.hp = GameManager.player_hp
	_expect(not rack.main.visible and not rack.can_focus(), "no herbs in the crosswind")
	rack.use_focused()
	_expect(not GameManager.has_story_flag("mill_herbs"), "the empty rack cannot be consumed")

	var sails = _map.active.marks.twin_vanes
	GameManager.set_story_flag("west_wheel")
	GameManager.set_story_flag("east_wheel")
	await _on_snow(shelf, sails.position.x)
	_expect(sails.can_focus() and not rack.can_focus(), "the vanes have their own reach")
	sails.use_focused()
	await _on_snow(shelf, rack.position.x)
	_expect(rack.main.visible and rack.extra_bundle.visible == delivered, "the sled adds a second bundle")
	GameManager.heal(80)
	_rider.hp = GameManager.player_hp
	rack.use_focused()
	_expect(not rack.can_focus() and rack.main.visible, "a healthy rider can leave the herbs")
	GameManager.take_damage(80)
	_rider.hp = GameManager.player_hp
	var expected := GameManager.player_hp + (66 if delivered else 44)
	rack.use_focused()
	rack.use_focused()
	var saved := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(saved.story_flags.get("mill_herbs", false) and saved.player_hp == expected and _rider.hp == expected,
			"one dose including the first chapter's parcel")
	await _leave_hill()
	SaveSystem.apply_progress(saved, true)
	await _load_hill("WindAbbey")
	await _arrive("wind_mill", 5700)
	rack = _map.active.marks.mill_herbs
	await _on_snow(_room.sections[1].bridge, rack.position.x)
	GameManager.take_damage(80)
	if not delivered:
		GameManager.set_story_flag(EquipmentManager.PINE_WAX)
	_expect(not rack.main.visible and not rack.extra_bundle.visible and not rack.can_focus(),
			"neither reload nor a late sled refills a used rack")
	await _leave_hill()


func _shared_sled() -> void:
	for stop in Planks.STOPS:
		GameManager.set_story_flag("remedy_" + stop)
	for leg in Mail.LEGS:
		GameManager.set_story_flag("mail_lifted_" + leg)
	for visit in 2:
		await _load_hill("ForestPost")
		await _arrive("white_mail", 20850)
		GameManager.take_damage(17)
		_rider.hp = GameManager.player_hp
		var before := GameManager.player_hp
		await _coast(21400, true)
		var expected := before + (9 if visit == 0 else 0)
		_expect(GameManager.player_hp == expected and _rider.hp == expected, "only new letters restore health")
		var saved := SaveSystem.read_slot(SaveSystem.active_slot)
		for leg in Mail.LEGS:
			_expect(saved.story_flags.get("mail_sent_" + leg, false), "deliver " + leg + " with the medicine")
		_expect(saved.story_flags.get(EquipmentManager.PINE_WAX, false) and Mail.carried() == 0,
				"one sled holds both loads after reload")
		await _leave_hill()
		SaveSystem.apply_progress(saved, true)


func _powder(brake := false) -> float:
	await _arrive("white_mail", 2930)
	await _coast(3475)
	Input.action_press("move_right")
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	for i in 100:
		await get_tree().physics_frame
		if _rider.is_on_floor():
			break
	if brake:
		Input.action_press("brake")
	await _frames(28)
	var speed: float = _rider.velocity.x
	_expect(_rider.snow_contact.surface == Patch.POWDER, "the same patch catches both jumps")
	if brake:
		_expect(_rider.snow_contact._skim == 0.0 and speed < 60, "braking ends the skim")
	await _frames(6)
	_expect(_rider.snow_contact._skim == 0.0, "soft landings are brief")
	_release()
	return speed


func _water() -> void:
	await _load_hill("RimeWorks")
	var first := SaveSystem.capture_progress().duplicate(true)
	GameManager.set_story_flag(Gifts.FLOAT_RING.service)
	await _arrive("signal_hill", 3030)
	await _skip(2515, _room.ground, false)
	GameManager.set_story_flag(Gifts.FLOAT_RING.part)
	await _arrive("signal_hill", 3030)
	await _skip(2515, _room.raceway[0], true)
	_expect(GameManager.player_hp == GameManager.player_max_hp, "the practice pool is clear of the patrol")
	_expect(not EquipmentManager.has_equipment(EquipmentManager.Slot.SUIT) and not Gifts.active(Gifts.FLOAT_RING),
			"a loan never grants a suit or a permanent move")

	# A jump from dry ground can also reach the ice. The western wheel
	# only counts a landing from this pool, never a pass on the low road.
	await _arrive("clock_cut", 8274)
	await _coast(7430)
	await _on_snow(_room.raceway[0], 7870)
	_expect(not GameManager.has_story_flag(FloatRun.WEST), "the wheel needs water")
	await _arrive("clock_cut", 8900)
	await _coast(8310)
	Input.action_press("move_left")
	Input.action_press("jump")
	await _frames(3)
	_expect(_rider.velocity.y < _rider.jump_force, "take off with the borrowed ring")
	await _on_snow(_room.raceway[0], 7870)
	_expect(not GameManager.has_story_flag(FloatRun.WEST), "a passage reset is not a water landing")
	await _arrive("clock_cut", 8900)
	await _skip(8310, _room.raceway[0], true)
	var saved := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(saved.story_flags.get(FloatRun.WEST, false) and not saved.story_flags.has(FloatRun.EAST),
			"first pump survives changing rooms")
	await _leave_hill()
	SaveSystem.apply_progress(saved, true)
	await _load_hill("RimeWorks")
	await _arrive("head_gate", 11300)
	_expect(Gifts.hint(Gifts.FLOAT_RING).contains("东侧"), "the borrowed ring still points to the second pool")
	_expect(_pumps() == [FloatRun.WEST], "only the western current runs")
	await _arrive("clock_cut", 17475)
	await _skip(18140, _room.raceway[1], true)
	await _arrive("head_gate", 11300)
	_expect(not Gifts.hint(Gifts.FLOAT_RING).contains("偏心桥"), "the wheel errand is complete")
	_expect(_pumps().size() == 2 and not GameManager.has_story_flag("rime_inlet"),
			"both pumps run independently of the story valve")
	await _jump(_room.raceway[1], -1)
	await _coast(9965)
	await _carry(_room.raceway[0], -1)
	await _coast(7650)
	_expect(GameManager.player_hp == GameManager.player_max_hp, "return on the jets")
	await _leave_hill()
	SaveSystem.apply_progress(first, true)


func _skip(x: float, rail: PackedVector2Array, ready: bool) -> void:
	var way := signf(x - _foot().x)
	await _coast(x)
	var pool: Patch = _rider._underfoot()
	_expect(pool and pool.kind == Patch.SLUSH and pool.moored_ring == ready, "local buoy at " + str(x))
	Input.action_press("move_right" if way > 0 else "move_left")
	Input.action_press("jump")
	await _frames(2)
	_expect((_rider.velocity.y < _rider.jump_force and _rider.snow_contact.wet == 0) == ready,
			"water takeoff at " + str(x))
	await _land()
	_expect(_on(rail), "wrong bank from " + str(x) + " at " + str(_foot()))


func _pumps() -> Array:
	var running := []
	for unit in _map.active.get_children():
		if unit is FloatRun.Jets and not unit.feed.is_empty() and unit.is_physics_processing():
			running.append(unit.feed)
	return running


func _gusts() -> void:
	await _load_hill("WindAbbey")
	await _arrive("weather_tower", 4922)
	await _swing(-1)
	_expect(not GameManager.has_story_flag(Rig.TOWER), "a swing facing away leaves the cable")
	await _arrive("weather_tower", 4922)
	await _swing(1)
	_expect(GameManager.has_story_flag(Rig.TOWER), "a real blade releases the tower")
	await _arrive("weather_tower", 5080)
	await _carry(_room.wind_run[0], 1)
	await _coast(6060)
	await _carry(_room.wind_run[1], 1)
	await _coast(7320)
	_expect(GameManager.player_hp == GameManager.player_max_hp, "both tower landings")

	await _arrive("fray_cliff", 18962)
	await _swing(1)
	_expect(GameManager.has_story_flag(Rig.FRAY), "free the second sail")
	await _arrive("fray_cliff", 19120)
	await _carry(_room.wind_run[0], 1)
	await _coast(20860)
	await _carry(_room.wind_run[1], 1)
	_expect(GameManager.player_hp == GameManager.player_max_hp, "the long jump above the powder is safe")
	await _arrive("knot_row", 8170)
	await _carry(_room.wind_run[1], 1)
	await _coast(10100)
	_expect(_on(_room.wind_run[0]), "the lower shelf catches a coast")

	# A kite by itself cannot turn back. Reach the real loom without
	# the suit using the spare lining, then equip and remove the suit.
	GameManager.set_story_flag(Gifts.KITE.part)
	GameManager.set_story_flag(Gifts.KITE.service)
	await _return_leap(false)
	GameManager.set_story_flag("ready_loom")
	GameManager.set_story_flag("braid_weft")
	GameManager.set_story_flag("spare_lining")
	await _arrive("knot_row", 18725)
	var loom: Node2D = _map.active.marks.strung_warp
	Input.action_press("brake")
	_rider.travel_rescue_passage(loom.global_position + Vector2.UP * 29)
	await _frames(17)
	_expect(loom.can_focus(), "reach the loom")
	loom.use_focused()
	_release()
	await _frames(10)
	var saved := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(saved.story_flags.get(Gifts.WARP, false) and not Gifts.can_tack(), "the lining alone is not a suit")
	await _leave_hill()
	SaveSystem.apply_progress(saved, true)
	await _load_hill("WindAbbey")
	await _return_leap(false)
	EquipmentManager.equip(EquipmentManager.Slot.SUIT)
	await _return_leap(true)
	var before := GameManager.gold
	await _coast(19085)
	_expect(GameManager.has_story_flag(Rig.REEL) and GameManager.gold == before + 15,
			"the kite pays on the balcony")
	saved = SaveSystem.read_slot(SaveSystem.active_slot)
	await _leave_hill()
	SaveSystem.apply_progress(saved, true)
	await _load_hill("WindAbbey")
	await _arrive("storm_walk", 19000)
	await _on_snow(_room.wind_run[1], 19000)
	_expect(GameManager.gold == before + 15 and GameManager.has_story_flag(Rig.REEL), "no second payment")
	EquipmentManager.unequip(EquipmentManager.Slot.SUIT)
	_expect(not Gifts.can_tack(), "the move follows the worn suit")
	await _leave_hill()


func _return_leap(trained: bool) -> void:
	await _arrive("storm_walk", 18730)
	Input.action_press("move_left")
	Input.action_press("jump")
	await _frames(3)
	for i in 70:
		await get_tree().physics_frame
		if _rider.velocity.y > 70:
			break
	Input.action_press("brake")
	Input.action_release("move_left")
	Input.action_press("move_right")
	await _frames(3)
	_expect(Gifts.hint(Gifts.KITE).contains("折返") == trained, "the kite caption follows the fitted sail")
	_expect((_rider.velocity.x > 0.0) == trained, "only a fitted kite can tack on the descent")
	await _land()
	_expect(_on(_room.wind_run[1]) == trained and GameManager.player_hp == GameManager.player_max_hp,
			"the balcony catches a tack without punishing a miss")
