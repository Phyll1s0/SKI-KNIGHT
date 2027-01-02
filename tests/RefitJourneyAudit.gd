extends "res://tests/SkiTraversalAudit.gd"

const Pack := preload("res://scripts/systems/TrailPack.gd")
const BOARD := EquipmentManager.Slot.SNOWBOARD
const SWORD := EquipmentManager.Slot.SWORD
const HELMET := EquipmentManager.Slot.HELMET
const LENS := EquipmentManager.Slot.GOGGLES
const SUIT := EquipmentManager.Slot.SUIT

func _effects(page: Control) -> String:
	var lines := PackedStringArray()
	for cell in page.rows.find_children("*", "Label", true, false):
		lines.append(cell.text)
	return " ".join(lines)

func _action(id: String) -> void:
	var press := InputEventAction.new()
	press.action = id
	press.pressed = true
	get_viewport().push_input(press)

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


func _deep_wax() -> void:
	# Start from the original two free passes, with both early wax cakes spent.
	GameManager.gold = 240
	GameManager.set_story_flag("twin_lamp_well_tuned")
	_expect(EquipmentManager.parts_available(BOARD) == 0, "a solved lock is not a claimed part")
	GameManager.set_story_flag("twin_lamp_well")
	_expect(not EquipmentManager.refit(BOARD) and GameManager.gold == 240 and
		Pack.contents().wax.amount == 1, "keep the first cake until a second is ready")
	GameManager.set_story_flag("twin_fold_closet")
	_expect(EquipmentManager.refit(BOARD) and EquipmentManager.refit_bonus(BOARD) == 38 and
		GameManager.gold == 150 and not Pack.contents().has("wax"), "two cakes and 90 gold")
	for flag in ["twin_stop_box", "twin_hammer_crypt"]:
		GameManager.set_story_flag(flag)
	_expect(not EquipmentManager.refit(BOARD) and Pack.contents().wax.amount == 2, "last pass needs three")
	GameManager.set_story_flag("twin_shadow_box")
	GameManager.gold = 149
	_expect(not EquipmentManager.refit(BOARD) and GameManager.gold == 149 and
		Pack.contents().wax.amount == 3, "do not spend wax when one coin short")
	GameManager.add_gold(1)
	_expect(EquipmentManager.refit(BOARD) and GameManager.gold == 0, "pay exactly 150 for the final pass")
	SaveSystem.apply_progress(SaveSystem._read_slot(), true)
	_expect(not EquipmentManager.refit(BOARD) and EquipmentManager.refit_bonus(BOARD) == 45 and
		not Pack.contents().has("wax"), "no stock or extra rank after reload")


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
		for slot in EquipmentManager.REFITS:
			EquipmentManager.unequip(slot)
		var disk := SaveSystem._read_slot()
		SaveSystem.apply_progress(disk, true)
		_expect(_bonuses() == effects, "gear bonuses survive disk slot " + str(i))
		for slot in EquipmentManager.REFITS:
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
	bench.open()
	bench.slots[BOARD].pressed.emit()
	var page := bench.details
	await _frames(4)
	_expect(page.rows.get_child_count() == 6 and "+8 / +12" in _effects(page) and "湿雪与硬辙" in _effects(page)
		and page.rows.get_rect().end.y + 8 <= page.leave.position.y,
		"all fitted effects fit above return")
	_expect("极速 850" in _effects(page) and "平行式" not in _effects(page) and "→" not in _effects(page),
		"the board reads the current speed, not a progression chart")
	GameManager.set_story_flag(EquipmentManager.PINE_WAX)
	page._select(BOARD)
	await _frames(3)
	_expect(page.rows.get_child_count() == 6 and "轻落" in _effects(page) and "硬辙" in _effects(page)
		and page.rows.get_rect().end.y + 24 <= page.leave.position.y,
		"pine wax and a full refit leave room to return")
	GameManager.set_story_flag(EquipmentManager.PINE_WAX, false)
	GameManager.set_story_flag("remedy_forage")
	page._select(LENS)
	_expect("下一份在苍松口" in _effects(page), "the lens recalls an out-of-order find")
	for key in ["remedy_fir_line", "remedy_frost_hand"]:
		GameManager.set_story_flag(key)
	page._select(LENS)
	_expect("白信坡" in _effects(page), "the lens recalls the returning sled")
	GameManager.set_story_flag(EquipmentManager.PINE_WAX)
	page._select(LENS)
	_expect("药包" not in _effects(page), "the lens clears a delivered errand")
	_expect("照夜雪镜" == page.item.text and "+40%" in _effects(page) and "+30%" in _effects(page),
		"the upgraded and fitted lens includes attack and reach")
	GameManager.set_story_flag("refit_felt_2", false)
	page._select(HELMET)
	_expect("+68%" in _effects(page) and "76%" not in _effects(page), "only the current reduction is visible")
	bench.hide()
	get_tree().paused = false
	SceneManager.go_to("res://scenes/maps/EndingVillage.tscn")
	await _frames(72)
	var shop = get_tree().current_scene.get_node("SmithNpc")
	await _ski(get_tree().current_scene.get_node("Player"), shop.position.x)
	_press_interact()
	var artisan = shop.bench
	artisan.choices[HELMET].pressed.emit()
	artisan.confirm.pressed.emit()
	await _frames(14)
	var clip = get_tree().get_first_node_in_group("gear_reveal")
	_expect(clip != null and "+76%" in clip.gain and "→" not in clip.gain and clip.elapsed < clip.TITLE,
		"the moving crest precedes the new total")
	_press_interact()
	await _frames(1)
	_expect(is_instance_valid(clip) and clip.elapsed > clip.TITLE and artisan.shelf.visible,
		"fast-forward lands on the caption, not the shop underneath")
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_B
	back.pressed = true
	get_viewport().push_input(back)
	await _frames(15)
	_expect(not is_instance_valid(clip) and get_tree().paused and artisan.choices[HELMET].has_focus(),
		"gamepad skip keeps the workshop open on the same piece")
	artisan.choices[HELMET].pressed.emit()
	_expect("+76%" in _effects(artisan.details) and
		is_equal_approx(EquipmentManager.knockback_received_multiplier(), 0.24),
		"reading back a fitted helmet matches actual knockback")
	shop.use_focused()
	await _temper(artisan, get_tree().current_scene.get_node("Player"))
	shop.use_focused()
	_expect(not get_tree().paused, "leave the workshop")
	bench.free()

