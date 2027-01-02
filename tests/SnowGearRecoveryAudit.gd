extends "res://tests/SnowLoadAudit.gd"

const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const CABIN := "res://scenes/maps/IntroCabin.tscn"
const KIT := [Slot.HELMET, Slot.GOGGLES, Slot.SNOWBOARD, Slot.SUIT]
const DROP_X := 520.0


func _survey() -> void:
	# SnowLoadAudit checks the disposable profile before calling this survey.
	add_child(lane)
	if SaveSystem.has_save() or GameManager.developer_mode_enabled:
		get_tree().quit(2)
		return
	process_mode = PROCESS_MODE_ALWAYS
	lane.position = Vector2(-8000, -3000)
	lane.add_child(Hill.snowline(PackedVector2Array([bed[0], bed[1], Vector2(4200, 810), Vector2(0, 810)])))
	await _journey()
	var map := get_tree().current_scene
	get_tree().current_scene = self
	map.free()
	await _frames(5)
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("SNOW_GEAR_RECOVERY_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _journey() -> void:
	var slot := SaveSystem.active_slot
	GameManager.set_story_flag("village_departure")
	GameManager.set_story_flag("workshop_prism")
	for gift in Gifts.BY_SLOT.values():
		GameManager.set_story_flag(gift.part)
		GameManager.set_story_flag(gift.service)
	for item in KIT:
		EquipmentManager.equip(item)
	for item in [Slot.HELMET, Slot.SUIT, Slot.SNOWBOARD]:
		_rank(item, 2)
	# Keep the measured lane in the same world across real map changes.
	# Enable the existing drop policy only on this instance.
	var camp = load(CABIN).instantiate()
	camp.drop_equipment_on_death = true
	get_tree().root.add_child(camp)
	get_tree().current_scene = camp
	runner = camp.get_node("Player")
	await _frames(8)
	_expect(camp.get_node("SavePointStart").rest_and_save(), "save the fitted kit at camp")
	var original := SaveSystem.read_slot(slot)
	_check_moves(true)
	var worn := await _ride("worn", true)
	runner.travel_rescue_passage(lane.to_global(Vector2(DROP_X, 536)))
	await _frames(6)
	var old_id := runner.get_instance_id()
	GameManager.gold += 9
	GameManager.set_story_flag("unbanked_gear_test")
	runner.die()
	var dropped: Dictionary = SaveSystem.read_slot(slot)
	_expect(dropped.pending_equipment_drops.size() == KIT.size(), "death persists all four drops")
	for key in SaveSystem.GEAR_KEYS.values():
		_expect(dropped.equipment.get(key) == 0, "save the empty slot for " + key)
	_expect(dropped.equipment_progress == original.equipment_progress, "keep all unlocks")
	_expect(dropped.gold == original.gold and dropped.player_hp == original.player_hp
			and dropped.respawn_x == original.respawn_x and dropped.respawn_y == original.respawn_y
			and not dropped.story_flags.has("unbanked_gear_test"), "a drop cannot bank the rest of the run")
	await _arrival()
	_expect(runner.get_instance_id() != old_id, "a new rider inherits the loss after death")
	_check_drops(dropped.pending_equipment_drops)
	var lost := await _ride("lost", false)
	# Continue directly, without an extra rest that could mask stale equipment.
	if not SaveSystem.load_save():
		_expect(false, "continue the same slot while the kit is on the slope")
		return
	await _arrival()
	_check_drops(dropped.pending_equipment_drops)
	_expect(lost.is_equal_approx(await _ride("lost_reload", false)), "restoring the slot does not lend back gear")

	# Ski across the restored pickups. Only their own collection can re-equip the rider.
	runner.travel_rescue_passage(lane.to_global(Vector2(DROP_X - 240, 536)))
	await _frames(6)
	Input.action_press("move_right")
	await _frames(65)
	Input.action_release("move_right")
	_check_moves(true)
	_expect(lane.to_local(runner.global_position).x > DROP_X + 40 and GameManager.pending_equipment_drops.is_empty(),
		"pass every pickup and reclaim the kit")
	var reclaimed := SaveSystem.read_slot(slot)
	_expect(reclaimed.pending_equipment_drops.is_empty() and reclaimed.equipment == original.equipment,
		"the last pickup saves the full kit and clears the drop list")
	_expect(worn.is_equal_approx(await _ride("reclaimed", true)), "the live rider regains the original handling")
	if not SaveSystem.load_save():
		_expect(false, "continue the pickup save")
		return
	await _arrival()
	_expect(SaveSystem.active_slot == slot and get_tree().get_nodes_in_group("equipment_pickup").is_empty(),
		"no duplicate drops on the same journey")
	_expect(worn.is_equal_approx(await _ride("reclaimed_reload", true)), "reloading does not stack the fittings")
	_check_moves(true)
	await _displaced_gear(dropped)
	await _legacy_gear(dropped)


func _check_moves(worn: bool) -> void:
	for gift in Gifts.BY_SLOT.values():
		var stays: bool = gift.slot in [Slot.SNOWBOARD, Slot.SWORD]
		_expect(Gifts.earned(gift) and Gifts.active(gift) == (stays or worn),
			"losing gear suspends only its own lesson " + gift.name)


func _displaced_gear(dropped: Dictionary) -> void:
	# A removed map and a nested scene both have positions, but neither is
	# ever a journey's current scene. A real drop on another hill must stay.
	const REMOTE := SaveSystem.ICE_CAVE_SCENE
	var old := dropped.duplicate(true)
	var remote: Dictionary
	for item in old.pending_equipment_drops:
		match int(item.slot):
			Slot.GOGGLES:
				item.scene_path = "res://scenes/maps/NoLongerHere.tscn"
			Slot.HELMET:
				item.scene_path = "res://scenes/maps/SurveyLake.tscn"
			Slot.SUIT:
				item.scene_path = REMOTE
				remote = item.duplicate(true)
	if not SaveSystem._write_slot(old) or not SaveSystem.load_save():
		_expect(false, "continue gear left in an unreachable scene")
		return
	await _arrival()
	_expect(EquipmentManager.has_equipment(Slot.GOGGLES) and EquipmentManager.has_equipment(Slot.HELMET),
		"unreachable gear returns to the camp despite stale coordinates")
	var camp := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(camp.pending_equipment_drops.size() == 2 and GameManager.get_pending_equipment_drops(REMOTE) == [remote],
		"both valid slopes keep their drops at the original coordinates")
	_expect(not EquipmentManager.has_equipment(Slot.SNOWBOARD) and not EquipmentManager.has_equipment(Slot.SUIT),
		"no early return of located gear")


func _legacy_gear(dropped: Dictionary) -> void:
	# Older journals can name goggles without saying where they fell.
	# They must follow a repaired fire on the first Continue. The other
	# items have valid slope positions but no unique keys.
	var records: Array = dropped.pending_equipment_drops.duplicate(true)
	var old := dropped.duplicate(true)
	old.respawn_y += 160
	old.pending_equipment_drops = records
	for item in records:
		match int(item.slot):
			Slot.GOGGLES:
				item.erase("scene_path")
				item.erase("x")
				item.erase("y")
				item.id = "old-pair"
			Slot.HELMET:
				item.erase("id")
			_:
				item.id = "old-pair"
	if not SaveSystem._write_slot(old) or not SaveSystem.load_save():
		_expect(false, "continue a pre-location drop ledger")
		return
	await _arrival()
	_expect(EquipmentManager.has_equipment(Slot.GOGGLES) and GameManager.pending_equipment_drops.size() == 3,
		"recover only the unplaced pair at the camp")
	var ids := {}
	for item in GameManager.pending_equipment_drops:
		var key: String = item.get("id", "")
		_expect(not key.is_empty() and not ids.has(key), "every surviving drop has its own key")
		ids[key] = true
	runner.travel_rescue_passage(lane.to_global(Vector2(DROP_X - 240, 536)))
	await _frames(6)
	Input.action_press("move_right")
	await _frames(65)
	Input.action_release("move_right")
	var recovered := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(GameManager.pending_equipment_drops.is_empty() and recovered.pending_equipment_drops.is_empty(),
		"collect old and unnamed drops exactly once")
	if not SaveSystem.load_save():
		_expect(false, "continue a recovered legacy save")
		return
	await _arrival()
	_expect(get_tree().get_nodes_in_group("equipment_pickup").is_empty(), "no restored ghost gear")
	for part in KIT:
		_expect(EquipmentManager.has_equipment(part), "all lost pieces worn after another launch")


func _arrival() -> void:
	await SceneManager.scene_transition_finished
	await _frames(8)
	runner = SceneManager.current_rider()
	_expect(get_tree().current_scene.scene_file_path == CABIN and runner.is_on_floor(), "arrive at the same camp")


func _check_drops(saved: Array) -> void:
	_check_moves(false)
	var ids := {}
	for item in saved:
		ids[int(item.slot)] = item.id
	_expect(ids.size() == KIT.size() and GameManager.pending_equipment_drops == saved, "same pending drops")
	for pickup in get_tree().get_nodes_in_group("equipment_pickup"):
		_expect(pickup.runtime_drop and pickup.drop_id == ids.get(pickup.slot), "restore each pickup once")
		ids.erase(pickup.slot)
	_expect(ids.is_empty(), "all lost gear is recoverable")
	for item in KIT:
		_expect(not EquipmentManager.has_equipment(item) and EquipmentManager.has_unlocked(item), "lost, not locked")


func _ride(stage: String, equipped: bool) -> Vector4:
	var ice := Patch.place(lane, runner, bed, 2100, 2000, Patch.ICE)
	await _begin(840, 1)
	await _frames(24)
	var start := runner.global_position.x
	await _frames(12)
	var glide := (runner.global_position.x - start) * Engine.physics_ticks_per_second / 12.0
	_expect(runner._underfoot() == ice and absf(glide - (730 if equipped else 580)) < 0.1,
		stage + ": measure the board's speed cap by distance on blue ice")
	ice.free()

	var rocks := Patch.place(lane, runner, bed, 2100, 340, Patch.SCREE)
	await _begin(174, 1)
	await _frames(1)
	var before := runner.velocity.x
	await _frames(1)
	var impact := before - runner.velocity.x
	_expect(runner._underfoot() == rocks and absf(impact - (44.16 if equipped else 184.0)) < 0.1,
		stage + ": the helmet, felt and suspension absorb a single rock strike")
	rocks.free()

	var water := Patch.place(lane, runner, bed, 2100, 620, Patch.SLUSH)
	await _begin(308, 1)
	for tick in 150:
		await get_tree().physics_frame
		if lane.to_local(runner.global_position).x >= 2410:
			break
	var exit_speed := runner.velocity.x
	_expect(runner.is_on_floor() and runner._underfoot() == null and absf(exit_speed - 354) < 6,
		stage + ": the wax stays on the starter pair too")
	await _frames(8)
	var gain := runner.velocity.x - exit_speed
	_expect(absf(gain - (96.0 if equipped else 49.92)) < 0.1, stage + ": acceleration over eight dry ticks")
	Input.action_release("move_right")
	water.free()
	print("GEAR_RIDE %s ice=%.2f impact=%.2f exit=%.2f gain=%.2f" % [stage, glide, impact, exit_speed, gain])
	return Vector4(glide, impact, exit_speed, gain)
