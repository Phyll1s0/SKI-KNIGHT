extends "res://tests/FirstAscentAudit.gd"

# Keep the same hands-off line from the front door to the bottom of the pass.
# The trap must be visible before the lip, and still bite if we never jump.
func _run() -> void:
	if not await _start_journey(): return
	_expect(not rider.snow_underfoot, "no spray on the cabin floor")
	if not await _cross_pass("TestMap"): return
	var map := rider.get_parent()
	var cam := rider.get_node("Camera2D") as Camera2D
	var trap := map.get_node("GorgeRime") as Area2D
	_expect(rider.snow_underfoot, "snow resumes outside")
	_expect(absf(cam.get_screen_center_position().x - rider.position.x) < 200, "start in sight of the village")
	for id in ["MailLift", "ParcelHoist", "LastPost/MailSling", "LastPost/ClockSling", "LastPost/DispatchSling"]:
		var car = map.get_node(id)
		_expect(car._shaft == car.get_node("LiftTrack"), id + " winds in the line")
		_expect(car.modulate.a == 1.0 and car._spill.enabled == car.is_active(), id + " lamp shows power")
	var post = map.get_node("LastPost")
	var last_hook := 0.0
	for bag in post.packed:
		var hook: Vector2 = post.to_local(bag.global_position)
		_expect(hook.x > last_hook + 44.0 and hook.x < 6560 and absf(hook.y - 332.5) < 2.0,
				"the sorting rack has four spaced hooks: " + str(hook))
		last_hook = hook.x
	var seen := 0
	var previous := GameManager.player_hp
	_hold([KEY_D])
	for frame in 2400:
		await _frames(1)
		if rider.position.x > 4740: break
		var center := cam.get_screen_center_position()
		var half := cam.get_viewport_rect().size / (cam.zoom * 2.0)
		var distance := (trap.position - center).abs()
		if distance.x + 56 <= half.x and distance.y + 14 <= half.y:
			seen += 1
		else:
			seen = 0
		if rider.position.x > 4480 and GameManager.player_hp < previous:
			break
		previous = GameManager.player_hp
	_hold([])
	_expect(previous - GameManager.player_hp == trap.damage, "the no-jump line still catches the rime")
	var lead := seen - 1 # Don't count the tick on which damage landed.
	_expect(lead >= 60, "one second to read the ice before contact: " + str(lead))
	print("GORGE_VIEW ", lead, " frames")
	await _frames(180)
	for fault in failures: push_error(fault)
	if failures.is_empty(): print("FIRST_LIGHT_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)