func _cuts(p) -> Array:
	var cuts := []
	var old: Vector2 = p.velocity
	p._strike_speed = 0.0
	for ratio in [0.0, 0.65, -0.9]:
		p.velocity.x = ratio * p.max_ski_speed
		cuts.append(p._get_attack_damage_value())
	p.velocity.x = 0
	p._strike_speed = 0.9 * p.max_ski_speed
	cuts.append(p._get_attack_damage_value())
	p._strike_speed = 0.0
	p.velocity = old
	return cuts

func _temper(artisan, p) -> void:
	GameManager.gold = 800
	_expect(not EquipmentManager.refit(SWORD), "gold cannot bypass the first crossing")
	var ranged: int = p._get_ice_blade_damage_value()
	for i in range(1, 5):
		GameManager.set_story_flag("refit_wax_%d" % i, false)
	var base := _cuts(p)
	for i in range(1, 5):
		GameManager.set_story_flag("refit_wax_%d" % i)
		_expect(_cuts(p) == [base[0], base[1]+2*i, base[2]+3*i, base[3]+3*i],
			"wax only rewards moving or banked cuts, pass " + str(i))
	GameManager.set_story_flag("forest_post_passed")
	GameManager.gold = 59
	artisan._list()
	artisan.choices[SWORD].pressed.emit()
	_expect(artisan.confirm.disabled and not EquipmentManager.refit(SWORD)
		and GameManager.gold == 59 and Pack.contents().frost_iron.amount == 1, "short a coin, no temper")
	artisan.back()
	GameManager.gold = 800
	artisan.choices[SWORD].pressed.emit()
	artisan.confirm.pressed.emit()
	await _frames(4)
	var clip = get_tree().get_first_node_in_group("gear_reveal")
	_expect(clip != null and "+2" in clip.gain and GameManager.gold == 740
		and not Pack.contents().has("frost_iron"), "first temper spends one iron and 60 coins")
	await _frames(240)
	var legacy := SaveSystem._read_slot()
	legacy.story_flags.erase("spent_steel_1")
	SaveSystem.apply_progress(legacy, true)
	_expect(EquipmentManager.refit_rank(SWORD) == 1 and Pack.contents().frost_iron.amount == 1,
		"legacy gold-only temper never bills the old save")
	SaveSystem.apply_progress(SaveSystem._read_slot(), true)
	var sources := [["rime_works_passed"], ["wind_abbey_passed", "kiln_bell_quiet"],
		["chime_fault_passed", "moon_traverse_passed", "bone_scale_still"]]
	for i in 3:
		_expect(not EquipmentManager.refit(SWORD), "each lock caps the forge")
		GameManager.set_story_flag("boss%d_defeated" % (i + 1))
		var purse := GameManager.gold
		artisan._list()
		artisan.choices[SWORD].pressed.emit()
		_expect(artisan.confirm.disabled and artisan.confirm.text == "霜铁不足"
			and not EquipmentManager.refit(SWORD) and GameManager.gold == purse, "coins alone cannot buy a rank")
		artisan.back()
		for flag in sources[i]:
			GameManager.set_story_flag(flag)
			GameManager.set_story_flag(flag)
		_expect(Pack.contents().frost_iron.amount == i + 2 and EquipmentManager.refit(SWORD)
			and not Pack.contents().has("frost_iron"), "exact iron cost, no store required")
		_expect(GameManager.gold == purse - [140, 240, 360][i], "exact fee for pass " + str(i + 2))
	SaveSystem.apply_progress(SaveSystem._read_slot(), true)
	_expect(GameManager.gold == 0 and not EquipmentManager.can_refit(SWORD), "four tempers survive reload")
	_expect(_cuts(p) == [base[0]+8, base[1]+16, base[2]+20, base[3]+20]
		and p._get_ice_blade_damage_value() == ranged, "flat melee bonus once; projectiles unchanged")
	artisan.choices[SWORD].pressed.emit()
	_expect("+8" in _effects(artisan.details) and str(base[0]+8) in _effects(artisan.details), "actual standing cut")
	artisan.back()

