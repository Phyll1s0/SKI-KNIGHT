extends Node

# Compare the mountain fixture, album, journal and village,
# including versions that store only the two ends of an interaction.
const Item := preload("res://scripts/patrol/Afterlight.gd")
const Art := preload("res://scripts/patrol/AfterlightArt.gd")
const Album := preload("res://scripts/ui/AfterlightAlbum.gd")
const Plates := preload("res://scripts/systems/GlassPlate.gd")
const Slip := preload("res://scripts/ui/PlateRibbon.gd")
const Echo := preload("res://scripts/systems/VillageEchoes.gd")
const Reader := preload("res://scenes/ui/StoryLog.tscn")
const ACTORS := ["PostFriend", "PostFriend", "ChildNpc", "ForgeFriend", "ForgeFriend"]
var checks := 0
var failed := false


func _ready() -> void:
	var profile := OS.get_user_data_dir().get_file()
	if not profile.begins_with("Skiknight-Campaign-QA-") or profile == "Skiknight-Campaign-QA-" \
			or DisplayServer.get_name() != "headless" or GameManager.developer_mode_enabled:
		get_tree().quit(2)
		return
	for slot in range(1, SaveSystem.SLOT_COUNT + 1):
		if FileAccess.file_exists(SaveSystem.slot_path(slot)):
			get_tree().quit(2)
			return
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _check(ok: bool, location: String) -> void:
	checks += 1
	if not ok:
		failed = true
		push_error(location)


func _run() -> void:
	var cases := 0
	for i in Art.FLAGS.size():
		var key: String = Art.FLAGS[i]
		var page: String = Plates.TRAIL[i]
		var end := Item.new()
		end.act = i
		end.key = key
		end.plate = page
		end.job = Item.JOBS[i]
		end.tool = false
		add_child(end)
		for mask in 16:
			GameManager.story_flags = {Echo.Fate.HOME:true, Echo.INTRO:true}
			var summary := bool(mask & 4)
			var tool := bool(mask & 1)
			var found := bool(mask & 2)
			var film := bool(mask & 8)
			if summary:
				GameManager.story_flags[key] = true
			if tool:
				GameManager.story_flags[key + "_set"] = true
			if found:
				GameManager.story_flags[key + "_found"] = true
			if film:
				GameManager.story_flags[StoryLogManager.get_read_flag(page)] = true
			var saved := GameManager.story_flags.duplicate()
			var book := StoryLogManager.serialize()
			var id := key + "/" + str(mask)
			var done := Art.complete(key)
			_check(done == (summary or (tool and found)), id + "/pair")
			end._refresh()
			_check(done == (end.fixed and end.found) and end.prop.visible == (not (found or done)), id + "/mountain")
			_check(Album.snapshot()[i] == int(film) + 2 * int(done), id + "/album")
			var slip := Slip.note(page)
			_check(slip.is_empty() == (not film) and ("翻相纸" in slip) == (done and film), id + "/journal")
			var replies := Echo.replies()
			var line := key.trim_prefix("afterlight_") + ("_print" if film else "")
			_check(replies == ({ACTORS[i]:line} if done else {}), id + "/dialogue")
			_check(saved == GameManager.story_flags and book == StoryLogManager.serialize(), id + "/save")
			cases += 1
		end.free()
	_slots()
	if not failed:
		print("PAIRING_AUDIT_OK combinations=", cases, " checks=", checks, " slot_reads=10")
	get_tree().quit(int(failed))


# Reuse a single reader across five profiles. The same picture can be an
# old page, a flag without a readable page, or missing altogether.
func _slots() -> void:
	const PHOTO := "plate_wind"
	const ITEM := "afterlight_wind"
	const LEAVES := [1, 1, 2, 3, 3]
	const VOICES := ["", "", "wind", "wind_print", ""]
	var blank := SaveSystem.capture_progress().duplicate(true)
	for slot in range(1, 6):
		SaveSystem.select_slot(slot)
		var data := blank.duplicate(true)
		data.gold = 90 + slot
		data.current_scene = "res://scenes/maps/EndingVillage.tscn"
		data.respawn_scene = data.current_scene
		data.story_flags = {Echo.Fate.HOME: true, Echo.INTRO: true}
		data.story_log = {}
		match slot:
			1:
				data.story_flags[ITEM + "_set"] = 1
				data.story_flags[ITEM + "_found"] = "false"
			2:
				data.story_flags[ITEM + "_found"] = 1
				data.story_flags[StoryLogManager.get_read_flag(PHOTO)] = true
			3, 5:
				data.story_flags[ITEM + "_set"] = true
				data.story_flags[ITEM + "_found"] = 1
			4:
				data.story_flags[ITEM] = true
		if slot == 5:
			data.story_flags[Echo.Fate.RIFT] = true
		if slot in [1, 4, 5]:
			var entry := {"id": PHOTO, "type": "底片", "title": "旧片", "body": "背面的字 %d" % slot}
			data.story_log = {"entries": {PHOTO: entry}, "order": [PHOTO], "bookmark": PHOTO}
		_check(SaveSystem._write_slot(data), "fixture %d" % slot)

	var reader := Reader.instantiate() as StoryLog
	add_child(reader)
	for slot in [1, 4, 2, 5, 3, 5, 4, 3, 1, 2]:
		SaveSystem.select_slot(slot)
		var path := SaveSystem.SAVE_PATH
		var digest := FileAccess.get_sha256(path)
		SaveSystem.apply_progress(SaveSystem.read_slot(slot), true)
		var flags := GameManager.story_flags.duplicate()
		var log_before := StoryLogManager.serialize().duplicate(true)
		var voice: String = VOICES[slot - 1]
		_check(Echo.replies() == ({"ChildNpc": voice} if not voice.is_empty() else {}), "voice %d" % slot)
		_check(Album.snapshot() == PackedInt32Array([0, 0, LEAVES[slot - 1], 0, 0]), "album %d" % slot)
		reader.open_log()
		var ribbon := reader._index._ribbon
		_check(ribbon.visible == (slot in [1, 4, 5]) and not ribbon.unfolded, "old ribbon %d" % slot)
		if ribbon.visible:
			ribbon.pressed.emit()
			_check(ribbon._caption.text == Slip.WORDS[PHOTO][1 if slot == 1 else 3], "new slip %d" % slot)
			_check(reader._detail_body.text == "背面的字 %d" % slot, "original body %d" % slot)
		else:
			_check(ribbon._caption.text.is_empty(), "hidden caption %d" % slot)
		reader.close_log()
		_check(GameManager.gold == 90 + slot and GameManager.story_flags == flags, "no reward %d" % slot)
		_check(StoryLogManager.serialize() == log_before and FileAccess.get_sha256(path) == digest,
			"bookmark or progress changed %d" % slot)
	reader.free()
