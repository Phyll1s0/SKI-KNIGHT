extends Node

const Story := preload("res://scripts/systems/BellChronicle.gd")
const Reader := preload("res://scenes/ui/StoryLog.tscn")
var failed := false


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		print("BOOK_FAIL ", what)
		failed = true


func _add(id: String, body := "雪停了。") -> void:
	StoryLogManager.record_entry(id, "旧信", body, "邮路", "纸条", false)


func _check_index(book: StoryLog) -> void:
	var index := book._index
	book._by_id("mentor_broken_wind_direction")
	var saved := StoryLogManager.serialize()
	var found := []
	for page in index._slots.size():
		for i in index._slots.size():
			var mark := index._marks[i]
			if not mark.visible:
				continue
			_check(mark.size.x >= 400 and index.get_global_rect().encloses(mark.get_global_rect()),
				"single column of readable titles")
			found.append(index._slots[i])
		if not index._forward.visible or found.size() >= index._slots.size():
			break
		index._forward.pressed.emit()
	_check(found == index._slots and index._back.visible, "every collected title exactly once")
	_check(index._tabs[0].text == "雪松邮路" and index._tabs[1].text == "〉" and not index._tabs[2].visible,
		"one readable chapter with an arrow to the next")
	_check(StoryLogManager.serialize() == saved, "browsing the index preserves the facing page and unread seals")
	book._move(1)
	_check(book._choice == "mentor_training_rule" and index._marks[3].visible and not index._marks[2].visible,
		"the next letter brings its index page into view")
	index._mode.pressed.emit()
	_check(index._marks[3].visible and index._marks[0].visible and not index._marks[6].visible,
		"gallery keeps the selected letter in a group of six")
	index._mode.pressed.emit()
	_check(index._marks[3].visible and not index._marks[2].visible, "back to the selected title")
	index._back.pressed.emit()
	_check(index._marks[2].visible and not index._back.visible, "return to the first sheet")
	index._tabs[1].pressed.emit()
	_check(book._volume == 1 and index._tabs[0].text == "〈" and index._tabs[1].text == "冰川引水"
		and index._tabs[2].text == "〉", "next chapter, both directions available")
	index._tabs[0].pressed.emit()
	_check(book._volume == 0, "return to the previous chapter")


func _check_clicks(book: CanvasLayer) -> void:
	for action in ["attack", "interact", "open_story_log"]:
		book._by_id("mentor_departure_warning")
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = book._index._marks[1].get_global_rect().get_center()
		InputMap.action_add_event(action, click)
		for down in [true, false]:
			var event := click.duplicate() as InputEventMouseButton
			event.pressed = down
			get_viewport().push_input(event, true)
		InputMap.action_erase_event(action, click)
		_check(book.visible and not book._spread.visible and book._position == 1, "mouse bound to " + action)


