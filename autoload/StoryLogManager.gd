extends Node

signal entry_read(entry_id: String)
signal log_changed
signal terrain_changed
signal imprint(key: String, kind: String)
signal clear_imprints

const Chronicle := preload("res://scripts/systems/BellChronicle.gd")
const Exposure := preload("res://scripts/ui/JournalExposure.gd")

const SLED_LETTERS: Array[String] = ["rescue_mail_record","rescue_thaw_record"]
const LENS_FLAG := "sled_letters_reunited"
const LOCKKEEPER_RECORD_IDS: Array[String] = [
	"lockkeeper_first_archive",
	"lockkeeper_second_wind_rule",
	"lockkeeper_third_chain_map",
]
const LOCKKEEPER_COMPLETE_FLAG := "three_lockkeeper_records_complete"
const MENTOR_ACTION_IDS: Array[String] = [
	"mentor_training_rule",
	"mentor_glacier_beacon_action",
	"mentor_highland_watch_action",
	"lockkeeper_third_chain_map",
	"mentor_summit_retreat_action",
]
const MENTOR_ACTION_COMPLETE_FLAG := "mentor_action_line_complete"
const BOSS_IDENTITY_IDS: Array[String] = [
	"boss_identity_first_lock",
	"boss_identity_second_lock",
	"boss_identity_third_lock",
]
const BOSS_IDENTITY_COMPLETE_FLAG := "three_boss_identities_complete"

var read_entries: Dictionary = {}
var read_order: Array[String] = []
var bookmark := ""
var episode := -1
var leaf := 0
var ridge_album := preload("res://scripts/systems/RidgeAlbum.gd").new()
var moon_song := preload("res://scripts/systems/RimSong.gd").new()
var snow_notes := preload("res://scripts/systems/SnowNotes.gd").new()
# A found page and a page opened in the book are different things. Neither
# the red thread nor a developed photograph can satisfy a story condition.
var unread: Dictionary = {}
var _revealed: Dictionary = {}
var _restoring := false


func _ready() -> void:
	GameManager.story_flag_changed.connect(_on_flag)
	GameManager.room_discovered.connect(_on_room)


func _on_room(scene: String, id: String) -> void:
	if id == "cirque_cloud" and scene == "res://scenes/maps/GlacierMaze.tscn":
		_discover_links()


func _on_flag(flag: String, value: bool) -> void:
	if not value or _restoring or read_entries.is_empty():
		return
	if flag in Chronicle.REPLIES.values():
		_discover_links()
		return
	for pair in Exposure.PAIRS.values():
		if flag == pair[2]:
			_discover_links()
			return


func _mark(key: String, kind: String, announce := true) -> void:
	unread.erase(key)
	unread[key] = kind
	if announce:
		imprint.emit(key, kind)


func _discover_links(found := "") -> void:
	for id in Exposure.PAIRS:
		if _revealed.has(id) or not read_entries.has(id) or not Exposure.developed(id):
			continue
		_revealed[id] = true
		if not _restoring and id != found:
			_mark(id, "print")
	for i in Chronicle.VOLUMES.size():
		var key := thread_key(i)
		if _revealed.has(key) or not Chronicle.ready(i):
			continue
		_revealed[key] = true
		if not _restoring:
			_mark(key, "thread")


func thread_key(volume: int) -> String:
	return "thread:%d" % volume


func unread_volume(volume: int) -> bool:
	for key: String in unread:
		if key == thread_key(volume) or (read_entries.has(key) and Chronicle.index_of(key) == volume):
			return true
	return false


func _clear_margins() -> void:
	unread.clear()
	_revealed.clear()
	clear_imprints.emit()


func reset() -> void:
	_clear_margins()
	moon_song.intervals.clear()
	ridge_album.pictures.clear()
	snow_notes.restore(null)
	bookmark = ""
	episode = -1
	leaf = 0
	read_entries.clear()
	read_order.clear()
	log_changed.emit()


# Terrain travels with the next safe save. It never issues a story receipt,
# moves the letter bookmark, or banks the rider's unsaved field progress.
func record_terrain(kind: String, site: String, event: String = "") -> bool:
	if not snow_notes.record(kind, site, event):
		return false
	terrain_changed.emit()
	return true


