extends "res://tests/RidgeRide.gd"

const Light := preload("res://scripts/patrol/NeedleLight.gd")
const Wake := preload("res://scripts/patrol/WhaleWake.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	TrailOptions.values.input_hints = true
	EquipmentManager.ensure_departure_goggles()
	await _load_hill("RimeWorks")
	await _arrive("lamp_well", 5060)
	await _coast(5620)
	var rig: Light = _map.active.get_node("NeedleLight")
	_expect(_on(_room.ground) and not rig._lit, "ski under the shade without a cut")
	for way in [-1, 1]:
		var bank: PackedVector2Array = _room.lampshade.banks[int(way < 0)]
		var edge: float = bank[-1 if way > 0 else 0].x
		await _on_snow(bank, edge - way * 168)
		var hp := GameManager.player_hp
		await _frames(3)
		Input.action_press("move_right" if way > 0 else "move_left")
		Input.action_press("jump")
		await _frames(4)
		Input.action_release("jump")
		await _land()
		_expect(_on(_room.lampshade.rim) and hp == GameManager.player_hp, "tap from rest on either lip")
	_mapped_floor(_map, "lamp_well", _room.origin + Light.REST, true, "stand on the light")
	Input.action_press("brake")
	await _frames(23)
	_expect(rig._warm, "the top is ready")
	Input.action_press("jump")
	await _frames(8)
	_expect(rig._bank >= 0 and not GameManager.has_story_flag(Light.EYE), "no reward in midair")
	await _arrive("lamp_well", 5350)
	_expect(not rig._warm and rig._bank < 0 and not GameManager.has_story_flag(Light.EYE),
			"no launch or flag carried through a door")
	for way in [-1, 1]:
		await _ascend(way, rig)
		_expect(SaveSystem.read_slot(SaveSystem.active_slot).story_flags.get(Light.EYE, false),
				"only the high landing lights the whale")
	GameManager.set_story_flag("pilot_signal")
	await _tap(rig, false)
	GameManager.set_story_flag("lamp_glove")
	await _tap(rig, true)
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("MoonTraverse")
	for key in Wake.HEIGHTS:
		await _arrive(key, Wake.HEIGHTS[key][0])
		var bow := _map.active.get_node("WhaleWake") as Wake
		_expect(bow._sky.paired and bow._early, "the second silhouette returns at " + key)
		_expect(not GameManager.has_story_flag(Wake.memory(key)), "still have to cross the lake")
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("NEEDLE_LIGHT_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _tap(rig: Light, together: bool) -> void:
	# Settle away from the shade and step down with no brake held.
	await _arrive("lamp_well", 5350)
	_rider.travel_rescue_passage(_room.origin + Light.REST + Vector2.UP * 37)
	await _frames(23)
	_expect(_on(_room.lampshade.rim) and not rig._warm, "need a real press")
	Input.action_press("brake")
	await _frames(3)
	_expect(rig._warm == together, "only the matching shade and signal give a quick press")
	_release()


func _ascend(way: int, rig: Light) -> void:
	var direction := "move_right" if way > 0 else "move_left"
	await _arrive("lamp_well", Light.HOME - way * 390)
	var hp := GameManager.player_hp
	_rider.velocity.x = 561 * way
	await _coast(Light.HOME - way * 108)
	Input.action_press(direction)
	Input.action_press("attack")
	await _frames(3 if way > 0 else 28)
	Input.action_release("attack")
	Input.action_press("jump")
	await _frames(5)
	Input.action_release("jump")
	await _land()
	_expect(_on(_room.lampshade.rim), "close cut or late jump to lamp")
	Input.action_press("brake")
	await _frames(16)
	_expect(rig._warm, "ready for the high arc")
	# Fold back towards the side we came from.
	Input.action_press("move_right" if way < 0 else "move_left")
	Input.action_press("jump")
	await _frames(6)
	_release()
	await _land()
	var shelf: PackedVector2Array = _room.lampshade.banks[2 if way > 0 else 3]
	_expect(_on(shelf) and GameManager.player_hp == hp, "change direction on the bronze rim")
