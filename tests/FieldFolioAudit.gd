extends "res://tests/SkiTraversalAudit.gd"

const FOLIO := preload("res://scripts/ui/FieldFolio.gd")
const CHART := preload("res://scripts/ui/MountainChart.gd")

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	TrailOptions.values.titles = false
	var map := preload("res://scenes/maps/TestMap.tscn").instantiate()
	map.area_title = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	await _frames(20)
	for ch in "雪誓徽记剧情日志回锋纹逆风留言第一守锁者岚爪回铃手记瞭望台·":
		_expect(load(FOLIO.INK.BRUSH).has_char(ch.unicode_at(0)), "brush glyph " + ch)
	for line in ["驮橇行商", "货单", "风雪工棚", "避风匠棚", "整备", "风雪针样", "星纹雪服", "照夜雪镜", "乘风双板", "巡山雪盔", "明光镜片", "暖帽绒", "显示", "声音", "操控", "辅助", "察看", "点火", "登篮", "返航", "山路拾遗", "背包", "修板匠", "改良", "招式", "北岭山口", "星霜冰川", "折风高脊", "深井冰窟", "雪冠绝顶", "旧试板坪", "墨冰迷廊", "归程新雪道", "回到营火", "回铃手记"]:
		_check_type(line, FOLIO.INK.BRUSH_FACE)
	for line in ["赫尔岑", "蓝袍巫师", "风门巫师 · 逆风执杖", "白夜回响", "灯火连山", "白夜尽头", "第六张底片", "北岭红围巾"]:
		_check_type(line, FOLIO.INK.BRUSH_FACE)
	_check_type("舊巡山廊", FOLIO.INK.LEGACY_FACE)
	var title := Label.new()
	FOLIO.INK.heading(title, 38)
	FOLIO.INK.set_title(title, "舊巡山廊")
	_expect(title.get_theme_font("font") == FOLIO.INK.LEGACY_FACE, "fallback as a whole title")
	FOLIO.INK.set_title(title, "回铃手记")
	_expect(title.get_theme_font("font") == FOLIO.INK.BRUSH_FACE, "turning a page restores the brush")
	title.free()
	await _ski(map.get_node("Player"), 400)
	await _check_camp(map)
	await _check_field(map)
	await _check_full_belt(map)
	await _check_chart(map)
	await _check_hidden_entrance(map)
	await _check_objects(map)
	for failure in failures:
		push_error("FIELD_FOLIO: " + failure)
	if failures.is_empty(): print("FIELD_FOLIO_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _check_type(words: String, expected: Font) -> void:
	var server := TextServerManager.get_primary_interface()
	var face := FOLIO.INK.title_face(words)
	_expect(face == expected, "face for " + words)
	var run := server.create_shaped_text()
	server.shaped_text_add_string(run, words, face.get_rids(), 42)
	server.shaped_text_shape(run)
	var glyphs := server.shaped_text_get_glyphs(run)
	_expect(glyphs.size() == words.length(), "glyph count for " + words)
	for glyph in glyphs:
		_expect(glyph.font_rid == expected.get_rids()[0] and glyph.index > 0, "mixed or missing glyph in " + words)
	server.free_rid(run)


func _check_objects(map) -> void:
	const Finds := preload("res://scripts/systems/TrailFinds.gd")
	var pause = map._get_pause_menu()
	var journal = pause.get_node("Journal")
	for key: String in Finds.ITEMS:
		GameManager.set_story_flag(key, false)
	pause.open_menu()
	pause._show_journal(true)
	_expect(not journal.objects.visible, "nothing hinted at in an empty pack")
	var pages := StoryLogManager.get_read_count()
	GameManager.set_story_flag("coat_copper")
	pause._show_journal(true)
	journal.objects.pressed.emit()
	var collection = journal.keepsakes
	_expect(collection.entries == ["coat_copper"] and not collection.counter.visible, "only the recovered spool")
	await _key(KEY_ESCAPE)
	_expect(get_tree().paused and journal.visible and journal.objects.has_focus(), "one back returns to the index")
	const Marks := preload("res://scripts/systems/HiddenCache.gd")
	for key: String in Finds.ITEMS:
		GameManager.set_story_flag(key)
	GameManager.set_story_flag(Marks._BLONDE_SKIN_UNLOCK_FLAG)
	pause._show_journal(true)
	journal.objects.pressed.emit()
	_expect(collection.entries[collection.selected] == "coat_copper", "reopening follows the item, not its slot")
	while collection.previous.visible:
		collection.previous.pressed.emit()
	for key in Finds.Relics.GOODS:
		_expect(collection.entries.has(key), "every fitting can be inspected: " + key)
	var cutouts := {}
	for i in collection.entries.size():
		var id: String = collection.entries[i]
		if i > 0 and i % collection.COUNT == 0:
			await _key(KEY_PAGEDOWN)
		collection.marks[i % collection.COUNT].grab_focus()
		_expect(collection.title.text == Finds.ITEMS[id][1] and collection.stamp.texture != null, id)
		var image: AtlasTexture = collection.stamp.texture
		var key := image.atlas.resource_path + str(image.region)
		_expect(not cutouts.has(key), "each memento has its own silhouette: " + id)
		_expect(Rect2(Vector2.ZERO, image.atlas.get_size()).encloses(image.region), "illustration inside the sheet: " + id)
		cutouts[key] = id
		_expect(collection.title.get_theme_font("font") == FOLIO.INK.BRUSH_FACE, "legible " + id)
		_expect(collection.letter.get_line_count() <= collection.letter.max_lines_visible, "no overflow: " + id)
		var line: Label = collection.effects
		if id in Marks._TRAIL_CACHE_IDS:
			_expect(line.visible and "路标 5/5" in line.text and "刹车蓄势 +0.15 秒" in line.text and "晨曦发色" in line.text,
				"all five lessons recall both earned bonuses: " + id)
		else:
			_expect("路标" not in line.text and "发色" not in line.text, "no stale bonus on " + id)
		if line.visible:
			var width := line.get_theme_font("font").get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, line.get_theme_font_size("font_size")).x
			_expect(width <= 510.0 and not line.get_rect().intersects(collection.letter.get_rect()), "one clear line of effects: " + id)
	_expect(not collection.next.visible and collection.previous.visible, "last collected spread")
	var final_index: int = collection.selected
	collection.marks[-1].pressed.emit()
	collection.next.pressed.emit()
	_expect(collection.selected == final_index, "empty slots and the end of the book never wrap")
	await _pad(JOY_BUTTON_B)
	_expect(journal.visible and journal.objects.has_focus(), "gamepad returns to keepsakes button")
	_expect(pages == StoryLogManager.get_read_count(), "keepsakes never mint journal pages")
	pause.close_menu()


