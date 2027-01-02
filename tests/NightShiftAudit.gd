extends "res://tests/RidgeRide.gd"

const Shift := preload("res://scripts/patrol/NightShift.gd")
const Wheel := Shift.Gifts.WHEEL
const ROOM := "hammer_crypt"
var _works: Shift


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	var start := SaveSystem.capture_progress().duplicate(true)
	await _visit(2290)
	await _misses()
	await _strike_and_stamp()
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _visit(5230)
	await _turn_and_return()
	await _call_back()
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _visit(4390)
	await _revisit()
	await _leave_hill()
	SaveSystem.apply_progress(start, true)
	await _visit(3200)
	await _helmet()
	await _leave_hill()
	SaveSystem.apply_progress(start, true)
	await _visit(4300)
	await _manual()
	await _leave_hill()
	for problem in failures:
		push_error(problem)
	if failures.is_empty():
		print("NIGHT_SHIFT_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _visit(x: float) -> void:
	await _load_hill("ChimeFault")
	await _arrive(ROOM, x)
	_works = _map.active.get_node("NightShift")


func _misses() -> void:
	await _coast(4130)
	_expect(_works._phase == 0, "passing the lower road cannot play a note")
	await _arrive(ROOM, 5180)
	await _cut(5675)
	_expect(_works._phase == 0, "the little lantern cannot lead the phrase")
	await _arrive(ROOM, 2970)
	_rider._hurt_control_timer = 0.7
	Input.action_press("attack")
	await _frames(2)
	_release()
	await _frames(70)
	_expect(_works._phase == 0, "the bell cannot sound while staggered")


func _strike_and_stamp() -> void:
	await _arrive(ROOM, 2320)
	await _cut(2862)
	_expect(_works._phase == 1, "a real cut at the crack releases the hammer")
	await _coast(3470)
	await _leap(1, 8)
	_expect(_works._phase == 2 and _works._standing(_works._stamp, _foot(), Shift.HAMMER),
			"a short jump lands on the hammer")
	_expect(not _works._box._unlatched(), "the two big notes cannot open the chest alone")


func _turn_and_return() -> void:
	var hp := GameManager.player_hp
	var money := GameManager.gold
	_expect(_works._phase == 2, "the first two beats persist across a reload")
	await _cut(5675)
	_expect(_works._phase == 3 and not _works._moving, "the hooked lantern now flips the cable")
	await _coast(6735)
	Input.action_press("move_right")
	Input.action_press("jump")
	await _frames(5)
	Input.action_release("jump")
	await _land()
	_expect(_works._aboard and not _works._moving and GameManager.player_hp == hp,
			"the vent carries a forward lean over the patrol")
	Input.action_press("brake")
	await _frames(299)
	await _check_chart()
	Input.action_press("jump")
	await _frames(6)
	Input.action_release("jump")
	_expect(not _rider.is_on_floor(), "a real jump just before the end of the cable")
	await _frames(95)
	_expect(not _works._moving and _works._aboard and not _works._east,
			"holding the brake does not send the basket straight back")
	_expect(_works._box._unlatched() and not _works._box._opened and GameManager.gold == money,
			"reaching the last note only lifts the latch")
	_release()
	await _frames(4)
	Input.action_press("brake")
	await _frames(36)
	_expect(_works._moving, "a fresh brake press can reverse without dropping through the rim")
	await _frames(273)
	Input.action_press("jump")
	await _frames(31)
	Input.action_release("jump")
	await _frames(72)
	_expect(not _works._moving and _works._east and _works._aboard, "ride back to the shaft")
	_release()


func _check_chart() -> void:
	var chart: FullMap = _map.get_node("HUD/Minimap").full_map
	var before := _foot()
	var cradle := _works._basket.position
	chart.open_map()
	await _frames(7)
	_expect(get_tree().paused and chart.visible and _foot().distance_to(before) < 1
			and _works._basket.position.distance_to(cradle) < 1, "chart pauses both traveller and basket")
	chart.close_map()


func _call_back() -> void:
	await _arrive(ROOM, 5220)
	for east in [true, false]:
		var eye := _works._iron.call_bell(east)
		var height := Land.foot(_room.ground, eye.x).y - eye.y
		_expect(height > 29 and height < 85, "recall bell sits above the snow within sword reach")
	var bell := _works._iron.call_bell(true)
	await _coast(bell.x + 112)
	Input.action_press("move_left")
	Input.action_press("attack")
	await _frames(8)
	_release()
	await _frames(334)
	_expect(not _works._east and not _works._moving, "the bell at the empty station can recall the basket")
	await _arrive(ROOM, _works._box.position.x)
	await _frames(5)
	_expect(InteractionFocus.focused == _works._box, "a real interaction opens the prize")
	var amount := GameManager.gold
	_press_interact()
	await _frames(15)
	_expect(_works._box._opened and GameManager.gold == amount + _works._box.data.gold,
			"only the open chest pays")


func _revisit() -> void:
	_expect(_works._phase == 4 and _works._box._opened, "the press and open chest survive re-entry")
	var money := GameManager.gold
	await _arrive(ROOM, _works._iron.call_bell(true).x)
	Input.action_press("brake")
	await _frames(12)
	_expect(not _works._moving, "stopping alone does not summon the empty basket")
	GameManager.set_story_flag(Shift.CUP + "_found")
	GameManager.set_story_flag(Shift.CUP + "_set")
	await _frames(24)
	_expect(_works._moving, "the old two-piece rubbing calls the basket under braking")
	_release()
	_works._box.use_focused()
	_expect(GameManager.gold == money, "the rubbing and the latch never repay the cache")


func _helmet() -> void:
	await _arrive(ROOM, 2320)
	await _cut(2862)
	GameManager.set_story_flag(Wheel.part)
	EquipmentManager.equip(Wheel.slot)
	await _arrive(ROOM, Shift.HEAD)
	Input.action_press("brake")
	await _frames(5)
	_expect(_works._phase == 1, "the unserviced part cannot drive the counterweight")
	GameManager.set_story_flag(Wheel.service)
	await _frames(15)
	_expect(_works._phase == 2 and _on(_room.ground), "a serviced wheel drives the lower pedal")
	_release()


func _manual() -> void:
	var box := _works._box
	for side in [-1, -1, 1, -1]:
		await _on_snow(_room.ground, box.position.x + box.SPAN * side)
		box.use_focused()
		await _frames(4)
	_expect(box._unlatched() and not box._opened and _works._phase == 4,
			"the original pair still unlocks the chest without the crossing")


func _cut(x: float) -> void:
	await _coast(x)
	Input.action_press("move_right")
	Input.action_press("attack")
	await _frames(5)
	Input.action_release("attack")
	await _frames(25)
	_release()


func _leap(way: int, delay: int) -> void:
	Input.action_press("move_right" if way > 0 else "move_left")
	Input.action_press("jump")
	await _frames(5)
	Input.action_release("jump")
	await _frames(delay)
	_release()
	await _land()
