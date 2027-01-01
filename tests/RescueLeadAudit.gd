extends "res://tests/RidgeRide.gd"

const Lead := preload("res://scripts/patrol/RescueLead.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Slot := preload("res://autoload/EquipmentManager.gd").Slot


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	var first := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("WindAbbey")
	await _arrive("folded_wing", 9460)
	_expect(not _map.active.has_node("RescueLead"), "the dog is still with the sled")
	await _arrive("lost_train", 3990)
	await _swing(-1)
	_expect(not GameManager.has_story_flag(Lead.FREE), "a cut facing away misses the clasp")
	await _swing(1)
	_expect(GameManager.has_story_flag(Lead.FREE), "cut the knot on the stretcher")
	await _kit()
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("WindAbbey")
	await _arrive("lost_train", 6510)
	var lead: Lead = _map.active.get_node("RescueLead")
	_expect(lead._loose and not lead._buried and not lead._satchel.visible, "rescue and spent kit survive a reload")
	await _leave_hill()
	SaveSystem.apply_progress(first, true)
	await _load_hill("WindAbbey")
	await _lamp()
	await _arrive("folded_wing", 9450)
	lead = _map.active.get_node("RescueLead")
	_expect(not lead._hitched, "no pull before fastening the rig")
	GameManager.set_story_flag("swallow_haul")
	await _pull("folded_wing", 401)
	GameManager.set_story_flag("cotton_reel")
	await _pull("camp_cloth", 495)
	await _leave_hill()
	await _load_hill("ChimeFault")
	await _pull("empty_cage", 495)
	await _leave_hill()
	await _load_hill("MoonTraverse")
	await _pull("lens_cell", 495)
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("RESCUE_LEAD_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _kit() -> void:
	var lead: Lead = _map.active.get_node("RescueLead")
	await _coast(6290)
	Input.action_press("brake")
	await _frames(165)
	_expect(lead._satchel.visible and lead._buried, "dog digs at the arch and leaves a full-health ration")
	# A full-health skier can leave without spending the kit. The dog
	# must return up the first bank while the bag stays under the arch.
	_release()
	await _coast(5550, true)
	await _frames(66)
	_expect(lead._dog.position.x < 6000 and lead._satchel.visible and
			absf(lead._satchel.position.x - 6510) < 2, "leave the bag behind and follow back uphill")
	await _on_snow(_room.ground, 6510)
	GameManager.take_damage(35)
	var before := GameManager.player_hp
	Input.action_press("brake")
	await _frames(12)
	_expect(GameManager.player_hp == before + 16 and not lead._satchel.visible, "no duplicate healing while holding brake")
	_release()


func _lamp() -> void:
	GameManager.set_story_flag(Gifts.LAMP.part)
	await _arrive("lost_train", 4050)
	Input.action_press("brake")
	await _frames(35)
	_expect(not GameManager.has_story_flag(Lead.FREE), "an empty lamp stays cold")
	EquipmentManager.unequip(Slot.GOGGLES)
	GameManager.set_story_flag(Gifts.LAMP.service)
	await _frames(35)
	_expect(not GameManager.has_story_flag(Lead.FREE), "goggles must be worn")
	EquipmentManager.equip(Slot.GOGGLES)
	await _frames(35)
	_expect(GameManager.has_story_flag(Lead.FREE), "a full lamp thaws the clasp while braking")
	_release()


func _pull(key: String, pace: float) -> void:
	var x: float = Lead.STOPS[key].x
	await _arrive(key, x)
	var lead: Lead = _map.active.get_node("RescueLead")
	Input.action_press("brake")
	await _frames(39)
	_expect(lead._hitched and absf(_foot().x - x) < 6, key + " holds still until the skier pushes")
	Input.action_release("brake")
	Input.action_press("move_right")
	await _frames(66)
	_expect(lead._hitched and _rider.velocity.x >= pace - 6, key + " take the load uphill")
	Input.action_press("jump")
	await _frames(7)
	_expect(not lead._hitched and not _rider.is_on_floor(), key + " jump releases the line")
	await _land()
	_expect(GameManager.player_hp == GameManager.player_max_hp, key + " ride out without damage")
	await _arrive(key, x)
	Input.action_press("brake")
	for tick in 216:
		await get_tree().physics_frame
		if lead._hitched:
			break
	_expect(lead._hitched, key + " reattach after a missed run")
	Input.action_release("brake")
	Input.action_press("move_left")
	await _frames(8)
	_expect(not lead._hitched and _rider.velocity.x < 0, key + " rewinding never drags the skier forward")
	_release()