func _window(book) -> void:
	const Song := preload("res://scripts/systems/RimSong.gd")
	var song := StoryLogManager.moon_song
	var old := StoryLogManager.serialize()
	old.erase("moon_song")
	var count := StoryLogManager.get_read_count()
	for bad in [null, 3, "moon", [], [42, 77, 66], [1, -2, 3, 4], [0, 1, 2, 3], [1, 2, "3", 4], [2, 3, 4, 10001]]:
		song.restore(bad)
		_check(song.intervals.is_empty(), "ignore broken song")
	var steps := [2267, 4283, 5600, 2000]
	song.restore(steps)
	SaveSystem.save()
	StoryLogManager.reset()
	_check(song.intervals.is_empty(), "a new journey starts silent")
	StoryLogManager.deserialize(SaveSystem._read_slot().story_log)
	_check(song.intervals == steps and StoryLogManager.get_read_count() == count, "four beats without another page")
	book.open_log()
	book._by_id("firelight_home")
	var window = book._chimes
	_check(not window.visible, "no picture before the village answers")
	GameManager.set_story_flag(Song.ANSWER)
	book._by_id("firelight_home")
	_check(window.is_visible_in_tree() and not book._pin.visible, "a window, not a destination")
	for mark in book._index._marks:
		if mark.visible:
			_check(not mark.get_global_rect().intersects(window.get_global_rect()), "no overlapping stamps")
	_check(not book._index._thread.get_global_rect().intersects(window.get_global_rect()), "clear of the binding")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_LEFT_STICK
	pad.pressed = true
	var first_reed := SoundManager._next_reed
	book._input(pad)
	var voices: Array[int] = []
	var beats: Array[float] = []
	var elapsed := 0.0
	while window._notes and window._notes.is_running() and elapsed < 2.2:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		for i in window.lamps.size():
			if window.lamps[i].modulate.r > 1.1 and not i in voices:
				voices.append(i)
				beats.append(elapsed)
	_check(window._notes and not window._notes.is_running(), "the window answers within one musical bar")
	_check(voices == [4, 3, 2, 1, 0], "lights run back from the peak")
	var melody: Array[int] = []
	for i in Song.NOTES.size():
		var reed := SoundManager._reeds[(first_reed + i) % SoundManager._reeds.size()]
		melody.append(55 + roundi(12 * log(reed.pitch_scale) / log(2.0)))
	_check(melody == [62, 64, 66, 62, 59], "the window replies in the five notes of the prelude")
	if beats.size() == 5:
		_check(beats[3] - beats[2] > beats[4] - beats[3], "braking before the last gap survives")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = window.get_global_rect().get_center()
	for down in [true, false]:
		click.pressed = down
		get_viewport().push_input(click.duplicate(), true)
	_check(window._notes != null and window._notes.is_running(), "click the illustration")
	book._by_id("mentor_departure_warning")
	_check(not window.visible and not window._notes.is_running(), "page turn cancels the echo")
	book.close_log()
	StoryLogManager.deserialize(old)
	_check(song.intervals.is_empty(), "a legacy slot cannot inherit another skier's timing")
	GameManager.set_story_flag(Song.ANSWER, false)


func _exposures(book) -> void:
	const Glacier := "res://scenes/maps/GlacierMaze.tscn"
	StoryLogManager.reset()
	GameManager.story_flags.clear()
	GameManager.clear_room_progress()
	_add("plate_lune", "师父的影子。")
	var last_plate := StoryLogManager.get_entry("plate_lune")
	_check("五道" not in Story.letter_text(last_plate), "the observatory is not necessarily the fifth find")
	for id in ["plate_post", "plate_ice", "plate_wind", "plate_forge"]:
		_add(id)
	_check("五道底片槽都齐了" in Story.letter_text(last_plate) and last_plate.body == "师父的影子。",
			"the last plate adds a marginal note, regardless of order")
	GameManager.set_story_flag("aurora_homecoming")
	_check("最后一格" in Story.letter_text(last_plate), "the last exposure waits by the hearth")
	GameManager.set_story_flag("ending_aurora")
	_check("第六张" in Story.letter_text(last_plate) and "最后一格" not in Story.letter_text(last_plate), "a printed page no longer asks for the shutter")
	StoryLogManager.reset()
	GameManager.story_flags.clear()
	_add("cirque_pilot_log")
	GameManager.set_story_flag("cirque_burner_lit")
	book.open_log()
	var printout = book._print
	_check(printout.visible and not printout._reveal, "lighting the burner is not visiting the station")
	book.close_log()
	GameManager.discover_room(Glacier, "cirque_cloud")
	book.open_log()
	_check(printout._reveal != null, "a flight develops the tag even without the pin")
	for tick in 140:
		await get_tree().physics_frame
	_check(is_equal_approx(printout.material.get_shader_parameter("develop"), 1.0), "ink develops while paused")
	book.close_log()
	StoryLogManager.reset()
	GameManager.set_story_flag("abbey_veered")
	_add("mentor_highland_watch_action")
	var cabin := preload("res://scenes/maps/IntroCabin.tscn").instantiate()
	var letter := cabin.get_node("PaperNote")
	var words := "%s\n\n%s" % [letter.note_text, letter.signature_text]
	cabin.free()
	_add("mentor_departure_warning", words)
	book.open_log()
	book._by_id("mentor_highland_watch_action")
	_check(printout._reveal != null, "operating the vanes before finding their record")
	book._by_id("mentor_departure_warning")
	_check(not printout._reveal and printout.material.get_shader_parameter("develop") == 0.0,
		"turning the page cancels the last exposure and keeps the second bowl hidden")
	var body = book._detail_body
	_check(body.pages.size() == 1 and body.text == words and body.position.y + body.get_content_height() <= 580,
		"keep the signature on the first letter")
	_check(printout.position.y + printout.size.y * printout.scale.y < body.position.y, "type clears the painting")
	book.close_log()
	_add("firelight_home")
	book.open_log()
	book._by_id("mentor_departure_warning")
	_check(printout._reveal != null, "the first letter remembers coming home")
	book.close_log()
	_check(not printout._reveal and StoryLogManager.get_read_count() == 3, "no timer or extra page")

	const OLD_NOTE := "末班药橇一直没等到回执。驿站的灯整夜亮着，桥下那只旧邮袋却一夜比一夜沉。\n今早去翻袋口，霜里多了一枚小小的掌印——和我多年前抱下山的那双一样。\n\n—— 师父的旧地图批注"
	var known := {
		"mentor_route_annotation": "viaduct_mail_delivered",
		"lockkeeper_third_chain_map": "fault_reversed",
		"mentor_summit_retreat_action": "lunar_drive",
	}
	for id in known:
		if id == "mentor_route_annotation":
			_add(id, OLD_NOTE)
		else:
			_add(id)
		book.open_log()
		book._by_id(id)
		if id == "mentor_route_annotation":
			_check(body.pages.size() == 1 and "旧回执上" in body.text and "十年前" in body.text
				and body.text.ends_with("师父的旧地图批注"), "the old handprint and signature fit below the plate")
			_check(StoryLogManager.get_entry(id).body == OLD_NOTE, "never rewrite the original letter")
		_check(printout.visible and not printout._reveal, "clue before answer " + id)
		_check(book._index._prints.has("mentor_departure_warning") == (id == "mentor_route_annotation"),
			"keep only the current volume's thumbnails while turning to " + id)
		GameManager.set_story_flag(known[id])
		book._by_id(id)
		_check(printout._reveal != null, "second exposure " + id)
		book.close_log()


