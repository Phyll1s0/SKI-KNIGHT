extends "res://tests/SnowLoadAudit.gd"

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
	var worn := await _ride("worn", true)
	runner.travel_rescue_passage(lane.to_global(Vector2(DROP_X, 536)))
	await _frames(6)
	var old_id := runner.get_instance_id()
	runner.die()
	var dropped: Dictionary = SaveSystem.read_slot(slot)
	_expect(dropped.pending_equipment_drops.size() == KIT.size(), "death persists all four drops")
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


func _arrival() -> void:
	await SceneManager.scene_transition_finished
	await _frames(8)
	runner = SceneManager.current_rider()
	_expect(get_tree().current_scene.scene_file_path == CABIN and runner.is_on_floor(), "arrive at the same camp")


func _check_drops(saved: Array) -> void:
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
