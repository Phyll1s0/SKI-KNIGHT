extends "res://tests/SkiTraversalAudit.gd"

const BOARD := EquipmentManager.Slot.SNOWBOARD
const HELMET := EquipmentManager.Slot.HELMET
const LENS := EquipmentManager.Slot.GOGGLES
const SUIT := EquipmentManager.Slot.SUIT

func _effects(page: Control) -> String:
	var lines := PackedStringArray()
	for cell in page.rows.find_children("*", "Label", true, false):
		lines.append(cell.text)
	return " ".join(lines)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _bonuses() -> Array:
	return [
		EquipmentManager.max_speed_bonus(), EquipmentManager.attack_range_bonus(),
		EquipmentManager.attack_damage_bonus(), EquipmentManager.fall_damage_reduction(),
		EquipmentManager.collision_damage_reduction(), EquipmentManager.collision_damage_mult(),
		EquipmentManager.has_lighting(), EquipmentManager.is_cold_proof()
	]


func _gear_roundtrip() -> void:
	# The starter board has wax but no shop speed bonus.
	EquipmentManager.equip(BOARD)
	_expect(EquipmentManager.max_speed_bonus() == 150.0, "shop runners fitted before save")
	var original := SaveSystem.active_slot
	var equipped := EquipmentManager.equipment_level.duplicate()
	var available := EquipmentManager.unlocked_level.duplicate()
	var effects := _bonuses()
	for i in range(1, SaveSystem.SLOT_COUNT + 1):
		SaveSystem.select_slot(i)
		SaveSystem.save()
		for slot in EquipmentManager.Slot.values():
			EquipmentManager.unequip(slot)
		var disk := SaveSystem._read_slot()
		SaveSystem.apply_progress(disk, true)
		_expect(_bonuses() == effects, "gear bonuses survive disk slot " + str(i))
		for slot in EquipmentManager.Slot.values():
			var worn: Variant = EquipmentManager.equipment_level[slot]
			var owned: Variant = EquipmentManager.unlocked_level[slot]
			_expect(worn is int and worn == equipped[slot], "integer worn level")
			_expect(owned is int and owned == available[slot], "integer unlocked level")
		if i == SaveSystem.SLOT_COUNT:
			var old := disk.duplicate(true)
			old.erase("equipment_progress")
			SaveSystem.apply_progress(old, true)
			_expect(_bonuses() == effects and EquipmentManager.unlocked_level == equipped, "legacy worn gear")
			disk.equipment.snowboard = 0.0
			SaveSystem.apply_progress(disk, true)
			_expect(EquipmentManager.has_unlocked(BOARD) and EquipmentManager.max_speed_bonus() == 0,
				"a dropped board stays unlocked but cannot add speed")
	SaveSystem.select_slot(original)
	SaveSystem.apply_progress(SaveSystem._read_slot(), true)