func record_initial_skid(opening: Dictionary) -> void:
	# A loaded copy of the same page is not the rider's first contact.
	if is_same(snow_notes.pages.get("ice"), opening) and opening.first.is_empty():
		opening.first = "missed_stop"
		terrain_changed.emit()


func record_entry(
	entry_id: String,
	title: String,
	body: String,
	source: String,
	entry_type: String = "记录",
	persist_progress: bool = true,
	turn_page: bool = true
) -> bool:
	var clean_id := entry_id.strip_edges()
	var clean_body := body.strip_edges()
	if clean_id.is_empty() or clean_body.is_empty():
		return false
	var was_read := read_entries.has(clean_id)
	var origin: Array = read_entries.get(clean_id, {}).get("origin", [])
	if not was_read:
		var scene := get_tree().current_scene
		var room := GameManager.current_room_id
		if scene and scene.scene_file_path == GameManager.current_room_scene and not room.is_empty():
			origin = [scene.scene_file_path.get_file().get_basename(), room]
	read_entries[clean_id] = {
		"id": clean_id,
		"title": title.strip_edges() if not title.strip_edges().is_empty() else "无题记录",
		"body": clean_body,
		"source": source.strip_edges(),
		"type": entry_type.strip_edges() if not entry_type.strip_edges().is_empty() else "记录",
	}
	if not origin.is_empty():
		read_entries[clean_id].origin = origin
	if not was_read:
		read_order.append(clean_id)
	if not was_read and turn_page:
		bookmark = clean_id
		episode = -1
		leaf = 0
	GameManager.set_story_flag(get_read_flag(clean_id), true)
	_check_collection_progress()
	if not was_read:
		_mark(clean_id, "page")
		_discover_links(clean_id)
	entry_read.emit(clean_id)
	log_changed.emit()
	if persist_progress and not was_read:
		SaveSystem.save()
	return not was_read


# A later visit can change a page without rediscovering it or moving the bookmark.
func revise_body(entry_id: String, body: String) -> bool:
	if not read_entries.has(entry_id) or body.is_empty() or read_entries[entry_id].body == body:
		return false
	read_entries[entry_id].body = body
	_mark(entry_id, "revised", false)
	log_changed.emit()
	return true


# Keep a keeper's parting clue with its sketch. The victory save follows this call.
func add_postscript(entry_id: String, note: String) -> void:
	if not read_entries.has(entry_id):
		return
	var entry: Dictionary = read_entries[entry_id]
	if not String(entry.body).ends_with(note):
		entry.body += "\n\n" + note
		if not unread.has(entry_id):
			unread[entry_id] = "revised"
		log_changed.emit()


func is_read(entry_id: String) -> bool:
	var clean_id := entry_id.strip_edges()
	return not clean_id.is_empty() and (
		read_entries.has(clean_id) or GameManager.has_story_flag(get_read_flag(clean_id))
	)


func get_entry(entry_id: String) -> Dictionary:
	var value: Variant = read_entries.get(entry_id, {})
	return value.duplicate(true) if value is Dictionary else {}


func get_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for entry_id in read_order:
		var entry := get_entry(entry_id)
		if not entry.is_empty():
			entries.append(entry)
	return entries


func get_read_count() -> int:
	return get_entries().size()


func get_collection_read_count(entry_ids: Array[String]) -> int:
	var total := 0
	for entry_id in entry_ids:
		if is_read(entry_id):
			total += 1
	return total


func is_collection_complete(entry_ids: Array[String]) -> bool:
	return get_collection_read_count(entry_ids) == entry_ids.size()


func get_read_flag(entry_id: String) -> String:
	return "story_entry_%s" % entry_id.strip_edges()


func write_bookmark(journal: Dictionary, partial := false) -> bool:
	# A saved snow leaf can take a ribbon even before the first letter.
	var moved := snow_notes.write_bookmark(journal.get("snow_notes"))
	if partial and (not journal.get("entries") is Dictionary or not journal.entries.has(bookmark)):
		return moved
	journal.bookmark = bookmark
	journal.episode = episode
	journal.leaf = leaf
	journal.unread = unread.duplicate()
	# JSON sorts object keys. A newly developed photo may be an old find.
	journal.unread_order = unread.keys()
	return true


