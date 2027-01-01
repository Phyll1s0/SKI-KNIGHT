extends "res://tests/RidgeRide.gd"

const Walk := preload("res://scripts/patrol/WeaversWalk.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const FEATURES := ["cedar_antlers", "upstream_aqueduct", "freed_crane_fray_cliff", "rowan_pip_sun_tree"]


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	await _load_hill("WindAbbey")
	# Completing the two actual bells lowers the crane. A prior rescue
	# cannot ring them for the player, even if it was earned in this room.
	await _arrive("fray_cliff", 10393)
	var banner := _find(2)
	GameManager.set_story_flag(FEATURES[2])
	await _swing(1)
	_expect(banner._seen and not banner._awake and banner._cloth._open < 0.9, "one bell is not a weft")
	await _arrive("fray_cliff", 11410)
	await _swing(1)
	_expect(GameManager.has_story_flag("braid_weft") and banner._awake, "strike both bells")
	await _ride("fray_cliff", 1, true)
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("WindAbbey")
	await _ride("fray_cliff", -1, true)
	for key in ["bright_loom", "dyer_hall", "knot_row"]:
		var plan: Array = Walk.LOOMS[key]
		GameManager.set_story_flag(plan[2])
		await _ride(key, 1, false)
		GameManager.set_story_flag(FEATURES[plan[1]])
		await _ride(key, -1, true)
		await _ride(key, 1, true)
	# A completed warp does not pitch the shelter early.
	await _arrive("camp_cloth", 11985)
	for deck in _room.decks:
		var edge: PackedVector2Array = deck.surface
		if edge[0].x < 13025 and edge[-1].x > 13025:
			await _on_snow(edge, 13025)
	_expect(_foot().y < 595, "start with the finished cloth in hand")
	for j in 4:
		_expect(not _find(j)._awake, "keep the last cloth rolled until camp")
	GameManager.set_story_flag("woven_shelter")
	await _coast(15300, true)
	_expect(GameManager.player_hp == GameManager.player_max_hp, "drop from the loom onto the homeward slope")
	for j in 4:
		var panel := _find(j)
		_expect(panel._awake and panel._seen and panel._guest != null, "gathered design " + str(j))
	await _leave_hill()
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("WEAVERS_WALK_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _find(index: int) -> Walk:
	return _map.active.get_node("WeaversWalk" + str(index))


func _ride(key: String, side: int, friend: bool) -> void:
	var plan: Array = Walk.LOOMS[key]
	await _arrive(key, plan[0] - side * 420)
	var banner := _find(plan[1])
	var label := key + " " + str(side) + " " + str(friend)
	await _coast(plan[0] + side * 135)
	_expect(banner._awake and banner._cloth._open > 0.96, label + " cloth down")
	_expect(banner._spent and banner._side == side and _rider.wax_remaining > 0, label + " brush the hem")
	_expect((banner._guest != null and banner._guest.visible) == friend, label + " moving figure")
	if key == "bright_loom":
		var bank := false
		for patch in _rider.snow_patches:
			var at: Vector2 = _map.active.to_local(patch.global_position)
			if absf(at.x - 13867) < 8:
				bank = true
				var packed := side == 1 and friend
				_expect(patch.kind == (Patch.TRACK if packed else Patch.POWDER), label + " amber hoofprints")
		_expect(bank, "found the drift after the loom")
