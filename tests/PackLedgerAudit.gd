extends "res://tests/SkiTraversalAudit.gd"

const Pack := preload("res://scripts/systems/TrailPack.gd")
const Slot := EquipmentManager.Slot
const Ink := preload("res://scripts/ui/SummitUI.gd")
const STOPS := {
	"EndingVillage": ["SmithNpc"],
	"TestMap": [],
	"GlacierMaze": ["ShopMerchantRight"],
	"BlizzardHighlands": ["WorkshopMerchantBossApproach"],
	"IceCave": [],
	"SnowyPeak": [],
}

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		push_error("PackLedgerAudit requires an isolated profile")
		get_tree().quit(2)
		return
	TrailOptions.values.titles = false
	var clean := SaveSystem.capture_progress().duplicate(true)
	_check_stock()
	SaveSystem.apply_progress(clean, true)
	for zone: String in STOPS:
		var map = load("res://scenes/maps/%s.tscn" % zone).instantiate()
		map.area_title = ""
		get_tree().root.add_child(map)
		get_tree().current_scene = map
		await _frames(20)
		if zone == "TestMap":
			await _check_pack(map)
			SaveSystem.apply_progress(clean, true)
		var shops := get_tree().get_nodes_in_group("shop")
		var expected := int({"GlacierMaze":2, "BlizzardHighlands":1}.get(zone, 0))
		_expect(shops.size() == expected, "no duplicate trade stalls: " + zone)
		for merchant in shops:
			_expect((merchant.shop_panel.refit != null) == (String(merchant.name) in STOPS[zone]),
				"only workshop stalls have benches")
		for stop: String in STOPS[zone]:
			await _visit(map, map.get_node(stop))
		get_tree().current_scene = self
		map.free()
		await _frames(2)
	for failure in failures:
		push_error("PACK: " + failure)
	if failures.is_empty():
		print("PACK_LEDGER_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _check_stock() -> void:
	for id: String in Pack.INSTALLED:
		GameManager.story_flags.clear()
		GameManager.set_story_flag(id)
		_expect(Pack.contents().has(id), "loose object " + id)
		GameManager.set_story_flag(Pack.INSTALLED[id])
		_expect(not Pack.contents().has(id) and id in Pack.Finds.collected(), "installed, still in journal " + id)
	GameManager.story_flags.clear()
	for id in Pack.Marks._TRAIL_CACHE_IDS:
		GameManager.set_story_flag(id)
		var trail: Dictionary = Pack.contents().trail
		_expect((Pack.Marks.edge_effect() in trail.text) == (trail.amount >= 3)
			and (Pack.Marks.HAIR in trail.text) == (trail.amount == 5), "trail milestones %d" % trail.amount)
	GameManager.story_flags.clear()
	for id in Pack.Relics.FABRIC:
		GameManager.set_story_flag(id)
	GameManager.has_suit_fragment = true
	GameManager.has_goggles_part = true
	_expect(Pack.contents().size() == 5 and Pack.contents().values().all(func(item): return item.amount == 1),
		"three fabrics and two keeper pieces have a count even as singles")
	EquipmentManager.equip(Slot.SUIT)
	EquipmentManager.equip(Slot.GOGGLES, 2)
	EquipmentManager.equip(Slot.HELMET)
	EquipmentManager.equip(Slot.SNOWBOARD)
	const Shop := preload("res://scripts/systems/Shop.gd")
	for slot in EquipmentManager.worn_slots():
		var label := EquipmentManager.gear_name(slot)
		var notice := NotificationManager.get_equipment_description(slot, EquipmentManager.equipment_level[slot])
		_expect(label == Shop.OFFERS[slot][0] and notice.name == label, "same name in the shop, pickup and gear: " + label)
		if slot in [Slot.HELMET, Slot.GOGGLES]:
			_expect(Shop.OFFERS[slot][1] == notice.desc, "matches the permanent equipment effect: " + label)
	_expect(Pack.contents().is_empty(), "no finished equipment in inventory")
	EquipmentManager.unequip(Slot.SUIT)
	EquipmentManager.unequip(Slot.GOGGLES)
	_expect(Pack.contents().is_empty(), "a lost coat or lens does not refund parts")

func _squeeze(values: Array, axis := JOY_AXIS_TRIGGER_LEFT) -> void:
	for value in values:
		var event := InputEventJoypadMotion.new()
		event.axis = axis
		event.axis_value = value
		get_viewport().push_input(event)
		await _frames(1)

func _check_pack(map) -> void:
	var bag = get_tree().get_first_node_in_group("backpack_ui")
	KeybindManager.set_primary_key("attack", KEY_B)
	_expect(KeybindManager.get_primary_event("open_pack") == null, "an older B binding wins")
	_expect(KeybindManager.get_gamepad_text("open_pack") == "左扳机 LT", "pack still has a pad shortcut")
	await _squeeze([1.0, 0.0], JOY_AXIS_TRIGGER_RIGHT)
	await _squeeze([0.06, 0.32, 0.58, 0.0])
	_expect(not bag.visible, "resting on LT or pulling RT leaves the pack closed")
	await _squeeze([0.7, 0.84, 1.0, 0.54, 0.72])
	_expect(bag.visible and get_tree().paused, "one squeeze opens once despite continuous pressure")
	await _squeeze([0.22, 0.74, 0.99, 0.0])
	_expect(not bag.visible and not get_tree().paused, "releasing and pressing LT again closes the pack")
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	trigger.axis_value = 1.0
	KeybindManager.set_primary_event("field_kit", trigger)
	await _squeeze([0.70, 0.83, 1.0, 0.56, 0.71], JOY_AXIS_TRIGGER_RIGHT)
	_expect(map.get_node("HUD/FieldKit").visible, "RT opens the kit just once")
	await _squeeze([0.12, 0.84, 0.98, 0.0], JOY_AXIS_TRIGGER_RIGHT)
	_expect(not get_tree().paused, "a second squeeze closes the kit")
	var paddle := InputEventJoypadButton.new()
	paddle.button_index = JOY_BUTTON_PADDLE1
	KeybindManager.set_primary_event("open_pack", paddle)
	await _squeeze([1.0, 0.0])
	_expect(not bag.visible and KeybindManager.get_gamepad_text("open_pack") == KeybindManager._binding_to_text(KeybindManager._serialize_event(paddle))
		and KeybindManager.get_primary_event("open_pack") == null,
		"a custom gamepad button replaces the trigger and updates the settings label")
	await _press(JOY_BUTTON_PADDLE1, true)
	_expect(bag.visible, "open with the rebound controller button")
	await _press(JOY_BUTTON_B, true)
	KeybindManager.reset_to_default()
	await _press(KEY_B)
	_expect(bag.visible and get_tree().paused and bag.entries.is_empty() and bag.bag.visible
		and bag.wallet.text == "0", "empty pocket is not a grid of locked items")
	await _press(KEY_ESCAPE)
	_expect(not get_tree().paused and not map._get_pause_menu().visible, "close once without opening pause")
	var pause = map._get_pause_menu()
	var button: Button = pause.get_node("VBox/BackpackBtn")
	await _press(KEY_ESCAPE)
	await _squeeze([1.0])
	_expect(not bag.visible and pause.visible, "LT never steals input from a modal")
	await _press(KEY_ESCAPE)
	await _squeeze([0.90, 0.0])
	_expect(not bag.visible and not get_tree().paused, "a held squeeze cannot fire after the menu closes")
	await _press(KEY_ESCAPE)
	await _click(button)
	_expect(bag.visible and bag.get_canvas_layer_node().layer > pause.get_canvas_layer_node().layer,
		"the pause shade stays behind the open pack")
	await _click(bag.leave)
	_expect(not bag.visible and get_tree().paused and button.has_focus(), "clicking back returns to the pack button")
	await _press(KEY_ESCAPE)
	_expect(not pause.visible and not get_tree().paused, "one more back resumes skiing")
	SaveSystem.select_slot(1)
	SaveSystem.save()
	SaveSystem.select_slot(2)
	GameManager.add_gold(134)
	for leg in Pack.Relay.LEGS:
		GameManager.set_story_flag("mail_lifted_" + leg)
	GameManager.set_story_flag("mail_sent_wind_fir")
	for id in Pack.Finds.ITEMS:
		GameManager.set_story_flag(id)
	GameManager.has_suit_fragment = true
	GameManager.has_goggles_part = true
	SaveSystem.save()
	KeybindManager.set_primary_key("open_pack", KEY_P)
	await _press(KEY_B)
	_expect(not bag.visible, "old binding released")
	await _press(KEY_P)
	KeybindManager.reset_to_default()
	_expect(bag.visible and bag.wallet.text == "134" and bag.entries.count("wax") == 1 and bag.stacks.wax.amount == 2 and bag.stacks.trail.amount == 5,
		"one icon per find even with two waxes and five markers")
	_expect(bag.entries.size() > bag.COUNT and not bag.entries.has("cirque_cloud_spurs")
		and not bag.entries.has(Pack.Finds.Hardware.SUN_BEARING), "equipment and mounted survey plates stay out")
	_expect(bag.entries.count("post_relay") == 1 and bag.stacks.post_relay.amount == 2,
		"only undelivered mail travels in one stack")
	_expect("highland_wind_trace" in bag.entries and "foundry_return_chime" in bag.entries
		and "hidden_cache_chain_memory" in bag.entries, "both signal clues and the survey box travel with the rider")
	var direction := InputEventJoypadButton.new()
	direction.button_index = JOY_BUTTON_DPAD_RIGHT
	KeybindManager.set_primary_event("open_pack", direction)
	bag.marks[0].grab_focus()
	await _press(JOY_BUTTON_DPAD_RIGHT, true)
	_expect(bag.visible and bag.selected != 0 and get_tree().paused, "a rebound direction navigates instead of closing the pack")
	KeybindManager.reset_to_default()
	if not bag.visible: bag.open_pack()
	bag.marks[0].grab_focus()
	var next_page := InputEventJoypadButton.new()
	next_page.button_index = JOY_BUTTON_RIGHT_SHOULDER
	KeybindManager.set_primary_event("open_pack", next_page)
	await _press(JOY_BUTTON_RIGHT_SHOULDER, true)
	KeybindManager.reset_to_default()
	_expect(bag.visible and bag.selected == bag.COUNT, "RB opens the next spread")
	await _press(JOY_BUTTON_LEFT_SHOULDER, true)
	_expect(bag.selected == 0, "LB returns to the first spread")
	var visited := {}
	while true:
		for i in bag.marks.size():
			if not bag.marks[i].visible:
				continue
			bag.marks[i].grab_focus()
			var key: String = bag.entries[bag.selected]
			var line: Dictionary = bag.stacks[key]
			_expect(bag.stamp.texture != null and bag.title.text == line.label and not visited.has(key), "unique image: " + key)
			_expect(bag.amounts[i].visible == (line.amount > 0) and bag.amounts[i].text == ("×%d" % line.amount if line.amount else ""),
				"only materials have a stock count: " + key)
			_expect(bag.title.get_theme_font("font") == Ink.BRUSH_FACE, "whole title " + key)
			_expect(bag.letter.get_line_count() <= 4 and bag.letter.get_rect().end.y < bag.leave.position.y, "legible description " + key)
			visited[key] = true
		if not bag.next.visible: break
		bag.next.pressed.emit()
	_expect(visited.size() == bag.stacks.size(), "all stacks across page turns: %d / %d" % [visited.size(), bag.stacks.size()])
	await _press(JOY_BUTTON_B, true)
	_expect(not bag.visible and not get_tree().paused, "controller back closes only the pack")
	SaveSystem.select_slot(1)
	SaveSystem.apply_progress(SaveSystem._read_slot(), true)
	await _press(KEY_B)
	_expect(bag.entries.is_empty() and bag.wallet.text == "0" and not bag.next.visible, "changing slots forgets all stale entries")
	await _press(KEY_B)
	SaveSystem.select_slot(2)
	SaveSystem.apply_progress(SaveSystem._read_slot(), true)
	await _press(KEY_B)
	_expect(bag.wallet.text == "134" and bag.entries.size() == visited.size(), "reopen the populated save")
	await _press(KEY_B)
	for leg in Pack.Relay.LEGS:
		GameManager.set_story_flag("mail_sent_" + leg)
	_expect(not Pack.contents().has("post_relay"), "handing off the last bag frees the slot")
	_expect(EquipmentManager.parts_available(Slot.SNOWBOARD) == 2 and EquipmentManager.refit(Slot.SNOWBOARD)
		and Pack.contents().wax.amount == 1 and EquipmentManager.refit(Slot.SNOWBOARD)
		and not Pack.contents().has("wax"), "the same wax stays visible until the last fitting")
	SaveSystem.select_slot(1)

func _visit(map, shop) -> void:
	var spot: String = map.name + "/" + shop.name
	var rider = map.get_node("Player")
	rider.travel_rescue_passage(shop.global_position + Vector2(-24, -53))
	map._refresh_room_membership()
	await _frames(34)
	_expect(rider.is_on_floor() and InteractionFocus.focused == shop, "reach " + spot + " at " + str(rider.position))
	if InteractionFocus.focused != shop:
		return
	_press_interact()
	await _frames(2)
	if shop.is_in_group("shop"):
		for row in shop.shop_panel.rows:
			for part: Label in [row.title, row.detail]:
				_expect(part.get_minimum_size().x <= 224 and part.get_rect().end.y < 51
						and part.get_rect().end.x <= row.note.position.x, "gear copy fits before price: " + part.text)
			_expect(row.title.get_rect().end.y <= row.detail.position.y, "room below " + row.title.text)
		for slot in [Slot.HELMET, Slot.GOGGLES]:
			var label: Label = shop.shop_panel.rows[shop._shelf.find(slot)].detail
			_expect(label.get_line_count() == 2 and label.text.replace("\n", " · ") == shop.OFFERS[slot][1],
					"the two-line offer preserves every bonus at " + spot)
		_expect(not shop.shop_panel.rows[3].line.visible and not shop.shop_panel.rows[1].line.visible,
			"no unreached lens or unstitched upgrade at " + spot)
		_expect(shop.shop_panel.refit.has_focus(), "workshop route without any purchasable goods")
		await _press(JOY_BUTTON_A, true)
	var artisan = shop.bench
	if shop.name == &"SmithNpc":
		_expect(artisan.voice.text == shop.get_resolved_dialogue() and not StoryLogManager.is_read("winter_pattern"), "the smith speaks without opening the trader journal")
	_expect(artisan and artisan.visible and artisan.choices.keys() == [Slot.SNOWBOARD, Slot.GOGGLES],
			"only the skis and the mentor's goggles at " + spot)
	if artisan and artisan.visible:
		await _press(JOY_BUTTON_A, true)
		_expect(artisan.details.visible and not artisan.fitting.visible, "no free refit without parts")
		await _press(JOY_BUTTON_B, true)
		_expect(artisan.shelf.visible and get_tree().paused, "controller returns to artisan")
		await _press(JOY_BUTTON_DPAD_DOWN, true)
		await _press(JOY_BUTTON_A, true)
		_expect(artisan.details.visible and not artisan.fitting.visible
				and artisan.details.item.text == EquipmentManager.FIRST_GOGGLES and not EquipmentManager.has_lighting(),
				"the gift can be inspected, not refitted for free or upgraded at " + spot)
		await _press(JOY_BUTTON_B, true)
		await _press(JOY_BUTTON_B, true)
	if shop.is_in_group("shop"):
		_expect(shop.shop_panel.refit.has_focus() and get_tree().paused, "return to shop button")
		GameManager.add_gold(108)
		shop._open_bench()
		GameManager.add_gold(-60)
		shop.use_focused()
		await _press(JOY_BUTTON_DPAD_UP, true)
		_expect(shop.shop_panel.rows[0].buy.has_focus(), "after spending, up skips the unaffordable board")
		GameManager.add_gold(-48)
		await _press(JOY_BUTTON_B, true)
	_expect(not shop.has_open_panel() and not get_tree().paused, "leave " + spot)
	get_tree().paused = false

func _click(button: Button) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = button.get_global_rect().get_center()
		get_viewport().push_input(event, true)
		await _frames(2)

func _press(index: int, pad := false) -> void:
	for down in [true, false]:
		var event
		if pad:
			event = InputEventJoypadButton.new()
			event.button_index = index
		else:
			event = InputEventKey.new()
			event.keycode = index
			event.physical_keycode = index
		event.pressed = down
		get_viewport().push_input(event)
		await _frames(2)
