extends Node

const Story := preload("res://scripts/systems/BellChronicle.gd")
const Notes := preload("res://scripts/systems/SnowNotes.gd")
const SITES := {
	"thin_ice": "冻浦码头", "track": "雪道涵洞", "powder": "旧试板坪", "ice": "靴印岬",
	"wind": "旧压石场", "slush": "融金槽", "cornice": "蓝旗阵", "scree": "旧压石场",
}
var _notes := StoryLogManager.snow_notes
var _failures: Array[String] = []
var _receipts: Array[String] = []


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or SaveSystem.has_save():
		get_tree().quit(2)
		return
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		_failures.append(reason)


func _run() -> void:
	StoryLogManager.imprint.connect(func(id, _kind): _receipts.append(id))
	_check_encounters()
	_check_slots()
	if _failures.is_empty():
		print("SNOW_NOTES_AUDIT_OK")
	for reason in _failures:
		push_error(reason)
	get_tree().quit(int(not _failures.is_empty()))


func _check_encounters() -> void:
	var flags := GameManager.story_flags.duplicate(true)
	var book := StoryLogManager.serialize()
	book.erase("snow_notes")
	_check(not StoryLogManager.record_terrain("snow", "雪道")
		and not StoryLogManager.record_terrain("ice", " ")
		and not StoryLogManager.record_terrain("track", "雪道", "slope_turn")
		and not StoryLogManager.record_terrain("wind", "山口", "crossed")
		and _notes.pages.is_empty(), "invalid observations and turns alone cannot discover a page")
	for kind in SITES:
		_check(StoryLogManager.record_terrain(kind, SITES[kind]), "discover " + kind)
		_check(not StoryLogManager.record_terrain(kind, "第二处"), "keep the first location " + kind)
		_check(_notes.postscripts(kind).is_empty(), "no promised outcomes " + kind)
		for event in Notes.LEAVES[kind].after:
			_check(StoryLogManager.record_terrain(kind, "第二处", event)
				and not StoryLogManager.record_terrain(kind, "第三处", event), "one postscript " + event)
		_check(_notes.pages[kind].site == SITES[kind] and _notes.postscripts(kind).size() in [1, 2],
			"keep the opening and at most two postscripts " + kind)
	_check(StoryLogManager.record_terrain("track", "新坡", "slope_turn")
		and not StoryLogManager.record_terrain("powder", "新坡", "slope_turn"), "one turn in the whole book")
	_check(not StoryLogManager.record_terrain("powder", "雪窝", "landed")
		and not StoryLogManager.record_terrain("ice", "冰川", "missed_stop")
		and "卷了起来" in _notes.opening("powder") and "围巾" in _notes.opening("ice"),
		"later falls and failed brakes cannot rewrite a neutral opening")
	_check(_notes.postscripts("ice") == [Notes.LEAVES.ice.after.carve_stop, Notes.LEAVES.ice.after.carve_turn],
		"show the contrasting experiences without forgetting the earlier stop")
	var after := StoryLogManager.serialize()
	after.erase("snow_notes")
	_check(after == book and GameManager.story_flags == flags and _receipts.is_empty()
		and not Story.complete() and not SaveSystem.has_save(), "no story, HUD, completion or save side effects")
	var stored := StoryLogManager.serialize()
	StoryLogManager.reset()
	_check(_notes.pages.is_empty(), "new journeys do not inherit snow")
	StoryLogManager.deserialize(JSON.parse_string(JSON.stringify(stored)))
	_check(_notes.pages.keys() == SITES.keys() and _notes.serialize() == stored.snow_notes,
		"JSON preserves encounter order, observations and locations")
	StoryLogManager.deserialize(book)
	_check(_notes.pages.is_empty(), "an old book opens without inferred terrain")
	StoryLogManager.record_terrain("powder", "雪窝", "landed")
	StoryLogManager.record_terrain("ice", "冰川", "missed_stop")
	var snapshot := StoryLogManager.serialize()
	StoryLogManager.record_terrain("ice", "冰川", "parallel_stop")
	StoryLogManager.deserialize(snapshot)
	_check("膝盖" in _notes.opening("powder") and "早停了腿" in _notes.opening("ice")
		and _notes.postscripts("ice").is_empty(), "the first landing and skid survive an isolated snapshot")
	StoryLogManager.deserialize({"snow_notes": {"bookmark": "wind", "pages": [
		null, 42, {}, {"kind": "unknown", "site": "空"}, {"kind": "scree", "site": false},
		{"kind": "wind", "site": "   "}, {"kind": "thin_ice", "site": "旧渡口", "first": 12,
			"events": [null, "carve_stop", "crossed", "crossed"]},
		{"kind": "thin_ice", "site": "第二处"}, {"kind": "ice", "site": "蓝湖", "events": "parallel_stop"},
	]}})
	_check(_notes.pages.keys() == ["thin_ice", "ice"] and _notes.bookmark.is_empty()
		and _notes.pages.thin_ice.site == "旧渡口" and _notes.pages.thin_ice.events == ["crossed"]
		and _notes.pages.ice.events.is_empty(), "skip damaged rows and unrelated, duplicate or malformed events")
	StoryLogManager.reset()


func _check_slots() -> void:
	SaveSystem.select_slot(1)
	StoryLogManager.record_terrain("ice", "靴印岬", "parallel_stop")
	_notes.bookmark = "ice"
	_check(SaveSystem.save(), "safe save without letters")
	StoryLogManager.reset()
	SaveSystem.select_slot(2)
	StoryLogManager.record_entry("old_letter", "旧信", "雪停了。", "村口", "纸条", false)
	StoryLogManager.record_terrain("wind", "风口")
	StoryLogManager.record_terrain("powder", "坡底")
	_notes.bookmark = "wind"
	_check(SaveSystem.save(), "second journey")
	var safe := SaveSystem._read_slot()
	GameManager.gold += 5
	_notes.bookmark = "powder"
	StoryLogManager.record_terrain("powder", "坡底", "soft_stop")
	SaveSystem.save_bookmark()
	safe.story_log.snow_notes.bookmark = "powder"
	_check(SaveSystem._read_slot() == safe, "a ribbon can move but cannot bank gold or an unsaved postscript")
	StoryLogManager.record_terrain("slush", "融金槽")
	_notes.bookmark = "slush"
	SaveSystem.save_bookmark()
	_check(SaveSystem._read_slot() == safe, "a partial save cannot point to an unsaved leaf")
	SaveSystem.select_slot(1)
	SaveSystem.apply_progress(SaveSystem._read_slot(), true)
	_check(_notes.pages.keys() == ["ice"] and _notes.bookmark == "ice"
		and _notes.pages.ice.events == ["parallel_stop"] and StoryLogManager.get_read_count() == 0,
		"first contact can also be a successful stop in a letterless slot")
	SaveSystem.select_slot(2)
	SaveSystem.apply_progress(SaveSystem._read_slot(), true)
	_check(_notes.pages.keys() == ["wind", "powder"] and _notes.bookmark == "powder"
		and StoryLogManager.bookmark == "old_letter", "independent letter and snow bookmarks after a slot change")
	StoryLogManager.reset()