func _check_camp(map) -> void:
	var camp = map.get_node("SavePoint1")._rest_menu
	var oaths = map.get_node("HUD/SnowOathMenu")
	for id in ["return_edge", "light_snow_blade", "pathfinding_bell"]:
		SnowOathManager.unlock_oath(id, false)
	_press_interact()
	await _frames(3)
	_expect(camp.visible and get_tree().paused, "interact at the first bell")
	if not camp.visible: return
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	_expect(camp._caption.text == "雪誓徽记", "the focused pin opens the named page")
	await _pad(JOY_BUTTON_A)
	_expect(oaths.visible and not camp.visible and get_tree().paused, "open equipment without breaking camp")
	if not oaths.visible: return
	_expect(oaths._tiles.size() == 15 and oaths._tiles.return_edge.has_focus(), "focus enters the first available pin")
	for id in SnowOathManager.OATH_ORDER:
		var icon := preload("res://scripts/ui/FieldFolio.gd").pin(id)
		_expect(Rect2(Vector2.ZERO, icon.atlas.get_size()).encloses(icon.region), id + " has a valid icon")
		_expect(oaths._tiles[id].get_rect().end.x < 748, id + " stays left of the divider")
		var family: String = SnowOathManager.get_definition(id).category
		var row: int = oaths.FAMILIES.keys().find(family)
		_expect(oaths._tiles[id].position.y == oaths._tiles[SnowOathManager.OATH_ORDER[row * 3]].position.y,
			id + " grouped by discipline")
	await _pad(JOY_BUTTON_A)
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	await _pad(JOY_BUTTON_A)
	_expect(oaths.get_pending_cost() == 3 and not oaths._confirm_button.disabled,
		"two pins occupy three sockets")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	_expect(oaths.get_pending_cost() == 3 and not oaths._toggle_button.visible, "locked pin cannot be equipped")
	for label in oaths.find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			for pin in SnowOathManager.OATHS.values():
				_expect(not label.text.contains(pin.source), "no unlock keys on the page")
			for hint in ["隐藏破甲挑战", "读完三位", "击败第一", "从冰川商人", "北岭山口", "雪山入口", "重燃蓝灯"]:
				_expect(not label.text.contains(hint), "no directions to an undiscovered pin")
	await _pad(JOY_BUTTON_B)
	_expect(SnowOathManager.equipped_oaths.is_empty() and get_tree().paused and camp.visible
		and camp._choices.get_node("Oaths").has_focus(), "cancel discards changes and restores focus at the bell")
	await _pad(JOY_BUTTON_A)
	await _pad(JOY_BUTTON_A)
	for i in 3: await _pad(JOY_BUTTON_DPAD_DOWN)
	_expect(oaths._confirm_button.has_focus(), "the last row leads to confirm")
	await _pad(JOY_BUTTON_A)
	_expect(SnowOathManager.is_equipped("return_edge") and camp.visible and get_tree().paused, "commit returns to camp")
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	await _pad(JOY_BUTTON_A)
	var atlas = map.get_node("HUD/Minimap/FullMap")
	_expect(atlas.is_open(), "map opens from the same pause")
	await _pad(JOY_BUTTON_B)
	_expect(camp.visible and camp._choices.get_node("Map").has_focus(), "map returns to its camp button")
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	_expect(camp._caption.text == "手记", "the book has a short caption")
	await _pad(JOY_BUTTON_A)
	var book = get_tree().get_first_node_in_group("story_log_ui")
	_expect(book.visible and book.get_visible_entry_ids().is_empty(), "empty journal at the camp")
	await _pad(JOY_BUTTON_B)
	_expect(camp.visible and camp._choices.get_node("StoryLog").has_focus(), "journal returns to its camp button")
	await _pad(JOY_BUTTON_B)
	_expect(not get_tree().paused and not camp.visible, "only leaving the camp resumes skiing")

