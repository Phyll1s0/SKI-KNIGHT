extends "res://tests/SkiTraversalAudit.gd"

const Story := preload("res://scripts/systems/BellChronicle.gd")
const Glass := preload("res://scripts/systems/GlassPlate.gd")
const Sheet := preload("res://scripts/systems/PaperNote.gd")
const Ink := preload("res://scripts/ui/JournalImprint.gd")
var _ink: Ink
var _reader: StoryLog
var _events: Array[String] = []


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or SaveSystem.has_save():
		get_tree().quit(2)
		return
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var map := preload("res://scenes/maps/IntroCabin.tscn").instantiate()
	map.area_title = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	_reader = map.get_node("HUD/StoryLog")
	_ink = NotificationManager.journal
	StoryLogManager.imprint.connect(func(id, reason): _events.append(reason + "/" + id))
	await _frames(20)
	await _check_margin(map)
	await _check_plate(map)
	await _check_links()
	await _check_prints()
	await _check_unread_order()
	await _check_letters(map)
	_check_damaged_pages()
	get_tree().current_scene = self
	map.queue_free()
	await _frames(3)
	if failures.is_empty():
		print("JOURNAL_IMPRINT_AUDIT_OK")
	else:
		for issue in failures:
			push_error(issue)
	get_tree().quit(int(not failures.is_empty()))


func _check_damaged_pages() -> void:
	var journal := {
		"entries": {
			"first": {"id":"first", "body":"旧信", "title":3, "source":{}, "type":false},
			"broken": {"id":"broken", "body":[]},
			"missing": {"id":{}, "body":"no key"},
			"last": {"id":"last", "body":"回信"}
		},
		"order":["last", {}, null, "broken", "last", "first"], "bookmark":"last",
		"unread":{"last":"revised", "broken":"page"}, "unread_order":[19, "last"]
	}
	var letters := StoryLogManager
	var count := _events.size()
	letters.deserialize(journal)
	_expect(not letters._restoring and letters.read_order == ["last", "first"] and
			letters.bookmark == "last" and letters.unread == {"last":"revised"},
			"a broken page must not swallow its neighbour or its ribbon")
	var page := letters.get_entry("first")
	_expect(page.get("title") == "无题记录" and page.get("source") == "" and page.get("type") == "记录",
			"keep a valid body when a caption is damaged")
	journal.bookmark = []
	journal.leaf = 7
	letters.deserialize(journal)
	_expect(letters.bookmark == "first" and letters.leaf == 0 and _events.size() == count,
			"invalid ribbon falls back silently")
	letters.record_entry("recovered", "新信", "灯亮了。", "", "记录", false)
	_expect(_events.size() == count + 1 and letters.is_read("recovered"), "new pages still announce")
	letters.deserialize(letters.serialize())
	_expect(letters.read_order == ["last", "first", "recovered"], "recovered order round trip")