func _earlier_edition(book) -> void:
	var reply := "rescue_village_reply"
	var pages := {}
	for id: String in Story.EARLY_TITLES:
		pages[id] = {"id": id, "title": Story.EARLY_TITLES[id][0], "body": "雪停了。\n\n署名"}
	pages.mentor_core_warning.body = "上回见他，冠沿的霜已经冻住了眉毛。\n我喊了好几声，他都没应。直到霜裂开一线，他才认出我来。\n他问，山脚的灯还亮着吗？\n\n署名"
	pages.snow_king_last_gate_identity.body = "他站在白夜最深的裂口。披风里露出一角旧袖章，和邮袋上的落款一样淡。\n\n他把手搭在结满霜的冠上。\n炉上的汤，不知道师父热到第几回了。\n\n晚来的回信"
	StoryLogManager.deserialize({"entries": pages, "order": pages.keys(), "bookmark": reply})
	var original := StoryLogManager.serialize().duplicate(true)
	book.open_log()
	_check(book._choice == reply and book._number.text == "第 71 页", "the renamed village reply reopens at the saved leaf")
	for id: String in pages:
		book._by_id(id)
		if id == "mentor_core_warning":
			_check("震裂我额上的霜" in book._detail_body.text and book._detail_body.text.ends_with("署名"), "the old warning keeps its signature")
		if id == "snow_king_last_gate_identity":
			_check("他站在" not in book._detail_body.text and "红围巾" in book._detail_body.text and "师父把旧雪镜" in book._detail_body.text
					and book._detail_body.text.ends_with("晚来的回信"), "only revise known lines in legacy portraits")
		var expected: String = Story.EARLY_TITLES[id][1]
		var slot: int = book._index._slots.find(id)
		_check(slot >= 0 and book._index._marks[slot].tooltip_text == expected
			and book._detail_title.text == expected, "index and letter share the new heading: " + id)
	book._by_id(reply)
	book.close_log()
	_check(original == StoryLogManager.serialize(), "display aliases do not rewrite signed letters, order or bookmark")
	_check(Story.display_title({"id":reply, "title":"旧信"}) == "旧信"
		and Story.display_title({"id":"other", "title":pages[reply].title}) == pages[reply].title,
		"only the named edition of the matching page is revised")
	for pair in [
		["冰川迷宫·守锁工坊", "冰川东营·风雪工棚"],
		["风门前庭·装备工坊", "风门前庭·避风匠棚"],
		["废弃训练场", "旧试板坪"],
		["风铃庇护所", "风铃雪棚"],
		["黑方迷道", "墨冰迷廊"],
		["白夜核心前庭", "白夜井口"],
		["锁链记忆室", "回链石室"],
		["王座山门", "雪冠山门"],
	]:
		var card := {"id":"winter_pattern", "type":"商人手记", "source":pair[0]}
		_check(Story.byline(card).ends_with(pair[1]) and card.source == pair[0], "preserve the original source stamp: " + pair[0])