func _check_field(map) -> void:
	var book = get_tree().get_first_node_in_group("story_log_ui")
	StoryLogManager.record_entry("one", "逆风留言", "听见两声铃。","山脚小屋","纸条",false)
	StoryLogManager.record_entry("two", "折风路标", "沿着风折断的方向往上。","雪线入口","碑文",false)
	await _pad(JOY_BUTTON_DPAD_UP)
	_expect(book.visible and book._choice == "two", "new entry opens at the last page")
	await _pad(JOY_BUTTON_DPAD_UP)
	_expect(book.visible and book._choice == "one", "up moves through the index instead of closing the book")
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	_expect(book._choice == "two" and not book._prev.disabled and book._next.disabled, "turn a page")
	await _pad(JOY_BUTTON_DPAD_LEFT)
	await _pad(JOY_BUTTON_B)
	await _key(KEY_N)
	_expect(book.visible and book._choice == "one", "keyboard reopens a bookmarked page")
	await _key(KEY_N)
	_expect(not book.visible and not get_tree().paused, "journal key resumes skiing")
	var kit = map.get_node("HUD/FieldKit")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_expect(kit.visible and kit.strip.get_child_count() == 1 and kit.caption.text == "回锋纹",
		"only the pinned oath appears in the field, empty sockets remain at camp")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_expect(kit.visible and kit.leave.has_focus(), "down reaches the return button")
	await _pad(JOY_BUTTON_A)
	_expect(not kit.visible and not get_tree().paused, "confirm return releases the pause")
	SnowOathManager.unlock_oath("light_snow_blade", false)
	_expect(SnowOathManager.set_loadout(["return_edge", "light_snow_blade"]), "two worn pins")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	_expect(kit.visible and kit.strip.get_child_count() == 2 and kit.strip.get_child(1).has_focus(),
		"right moves the read-only field strip")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_DPAD_UP)
	_expect(kit.strip.get_child(1).has_focus(), "return remembers the last tile")
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	_expect(kit.heading.text == "雪具" and kit.strip.get_child_count() == 1, "one worn pair, no empty gear sockets")
	await _pad(JOY_BUTTON_LEFT_SHOULDER)
	_expect(kit.heading.text == "雪誓徽记", "no placeholder page for unlearned moves")
	await _pad(JOY_BUTTON_B)
	_expect(not kit.visible and not get_tree().paused, "close the field strip")