func _check_fitted_pages() -> void:
	const Bench := preload("res://scripts/ui/RefitBench.gd")
	var bench := Bench.new()
	add_child(bench)
	get_tree().paused = true
	_expect(not get_tree().has_group("gear_reveal"), "loading all five slots never replays upgrades")
	for skill in SkillManager.KEEPER_TURNS:
		SkillManager.unlock(skill)
	for flag in ["cirque_cloud_spurs", "workshop_vane", "workshop_prism", "workshop_lune"]:
		GameManager.set_story_flag(flag)
	bench.open(true)
	bench.slots[BOARD].pressed.emit()
	var page := bench.details
	await _frames(4)
	_expect(page.rows.get_child_count() == 7 and page.rows.get_rect().end.y + 8 <= page.stock.position.y,
		"all seven ski effects fit above the workshop stock")
	_expect("极速 +150" in _effects(page) and "极速 +120" in _effects(page) and not page.action.visible,
		"both speed gains are separate and a fully waxed pair cannot spend again")
	page._select(LENS)
	_expect("雪镜 II" == page.item.text and "+40%" in _effects(page) and "+30%" in _effects(page),
		"the upgraded and fitted lens includes attack and reach")
	GameManager.set_story_flag("refit_felt_2", false)
	page._select(HELMET)
	_expect(page.action.visible and "68%  →  76%" in _effects(page), "liner preview accounts for the existing suspension")
	page.action.pressed.emit()
	await _frames(14)
	var clip = get_tree().get_first_node_in_group("gear_reveal")
	_expect(clip != null and "68%  →  76%" in clip.gain and clip.elapsed < clip.TITLE,
		"the moving crest precedes the new total")
	_press_interact()
	await _frames(1)
	_expect(is_instance_valid(clip) and clip.elapsed > clip.TITLE and not page.visible,
		"fast-forward lands on the caption, not the shop underneath")
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_B
	back.pressed = true
	get_viewport().push_input(back)
	await _frames(15)
	_expect(not is_instance_valid(clip) and get_tree().paused and bench.slots[HELMET].has_focus(),
		"gamepad skip keeps the camp open on the same piece")
	bench.slots[HELMET].pressed.emit()
	_expect("+76%" in _effects(page) and not page.action.visible and
		is_equal_approx(EquipmentManager.knockback_received_multiplier(), 0.24),
		"reading back a fitted helmet matches actual knockback")
	bench.free()
	get_tree().paused = false

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		push_error("RefitJourneyAudit needs a disposable profile")
		get_tree().quit(2)
		return
	var cabin = load("res://scenes/maps/IntroCabin.tscn").instantiate()
	get_tree().root.add_child(cabin)
	get_tree().current_scene = cabin
	await _frames(10)
	var portal = cabin.get_node("DoorPortal")
	var target: String = portal.target_scene
	_expect(InteractionFocus.focused == null, "no prompt competes with the first movement")
	Input.action_press("move_right")
	for frame in 270:
		await get_tree().physics_frame
		if SceneManager.is_transitioning():
			break
	Input.action_release("move_right")
	if not SceneManager.is_transitioning():
		push_error("ground route from the desk to the door is blocked")
		get_tree().quit(1)
		return
	await _frames(106)
	var map = get_tree().current_scene
	_expect(map.scene_file_path == target and SceneManager._chapter.visible and
		SceneManager._chapter.title == "雪山入口" and get_tree().paused and
		SceneManager._overlay.color.a == 1.0, "first crossing holds a full black title")
	var skip := InputEventAction.new()
	skip.action = "ui_accept"
	skip.pressed = true
	get_viewport().push_input(skip)
	await _frames(68)
	_expect(not SceneManager.is_transitioning() and not get_tree().paused, "skip releases the rider")
	_expect(GameManager.discovered_rooms.has(target), "chapter discovery recorded")
	_expect(absf(map.get_node("Player").position.x - map.get_node("FromCabin").position.x) < 1, "entry stays level while idle")
	var rider = map.get_node("Player")
	Input.action_press("move_left")
	await _frames(54)
	Input.action_release("move_left")
	_expect(rider.is_on_floor() and rider.position.x > -480 and rider.position.x < 140 and rider.position.y < 730,
		"skiing towards the village stays on the snowbank: " + str(rider.position))
	Input.action_press("move_left")
	for i in 520:
		await get_tree().physics_frame
		if SceneManager.is_transitioning(): break
	Input.action_release("move_left")
	await _frames(65)
	var village := get_tree().current_scene
	if village.name != &"EndingVillage":
		push_error("first-act village road is not physically reachable")
		get_tree().quit(1)
		return
	_expect(not GameManager.has_story_flag("ending_village_intro_seen") and not village.has_node("ReplyLedger"),"a first-act walk cannot consume the epilogue")
	Input.action_press("move_right")
	for i in 220:
		await get_tree().physics_frame
		if SceneManager.is_transitioning(): break
	Input.action_release("move_right")
	await _frames(200)
	map = get_tree().current_scene
	if map.scene_file_path != target:
		push_error("village road does not lead back to the first pass")
		get_tree().quit(1)
		return
	rider = map.get_node("Player")
	await _ski(rider, 240)
	_expect(rider.position.x > 220, "the snowbank feeds back onto the main track")
	for glyph in "第一二三四五幕雪山入口冰川迷宫暴风高地下窟顶峰":
		_expect(SceneManager._chapter.brush.has_char(glyph.unicode_at(0)), "chapter glyph: " + glyph)
	SceneManager.go_to(target, "FromCabin", true)
	_expect(not SceneManager.is_chapter_intro(), "reloading the same scene skips its title")
	await _frames(70)
	map = get_tree().current_scene
	var p = map.get_node("Player")
	await _ski(p, 1195)
	_expect(EquipmentManager.has_equipment(LENS) and p.position.x > 1150, "first hollow gives the goggles without a jump")
	var chest = map.get_node("HiddenCacheTrainingPeak")
	_expect(not EquipmentManager.refit(BOARD), "cannot refit without wax")
	p.travel_rescue_passage(chest.global_position + Vector2.UP * 12)
	await _frames(6)
	_expect(InteractionFocus.focused == chest, "training cache has focus")
	_press_interact()
	var gold := GameManager.gold
	chest.use_focused()
	_expect(gold == GameManager.gold and EquipmentManager.parts_available(BOARD) == 1, "cache cannot be farmed")
	var point = map.get_node("SavePoint1")
	p.travel_rescue_passage(point.global_position)
	await _frames(15)
	GameManager.take_damage(29)
	var rest = point._rest_menu
	_expect(rest.open_menu(), "open a real rest point")
	var rest_disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	_expect(rest_disk.player_hp==GameManager.player_max_hp and rest_disk.gold==gold,"camp arrival restores and saves before selecting a tile")
	rest._refit_button.pressed.emit()
	await _frames(5)
	var bench = rest._bench
	const Art := preload("res://scripts/systems/TrailHardware.gd")
	var pair := EquipmentManager.gear_icon(BOARD)
	_expect(pair.region == Art.REGIONS[Art.Part.SKIS] and pair.get_width() == pair.get_height(),
		"the fitting icon keeps both skis in proportion")
	_expect(bench.is_visible_in_tree() and bench.selected == BOARD and bench.overview.visible
		and not bench.details.visible, "the first page is a quiet gear shelf")
	bench.slots[BOARD].pressed.emit()
	var page = bench.details
	_expect(page.visible and page.action.has_focus() and "0%  →  15%" in _effects(page),
		"only the open workshop page previews the next rank")
	page.action.pressed.emit()
	var clip = get_tree().get_first_node_in_group("gear_reveal")
	_expect(clip != null and "0%  →  15%" in clip.gain, "the reveal carries the change just applied")
	_expect(EquipmentManager.refit_bonus(BOARD) == 15 and not EquipmentManager.refit(BOARD)
		and not EquipmentManager.has_equipment(BOARD), "refitting never unlocks the shop board")
	await _watch_upgrade("初行双板")
	_expect(get_tree().paused and bench.overview.visible and bench.slots[BOARD].has_focus(),
		"the reveal gives the selected ski back to the resting rider")
	bench.leave.pressed.emit()
	rest.close_menu()
	var field = map.get_node("HUD/FieldKit")
	for action in ["field_kit","move_right","move_left","ui_cancel"]:
		var key := InputEventAction.new()
		key.action = action
		key.pressed = true
		get_viewport().push_input(key)
		await _frames(2)
		if action == "move_right":
			field.strip.get_child(0).pressed.emit()
			_expect(field.details.visible and not field.details.action.visible and "15%" in _effects(field.details),
				"the field page inspects the same rank without spending")
			var back := InputEventAction.new()
			back.action = "ui_cancel"
			back.pressed = true
			get_viewport().push_input(back)
			_expect(not field.details.visible and field.strip.get_child(0).has_focus(), "only the gear page closes")
		if action != "ui_cancel":
			_expect(field.visible and get_tree().paused and field.gear==(action=="move_right"),"inspect kit: "+action)
	_expect(not field.visible and not get_tree().paused,"kit returns control to the rider")
	var pause = map._get_pause_menu()
	pause.open_menu()
	pause.get_node("VBox/EquipmentBtn").pressed.emit()
	_expect(pause.kit.overview.visible and not pause.kit.details.visible, "no stat line on the pause shelf")
	pause.kit.slots[BOARD].pressed.emit()
	page = pause.kit.details
	_expect("初行双板" in page.item.text and "15%" in _effects(page), "the first pair remembers its real upgrade")
	page._select(LENS)
	_expect(page.item.text == "雪镜" and not page.action.visible and not page.stock.visible, "pause inspects gear without spending")
	_expect(NotificationManager.LENS not in _effects(page), "no future part in the gear book")
	GameManager.has_goggles_part = true
	GameManager.has_suit_fragment = true
	page._select(SUIT)
	_expect(NotificationManager.PATTERN in _effects(page) and "衣料" in _effects(page), "the paper pattern and samples are one fitting")
	page._select(LENS)
	_expect(NotificationManager.LENS in _effects(page) and "雪镜 II" in _effects(page), "the loose lens belongs to the second goggles")
	for skill in [SkillManager.Skill.PARALLEL_SKIING, SkillManager.Skill.BACK_FLIP, SkillManager.Skill.CARVING]:
		SkillManager.unlock(skill)
	page._select(BOARD)
	var effects := _effects(page)
	_expect("极速 +120" in effects and "二段跳" in effects and "刹车" in effects, "the moves share a page, not a single line")
	page.leave.pressed.emit()
	pause.kit.leave.pressed.emit()
	_expect(pause.get_node("VBox/EquipmentBtn").has_focus(), "return restores equipment focus")
	pause.close_menu()
	GameManager.story_flags.clear()
	_expect(SaveSystem.load_save(), "load a refit save")
	await _frames(72)
	_expect(EquipmentManager.refit_rank(BOARD) == 1 and EquipmentManager.parts_available(BOARD) == 0, "spent material survives reload")
	var sources := {}
	for stage in ["TestMap", "GlacierMaze", "BlizzardHighlands", "IceCave", "SnowyPeak"]:
		SceneManager.go_to("res://scenes/maps/%s.tscn" % stage)
		await _frames(65)
		for cache in get_tree().get_nodes_in_group("hidden_cache"):
			if EquipmentManager.part_for_cache(cache.cache_id).is_empty():
				continue
			_expect(not sources.has(cache.cache_id), "unique cache: " + cache.cache_id)
			sources[cache.cache_id] = true
			if cache.name == &"RefitCache":
				p = get_tree().current_scene.get_node("Player")
				p.travel_rescue_passage(cache.global_position + Vector2.UP * 10)
				await _frames(14)
				_expect(InteractionFocus.focused == cache and p.is_on_floor(), "reachable shelf: " + stage)
				_press_interact()
			else:
				GameManager.set_story_flag(cache.cache_id)
			_expect(GameManager.has_story_flag(cache.cache_id), "collected " + cache.cache_id)
	_expect(sources.size() == 8, "all eight parts are in the campaign")
	for slot: EquipmentManager.Slot in EquipmentManager.REFITS:
		if slot != BOARD:
			EquipmentManager.unequip(slot)
			_expect(not EquipmentManager.refit(slot), "parts alone do not grant gear")
			EquipmentManager.equip(slot)
			_expect(EquipmentManager.refit(slot), "first refit")
		_expect(EquipmentManager.refit(slot) and not EquipmentManager.refit(slot), "two ranks maximum")
	_expect(EquipmentManager.refit_bonus(BOARD) == 30 and is_equal_approx(EquipmentManager.knockback_received_multiplier(), 0.3), "control and knockback")
	_expect(is_equal_approx(EquipmentManager.attack_range_bonus(), 0.2) and not EquipmentManager.has_lighting(), "reach does not grant lighting")
	EquipmentManager.equip(LENS, 2)
	const Reward := preload("res://scripts/systems/BossRewardPickup.gd")
	_expect(not Reward.has_part(LENS) and not Reward.has_part(SUIT), "finished gear no longer shows its ingredients")
	_expect(is_equal_approx(EquipmentManager.attack_range_bonus(), 0.3), "reach carries to new lenses")
	_expect(p._get_incoming_damage_value(8, "冰球炮弹") == 6 and p._get_incoming_damage_value(2, "冰球炮弹") == 1 and
		p._get_incoming_damage_value(8, "坠落") == 8 and p._get_incoming_damage_value(8, "寒冷区域") == 8, "lining only softens direct hits")
	EquipmentManager.unequip(SUIT)
	_expect(p._get_incoming_damage_value(8, "冰球炮弹") == 8, "drop suspends lining")
	EquipmentManager.equip(SUIT)
	_expect(EquipmentManager.refit_bonus(SUIT) == 2, "recovery restores lining")
	_gear_roundtrip()
	await _check_fitted_pages()
	SceneManager.go_to(target, "FromCabin", true)
	await _frames(58)
	_expect(SceneManager._chapter.visible and SceneManager._chapter.title == "雪山入口", "a return from another act replays its title")
	await SceneManager.scene_transition_finished
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("REFIT_JOURNEY_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)