func _last_gate(book) -> void:
	const Peak := preload("res://scripts/systems/SnowyPeak.gd")
	const ID := "snow_king_last_gate_identity"
	var body := Story.CROWN_SIGHT + "\n\n" + Story.CROWN_QUESTION + "\n" + Story.CROWN_HAND + Story.LAST_GATE
	body += "\n\n" + "\n".join(Peak._ENDING_QUOTES)
	StoryLogManager.reset()
	_add(ID, body)
	for clear in [false,true]:
		GameManager.set_story_flag(Story.CROWN_CLEAR,clear)
		book.open_log()
		book._by_id(ID)
		var leaf = book._detail_body
		_check(leaf.pages.size() == 1 and Story.LAST_GATE in leaf.text, "the last gate fits its original leaf")
		_check(leaf.text.ends_with(Story.CROWN_DAWN if clear else Story.CROWN_SOUP)
				and (Story.CROWN_SOUP in leaf.text) != clear, "the summit has only one farewell")
		book.close_log()
	_check(StoryLogManager.get_entry(ID).body == body, "the earlier ink stays in the save")


func _enter_village():
	var village = load("res://scenes/maps/EndingVillage.tscn").instantiate()
	get_tree().root.add_child(village)
	get_tree().current_scene = village
	for i in 4: await get_tree().process_frame
	return village


func _check_village_clues() -> void:
	StoryLogManager.reset()
	GameManager.story_flags.clear()
	GameManager.set_story_flag("boss1_defeated")
	var village = await _enter_village()
	_check("第一道锁" in village.get_node("ChildNpc").dialogue_text, "the child hasn't seen the descent yet")
	get_tree().current_scene = self
	village.free()
	for volume in Story.VOLUMES:
		for id in volume.slots:
			if id not in ["firelight_home", "rescue_village_reply", "home_negatives"]:
				_add(id)
	GameManager.set_story_flag("descent_homecoming_complete")
	GameManager.set_story_flag("aurora_homecoming")
	village = await _enter_village()
	var guide = village.get_node("GuideNpc")
	_check("值班簿" in guide.dialogue_text, "the first homecoming page updates the elder")
	_add("rescue_village_reply")
	_check("相机" in guide.dialogue_text, "reading the ledger updates the elder without reloading")
	get_tree().current_scene = self
	village.free()