func _stock(shop, price: int) -> void:
	# The simulated victories also teach turns on load. Restore the whole
	# rider so those moves and their level caps cannot fund the next test.
	var original := SaveSystem.capture_progress().duplicate(true)
	var flags := GameManager.story_flags.duplicate()
	GameManager.gold = 1000
	GameManager.story_flags = {}
	_expect(not shop._purchase(shop.IRON) and GameManager.gold == 1000, "no steel before the forge is available")
	GameManager.story_flags = flags.duplicate()
	for id in EquipmentManager.CROSSINGS + EquipmentManager.KEEPER_FLAGS:
		GameManager.set_story_flag(id)
	if price == 380:
		GameManager.set_story_flag("glacier_steel_bought")
	_expect(shop._purchase(shop.IRON) and GameManager.gold == 1000 - price, "one stock unit at " + shop.shop_name)
	_expect(NotificationManager.last_entry == shop.IRON_NAME, "stock purchase is acknowledged")
	SaveSystem.apply_progress(SaveSystem._read_slot(), true)
	_expect(not shop._purchase(shop.IRON) and GameManager.gold == 1000 - price
		and Pack.contents().frost_iron.amount == (10 if price == 380 else 9), "stock does not respawn on load")
	GameManager.set_story_flag(shop.steel_stock, false)
	for id in EquipmentManager.SIDE_KEEPERS:
		GameManager.set_story_flag(id)
	_expect(not shop._purchase(shop.IRON) and Pack.contents().frost_iron.amount == 10, "no surplus sale")
	SaveSystem.apply_progress(original)
	SaveSystem.save()

func _walk_to_exit(direction := "move_right") -> bool:
	Input.action_press(direction)
	for i in 390:
		await get_tree().physics_frame
		if SceneManager.is_transitioning(): break
	Input.action_release(direction)
	if SceneManager.is_transitioning(): return true
	push_error("footpath blocked at " + str(get_tree().current_scene.get_node("Player").position))
	get_tree().quit(1)
	return false