func _check_full_belt(map) -> void:
	var saved := SaveSystem.capture_progress().duplicate(true)
	var hints: bool = TrailOptions.values.input_hints
	TrailOptions.values.input_hints = false
	GameManager.player_level = 10
	GameManager.discover_room("res://scenes/maps/SnowyPeak.tscn", "summit_ribbon")
	for flag in ["twin_blue_transom", "twin_return_glow", "forest_post_passed", "refit_sword_1", "refit_wax_1"]:
		GameManager.set_story_flag(flag)
	var pins := ["ember_knot", "sail_edge"]
	for id in SnowOathManager.OATH_ORDER:
		SnowOathManager.unlock_oath(id, false)
		if SnowOathManager.get_definition(id).cost == 1:
			pins.append(id)
		var icon := FOLIO.pin(id)
		_expect(icon.get_width() == icon.get_height(), "square mount without stretching " + id)
	_expect(pins.size() == 9 and SnowOathManager.set_loadout(pins), "nine pins on eleven sockets")
	var kit = map.get_node("HUD/FieldKit")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	for tile in kit.strip.get_children():
		var rect: Rect2 = tile.get_global_rect()
		_expect(rect.position.x >= 78 and rect.end.x <= 1202, "strip respects both edges: " + str(rect))
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	_expect(kit.detail.visible and "+2 / +3" in kit.detail.text, "wax stats are not input prompts")
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	_expect(kit.detail.visible and "+2" in kit.detail.text, "tempered damage survives hidden prompts")
	await _pad(JOY_BUTTON_B)
	var leaf = map._get_pause_menu().get_node("Journal")
	leaf._draw_kit()
	var count := 0
	for pin in leaf.loadout.get_children():
		if pin.tooltip_text.is_empty(): continue
		count += 1
		_expect(pin.position.x >= 716 and pin.get_rect().end.x <= 1163, "pin stays on the right page")
	_expect(count == pins.size(), "journal draws every pin")
	TrailOptions.values.input_hints = hints
	SaveSystem.apply_progress(saved, true)

func _check_chart(map) -> void:
	var atlas = map.get_node("HUD/Minimap/FullMap")
	var file: String = map.scene_file_path
	GameManager.clear_room_progress()
	GameManager.discover_room(file, "training_yard")
	GameManager.enter_room(file, "training_yard", "")
	GameManager.chart_ground(file,"training_yard",Vector2(500,665))
	atlas.open_map()
	_expect(not atlas._tabs.visible and atlas.get_filter() == 0, "no unused filters on a blank hillside")
	_expect(atlas._on_approach(), "the village and the camp share the approach")
	var before := GameManager.charted_tracks.duplicate(true)
	atlas._pan_by(Vector2(1600, -900))
	_expect(atlas._pan.is_zero_approx(), "the entire approach already fits")
	await _key(KEY_EQUAL)
	atlas._pan_by(Vector2(1600, -900))
	_expect(atlas._pan.x > 0 and atlas._pan.x < 150 and is_zero_approx(atlas._pan.y),
			"only the cropped length can scroll")
	await _key(KEY_TAB)
	_expect(atlas.visible and get_tree().paused and not atlas._can_locate() and atlas._pan.is_zero_approx()
			and is_equal_approx(atlas._zoom, atlas.SURVEY_ZOOM), "Tab returns to the rider inside the map")
	atlas.open_map()
	atlas.close_map()
	_expect(not get_tree().paused and before == GameManager.charted_tracks, "repeated opening cannot strand the pause or grant ink")
	GameManager.discover_room(file, "lift_gorge")
	GameManager.chart_ground(file,"lift_gorge",Vector2(4590,538))
	GameManager.enter_room(file,"lift_gorge","")
	atlas.open_map()
	_expect(atlas._passes.size() == 1 and atlas._frontiers.size() > 0, "the upper ridge inks its takeoff, not its destination")
	await _pad(JOY_BUTTON_A)
	_expect(atlas.get_filter() == 1 and atlas._guide.visible, "cycle to the frontier")
	await _pad(JOY_BUTTON_A)
	_expect(atlas.get_filter() == 2 and atlas.get_selected_room_id() == "lift_gorge", "a skill filter centers the source room")
	_expect(not atlas.select_room("mentor_observatory"), "chart cannot enter an uncharted destination")
	await _pad(JOY_BUTTON_LEFT_SHOULDER)
	_expect(is_equal_approx(atlas._zoom, atlas.SURVEY_ZOOM), "one shoulder press opens the pass profile")
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	_expect(is_equal_approx(atlas._zoom, 1.0), "one shoulder press returns to the atlas")
	# The dummy renderer does not execute draw calls. Supply the screen-space
	# pin it would have drawn, then use the actual map input handler.
	atlas._exit_pin = Vector2(224,186)
	_pin_click(atlas, false)
	_expect(is_equal_approx(atlas._zoom, atlas.SURVEY_ZOOM), "the highlighted marker opens its takeoff")
	_pin_click(atlas, true)
	_expect(is_equal_approx(atlas._zoom, atlas.SURVEY_ZOOM), "a double click does not undo the first click")
	_pin_click(atlas, false)
	_expect(is_equal_approx(atlas._zoom, 1.0) and atlas.get_filter() == 2, "return without losing the selected pass")
	_expect(atlas._get_pathfinding_preview_rooms().is_empty(), "no unseen outlines without a bell")
	await _pad(JOY_BUTTON_RIGHT_STICK)
	_expect(atlas.is_open() and atlas.get_filter() == 0 and atlas.get_selected_room_id() == "lift_gorge"
			and not atlas._guide.visible and not atlas._can_locate(), "R3 leaves a filter for the skier")
	atlas.close_map()
	SnowOathManager.set_loadout(["pathfinding_bell"])
	atlas.open_map()
	atlas.set_filter(2)
	var sketches: Array[Dictionary] = atlas._get_pathfinding_preview_rooms()
	_expect(sketches.size() == 1 and sketches[0].id == "mentor_observatory" and not atlas.select_room("mentor_observatory"),
		"the bell sketches only the adjoining pass and does not survey it")
	atlas.close_map()
	SnowOathManager.set_loadout(["return_edge"])
	GameManager.discover_room(file, "mentor_observatory")
	GameManager.chart_ground(file,"mentor_observatory",Vector2(4600,260))
	atlas.open_map()
	_expect(atlas.get_filter() == 0 and atlas._passes.size() == 1,
		"opening resets the lens and deduplicates a two-way skill gate")
	atlas.set_filter(2)
	_expect(atlas._legend.text.contains("后空翻"), "a known gate names the skill")
	atlas.close_map()
	var seal := {"kind":"shortcut", "requirement":"冰刃", "unlock_flag":"watchtower_frontcourt_shortcut"}
	_expect(CHART.skill_pass(seal) and CHART.locked(seal), "a breakable shortcut starts as a skill pass")
	GameManager.set_story_flag(seal.unlock_flag, true)
	_expect(not CHART.skill_pass(seal) and not CHART.locked(seal), "a broken seal stays a normal passage")