func _return_letter() -> void:
	StoryLogManager.reset()
	GameManager.story_flags.clear()
	GameManager.set_story_flag("descent_homecoming_complete")
	GameManager.set_story_flag("ending_village_intro_seen")
	GameManager.set_story_flag("home_bell_answered")
	_add("firelight_home", preload("res://scripts/systems/EndingVillage.gd")._HOME_LIGHT)
	_add("under_lake_signal")
	var village = await _enter_village()
	village._remember_reply()
	_check(village.get_node("ReplyLedger").is_unread() and not StoryLogManager.read_entries.has("rescue_village_reply"),
		"the bell cannot open an unread letter")
	get_tree().current_scene = self
	village.free()
	_add("rescue_village_reply", "旧回信")
	_add("rescue_mail_record")
	SaveSystem.save()
	var order := StoryLogManager.read_order.duplicate()
	village = await _enter_village()
	var ledger = village.get_node("ReplyLedger")
	var page: String = SaveSystem._read_slot().story_log.entries.rescue_village_reply.body
	_check("麻布投递袋" in page and "琥珀" not in page and page.ends_with(ledger.signature_text),
		"returning with a rescue record updates the signed page without reopening it")
	GameManager.set_story_flag(Story.Relay.WEST)
	GameManager.set_story_flag(Story.Relay.NORTH)
	const Lamp := preload("res://scripts/systems/ReturnLamp.gd")
	for i in [1, 3]:
		GameManager.set_story_flag(Lamp.FLAGS[i])
	StoryLogManager.moon_song.restore([300, 200, 400, 300])
	village._try_call(village.get_node("AnswerBell").global_position + Vector2(21, -29), 0.0)
	var flashes := []
	var swings := {}
	while village._reply.is_running():
		await get_tree().process_frame
		for lamp in village._lamps:
			if not lamp._gleam or not lamp._gleam.visible or swings.get(lamp.station) == lamp._swing:
				continue
			swings[lamp.station] = lamp._swing
			var tint: Color = lamp._gleam.modulate
			_check(lamp._spill.enabled and lamp._spill.global_position.is_equal_approx(lamp._gleam.global_position),
				"reflected light follows the swinging glass")
			_check((tint.b > tint.r) == (flashes.size() >= 2 and flashes.size() < 7),
				"only the five moon notes shine blue, including at an already-lit station")
			flashes.append(lamp.station)
	_check(flashes == [2, 3, 4, 3, 2, 1, 0, 4, 3, 2, 1, 0], "the signal, song and amber wave all play")
	await get_tree().create_timer(0.55).timeout
	for lamp in village._lamps:
		_check(lamp._gleam and not lamp._gleam.visible and lamp.lamp.position == Lamp.HANG_AT
			and is_zero_approx(lamp.lamp.rotation) and lamp.lit == (lamp.station in [1, 3])
			and lamp._spill.enabled == lamp.lit and (lamp.lamp.material == null) == lamp.lit,
			"the receiving line settles back to the real station lights")
	var saved: Dictionary = SaveSystem._read_slot().story_log
	_check("琥珀" in saved.entries.rescue_village_reply.body and saved.order == order
		and saved.bookmark == "rescue_mail_record", "a later paired reply keeps the page and bookmark")
	var paired: String = saved.entries.rescue_village_reply.body
	village._remember_reply()
	_check(paired == ledger.journal_body() and paired.count(ledger.signature_text) == 1
		and not village._write_rescue_reply(), "repeat strikes do not append, duplicate the signature or dirty the page")
	get_tree().current_scene = self
	village.free()

	# An older save can already have both saddles, but still carry the short letter.
	StoryLogManager.revise_body("rescue_village_reply", page)
	SaveSystem.save()
	village = await _enter_village()
	saved = SaveSystem._read_slot().story_log
	_check(saved.entries.rescue_village_reply.body == paired and saved.order == order
		and saved.bookmark == "rescue_mail_record", "returning after pairing repairs the old page without a second strike")

	# With every parcel in the picture, soft wraps also consume paper.
	for route in preload("res://scripts/systems/RescueRouteData.gd").ROUTES.values():
		_add("rescue_%s_record" % route.id)
	village._write_rescue_reply()
	ledger = village.get_node("ReplyLedger")
	ledger._toggle_note()
	for i in 22:
		await get_tree().process_frame
	var body: Label = ledger.body_label
	_check(ledger.note_panel.get_global_rect().end.y < ledger.fold.get_global_rect().position.y
		and body.get_line_count() == body.get_visible_line_count()
		and body.text.replace("\n", "") == ledger.note_text.replace("\n", ""), "complete reply clears the fold button")
	ledger.fold.pressed.emit()
	_check(not ledger.has_open_panel() and not get_tree().paused, "fold the long reply and continue")
	get_tree().current_scene = self
	village.free()


