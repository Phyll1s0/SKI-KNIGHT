extends "res://tests/SpineWeaveAudit.gd"

# Old saves can resume at the lower control rather than the switchback.
# Only the upstream part is provided by the fixture: the skier must operate
# the control, take the original wind / lift, and open both ends on skis.
const DRIVES := [
	["RimeWorks", "horsehead", "wheel_loft", "head_gate", "spill_ice"],
	["WindAbbey", "weather_tower", "wind_clutch", "sail_spindle", "storm_walk"],
	["ChimeFault", "empty_cage", "chain_drum", "clockwell", "undertone"],
	["MoonTraverse", "ring_seat", "axle_ledge", "east_eye", "crossbeam"],
]


func _run() -> void:
	if DisplayServer.get_name() != "headless" or GameManager.developer_mode_enabled \
			or not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or SaveSystem.has_save():
		get_tree().quit(2)
		return
	get_tree().current_scene = null
	for task in DRIVES:
		label = task[0] + "/" + task[1]
		await _relay(task[0], task[1], task[2], task[3], task[4])
	_hold([])
	_expect(trips == DRIVES.size(), "incomplete relay coverage: %d" % trips)
	for problem in failures:
		push_error(problem)
	if failures.is_empty():
		print("DRIVE_RELAY_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _relay(area: String, hub: String, gallery: String, upstream: String, ahead: String) -> void:
	var book: Book = load("res://scripts/patrol/%sBook.gd" % Journey.BOOKS[area]).new()
	var yard: Dictionary = book.routes[hub]
	var room: Dictionary = book.routes[gallery]
	var drive: Dictionary = room.stops.filter(func(s): return s.place.x == room.drive_bay)[0]
	var old: Dictionary = yard.stops.filter(func(s): return s.flag == drive.flag)[0]
	_expect(old.needs == drive.needs, label + " mismatched parts")
	if not await _camp(area, yard, old.place.x): return
	var guide := Guide.new()
	guide.attach(self, false)
	# The moon dial belongs to the elevated rim, not the ground below it.
	await guide._approach(old.place)
	if guide.failed: return
	var hatch = guide.map.active.gates[gallery]
	# The caption resolves in _process, not on the physics contact tick.
	await get_tree().process_frame
	await _frames(1)
	_expect(hatch.locked() and not hatch.visible, label + " early shortcut")
	_expect(InteractionFocus.focused == guide.map.active.marks[old.flag], label + " cannot reach original control")
	await guide.use(old.flag, false)
	if guide.failed: return
	_expect(hatch.locked() and not hatch.visible, label + " free turn without part")
	GameManager.set_story_flag(old.needs)
	await guide.use(old.flag)
	if guide.failed: return
	_expect(not hatch.locked() and hatch.visible, label + " lower latch")
	_expect(SaveSystem._read_slot().get("story_flags", {}).get(drive.flag, false), label + " unsaved")
	if area == "ChimeFault": await guide._ride_chain()
	await guide.door(gallery)
	if guide.failed: return
	await get_tree().process_frame
	await _frames(1)
	var hill = guide.map.active
	_expect(not hill.gates[ahead].locked(), label + " onward locked")
	_expect(not hill.gates[upstream].locked(), label + " upstream locked")
	_expect(hill.marks[drive.flag].taken and not hill.marks[drive.flag].can_focus(), label + " double operation")
	if not await _cross(hub) or not await _cross(gallery): return
	print("RELAY_BERTH ", label, " / ", gallery, " hp=", GameManager.player_hp)
	trips += 1
