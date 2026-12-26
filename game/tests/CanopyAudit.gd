extends "res://tests/FirstAscentAudit.gd"

# Alternate to the long way round in GrandTour. Keep both walks: the cart
# should be a choice after collecting the bag, never its own access key.
func _run() -> void:
	if not await _start_journey() or not await _cross_pass("TestMap"):
		return
	if not await _cross_pass("GlacierMaze", [3200, 4410, 6630]):
		return
	_hold([])
	await _frames(45)
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("CANOPY_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _ride_patrol(scene: String, _entry_x := 0) -> bool:
	if not await _arrive(scene):
		return false
	var tour := preload("res://tests/PatrolRider.gd").new()
	tour.attach(self, true)
	await tour.door("siding")
	await tour.door("red_intake")
	await tour.door("mail_pit")
	if tour.failed:
		return _stop_trip()
	_expect(tour.map.active.gates.bore_round.locked(), "no free passage into the culvert")
	await tour.use("purse_mail_pit")
	await tour.use("take_canvas")
	await tour.check_tow("take_canvas")
	await tour.coast(9320)
	await tour._land(9695)
	await tour.door("bore_round")
	await tour.check_tow("take_canvas")
	if tour.failed:
		return _stop_trip()
	_expect(not GameManager.has_story_flag("rail_letter"), "the shuttle cannot deliver the letter")
	await tour.use("purse_bore_round")
	await tour.door("lamp_oil")
	await tour.use("lamp_fed")
	await tour.door("steam_house")
	await tour.guard("kiln_bell_quiet")
	await tour.use("cancelled_mail")
	await tour.door("stamp_sort")
	await tour.door("rope_floor")
	await tour.use("brass_cord")
	await tour.door("red_platform")
	await tour.use("rail_letter")
	await tour.door("post_yard")
	await tour.door("timber_cut")
	await tour.door("turn_basin")
	await tour.door("saw_cradle")
	await tour.use("wood_index")
	await tour.door("lantern_crane")
	await tour.use("purse_lantern_crane")
	if tour.failed:
		return _stop_trip()
	var lane: Dictionary = tour.map.active.route
	await tour.coast(lane.lifts[0][0].x)
	_hold([KEY_S])
	for tick in 240:
		if rider.global_position.y - lane.origin.y <= lane.lifts[0][1].y - 23:
			break
		await _frames(1)
	_expect(rider.global_position.y - lane.origin.y < 540, "empty basket rises to the trees")
	await _frames(205)
	_expect(rider.global_position.y - lane.origin.y < 540, "a passenger can stop and look at the canopy")
	await tour.door("resin_stacks")
	if tour.failed:
		return _stop_trip()
	_expect(GameManager.has_story_flag("pine_cable_back"), "catch seats from the canopy")
	_expect(not GameManager.has_story_flag("post_winch_gear"), "mill gear must still be earned")
	await tour.door("lantern_room")
	await tour._chime("lantern_room", "大小大")
	await tour.use("coal_names")
	await tour.door("resin_stacks")
	await tour.door("lantern_crane")
	await tour.door("kerf")
	await tour.door("saw_bridge")
	await tour.use("post_winch_gear")
	_expect(GameManager.has_story_flag("post_winch_gear"), "back to the saw after the lamp room")
	if tour.failed:
		return _stop_trip()
	return true


func _stop_trip() -> bool:
	_fail("lost the canopy line")
	return false