func _lake_letter() -> void:
	const OLD := "测风湖边丢了一把断尺，冰井深处落了一支音叉。"
	const SITES := [[preload("res://scenes/maps/SurveyLake.tscn"), "WindTrace"],
		[preload("res://scenes/maps/ChainFoundry.tscn"), "ReturnChime"]]
	var blank := SaveSystem.capture_progress().duplicate(true)
	for first in 2:
		SaveSystem.apply_progress(blank, true)
		for step in 2:
			var site: Array = SITES[(first + step) % 2]
			var branch: Node = site[0].instantiate()
			var cache := branch.get_node(site[1])
			branch.remove_child(cache)
			branch.free()
			add_child(cache)
			cache._open_cache()
			cache.free()
			SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
			_check(StoryLogManager.is_read("under_lake_signal") == (step == 1), "lake letter needs both finds")
		var page := StoryLogManager.get_entry("under_lake_signal")
		var body: String = page.get("body", "")
		_check("折风岬" in body and "回声穹桥" in body and "测风湖" not in body,
			"both orders name the actual rooms")
		var slip := {"id":"under_lake_signal", "body":OLD + "\n\n旧签"}
		var displayed := Story.letter_text(slip)
		_check("折风岬" in displayed and "回声穹桥" in displayed and displayed.ends_with("旧签"),
			"old lake slip keeps its signature")
		GameManager.set_story_flag(Story.Relay.WEST)
		GameManager.set_story_flag(Story.Relay.NORTH)
		var book: StoryLog = Reader.instantiate()
		add_child(book)
		book.open_log("under_lake_signal")
		var letter := book._detail_body
		_check(letter.pages.size() == 1 and letter.get_content_height() <= letter.size.y
			and letter.text == Story.letter_text(page) and letter.text.ends_with("你先吃。」")
			and book._print.visible and book._print.position.y + book._print.size.y * book._print.scale.y < letter.position.y,
			"both saddles, both place names and the signed reply fit under the photograph")
		book.close_log()
		book.free()
		var reply := Story.letter_text(slip)
		_check(reply.begins_with(displayed) and "你先吃" in reply and slip.body == OLD + "\n\n旧签",
			"both bells still answer an old slip without rewriting it")
	SaveSystem.apply_progress(blank, true)