func _check_legacy_lenses(clean: Dictionary) -> void:
	var old := clean.duplicate(true)
	SaveSystem.apply_progress(old)
	_expect(not EquipmentManager.has_equipment(LENS), "a temporary snapshot is restored exactly")
	SaveSystem.apply_progress(old, true)
	_expect(EquipmentManager.has_equipment(LENS) and EquipmentManager.has_unlocked(LENS)
		and NotificationManager.last_entry.is_empty(), "a slot that missed the old pickup receives it silently")
	old.equipment_progress.goggles = 2
	SaveSystem.apply_progress(old, true)
	_expect(not EquipmentManager.has_equipment(LENS) and EquipmentManager.has_unlocked(LENS, 2),
		"no free replacement for a previously owned lens")
	old.erase("equipment_progress")
	old.pending_equipment_drops = [{"slot": float(LENS), "level": 1, "id": "on_the_slope"}]
	SaveSystem.apply_progress(old, true)
	_expect(not EquipmentManager.has_equipment(LENS) and GameManager.pending_equipment_drops.size() == 1,
		"even pre-unlock-ledger saves keep their dropped goggles on the slope")
	old.pending_equipment_drops = []
	old.equipment.goggles = 2.0
	SaveSystem.apply_progress(old, true)
	_expect(EquipmentManager.has_lighting() and EquipmentManager.has_unlocked(LENS, 2),
		"never downgrade an existing pair of night goggles")


