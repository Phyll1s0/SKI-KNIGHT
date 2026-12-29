extends "res://tests/PackLedgerAudit.gd"

const Rolls := preload("res://scripts/systems/SurveyRolls.gd")
const VILLAGE := "res://scenes/maps/EndingVillage.tscn"
const GLACIER := "res://scenes/maps/GlacierMaze.tscn"
const HIGH := "res://scenes/maps/BlizzardHighlands.tscn"
const CAVE := "res://scenes/maps/IceCave.tscn"
const PEAK := "res://scenes/maps/SnowyPeak.tscn"


func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		push_error("SurveyRollsAudit requires an isolated profile")
		get_tree().quit(2)
		return
	TrailOptions.values.titles = false
	var slot := SaveSystem.active_slot
	SaveSystem.select_slot(4)
	_check_arrivals()
	SaveSystem.apply_progress({"gold": 9, "current_scene": VILLAGE}, true)
	var village = await _arrive_at(VILLAGE)
	await _village(village)
	_check_slots()
	_depart(village)
	var glacier = await _arrive_at(GLACIER)
	await _on_trail(glacier)
	_depart(glacier)
	var high = await _arrive_at(HIGH)
	await _workshop(high)
	_depart(high)
	GameManager.set_story_flag("descent_homecoming_complete")
	village = await _arrive_at(VILLAGE)
	await _homecoming(village)
	_depart(village)
	SaveSystem.select_slot(slot)
	await _frames(2)
	for failure in failures:
		push_error("SURVEY ROLLS: " + failure)
	if failures.is_empty():
		print("SURVEY_ROLLS_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _arrive_at(path: String) -> Node:
	var map = load(path).instantiate()
	map.area_title = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	await _frames(18)
	return map


func _depart(map: Node) -> void:
	get_tree().paused = false
	get_tree().current_scene = self
	map.free()


func _check_arrivals() -> void:
	SaveSystem.apply_progress({"gold": 110, "current_scene": VILLAGE}, true)
	for act in [-1, 0, 6]:
		_expect(not Rolls.owned(act) and not Rolls.available(act) and Rolls.price(act) == 0
			and not Rolls.buy(act), "out-of-range act %d" % act)
	_expect(Rolls.price(1) == 10 and Rolls.price(5) == 35, "price range")
	GameManager.discovered_rooms = {VILLAGE: {"ending_village": true}, GLACIER: {}, CAVE: {"echo_vault": false}}
	GameManager.charted_tracks[PEAK] = {"pilgrimage_ridge": {"*": true}}
	GameManager.sighted_places[HIGH] = {"shop:1:2": true}
	GameManager.atlas_goal = "SnowyPeak"
	for act in range(2, 6):
		_expect(Rolls.price(act) > Rolls.price(act - 1), "price rises with altitude")
		_expect(not Rolls.available(act) and not Rolls.buy(act), "village and previews grant no act %d" % act)
	_expect(GameManager.gold == 110 and GameManager.story_flags.is_empty(), "no payment for a preview")
	SaveSystem.apply_progress({"current_scene": HIGH, "evolution_count": 1}, true)
	_expect(Rolls.available(2) and Rolls.available(3) and not Rolls.available(4), "legacy keeper and camp")
	SaveSystem.apply_progress({"current_scene": VILLAGE, "story_flags": {"boss3_defeated": true}}, true)
	_expect(Rolls.available(4) and not Rolls.available(5), "an open gate is not an arrival")
	for zone: String in ["RimeWorks", "WindAbbey", "ChimeFault", "NorthTraverse", "MoonTraverse"]:
		var path := "res://scenes/maps/%s.tscn" % zone
		SaveSystem.apply_progress({"current_scene": VILLAGE, "discovered_rooms": {path: {"old_room": true}}}, true)
		for act in range(2, 6):
			_expect(Rolls.available(act) == (zone in Rolls.Journey.ACTS[act - 1]) and not Rolls.owned(act),
				"legacy discovery in " + zone)


func _village(map) -> void:
	var stall = map.get_node("SurveyStall")
	await _ski(map.get_node("Player"), 0)
	_expect(not stall.can_focus(), "the map seller leaves the jump cue clear")
	await _ski(map.get_node("Player"), stall.position.x)
	_expect(InteractionFocus.focused == stall and stall.has_node("Courier"), "ride up to the village sled")
	if InteractionFocus.focused != stall:
		return
	_press_interact()
	await _frames(2)
	var page = stall.counter
	_expect(get_tree().paused and page.visible and not StoryLogManager.is_read("winter_pattern"),
		"map stall opens without introducing the tailoring journal")
	_expect(page.rows[0].note.text == "金币不足" and page.leave.has_focus() and not Rolls.buy(1),
		"nine coins are not enough")
	for row in page.rows.slice(1):
		_expect(not row.line.visible and row.buy.disabled, "no locked previews")
	GameManager.add_gold(1)
	_expect(SaveSystem.save(), "seed a complete slot")
	var before := SaveSystem.read_slot(4)
	var pending := SaveSystem.SAVE_PATH + ".pending"
	var changes := []
	var on_gold := func(amount): changes.append(amount)
	var on_story := func(key, _value): changes.append(key)
	GameManager.gold_changed.connect(on_gold)
	GameManager.story_flag_changed.connect(on_story)
	# A directory in the pending file's place forces the real write to fail.
	var blocked := DirAccess.make_dir_absolute(pending) == OK
	_expect(blocked, "block only the QA pending file")
	if blocked:
		await _click(page.rows[0].buy)
		_expect(DirAccess.remove_absolute(pending) == OK, "unblock the QA pending file")
		_expect(not Rolls.owned(1) and GameManager.gold == 10 and GameManager.story_flags == before.story_flags
			and changes.is_empty() and SaveSystem.read_slot(4) == before, "failed write is invisible to observers and disk")
		_expect(page.greeting.text.contains("未能存档") and page.rows[0].buy.visible, "retry remains available")
	await _click(page.rows[0].buy)
	GameManager.gold_changed.disconnect(on_gold)
	GameManager.story_flag_changed.disconnect(on_story)
	_expect(changes.size() == 2 and Rolls.owned(1) and GameManager.gold == 0 and page.leave.has_focus(),
		"buy at the exact price, then focus the exit")
	var saved := SaveSystem.read_slot(4)
	_expect(saved.gold == 0 and saved.story_flags.get(Rolls.FLAG % 1, false), "purchase survives on disk")
	for field in ["discovered_rooms", "charted_tracks", "sighted_places", "atlas_room", "atlas_goal"]:
		_expect(saved[field] == before[field], "paper changes no " + field)
	await _press(KEY_ESCAPE)
	_expect(not get_tree().paused and not stall.has_open_panel(), "resume after trading")
	GameManager.add_gold(100)
	_expect(not Rolls.buy(1) and GameManager.gold == 100, "duplicate refused even with enough gold")


func _check_slots() -> void:
	SaveSystem.select_slot(5)
	SaveSystem.apply_progress({"gold": 42, "current_scene": VILLAGE}, true)
	_expect(SaveSystem.save() and not Rolls.owned(1) and not Rolls.available(2), "new slot does not inherit paper")
	SaveSystem.select_slot(4)
	SaveSystem.apply_progress(SaveSystem.read_slot(4), true)
	_expect(Rolls.owned(1) and GameManager.gold == 0, "reopen the paid journey")


func _on_trail(map) -> void:
	var merchant = map.get_node("ShopMerchant")
	map.get_node("Player").travel_rescue_passage(Vector2(509, 852))
	await _frames(20)
	_expect(InteractionFocus.focused == merchant and Rolls.available(2), "actual glacier camp")
	if InteractionFocus.focused != merchant:
		return
	GameManager.add_gold(40)
	_press_interact()
	await _frames(2)
	var leaf = merchant.shop_panel
	_expect(leaf.rows.size() == 3 and leaf.leave.has_focus(), "original stock and default focus")
	await _press(JOY_BUTTON_DPAD_LEFT, true)
	_expect(leaf.rolls.has_focus(), "controller reaches the paper counter")
	await _press(JOY_BUTTON_A, true)
	var page = merchant.counter
	if not page:
		_expect(false, "open the counter")
		return
	_expect(not leaf.visible and page.rows[1].buy.has_focus() and not page.rows[2].line.visible,
		"only the first two volumes at the glacier")
	await _press(JOY_BUTTON_A, true)
	_expect(Rolls.owned(2) and GameManager.gold == 25 and page.gold.text == "25", "buy at the sled")
	await _press(JOY_BUTTON_B, true)
	_expect(leaf.rolls.has_focus() and leaf.gold.text == "25" and get_tree().paused, "back to the same shop")
	for pair in [[HIGH, "buried_watchtower"], [CAVE, "echo_vault"], [PEAK, "pilgrimage_ridge"]]:
		GameManager.discover_room(pair[0], pair[1])
	GameManager.add_gold(75)
	await _click(leaf.rolls)
	var bottom := 0.0
	for row in page.rows:
		var item: Control = row.note if row.buy.disabled else row.buy
		var box := item.get_global_rect()
		_expect(row.line.visible and box.position.y >= bottom and box.end.y < page.leave.get_global_rect().position.y,
			"five full-size rows fit above the footer")
		bottom = box.end.y
	await _press(KEY_DOWN)
	await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	_expect(Rolls.owned(5) and not Rolls.owned(3) and not Rolls.owned(4) and GameManager.gold == 65,
		"buy a later volume independently by keyboard")
	await _press(KEY_ENTER)
	_expect(leaf.rolls.has_focus() and GameManager.gold == 65, "repeated confirm cannot buy another roll")
	await _press(KEY_ESCAPE)
	_expect(not get_tree().paused, "leave the main stock")


func _workshop(map) -> void:
	var shop = map.get_node("WorkshopMerchantBossApproach")
	var player = map.get_node("Player")
	player.travel_rescue_passage(shop.global_position + Vector2(-24, -53))
	map._refresh_room_membership()
	await _frames(34)
	_expect(InteractionFocus.focused == shop, "reach the highland workshop")
	if InteractionFocus.focused != shop:
		return
	GameManager.set_story_flag("boss1_defeated")
	for flag in shop.Relics.FABRIC:
		GameManager.set_story_flag(flag)
	GameManager.has_suit_fragment = true
	GameManager.has_goggles_part = true
	GameManager.add_gold(400)
	_press_interact()
	await _frames(2)
	var leaf = shop.shop_panel
	_expect(leaf.rows.size() == 5 and leaf.rows[0].buy.has_focus(), "full workshop defaults to the helmet")
	for row in leaf.rows:
		_expect(row.line.visible and row.buy.get_global_rect().end.y < leaf.rolls.get_global_rect().position.y,
			"all five workshop offers clear the new footer")
	_expect(not leaf.refit.get_global_rect().intersects(leaf.rolls.get_global_rect())
		and not leaf.leave.get_global_rect().intersects(leaf.rolls.get_global_rect()), "footer separation")
	leaf.refit.grab_focus()
	await _press(KEY_RIGHT)
	_expect(leaf.rolls.has_focus(), "workshop footer reaches paper")
	await _press(KEY_ENTER)
	await _press(KEY_ENTER)
	_expect(Rolls.owned(3) and GameManager.gold == 445, "buy the highland roll at the workshop")
	await _press(KEY_ESCAPE)
	await _press(KEY_LEFT)
	_expect(leaf.refit.has_focus(), "workshop still reaches refitting")
	await _press(KEY_ESCAPE)


func _homecoming(map) -> void:
	var stall = map.get_node("SurveyStall")
	_expect(not stall.has_node("Courier") and map.has_node("PostFriend"), "one courier on the balcony")
	await _ski(map.get_node("Player"), stall.position.x)
	_press_interact()
	await _frames(2)
	if not stall.has_open_panel():
		_expect(false, "village counter still open for business")
		return
	await _press(JOY_BUTTON_A, true)
	_expect(Rolls.owned(4) and GameManager.gold == 420, "buy the last missing roll back in town")
	await _click(stall.counter.leave)
	_expect(not get_tree().paused, "leave the village counter with the mouse")
	SaveSystem.apply_progress(SaveSystem.read_slot(4), true)
	for act in range(1, 6):
		_expect(Rolls.owned(act) and not Rolls.buy(act), "all paid volumes persist")
	SaveSystem.select_slot(5)
	SaveSystem.apply_progress(SaveSystem.read_slot(5), true)
	_expect(GameManager.gold == 42 and not Rolls.owned(1) and not Rolls.available(5), "other journey unaffected")
