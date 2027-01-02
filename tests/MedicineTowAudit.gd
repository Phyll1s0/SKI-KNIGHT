extends "res://tests/RidgeRide.gd"

const Hall := preload("res://scripts/systems/HaulGallery.gd")
const Tow := preload("res://scripts/systems/MedicineTow.gd")
var _hall: Hall
var _tow: Tow


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.input_hints = true
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	await _open()
	await _start_at(Tow.TRESTLE)
	_expect(InteractionFocus.idle_caption == Tow.CUES[Tow.TRESTLE], "the bell under the bridge")
	await _jump_for(1, _tow._right[Tow.TRESTLE])
	_expect(InteractionFocus.focused == _map.get_node("StorySteleDeepLock"), "the lower loop reaches the inscription")
	await _start_at(Tow.SLED)
	_expect(_tow._offer == Tow.FREE and not _tow._grips[Tow.SLED].visible, "no going up before the brake")
	Input.action_press("jump")
	await _frames(5)
	_expect(_tow._lift == Tow.FREE, "the unpowered sled does not catch a normal jump")
	await _on_snow(_hall.ground, 3730)
	_press_interact()
	await _frames(15)
	_expect(GameManager.has_story_flag(Hall.RELEASE) and _tow._grips[Tow.SLED].visible, "one brake drives both lifts")
	_expect(not _tow._grips[Tow.TWIN].visible, "a running winch is not the double loop")
	await _start_at(Tow.SLED)
	await _jump_for(-1, _tow._left[Tow.SLED])
	await _start_at(Tow.SLED)
	Input.action_press("jump")
	await _frames(4)
	_rider.travel_rescue_passage(_rider.global_position + Vector2.RIGHT * 9)
	_release()
	await _frames(2)
	_expect(_tow._lift == Tow.FREE and not _tow._held, "a tiny reset drops the line too")
	await _leave_hill()
	await _pair_keepsake("RimeWorks", "lamp_well", Tow.Grip.KNOT)
	await _open()
	await _start_at(Tow.TWIN)
	_expect(_tow._grips[Tow.TWIN].visible and _tow._offer == Tow.TWIN, "the saved loop reaches down to the shaft")
	await _jump_for(0, _tow._right[Tow.TWIN])
	_expect(not StoryLogManager.is_read(Hall.PRINT) and InteractionFocus.focused == _hall.get_node("Camera"),
			"the loop sets down beside the camera, without taking the plate")
	_press_interact()
	await _frames(8)
	_expect(StoryLogManager.is_read(Hall.PRINT), "take the glass")
	GameManager.set_story_flag(Hall.RELEASE, false)
	_expect(not _tow._grips[Tow.SLED].visible and not _tow._grips[Tow.TWIN].visible, "neither rope bypasses a lock")
	await _leave_hill()
	for note in failures:
		push_error(note)
	if failures.is_empty():
		print("MEDICINE_TOW_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _open() -> void:
	await _load_hill("GlacierMaze")
	_hall = _map.get_node("HaulGallery")
	_tow = _hall.get_node("MedicineTow")
	_room = {"origin":_hall.global_position, "id":Hall.BASIN}


func _foot() -> Vector2:
	return _hall.to_local(_rider.global_position + BOOTS)


func _start_at(index: int) -> void:
	await _on_snow(_tow._banks[index], _tow._grips[index].position.x)


func _jump_for(way: int, bank: PackedVector2Array) -> void:
	if way:
		Input.action_press("move_left" if way < 0 else "move_right")
	Input.action_press("jump")
	await _frames(5)
	_expect(_tow._held, "hold the loop")
	_release()
	await _land()
	await _frames(47)
	_expect(_on(bank) and _rider.hp == GameManager.player_max_hp, "the skis settle on the chosen bank")