func _run() -> void:
	_lake_letter()
	const Letters := preload("res://scripts/patrol/PatrolLetters.gd")
	for id in Letters.FIRST_PRINT:
		var first: String = Letters.FIRST_PRINT[id]
		var signed := {"id": id, "body": first + "\n\n旧签"}
		_check(Story.number(id) > 0 and Story.letter_text(signed) == Letters.TEXT[id] + "\n\n旧签"
			and signed.body == first + "\n\n旧签", "preserve the signed original: " + id)
		signed.body = first + "改"
		_check(Story.letter_text(signed) == signed.body, "do not replace a different draft: " + id)
	const Routes := preload("res://scripts/systems/RescueRouteData.gd")
	var reveals := ["半颗星", "三个孩子", "拇指全缝反了", "一直记着我的拍子", "两个人，守得住吗"]
	var index := 0
	for id in Story.EARLY_SLIPS:
		var old: Array = Story.EARLY_SLIPS[id]
		var original := {"id":id, "body":old[1] + "旧本\n\n旧签"}
		var slip: String = Routes.ROUTES[old[0]].letter
		_check(Story.letter_text(original) == slip + "\n\n旧签" and original.body.begins_with(old[1]),
			"refresh the evidence, not its old signature or the save: " + id)
		_check(reveals[index] not in slip and reveals[index] in "".join(Story.VOLUMES[index].letters),
				"the insight waits for the stitched account: " + id)
		index += 1
	var wind := {"id": "boss_identity_second_lock",
			"body": "她背向王座，面朝来路，把盾钉进了风口。\n她放平铜盾露出一架铁梯，「西窗补上了？」\n署名"}
	var letter := Story.letter_text(wind)
	_check(Story.WIND_SIGHT in letter and "他用冰杖" in letter and "铜盾" not in letter and "门帘添了绒？" in letter
			and letter.ends_with("署名") and "西窗" in wind.body, "show the sorcerer without rewriting old pages")
	wind.body = "霜从盾缘碎下来。赫尔岑把铜盾放平，露出一道垂进井里的铁梯。\n「你师父？往下走了。她嫌这儿漏风。」"
	_check(Story.letter_text(wind) == Story.WIND_REST + "\n「你师父？往下走了。她嫌这儿漏风。」",
			"the older postscript still refers to the mentor in the second line")
	var early := {"id": "boss_identity_third_lock", "type": "守锁者身份", "source": "雪崩巨人竞技场",
			"origin": ["IceCave", "chain_crucible"]}
	_check(Story.byline(early) == "铸锁炉心" and early.source == "雪崩巨人竞技场", "show the court's actual name")
	var pages: Array[String] = []
	for i in Story.VOLUMES.size():
		var chapter: Dictionary = Story.VOLUMES[i]
		for id in chapter.slots:
			_check(not id in pages and Story.number(id) == pages.size() + 1, "page " + id)
			pages.append(id)
		for key in chapter.stitch:
			_check(key in chapter.slots, "key " + key)
	_check(pages.size() == 72, "stable binding")
	var logbook = Reader.instantiate()
	add_child(logbook)
	logbook.open_log()
	_check(logbook._detail_title.text == "空白页" and logbook.get_visible_entry_ids().is_empty(), "blank leaf")
	const Ink := preload("res://scripts/ui/SummitUI.gd")
	logbook._set_heading("寄到雪山那边的信和从山上带回的铃声")
	_check(logbook._detail_title.get_theme_font("font") == Ink.PRINT_FACE
			and logbook._detail_title.get_theme_font_size("font_size") < 36, "long personal title uses print")
	logbook._set_heading("空白页")
	_check(logbook._detail_title.get_theme_font("font") == Ink.BRUSH_FACE
			and logbook._detail_title.get_theme_font_size("font_size") == logbook.TITLE_SIZE, "next page restores display lettering")
	_check(logbook._flyleaf.is_visible_in_tree() and not logbook._index.visible and not logbook._entry.visible
		and not logbook._keys.visible, "the empty journal is an illustrated flyleaf")
	var press = logbook._detail_body
	var clause := "听见两声铃，就回来吃饭。"
	var line := "我去看看。炉上有汤。" + clause
	press.typeset(line, Rect2(0, 0, 458, 240))
	var paragraph: TextParagraph = press.pages[0][0][0]
	_check(paragraph.get_line_count() == 2 and paragraph.get_line_size(1).x >= 5 * 22, "no orphaned closing word")
	_check(press.text == line, "line breaks leave the original intact")
	logbook.close_log()
	for id in Story.VOLUMES[0].stitch:
		GameManager.set_story_flag(StoryLogManager.get_read_flag(id))
	_check(not Story.ready(0), "flag without a readable note")
	var keys: Array = Story.VOLUMES[0].stitch
	_add(keys[2])
	logbook.open_log()
	_check(not logbook._index._marks[0].visible or logbook._index._marks[0].disabled, "unseen")
	_check(logbook._index._marks[0].tooltip_text.is_empty(), "no tooltip spoiler")
	_check(not logbook._flyleaf.visible and logbook._index._marks.filter(func(mark): return mark.visible).size() == 1
		and not logbook._index._folio.visible and not logbook._index._story.visible, "one collected title, no placeholders")
	_check(logbook._index._slots[Story.number(keys[2]) - 1] == keys[2], "fixed slot")
	_add(keys[1])
	_check(logbook._index._story.disabled and not Story.ready(0), "unfinished episode")
	_check(not logbook._index._chapter_only.visible, "no series control for an incomplete book")
	_add(keys[0])
	_add(keys[0])
	_check(Story.ready(0) and not Story.ready(1) and StoryLogManager.get_read_count() == 3, "three linked notes")
	logbook._index._story.pressed.emit()
	logbook._move(1)
	_check(
		logbook._spread.visible and logbook._spread._episode == 0 and logbook._spread._next.disabled,
		"stop at gap"
	)
	logbook._return_to_notes()
	logbook.close_log()
	_add("travelers_letter", "一封很长的信，一行接着一行，隔着整座山。\n".repeat(20))
	var old := StoryLogManager.serialize()
	old.erase("leaf")
	old.erase("bookmark")
	old.erase("episode")
	StoryLogManager.deserialize(old)
	logbook.open_log()
	_check(logbook._detail_body.pages.size() > 1 and logbook._choice == "travelers_letter", "legacy letter")
	SaveSystem.save()
	var gold := GameManager.gold
	GameManager.gold += 19
	logbook._move(1)
	logbook.close_log()
	var data = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	_check(data.gold == gold and data.story_log.leaf == 1, "bookmark only")
	StoryLogManager.deserialize(data.story_log)
	logbook.open_log()
	_check(logbook._detail_body.sheet == 1, "resume continuation")
	logbook.close_log()
	pages.reverse()
	for id in pages:
		if id not in ["home_negatives", "under_lake_signal"]:
			_add(id)
	for id in Story.REPLIES:
		var volume := Story.index_of(id)
		GameManager.set_story_flag(Story.REPLIES[id], false)
		_check(StoryLogManager.is_read(id) and not Story.stitched(id), "portrait without a parting reply: " + id)
		_check(not Story.ready(volume) and not Story.ready(5), "no future memory on a retry: " + id)
		GameManager.set_story_flag(Story.REPLIES[id])
		_check(Story.ready(volume), "a keeper's last line closes the volume: " + id)
	_check(Story.ready(5) and not Story.complete(), "the village can be read without the saddle echo")
	_add("home_negatives")
	_check(not Story.complete(), "the colophon still needs the two-saddle letter")
	_add("under_lake_signal")
	_check(Story.complete(), "colophon earned")
	SaveSystem.save()
	logbook.open_log()
	pages.reverse()
	pages.append("travelers_letter")
	_check(logbook.get_visible_entry_ids() == pages, "chronological binding plus legacy letters")
	_check(logbook._index._count.text.ends_with("72 / 72"), "loose letters do not inflate the bound page count")
	_check_index(logbook)
	_check_clicks(logbook)
	logbook._by_id("firelight_home")
	_check(logbook._index._chapter_only.visible, "can also read just the selected part")
	var current := InputEventJoypadButton.new()
	current.button_index = JOY_BUTTON_X
	current.pressed = true
	logbook._input(current)
	_check(logbook._spread._episode == 5, "pad can still open just the selected volume")
	logbook._return_to_notes()
	logbook._index.begin_reading()
	_check(logbook._spread._episode == 0, "start the full story at the first chapter, not the last find")
	logbook._move(1)
	logbook._move(1)
	logbook._move(-1)
	_check(logbook._paper.visible and StoryLogManager.episode == 1, "rapid turns keep the chosen page")
	logbook._move(-1)
	for v in 7:
		var spread = logbook._spread
		_check(spread.visible and spread._episode == v and spread._painting.texture != null, "spread %d" % v)
		for half in [spread._left, spread._right]:
			_check(half.pages.size() == 1 and half.get_content_height() <= half.size.y, "type area %d" % v)
		if v == 4:
			_check("师父从大衣里摸出半截旧铅笔" in spread._left.text and "明天早班" in spread._right.text, "one face under the crown")
		if v == 5:
			_check("她额上那圈浅白印子" in spread._right.text and "窗外，额上" not in spread._right.text, "no third person outside")
		if v == 6:
			_check(spread._title.text == "折角里的回执" and "回铃手记" in spread._seal.text, "folded receipt closes the binding")
		logbook._move(1)
	logbook.close_log()
	_check(logbook._paper == null, "closing during a turn releases the snapshots")
	StoryLogManager.deserialize(JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH)).story_log)
	logbook.open_log()
	_check(logbook._spread.visible and logbook._spread._episode == 6, "return to last page")
	logbook._return_to_notes()
	logbook._choose_volume(6)
	logbook._read(6)
	_check(not logbook._spread.visible, "loose leaves are not a colophon")
	logbook.close_log()
	var raw := StoryLogManager.get_entry("under_lake_signal").body as String
	for first in [Story.Relay.WEST, Story.Relay.NORTH]:
		var other := Story.Relay.WEST if first == Story.Relay.NORTH else Story.Relay.NORTH
		GameManager.set_story_flag(first)
		logbook.open_log()
		logbook._by_id("under_lake_signal")
		_check(not logbook._print.visible and logbook._detail_body.text == raw, "one bell is silent")
		logbook.close_log()
		GameManager.set_story_flag(other)
		logbook.open_log()
		_check(logbook._print.visible and logbook._detail_body.text.contains("你先吃"), "both sides answer")
		_check(logbook.get_visible_entry_ids() == pages, "the reply never displaces a numbered leaf")
		_check(StoryLogManager.get_entry("under_lake_signal").body == raw, "original note intact")
		logbook.close_log()
		GameManager.set_story_flag(first, false)
		GameManager.set_story_flag(other, false)
	await _window(logbook)
	await _exposures(logbook)
	_earlier_edition(logbook)
	_last_gate(logbook)
	_check(not get_tree().paused, "reading pause released")
	await _check_village_clues()
	await _return_letter()
	if not failed:
		print("BELL_CHRONICLE_AUDIT_OK")
	get_tree().quit(int(failed))