func _check_hidden_entrance(map) -> void:
	var mini = map.get_node("HUD/Minimap")
	var atlas = mini.full_map
	var file: String = map.scene_file_path
	GameManager.clear_room_progress()
	SnowOathManager.set_loadout(["pathfinding_bell"])
	var host := "rescue_mail_hall"
	var secret := "rescue_mail_back"
	var edge := {}
	for room in mini._rooms:
		if room.id != host: continue
		for gate in room.exits:
			if gate.target_room == secret: edge = gate
	_expect(not edge.is_empty(), "the archive connects to its old hall")
	if edge.is_empty(): return
	GameManager.discover_room(file,host)
	GameManager.chart_ground(file,host,edge.position)
	GameManager.enter_room(file,host,"")
	atlas.open_map()
	_expect(CHART.unseen_secret(file,edge), "standing at the hidden mouth is not discovery")
	_expect(atlas._frontiers.all(func(m): return m.edge.target_room!=secret), "no hidden frontier")
	for panel in [mini,atlas]:
		_expect(panel._get_pathfinding_preview_rooms().all(func(r):return r.id!=secret),
			"the bell never reveals an unentered recess")
	for point in mini._points:
		if point.pos.distance_to(edge.position)<48:
			_expect(not mini._point_visible(point), "the live marker also disappears")
	atlas.close_map()
	GameManager.discover_room(file,secret)
	GameManager.chart_ground(file,secret,edge.passage_peer)
	var stored: Variant = JSON.parse_string(JSON.stringify(GameManager.charted_tracks))
	GameManager.restore_chart(stored)
	atlas.open_map()
	_expect(not CHART.unseen_secret(file,edge), "hidden passage is charted after entry and restore")
	_expect(atlas._get_selected_room().exits.has(edge), "the chart now pairs the actual mouths")
	var place := Vector2(250,140)
	var gate := {"destination":"inner","target":secret,"sill":edge.position,"peer":edge.passage_peer}
	atlas._register_mouth(place, gate)
	_map_button(atlas, place, false)
	_expect(atlas.get_selected_room_id() == host, "a stray release must not follow a gate")
	_map_button(atlas, place + Vector2.RIGHT * 90, true)
	_map_button(atlas, place, false)
	_expect(atlas.get_selected_room_id() == host, "fast drag without motion events followed a gate")
	_map_button(atlas, place + Vector2.RIGHT * 23, true)
	_map_button(atlas, place + Vector2.RIGHT * 21, false)
	_expect(atlas.get_selected_room_id() == host, "a release just inside the gate stole another click")
	_map_button(atlas, place, true)
	_map_button(atlas, place, false, true)
	_expect(atlas.get_selected_room_id() == host, "a canceled click followed a gate")
	_map_button(atlas, place, true)
	_map_button(atlas, place + Vector2.ONE, false)
	_expect(atlas.get_selected_room_id() == secret, "click follows the discovered entrance")
	var runs: Array = atlas._survey.inked_runs(file,secret)
	_expect(not runs.is_empty() and atlas._survey_center(atlas._get_selected_room(),runs)==edge.passage_peer,
		"arrive at the opposite sill, never the room midpoint")
	_expect(atlas.select_room(host), "return to the known mouth")
	_expect(atlas._mouth_at(place).is_empty() and atlas._near_gate.is_empty(), "old gate survived a room change")
	atlas._register_mouth(place, gate)
	atlas._near_gate = atlas._mouth_at(place)
	var follow := InputEventJoypadButton.new()
	follow.button_index = JOY_BUTTON_X
	follow.pressed = true
	get_viewport().push_input(follow)
	_expect(atlas.is_open() and atlas.get_selected_room_id() == secret and atlas._arrival == edge.passage_peer,
		"X follows the paired mouth without closing the map")
	_check_mouth_bindings(atlas, host, secret, place, gate)
	await _pad(JOY_BUTTON_B)
	_expect(not atlas.is_open(), "B still exits the chart")
	KeybindManager.reset_to_default()
	SnowOathManager.set_loadout(["return_edge"])