func serialize() -> Dictionary:
	var journal := {
		"entries": read_entries.duplicate(true),
		"order": read_order.duplicate(),
		"moon_song": moon_song.intervals.duplicate(),
		"snow_notes": snow_notes.serialize(),
	}
	if not ridge_album.pictures.is_empty():
		journal.ridge_album = ridge_album.pictures.duplicate(true)
	write_bookmark(journal)
	return journal


func _page_text(value: Variant, fallback := "") -> String:
	if not value is String:
		return fallback
	var text: String = value.strip_edges()
	return text if not text.is_empty() else fallback


func deserialize(data: Variant) -> void:
	_restoring = true
	_clear_margins()
	ridge_album.restore(data.get("ridge_album") if data is Dictionary else null)
	moon_song.restore(data.get("moon_song", []) if data is Dictionary else [])
	snow_notes.restore(data.get("snow_notes") if data is Dictionary else null)
	bookmark = ""
	episode = -1
	leaf = 0
	read_entries.clear()
	read_order.clear()
	if data is Dictionary:
		var saved: Dictionary = data
		bookmark = _page_text(saved.get("bookmark"))
		if typeof(saved.get("episode")) in [TYPE_FLOAT,TYPE_INT]: episode = int(saved.episode)
		if typeof(saved.get("leaf")) in [TYPE_FLOAT,TYPE_INT]: leaf = maxi(0, int(saved.leaf))
		var entries_value: Variant = saved.get("entries", {})
		if entries_value is Dictionary:
			for entry_value in entries_value.values():
				if not entry_value is Dictionary:
					continue
				var entry: Dictionary = entry_value
				var entry_id := _page_text(entry.get("id"))
				var body := _page_text(entry.get("body"))
				if entry_id.is_empty() or body.is_empty():
					continue
				read_entries[entry_id] = {
					"id": entry_id,
					"title": _page_text(entry.get("title"), "无题记录"),
					"body": body,
					"source": _page_text(entry.get("source")),
					"type": _page_text(entry.get("type"), "记录"),
				}
				var origin := preload("res://scripts/systems/Postmarks.gd").from_entry(entry)
				if not origin.is_empty():
					read_entries[entry_id].origin = origin
		var order_value: Variant = saved.get("order", [])
		if order_value is Array:
			for order_id_value in order_value:
				var order_id := _page_text(order_id_value)
				if read_entries.has(order_id) and order_id not in read_order:
					read_order.append(order_id)
	for entry_id in read_entries:
		if String(entry_id) not in read_order:
			read_order.append(String(entry_id))
		GameManager.set_story_flag(get_read_flag(String(entry_id)), true)
	if not read_entries.has(bookmark):
		leaf = 0
		episode = -1
		bookmark = "" if read_order.is_empty() else read_order.back()
	_check_collection_progress()
	# Derive old stitches from the restored world, never replay them as pickups.
	_discover_links()
	if data is Dictionary and data.get("unread") is Dictionary:
		for key in data.unread:
			var kind: Variant = data.unread[key]
			if not key is String or not kind is String:
				continue
			if kind == "thread" and key.begins_with("thread:") and _revealed.has(key):
				unread[key] = kind
			elif read_entries.has(key) and (kind in ["page", "revised"] or (kind == "print" and _revealed.has(key))):
				unread[key] = kind
		# Only reorder validated marks. Earlier slots still know the pickup order.
		var keys: Array = data.unread_order if data.get("unread_order") is Array else read_order
		for key in keys:
			if key is String and unread.has(key):
				_mark(key, unread[key], false)
	_restoring = false
	log_changed.emit()


func _check_collection_progress() -> void:
	if is_collection_complete(SLED_LETTERS):
		GameManager.set_story_flag(LENS_FLAG,true)
	if is_collection_complete(LOCKKEEPER_RECORD_IDS):
		GameManager.set_story_flag(LOCKKEEPER_COMPLETE_FLAG, true)
	if is_collection_complete(MENTOR_ACTION_IDS):
		GameManager.set_story_flag(MENTOR_ACTION_COMPLETE_FLAG, true)
	if is_collection_complete(BOSS_IDENTITY_IDS):
		GameManager.set_story_flag(BOSS_IDENTITY_COMPLETE_FLAG, true)