func _action(action: String, held: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = held
	get_viewport().push_input(event)


func _press(action: String) -> void:
	_action(action, true)
	_action(action, false)


func _check_margin(map: Node) -> void:
	var toast = NotificationManager._notification_instance
	var chart := map.get_node("HUD/Minimap/Panel") as Control
	const Wrap := preload("res://scripts/player/NorthScarf.gd")
	const Spread := preload("res://scripts/ui/KeepsakeSpread.gd")
	NotificationManager.show_cache_acquired("hidden_cache_training_peak", "松脂蜡  ·  路标 3/5", "", "刹车蓄势 +0.15 秒")
	NotificationManager.show_item_acquired("北岭红围巾", "", "", Wrap.icon())
	await _frames(25)
	var box: Rect2 = toast.panel.get_global_rect()
	var screen := get_viewport().get_visible_rect()
	_expect(toast.icon.texture is AtlasTexture and toast.icon.texture.region == Spread.CUTS.hidden_cache_entry_valley_upper,
		"the training cache uses the pack's wax, not the box")
	_expect(screen.encloses(box) and box.position.x > screen.size.x * 0.64
		and box.end.y < screen.size.y * 0.25, "pickups leave both skis and the shutter clear")
	_expect(toast.item_name_label.get_theme_font("font") == SceneManager.get_ui_font()
		and toast.effect_label.get_theme_font("font") == SceneManager.get_ui_font(), "pickup and effect in print")
	_expect(box.encloses(toast.item_name_label.get_global_rect()) and box.encloses(toast.effect_label.get_global_rect()),
		"the longest trail receipt and its effect stay within the margin")
	var effect: Label = toast.effect_label
	var px := effect.get_theme_font_size("font_size")
	var width := effect.get_theme_font("font").get_string_size(effect.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	_expect(px >= 22 and width <= effect.size.x and not effect.get_global_rect().intersects(
		toast.item_name_label.get_global_rect()), "the brake bonus fits below the receipt without ellipsis")
	var rider = map.get_node("Player")
	var elapsed: float = toast._elapsed
	_expect(rider.enter_depth_passage(rider.global_position, rider.global_position), "start a covered passage")
	await _frames(15)
	_expect(rider.is_traversing_depth() and not toast.panel.is_visible_in_tree()
		and is_equal_approx(elapsed, toast._elapsed), "a pickup must not run through the dark crossing")
	await _frames(17)
	_action("toggle_minimap", true)
	await _frames(190)
	_expect(chart.visible and not toast.panel.is_visible_in_tree(), "the held map has the corner to itself")
	_action("toggle_minimap", false)
	await _frames(11)
	_expect(toast.panel.is_visible_in_tree() and toast.effect_label.visible, "folding the map resumes the same pickup")
	await _frames(147)
	_expect(toast.visible and toast.item_name_label.text == "北岭红围巾" and not toast.effect_label.visible
		and toast.icon.texture is AtlasTexture and toast.icon.texture.region == Wrap.icon().region,
		"a queued keepsake does not inherit the previous bonus or illustration")
	await _frames(133)
	_expect(not NotificationManager.is_busy(), "both pickups finish")


func _check_plate(map: Node) -> void:
	var plate := Glass.new()
	plate.entry = "plate_lune"
	plate.title = "月背"
	plate.caption = "右下角露出一双扶着相机的手。\n这回雪地够亮，连师父被风吹歪的影子都照进来了。"
	plate.place = "月台"
	plate.rider = map.get_node("Player")
	plate.position = plate.rider.position
	map.add_child(plate)
	plate.use_focused()
	await _frames(53)
	_expect(not get_tree().paused and _ink.target() == plate.entry and _ink._photo.visible
		and _ink._photo.texture == Glass.view_for(plate.entry), "the real plate develops while the rider still moves")
	_expect(_ink._caption.text == plate.caption.get_slice("\n", 0) and "64" in _ink._credit.text, "first image and fixed page")
	_action("toggle_minimap", true)
	await _frames(177)
	_expect(not _ink.visible and _ink.target().is_empty(), "no exposure over an open trail chart")
	_action("toggle_minimap", false)
	await _frames(11)
	_expect(_ink.target() == plate.entry, "the negative waits behind the chart")
	_press("open_story_log")
	await _frames(5)
	_expect(_reader.visible and _reader._choice == plate.entry and not _ink.visible, "read the current preview without a second copy")
	_reader.close_log()
	await _frames(4)
	_expect(not _ink.visible and not SaveSystem._read_slot().story_log.unread.has(plate.entry),
		"opening the bookmarked page persists even if its number did not change")
	GameManager.set_story_flag(StoryLogManager.get_read_flag(plate.entry), false)
	StoryLogManager.reset()
	var hints: bool = TrailOptions.values.input_hints
	var pad: bool = KeybindManager._pad_prompts
	var bindings := KeybindManager.custom_bindings.duplicate(true)
	for id in Glass.TRAIL:
		TrailOptions.values.input_hints = id != "plate_wind"
		KeybindManager._pad_prompts = id == "plate_post"
		KeybindManager.custom_bindings.open_story_log = KEY_MEDIAPREVIOUS if id == "plate_ice" else KEY_KP_SUBTRACT
		var title := "倒着盖的邮戳" if id == "plate_post" else "底片"
		var first := "往山下放的空吊篮结满了霜。" if id == "plate_ice" else "炉边的钟模里刻着：「不报时。只给山脚报平安。」"
		var body := first + ("凑近底片细看，篮底还扒着一只戴破手套的小手。" if id == "plate_ice" else "\n一排粗陶杯。")
		StoryLogManager.record_entry(id, title, body, "山路", "底片", false)
		await _frames(90)
		_expect(_ink.target() == id and _ink._photo.texture == Glass.view_for(id), "distinct exposure " + id)
		_expect(_ink._caption.text == first and StoryLogManager.get_entry(id).body == body,
			"preview one line without clipping the quotation or rewriting the journal")
		var prompt := KeybindManager.get_prompt_text("open_story_log")
		_expect((prompt in _ink._credit.text) == TrailOptions.values.input_hints
			and str(Story.number(id)) in _ink._credit.text, "show the page and respect the input setting")
		var credit := _ink._credit.get_rect()
		_expect(_ink._heading.text == title and Rect2(Vector2.ZERO, _ink._panel.size).encloses(credit)
			and not _ink._heading.get_rect().intersects(credit) and not _ink._caption.get_rect().intersects(credit),
			"leave room between the plate title and the binding")
		for label: Label in [_ink._heading, _ink._credit]:
			var width := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT,
				-1, label.get_theme_font_size("font_size")).x
			_expect(width <= label.size.x, "uncut plate text: " + label.text)
		await _frames(66)
		_expect(not _ink.visible, "plate fades after two and a half seconds")
	KeybindManager.custom_bindings = bindings
	KeybindManager._pad_prompts = pad
	TrailOptions.values.input_hints = hints
	StoryLogManager.reset()


func _add(id: String) -> void:
	StoryLogManager.record_entry(id, "旧信", "天晴了。", "邮站", "纸条", false)


func _check_links() -> void:
	for id in Story.VOLUMES[0].stitch:
		_add(id)
	var key := StoryLogManager.thread_key(0)
	_expect(Story.ready(0) and StoryLogManager.unread.has(key), "the first stitch leaves a mark")
	await _frames(335)
	_expect(_ink.target() == key and "半颗星" == _ink._heading.text, "one stitched volume after three brief receipts")
	_press("open_story_log")
	await _frames(3)
	_expect(_reader._spread.visible and _reader._spread._episode == 0 and not StoryLogManager.unread.has(key),
		"the field binding opens the just-completed chapter")
	_reader._return_to_notes()
	_expect(StoryLogManager.unread.size() == 2, "opening a chapter does not mark the rest of its letters read")
	var index = _reader._index
	for i in index._slots.size():
		var mark = index._marks[i]
		_expect(index.get_global_rect().encloses(mark.get_global_rect()), "title stays on the left")
		_expect(not mark.disabled or mark.tooltip_text == "", "missing leaves give nothing away")
		for j in i:
			_expect(not index._marks[j].get_global_rect().intersects(mark.get_global_rect()), "separate selectable headings")
	_press("open_pack")
	_expect(StoryLogManager.unread.size() == 1, "quick jump to next unseen page")
	index._jump.pressed.emit()
	_expect(StoryLogManager.unread.is_empty(), "the pointer can clear the last red seal")
	index._jump.pressed.emit()
	_expect(_reader._choice == StoryLogManager.read_order.back(), "latest when there are no new pages")
	index.toggle_index()
	_expect(index._marks[1].size == Vector2(72, 80), "the illustrations remain available")
	_reader.close_log()
	_add(Story.VOLUMES[0].stitch[0])
	_expect(_events.count("thread/" + key) == 1 and StoryLogManager.unread.is_empty(), "no repeated stitch")
	var old := StoryLogManager.serialize()
	old.erase("unread")
	StoryLogManager.deserialize(old)
	_expect(StoryLogManager.unread.is_empty() and _ink._queue.is_empty(), "legacy books never replay all their receipts")


func _check_prints() -> void:
	var source := "mentor_route_annotation"
	var before := StoryLogManager.bookmark
	GameManager.set_story_flag("viaduct_mail_delivered")
	await _frames(24)
	_expect(_ink.target() == source and StoryLogManager.unread.get(source) == "print"
		and StoryLogManager.bookmark == before, "a newly developed old page leaves the bookmark alone")
	var disk: Dictionary = JSON.parse_string(JSON.stringify(StoryLogManager.serialize()))
	disk.unread["thread:88"] = "thread"
	disk.unread["unfound"] = "page"
	StoryLogManager.deserialize(disk)
	_expect(StoryLogManager.unread == {source: "print"} and _ink._queue.is_empty() and not _ink.visible,
		"only valid marks survive a profile restore, with no stale toast")
	GameManager.set_story_flag("viaduct_mail_delivered", false)
	GameManager.set_story_flag("viaduct_mail_delivered")
	_expect(_events.count("print/" + source) == 1, "a repeated action never fakes a second exposure")
	StoryLogManager.reset()
	_add(source)
	_expect(StoryLogManager.unread.get(source) == "page" and _events.count("print/" + source) == 1,
		"a repair before its letter produces one new page, not a second announcement")
	_add("cirque_pilot_log")
	GameManager.discover_room("res://scenes/maps/GlacierMaze.tscn", "cirque_cloud")
	_expect(StoryLogManager.unread.get("cirque_pilot_log") == "print", "the high-air approach also develops the pilot log")
	StoryLogManager.reset()


func _check_unread_order() -> void:
	StoryLogManager.reset()
	var collected := ["plate_wind", "plate_post", "plate_ice"]
	for id in collected:
		_add(id)
	SaveSystem.save()
	var disk: Dictionary = SaveSystem._read_slot().story_log
	StoryLogManager.deserialize(disk)
	_expect(StoryLogManager.unread.keys() == collected, "save slots keep the pickup order, not sorted JSON keys")
	var gold := GameManager.gold
	GameManager.gold += 11
	_reader.open_log()
	await _frames(3)
	_reader.close_log()
	_expect(SaveSystem._read_slot().gold == gold, "closing the book does not bank currency")
	GameManager.gold = gold
	StoryLogManager.deserialize(SaveSystem._read_slot().story_log)
	_expect(StoryLogManager.unread.keys() == ["plate_wind", "plate_post"], "bookmark-only save keeps the remaining order")
	_reader.open_log()
	_reader._index.next_page()
	_expect(_reader._choice == "plate_post", "jump to the newest unread find after resuming")
	_reader.close_log()
	disk.erase("unread_order")
	StoryLogManager.deserialize(disk)
	_expect(StoryLogManager.unread.keys() == collected, "older marks follow the original field notes")
	var count := _events.size()
	StoryLogManager.revise_body("plate_wind", "雪停了。")
	SaveSystem.save()
	disk = SaveSystem._read_slot().story_log
	disk.unread_order.append_array([null, "unfound", "thread:88"])
	StoryLogManager.deserialize(disk)
	_expect(StoryLogManager.unread.keys() == ["plate_post", "plate_ice", "plate_wind"]
		and _events.size() == count, "a revised old find comes first without inventing pickups")
	StoryLogManager.reset()


func _check_letters(map: Node) -> void:
	var stocks := {}
	for id in ["mentor_route_annotation","glacier_sled_tare","rescue_village_reply","lockkeeper_first_archive","rescue_mail_record"]:
		var paper := preload("res://scenes/systems/PaperNote.tscn").instantiate() as Sheet
		paper.entry_id = id
		paper.note_text = "大雪封山，末班的邮袋还压在窗前。".repeat(8)
		paper.position = Vector2(333,696)
		map.add_child(paper)
		paper.dim.show()
		paper.note_panel.show()
		await _frames(7)
		var panel := paper.note_panel.get_theme_stylebox("panel") as StyleBoxTexture
		stocks[panel.region_rect] = true
		_expect(paper.body_label.get_line_count() == paper.body_label.get_visible_line_count()
			and paper.note_panel.get_global_rect().end.y < paper.fold.get_global_rect().position.y, "full letter " + id)
		paper.free()
	_expect(stocks.size() == 5, "five distinct papers including the original folded letter")