func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		push_error("RefitJourneyAudit needs a disposable profile")
		get_tree().quit(2)
		return
	var clean := SaveSystem.capture_progress().duplicate(true)
	_check_legacy_lenses(clean)
	SaveSystem.apply_progress({"evolution_count": 2}, true)
	_expect(EquipmentManager.parts_available(SWORD) == 2 and NotificationManager.last_entry.is_empty(),
		"legacy iron is credited silently")
	SaveSystem.apply_progress(clean, true)
	var cabin = load("res://scenes/maps/IntroCabin.tscn").instantiate()
	get_tree().root.add_child(cabin)
	get_tree().current_scene = cabin
	await _frames(10)
	_expect(InteractionFocus.focused == null, "no prompt competes with the first movement")
	if not await _walk_to_exit(): return
	await _frames(104)
	var street = get_tree().current_scene
	if street.name != &"EndingVillage":
		push_error("the cabin must open onto the village street")
		get_tree().quit(1)
		return
	var target: String = street.get_node("ReturnToPass").target_scene
	_expect(street.get_node("SmithNpc/PromptLabel").text == "交谈", "no bench work before the first fitting")
	_expect(InteractionFocus.focused == street.get_node("HomeDoor") and not street.has_node("ReplyLedger"),
		"the first step outside is the same door, not the ending")
	_press_interact()
	await _frames(88)
	cabin = get_tree().current_scene
	_expect(cabin.name == &"IntroCabin" and not cabin.has_node("CabinControls") and not cabin.has_node("Supper")
		and absf(cabin.get_node("Player").position.x - cabin.get_node("FromVillage").position.x) < 1,
		"back inside the door with no tutorial or automatic exit")
	if not await _walk_to_exit(): return
	await _frames(82)
	if not await _walk_to_exit(): return
	var street_before_title := get_tree().current_scene
	await _frames(30)
	_expect(get_tree().current_scene == street_before_title and SceneManager._chapter.visible and
		SceneManager._chapter.title == "北岭山口" and get_tree().paused,
		"the chapter title starts before the cold scene load")
	await get_tree().scene_changed
	await _frames(6)
	var map = get_tree().current_scene
	_expect(map.scene_file_path == target and SceneManager._chapter.visible and
		SceneManager._chapter.title == "北岭山口" and get_tree().paused and
		SceneManager._overlay.color.a == 1.0, "first crossing holds a full black title")
	var skip := InputEventAction.new()
	skip.action = "ui_accept"
	skip.pressed = true
	get_viewport().push_input(skip)
	await _frames(68)
	_expect(not SceneManager.is_transitioning() and not get_tree().paused, "skip releases the rider")
	_expect(GameManager.discovered_rooms.has(target), "chapter discovery recorded")
	var rider = map.get_node("Player")
	await _frames(240)
	_expect(rider.is_on_floor() and absf(rider.position.x - map.get_node("FromVillage").position.x) < 1,
		"the snowbank holds a stationary rider clear of the return gate")
	_check_village_approach(map, rider)
	if not await _walk_to_exit("move_left"): return
	await _frames(65)
	var village := get_tree().current_scene
	if village.name != &"EndingVillage":
		push_error("first-act village road is not physically reachable")
		get_tree().quit(1)
		return
	_expect(not GameManager.has_story_flag("ending_village_intro_seen") and not village.has_node("ReplyLedger"),"a first-act walk cannot consume the epilogue")
	if not await _walk_to_exit(): return
	_expect(not SceneManager.is_chapter_intro(), "the same village road does not replay act one")
	await _frames(84)
	map = get_tree().current_scene
	if map.scene_file_path != target:
		push_error("village road does not lead back to the first pass")
		get_tree().quit(1)
		return
	rider = map.get_node("Player")
	await _ski(rider, 240)
	_expect(rider.position.x > 220, "the snowbank feeds back onto the main track")
	for glyph in "第一二三四五幕北岭山口星霜冰川折风高脊深井窟雪冠绝顶":
		_expect(SceneManager._chapter.brush.has_char(glyph.unicode_at(0)), "chapter glyph: " + glyph)
	SceneManager.go_to(target, "FromCabin", true)
	_expect(not SceneManager.is_chapter_intro(), "reloading the same scene skips its title")
	await _frames(70)
	map = get_tree().current_scene
	var p = map.get_node("Player")
	var before_pass := NotificationManager.last_entry
	await _ski(p, 1195)
	_expect(p.position.x > 1150 and not map.has_node("GogglesPickup") and EquipmentManager.has_equipment(LENS)
		and before_pass == NotificationManager.last_entry, "the old hollow has no second reward")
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
	_expect(map.get_node("BellBrazier")._hot and is_equal_approx(GameManager.respawn_position.x, point.global_position.x),
		"lighting the first brazier matches the actual checkpoint")
	GameManager.take_damage(29)
	var rest = point._rest_menu
	_expect(rest.open_menu(), "open a real rest point")
	var rest_disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	_expect(rest_disk.player_hp==GameManager.player_max_hp and rest_disk.gold==gold,"camp arrival restores and saves before selecting a tile")
	_expect(not rest._choices.has_node("Refit"), "the bell cannot consume parts")
	rest._pack_button.pressed.emit()
	await _frames(5)
	var bag = get_tree().get_first_node_in_group("backpack_ui")
	_expect(bag.visible and not rest.visible and bag.stacks.wax.amount == 1 and bag.amounts[0].text == "×1" and bag.wallet.text == str(gold),
		"the bell opens the pack with the earned wax and gold")
	_expect(bag.stacks.keys().size() == 2 and bag.stacks.has("trail"), "no skis or goggles in the bag")
	bag.leave.pressed.emit()
	_expect(get_tree().paused and rest._pack_button.has_focus(), "return to camp, without a second rest")
	rest.close_menu()
	const Art := preload("res://scripts/systems/TrailHardware.gd")
	var pair := EquipmentManager.gear_icon(BOARD)
	_expect(pair.region == Art.REGIONS[Art.Part.SKIS] and pair.get_width() == pair.get_height(),
		"the fitting icon keeps both skis in proportion")
	if not await _walk_to_exit("move_left"): return
	await _frames(76)
	map = get_tree().current_scene
	p = map.get_node("Player")
	var shop = map.get_node("SmithNpc")
	await _ski(p, shop.position.x)
	_expect(InteractionFocus.focused == shop, "ski back to the village smith with the wax")
	_expect(shop.prompt_label.text == "改良", "the smith recognises a usable part")
	_press_interact()
	var artisan = shop.bench
	_expect(artisan.shelf.visible and artisan.choices.keys() == [BOARD, LENS],
		"only the current pair and first goggles can be inspected")
	artisan.choices[BOARD].pressed.emit()
	_expect(artisan.confirm.has_focus() and artisan.cost.text == "松脂蜡", "confirm one wax")
	_press_interact()
	_expect(artisan.shelf.visible and EquipmentManager.parts_available(BOARD)==1, "cancel saves the wax")
	artisan.choices[BOARD].pressed.emit()
	artisan.confirm.pressed.emit()
	artisan.confirm.pressed.emit()
	var clip = get_tree().get_first_node_in_group("gear_reveal")
	_expect(clip != null and "+15%" in clip.gain and "+2 / +3" in clip.gain and "→" not in clip.gain, "show only the gain just applied")
	_expect(EquipmentManager.refit_bonus(BOARD) == 15 and not EquipmentManager.refit(BOARD)
		and not EquipmentManager.has_equipment(BOARD), "refitting never unlocks the shop board")
	await _watch_upgrade("初行双板")
	_expect(get_tree().paused and artisan.shelf.visible and artisan.choices[BOARD].has_focus(),
		"the reveal returns to the artisan")
	_press_interact()
	_expect(not get_tree().paused and not Pack.contents().has("wax"), "no loose wax after fitting")
	_expect(shop.prompt_label.text == "交谈", "the smith changes his prompt before leaving his bench")
	if not await _walk_to_exit(): return
	await _frames(87)
	map = get_tree().current_scene
	p = map.get_node("Player")
	bag = get_tree().get_first_node_in_group("backpack_ui")
	_expect(map.scene_file_path == target and not GameManager.has_story_flag("ending_village_intro_seen")
		and GameManager.respawn_scene == target and GameManager.gold == gold, "the visit does not move the checkpoint or cost gold")
	var field = map.get_node("HUD/FieldKit")
	_action("field_kit")
	await _frames(2)
	_expect(field.visible and get_tree().paused and field.page == field.Page.GEAR and field.pages.size() == 1,
		"the field book has no empty badges or unlearned moves")
	field.strip.get_child(0).pressed.emit()
	_expect(field.details.visible and field.strip.get_child_count() == 2 and "15%" in _effects(field.details),
		"the field page inspects the same rank without spending")
	_action("ui_cancel")
	_expect(not field.details.visible and field.strip.get_child(0).has_focus(), "only the gear page closes")
	_action("ui_cancel")
	_expect(not field.visible and not get_tree().paused,"kit returns control to the rider")
	var pause = map._get_pause_menu()
	pause.open_menu()
	pause.get_node("VBox/EquipmentBtn").pressed.emit()
	_expect(pause.kit.overview.visible and not pause.kit.details.visible, "no stat line on the pause shelf")
	pause.kit.slots[BOARD].pressed.emit()
	var page = pause.kit.details
	_expect("初行双板" in page.item.text and "15%" in _effects(page), "the first pair remembers its real upgrade")
	page._move(1)
	_expect(page.item.text == "旧雪镜" and not pause.kit.slots[HELMET].visible and not pause.kit.slots[SUIT].visible, "skip the unowned helmet and suit")
	_expect(NotificationManager.LENS not in _effects(page), "no future part in the gear book")
	GameManager.has_goggles_part = true
	GameManager.has_suit_fragment = true
	page._move(1)
	_expect(page.selected == BOARD and "二段跳" not in _effects(page), "only learned turns appear")
	page._select(LENS)
	_expect(NotificationManager.LENS not in _effects(page) and "照夜雪镜" not in _effects(page), "loose parts never preview another tier")
	for skill in [SkillManager.Skill.PARALLEL_SKIING, SkillManager.Skill.BACK_FLIP, SkillManager.Skill.CARVING]:
		SkillManager.unlock(skill)
	page._select(BOARD)
	var effects := _effects(page)
	_expect("极速 700" in effects and p.max_ski_speed == 700 and "二段跳" not in effects and "刹车" not in effects,
		"the actual speed includes learned technique; skill names are not ski tiers")
	page.leave.pressed.emit()
	pause.kit.leave.pressed.emit()
	_expect(pause.get_node("VBox/EquipmentBtn").has_focus(), "return restores equipment focus")
	pause.get_node("VBox/BackpackBtn").pressed.emit()
	_expect(bag.visible and bag.stacks.pattern.label == NotificationManager.PATTERN
		and bag.stacks.lens_piece.label == NotificationManager.LENS, "both loose parts move to the pack")
	bag.leave.pressed.emit()
	_expect(get_tree().paused and pause.get_node("VBox/BackpackBtn").has_focus(), "bag returns to pause")
	pause.close_menu()
	_action("field_kit")
	_action("ui_page_down")
	await _frames(2)
	_expect(field.page == field.Page.MOVES and field.strip.get_child_count() == 3 and field.caption.text == "平行式",
		"only the three earned turns appear on their own page")
	var preview = field.strip.get_child(0).get_node("Sprite2D")
	var initial: int = p.sprite.frame
	var frame: int = preview.frame
	await _frames(12)
	_expect(preview.frame != frame and p.sprite.frame == initial and get_tree().paused,
		"the preview moves, but the skier stays paused")
	_action("move_right")
	_expect(field.caption.text == "后空翻" and field.detail.text == "二段跳", "browse a learned move")
	_action("ui_page_up")
	_expect(field.page == field.Page.GEAR, "return from technique to gear")
	_action("ui_cancel")
	GameManager.story_flags.clear()
	_expect(SaveSystem.load_save(), "load a refit save")
	await _frames(72)
	_expect(EquipmentManager.refit_rank(BOARD) == 1 and EquipmentManager.parts_available(BOARD) == 0, "spent material survives reload")
	var sources := {}
	for stage in ["TestMap", "GlacierMaze", "BlizzardHighlands", "IceCave", "SnowyPeak"]:
		SceneManager.go_to("res://scenes/maps/%s.tscn" % stage)
		await _frames(65)
		if stage == "GlacierMaze":
			_stock(get_tree().current_scene.get_node("ShopMerchant"), 320)
		elif stage == "BlizzardHighlands":
			_stock(get_tree().current_scene.get_node("WorkshopMerchantBossApproach"), 380)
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
	_expect(sources.size() == 8, "eight parts outside the bell rooms")
	for slot: EquipmentManager.Slot in EquipmentManager.REFITS:
		if slot != BOARD:
			EquipmentManager.unequip(slot)
			_expect(not EquipmentManager.refit(slot), "parts alone do not grant gear")
			EquipmentManager.equip(slot)
			_expect(EquipmentManager.refit(slot), "first refit")
		var fee := EquipmentManager.refit_fee(slot)
		if slot in [LENS, SUIT]:
			GameManager.gold = fee - 1
			_expect(fee > 0 and not EquipmentManager.refit(slot) and EquipmentManager.parts_available(slot) == 1, "keep the part without the fee")
			GameManager.add_gold(1)
		var before := GameManager.gold
		_expect(EquipmentManager.refit(slot) and not EquipmentManager.refit(slot), "no third pass with only two parts")
		_expect(GameManager.gold == before - fee, "charge once on success")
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
	_deep_wax()
	_gear_roundtrip()
	await _check_fitted_pages()
	SceneManager.go_to(target, "FromCabin", true)
	await _frames(58)
	_expect(SceneManager._chapter.visible and SceneManager._chapter.title == "北岭山口", "a return from another act replays its title")
	await SceneManager.scene_transition_finished
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("REFIT_JOURNEY_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _check_village_approach(map: Node, rider: CharacterBody2D) -> void:
	var before := GameManager.charted_tracks.duplicate(true)
	var stamps := GameManager.sighted_places.duplicate(true)
	var chart: FullMap = map.get_node("HUD/Minimap/FullMap")
	chart.open_map()
	var entry := chart._approach
	_expect(not entry.is_empty(), "the starting slope is visible before the first turn")
	if not entry.is_empty():
		_expect(entry.village < rider.global_position.x and entry.camp > rider.global_position.x,
			"return gate on the left and first hearth ahead")
		_expect(not map.get_node("BellBrazier")._hot, "the bell is cold before skis touch the camp")
		_expect(entry.post == map.get_node("PracticePost") and not entry.lit,
			"the red village bell marks a future rest, not an active save")
		var floor: Vector2 = chart.APPROACH.surface(entry.edge, rider.global_position.x)
		_expect(absf(floor.y - rider.global_position.y - 24.0) < 2.0,
			"the first portrait stands on the actual bank")
		_expect(entry.edge[-1].x < map._CONTROL_GATE_RULES[0].position.x,
			"no preview across the first training gate")
	chart.close_map()
	_expect(GameManager.charted_tracks == before and GameManager.sighted_places == stamps,
		"the approach is a preview, never survey progress or an unearned camp stamp")
