extends "res://tests/RidgeRide.gd"

const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Press := preload("res://scripts/patrol/ResinRun.gd")
const Chase := preload("res://scripts/patrol/HareTrail.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Lock := preload("res://scripts/patrol/TideLatch.gd")
const Jets := preload("res://scripts/patrol/WaterSteps.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	var start := SaveSystem.capture_progress().duplicate(true)
	await _cross()
	SaveSystem.apply_progress(start, true)
	await _rollers()
	for helmet in [true, false]:
		SaveSystem.apply_progress(start, true)
		await _latches(helmet)
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("VALLEY_CROSSINGS_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _surface(x: float) -> int:
	var toe: Vector2 = _map.active.to_global(Land.foot(_room.ground, x))
	for patch: Patch in _rider.snow_patches:
		if patch.touches(toe):
			return patch.kind
	return -1


func _cross() -> void:
	GameManager.set_story_flag(Gifts.LAMP.part)
	GameManager.set_story_flag(Gifts.LAMP.service)
	await _load_hill("ForestPost")
	await _arrive("lantern_tarn", 7540)
	_expect(not GameManager.has_story_flag(Chase.HOME) and _surface(4962) == Patch.POWDER,
			"visiting the shore first does not pack the snow")
	await _arrive("night_green", 7770)
	await _jump(_room.sections[2].bridge, 1)
	await _coast(9470, true)
	await _jump(_room.hare_run, -1)
	await _coast(8700, true)
	Input.action_press("brake")
	await _frames(30)
	_release()
	var nest := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(GameManager.has_story_flag(Chase.FOUND) and not GameManager.has_story_flag(Chase.HOME),
			"the high turn shelters the kit")
	await _leave_hill()
	SaveSystem.apply_progress(nest, true)
	await _load_hill("ForestPost")
	_expect(Gifts.hint(Gifts.LAMP).contains("望月湖肩"), "the lens remembers which shore to visit")
	await _arrive("lantern_tarn", 6200)
	Input.action_press("brake")
	await _frames(380)
	_release()
	_expect(not GameManager.has_story_flag(Chase.HOME) and _surface(6063) == Patch.POWDER,
			"waiting below the bridge cannot complete the escort")
	await _arrive("lantern_tarn", 6430)
	await _jump(_room.hare_run, 1)
	await _coast(6580, true)
	await _jump(_room.sections[1].bridge, 1)
	await _coast(7350, true)
	Input.action_press("brake")
	await _frames(405)
	_release()
	_expect(GameManager.has_story_flag(Chase.HOME) and _surface(4962) == Patch.TRACK and _surface(6063) == Patch.TRACK,
			"the east recovery ledge rejoins the live bridge")
	_expect(_surface(1967) == Patch.POWDER, "the unrelated drift before the crossing stays soft")
	_expect(Gifts.hint(Gifts.LAMP).contains(Gifts.LAMP.move), "the lens returns to bell finding")
	var home := SaveSystem.read_slot(SaveSystem.active_slot)
	await _leave_hill()

	# The regular west approach also works if the skier outruns the guide.
	SaveSystem.apply_progress(nest, true)
	await _load_hill("ForestPost")
	await _arrive("lantern_tarn", 4035)
	await _jump(_room.sections[1].bridge, 1)
	await _coast(7130)
	await _frames(100)
	_expect(GameManager.has_story_flag(Chase.HOME), "the high road brings the pair together")
	await _leave_hill()
	SaveSystem.apply_progress(home, true)
	await _load_hill("ForestPost")
	await _arrive("night_green", 7340)
	_expect(_surface(7310) == Patch.TRACK and _surface(9088) == Patch.TRACK and _surface(14075) == Patch.POWDER,
			"return to a faster lower road at the first bridge")
	await _leave_hill()


func _rollers() -> void:
	await _load_hill("ForestPost")
	await _arrive("blue_pith", 2450)
	_expect(Gifts.hint(Gifts.KITE).contains("背阴松坡"), "the empty press names the first tap")
	await _jump(_room.press, 1)
	await _frames(115)
	_expect(_surface(3829) == Patch.POWDER, "an empty press cannot cut the valley")
	await _arrive("amber_west", 625)
	await _coast(1450, true)
	_expect(_surface(1602) == Patch.POWDER, "the first low pass is still soft")
	await _arrive("amber_west", 755)
	await _jump(_room.press, 1)
	await _coast(3850)
	_expect(_surface(1602) == Patch.TRACK and _surface(3348) == Patch.TRACK, "the first wheel spans the hollow")
	GameManager.set_story_flag("north_resin")
	await _arrive("blue_pith", 2450)
	await _jump(_room.press, 1)
	_expect(_surface(5306) == Patch.POWDER, "the last drift waits for the rim")
	await _coast(5910)
	_expect(_surface(3829) == Patch.TRACK and _surface(5306) == Patch.TRACK, "resin from the first tap fuels the well")
	GameManager.set_story_flag("heart_oil")
	await _arrive("turn_apron", 2510)
	_expect(Gifts.hint(Gifts.KITE).contains("向阳树脊"), "the boiler still needs sun wax")
	await _leave_hill()
	GameManager.set_story_flag("sun_tree_tap")
	await _load_hill("ForestPost")
	await _arrive("turn_apron", 2210)
	await _coast(2495)
	await _jump(_room.press, 1)
	await _coast(6050)
	_expect(_surface(5545) == Patch.TRACK and GameManager.player_hp == GameManager.player_max_hp,
			"the ramp catches a fast exit at the boiler")
	_expect(not GameManager.has_story_flag("winter_wax") and not GameManager.has_story_flag(Press.WAX),
			"pressing the snow cannot light the fire or take the reward")
	GameManager.set_story_flag(Press.WAX)
	await _arrive("amber_west", 435)
	_expect(_surface(1602) == Patch.POWDER and Gifts.hint(Gifts.KITE).contains("松脂蜡"),
			"fresh snow, and a new use for the old wax")
	await _coast(2060)
	_expect(_surface(1602) == Patch.TRACK, "waxed skis can release the wheel from below")
	await _leave_hill()


func _ride_ice(x: float, expected: Vector2) -> void:
	await _arrive("high_tide", x)
	Input.action_press("brake")
	Input.action_press("jump")
	await _frames(2)
	await _land()
	Input.action_press("brake")
	await _frames(112)
	var rest := expected + Vector2.RIGHT * (x - Lock.LOW.x)
	_expect(_foot().distance_to(rest) < 4 and _rider.is_on_floor(), "ride from " + str(x) + " to " + str(rest))


func _latches(helmet: bool) -> void:
	if helmet:
		EquipmentManager.equip(EquipmentManager.Slot.HELMET)
	await _load_hill("RimeWorks")
	await _ride_ice(Lock.LOW.x, Lock.LOW)
	await _arrive("narrows", 9420)
	_expect(Gifts.hint(Gifts.WHEEL).contains("冻浦码头"), "the first bank is on the helmet card")
	await _coast(10250, true)
	_expect(not GameManager.has_story_flag(Lock.INLET), "passing the flags below cannot ram the ice above")
	if helmet:
		# Miss at speed before learning the ice brake. Turn back on the
		# snow beneath the latch, then jump from the moving approach.
		await _arrive("narrows", 6950)
		await _coast(9470)
		Input.action_press("brake")
		await _frames(45)
		_release()
		await _coast(7750)
		await _coast(8300)
		Input.action_press("move_right")
		Input.action_press("jump")
		await _frames(2)
		await _land()
		_expect(_on(_room.tide_bank), "recover the high line on the next approach")
		await _coast(10320, true)
	else:
		await _arrive("narrows", 8430)
		await _jump(_room.tide_bank, 1)
		await _coast(9880, true)
		_expect(not GameManager.has_story_flag(Lock.INLET) and _on(_room.tide_bank),
				"brake on a level bank without the first keeper's turn")
		await _swing(1)
	var gate := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(GameManager.has_story_flag(Lock.INLET) and not GameManager.has_story_flag(Lock.OUTLET),
			"one broken latch opens only the outward current")
	await _leave_hill()
	SaveSystem.apply_progress(gate, true)
	await _load_hill("RimeWorks")
	await _ride_ice(Lock.LOW.x + (113 if helmet else 0), Lock.CREST)
	_expect(Gifts.hint(Gifts.WHEEL).contains("满潮口"), "the helmet remembers the far bank")
	await _jump(_room.tide_bank, -1)
	if helmet:
		await _coast(12110, true)
	else:
		await _coast(12620, true)
		_expect(not GameManager.has_story_flag(Lock.OUTLET), "without a helmet the return sluice waits for a cut")
		await _swing(-1)
	_expect(GameManager.has_story_flag(Lock.OUTLET) and GameManager.player_hp == GameManager.player_max_hp,
			"land above the lamps and run west without injury")
	await _arrive("narrows", 6600)
	_expect(Gifts.hint(Gifts.WHEEL).contains(Gifts.WHEEL.home), "the original helmet lesson returns")
	var flowing := false
	for jet in _map.active.get_children():
		if jet is Jets and jet.feed == Lock.OUTLET and jet.way == -1:
			flowing = jet.is_physics_processing()
	_expect(flowing and not GameManager.has_story_flag("narrows_return_plank") and
			not GameManager.has_story_flag("clock_hour"), "the current leaves the ferry and the tidal clock alone")
	await _leave_hill()
