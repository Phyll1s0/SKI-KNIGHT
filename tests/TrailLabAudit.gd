extends Node2D

# Exercise the overlay with throwaway credentials and all five save slots.
# This scene must never touch a player's own profile or local verifier.
var failed := false


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or TrailLab.configured():
		get_tree().quit(2)
		return
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failed = true
		print("LAB_FAIL ", what)


func _credentials() -> String:
	var pin := "%08d" % randi_range(10240000, 99870000)
	var salt := Crypto.new().generate_random_bytes(16).hex_encode()
	var document := ConfigFile.new()
	document.set_value("access", "verifier", (salt + ":" + pin).sha256_text())
	document.set_value("access", "salt", salt)
	document.save("user://.trail-lab.cfg")
	return pin


func _key(code: int, value := 0) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	event.physical_keycode = code
	event.unicode = value
	Input.parse_input_event(event)
	await _frames(2)
	var release := event.duplicate()
	release.pressed = false
	Input.parse_input_event(release)
	await _frames(2)


func _type_digits(code: String) -> void:
	for c in code:
		await _key(c.unicode_at(0), c.unicode_at(0))


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _settle() -> void:
	for i in 225:
		if not SceneManager.is_transitioning() and TrailLab.pending.is_empty():
			break
		await _frames(1)
	await _frames(36)
	_check(not get_tree().paused and not SceneManager.is_transitioning(), "transition ended")


func _slots() -> Array:
	var slots := []
	for n in range(1, SaveSystem.SLOT_COUNT + 1):
		var file := SaveSystem.slot_path(n)
		slots.append(FileAccess.get_sha256(file) if FileAccess.file_exists(file) else "")
	return slots


func _run() -> void:
	var pin := _credentials()
	TrailOptions.values.titles = false
	var world := preload("res://scenes/maps/IntroCabin.tscn").instantiate()
	world.area_title = ""
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await _frames(54)
	for n in range(1, SaveSystem.SLOT_COUNT + 1):
		SaveSystem.select_slot(n)
		GameManager.gold = 17 * n
		SaveSystem.save()
	var before := _slots()
	_check(not before.has("") and before.size() == 5, "five test journeys")
	var overlay = world.get_node("HUD/DeveloperOverlay")
	await _key(KEY_F9)
	await _type_digits(pin.left(-1))
	await _key(KEY_ENTER)
	_check(not GameManager.developer_mode_enabled and overlay._secret.is_empty(), "invalid attempt")
	await _type_digits(pin)
	_check(overlay._mask.text == "•".repeat(pin.length()), "mask")
	PlaytestTelemetry.start_new_save_session()
	var events := PlaytestTelemetry.events.size()
	var baseline := SaveSystem.capture_progress().duplicate(true)
	await _key(KEY_ENTER)
	if not GameManager.developer_mode_enabled:
		print("LAB_FAIL unable to open")
		get_tree().quit(1)
		return
	_check(not PlaytestTelemetry.session_active, "suspend normal telemetry")
	var menu = overlay._screen
	menu._set_filter("首领")
	_check(menu._found.size() == 4, "four duels")
	menu._search("岚爪")
	_check(menu._found.size() == 1, "region and target search")
	menu._favorite()
	_check(TrailLab.favorites.size() == 1, "favorite")
	await _key(KEY_F7)
	await _key(KEY_F4)
	_check(
		GameManager.evolution_count == 3 and not GameManager.has_story_flag("boss1_defeated"),
		"loadout leaves opponents intact"
	)
	await _key(KEY_F11)
	await _key(KEY_ENTER)
	await _settle()
	var scene = get_tree().current_scene
	_check(GameManager.current_room_id == "star_vault" and GameManager.developer_invulnerable, "arrive immune")
	var rider = scene.get_node("Player")
	rider.take_damage(9999)
	_check(not rider._is_dead and rider.is_on_floor(), "arrival floor")
	StoryLogManager.record_entry("lab_entry", "试滑", "试滑手记", "", "纸条", false)
	SaveSystem.select_slot(1)
	SaveSystem.save()
	SaveSystem.save_room_progress_only()
	SaveSystem.save_equipment_drops_only()
	SaveSystem.delete_save()
	_check(
		not SaveSystem.load_save() and SaveSystem.active_slot == 5 and _slots() == before,
		"protected save operations"
	)
	await _key(KEY_F11)
	_check(not GameManager.developer_invulnerable, "immunity toggle")
	rider.die()
	await _frames(104)
	await _settle()
	_check(
		(
			not is_instance_valid(scene)
			and GameManager.current_room_id == "star_vault"
			and GameManager.developer_mode_enabled
		),
		"death retry"
	)
	GameManager.set_story_flag("boss1_defeated")
	await _key(KEY_F10)
	await _settle()
	_check(
		not GameManager.has_story_flag("boss1_defeated") and GameManager.current_room_id == "star_vault",
		"fight restart"
	)
	await _key(KEY_F8)
	await _settle()
	_check(
		GameManager.gold == baseline.gold and not StoryLogManager.is_read("lab_entry"),
		"bookmark restores story and purse"
	)
	await _key(KEY_F2)
	_check(GameManager.gold == baseline.gold + 500, "edit purse")
	await _key(KEY_F5)
	await _settle()
	_check(GameManager.gold == baseline.gold, "undo")
	TrailLab.jump_to("ForestPost:房间:long_wick")
	await _settle()
	_check(
		GameManager.current_room_id == "long_wick" and get_tree().current_scene.get_node("Player").is_on_floor(),
		"dynamically mounted hillside"
	)
	TrailLab.back()
	await _settle()
	_check(get_tree().current_scene.scene_file_path == baseline.current_scene, "location history")
	TrailLab.tweak("kit")
	for id in SnowOathManager.OATH_ORDER:
		_check(SnowOathManager.is_unlocked(id), "test kit unlocks " + id)
	TrailLab.leave()
	await _settle()
	_check(
		not GameManager.developer_mode_enabled and TrailLab.history.is_empty() and TrailLab.favorites.is_empty(),
		"clean exit"
	)
	_check(
		PlaytestTelemetry.session_active and PlaytestTelemetry.events.size() == events, "resume normal telemetry"
	)
	var restored := SaveSystem.capture_progress()
	for k in baseline:
		_check(restored.get(k) == baseline[k], "restore " + k)
	_check(_slots() == before, "five original files after leaving")
	PlaytestTelemetry.discard_session()
	_check(TrailLab.unlock(pin), "second session")
	TrailLab.tweak("gold")
	TrailLab.abandon()
	_check(
		GameManager.gold == baseline.gold and not GameManager.developer_mode_enabled and _slots() == before,
		"menu abandonment"
	)
	if not failed:
		print("TRAIL_LAB_AUDIT_OK")
	get_tree().quit(int(failed))