func _check_mouth_bindings(atlas: FullMap, host: String, secret: String, place: Vector2, gate: Dictionary) -> void:
	var rt := InputEventJoypadMotion.new()
	rt.axis = JOY_AXIS_TRIGGER_RIGHT
	rt.axis_value = 0.95
	KeybindManager.set_primary_event("attack", rt)
	for n in 2:
		atlas.select_room(host)
		atlas._register_mouth(place, gate)
		atlas._near_gate = atlas._mouth_at(place)
		get_viewport().push_input(rt.duplicate())
		_expect(atlas.get_selected_room_id() == (secret if n == 0 else host), "one crossing per squeeze")
	_expect(KeybindManager.get_prompt_text(atlas._mouth_action()) == "右扳机 RT", "the prompt follows the trigger")
	rt.axis_value = 0.0
	get_viewport().push_input(rt)
	KeybindManager.reset_to_default()
	for action in ["move_right", "interact"]:
		var x := InputEventJoypadButton.new()
		x.button_index = JOY_BUTTON_X
		x.pressed = true
		KeybindManager.set_primary_event(action, x)
		atlas.select_room(host)
		atlas._register_mouth(place, gate)
		atlas._near_gate = atlas._mouth_at(place)
		get_viewport().push_input(x)
		_expect(atlas.get_selected_room_id() == secret and KeybindManager.get_prompt_text(atlas._mouth_action()) == "X",
			"the displaced button follows the mouth when attack is reserved")
		x.pressed = false
		get_viewport().push_input(x)
		if action != "interact": KeybindManager.reset_to_default()
	# With Attack now on B the next press must still return to the slope.
	atlas.select_room(host)
	atlas._register_mouth(place, gate)
	atlas._near_gate = atlas._mouth_at(place)


func _map_button(atlas: FullMap, point: Vector2, down: bool, canceled := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.canceled = canceled
	event.position = point
	atlas._on_map_canvas_input(event)

func _pin_click(atlas, twice: bool) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.double_click = twice and down
		event.position = atlas._exit_pin
		atlas._on_map_canvas_input(event)

func _pad(index: JoyButton) -> void:
	for pressed in [true,false]:
		var button := InputEventJoypadButton.new()
		button.button_index = index
		button.pressed = pressed
		Input.parse_input_event(button)
		await _frames(3)

func _key(code: Key) -> void:
	for pressed in [true,false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = pressed
		Input.parse_input_event(key)
		await _frames(3)
