extends Node
# SaveSystem — Autoload
# 使用 user:// 存档，JSON 格式

signal save_recovered

var _pending := PackedByteArray()
var _retry := Timer.new()

const SLOT_COUNT := 5
const SLOT_PREF := "user://journey_slot.cfg"
var active_slot := 1
var SAVE_PATH: String:
	get: return slot_path(active_slot)

func _ready() -> void:
	_retry.process_mode = Node.PROCESS_MODE_ALWAYS
	_retry.one_shot = true
	_retry.timeout.connect(_retry_save)
	add_child(_retry)
	if not OS.has_feature("web"):
		get_tree().root.close_requested.connect(_flush_survey_on_close)
	var prefs := ConfigFile.new()
	if prefs.load(SLOT_PREF)==OK:
		active_slot = clampi(int(prefs.get_value("journey","slot",1)),1,SLOT_COUNT)

func slot_path(slot: int) -> String:
	return "user://skiknight_save.json" if slot==1 else "user://skiknight_save_%02d.json"%slot

func select_slot(slot: int) -> void:
	if GameManager.developer_mode_enabled: return
	if slot<1 or slot>SLOT_COUNT: return
	if active_slot != slot:
		_cancel_retry()
	active_slot = slot
	var prefs := ConfigFile.new()
	prefs.set_value("journey","slot",slot)
	prefs.save(SLOT_PREF)

# Use the normal slot reader's defaults for a new rider. A confirmed restart
# must leave a resumable cabin even if the game closes during the opening.
func begin_journey(slot: int, cabin: String, replace_existing: bool) -> bool:
	if slot < 1 or slot > SLOT_COUNT or GameManager.developer_mode_enabled or SceneManager.is_transitioning():
		return false
	var path := slot_path(slot)
	if FileAccess.file_exists(path) != replace_existing:
		return false
	var first := {
		"current_scene": cabin,
		"respawn_scene": "",
		"growth_version": 2,
		"story_flags": {preload("res://scripts/patrol/PatrolLinks.gd").FRESH: true},
		"charted_tracks": {},
	}
	if not _can_resume(first):
		return false
	# Check the first write before leaving the picker, even for an empty slot.
	# A failed opening must not switch riders or schedule a delayed overwrite.
	if replace_file(path, JSON.stringify(first, "\t").to_utf8_buffer()) != OK:
		return false
	select_slot(slot)
	apply_progress(first, true)
	GameManager.rest_pacing_samples.clear()
	return true


func slot_label(slot: int) -> String:
	return slot_preview(slot).label


# The last room visited and the camp reached by Continue may be different.
# Read once so the caption and illustration always describe the same journey.
func slot_preview(slot: int) -> Dictionary:
	if not FileAccess.file_exists(slot_path(slot)):
		return {"area": "IntroCabin", "label": "空白"}
	var data := read_slot(slot)
	if not _can_resume(data):
		return {"area": "", "label": "无法读取"}
	var area := String(_resume_route(data).scene).get_file().get_basename()
	var label := "%s · 等级 %d" % [GameManager.AREA_NAMES.get(area, "山中"), _saved_level(data)]
	return {"area": area, "label": label}


# Accept 0/1 as well as Boolean switches. Never let a
# damaged array or a string such as "false" stand in for an opened lock.
func saved_flags(raw: Variant) -> Dictionary:
	var result := {}
	if raw is Dictionary:
		for key in raw:
			if not key is String:
				continue
			var value: Variant = raw[key]
			if value is bool:
				result[key] = value
			elif (value is int or value is float) and (value == 0 or value == 1):
				result[key] = value == 1
	return result


func _resume_scene(data: Dictionary) -> String:
	var camp: String = data.get("respawn_scene", "")
	return camp if not camp.is_empty() else data.get("current_scene", "")


# Slot previews must resolve locks from that file, not the active rider.
func _resume_route(data: Dictionary) -> Dictionary:
	var scene := _resume_scene(data)
	var entrance := ""
	var flags := checkpoint_flags(data)
	if scene in [SNOWY_PEAK_SCENE, "res://scenes/maps/MoonTraverse.tscn"] \
			and not flags.get(BOSS3_DEFEATED_FLAG, false):
		scene = ICE_CAVE_SCENE
		entrance = "FromPeak"
	if scene in [ICE_CAVE_SCENE, "res://scenes/maps/ChimeFault.tscn", "res://scenes/maps/NorthTraverse.tscn"] \
			and not flags.get(BOSS2_DEFEATED_FLAG, false):
		scene = BLIZZARD_HIGHLANDS_SCENE
		entrance = "FromIceCave"
	if scene in [BLIZZARD_HIGHLANDS_SCENE, "res://scenes/maps/WindAbbey.tscn"] \
			and not flags.get(BOSS1_DEFEATED_FLAG, false):
		scene = GLACIER_MAZE_SCENE
		entrance = "FromBlizzard"
	return {"scene": scene, "entrance": entrance}


func _journey_scene(path: String) -> bool:
	return path.get_base_dir() == "res://scenes/maps" and path.ends_with(".tscn") \
			and GameManager.AREA_NAMES.has(path.get_file().get_basename()) \
			and ResourceLoader.exists(path, "PackedScene")


# Validate before any autoload is changed. Older saves can omit fields entirely.
func _can_resume(data: Dictionary) -> bool:
	for key in ["current_scene", "respawn_scene"]:
		if not data.get(key, "") is String:
			return false
	if not _journey_scene(_resume_scene(data)):
		return false
	for key in ["growth_version", "player_level", "player_exp", "evolution_count", "player_hp", "gold", "respawn_x", "respawn_y"]:
		if typeof(data.get(key, 0)) not in [TYPE_FLOAT, TYPE_INT]:
			return false
	for key in ["has_double_jump", "has_suit_fragment", "has_goggles_part"]:
		if not data.get(key, false) is bool:
			return false
	for key in ["equipment", "equipment_progress"]:
		var ranks: Variant = data.get(key, {})
		if not ranks is Dictionary:
			return false
		for gear in GEAR_KEYS.values():
			if typeof(ranks.get(gear, 0)) not in [TYPE_FLOAT, TYPE_INT]:
				return false
	return data.get("skills", {}) is Dictionary and data.get("pending_equipment_drops", []) is Array

const GLACIER_MAZE_SCENE := "res://scenes/maps/GlacierMaze.tscn"
const BLIZZARD_HIGHLANDS_SCENE := "res://scenes/maps/BlizzardHighlands.tscn"
const ICE_CAVE_SCENE := "res://scenes/maps/IceCave.tscn"
const SNOWY_PEAK_SCENE := "res://scenes/maps/SnowyPeak.tscn"
const BOSS1_DEFEATED_FLAG := "boss1_defeated"
const BOSS2_DEFEATED_FLAG := "boss2_defeated"
const BOSS3_DEFEATED_FLAG := "boss3_defeated"
const FINAL_BOSS_DEFEATED_FLAG := "final_boss_defeated"
const PEAK_DESCENT_START_X := 4100.0
const KEEPER_SKILLS := {
	BOSS1_DEFEATED_FLAG: "parallel_skiing",
	BOSS2_DEFEATED_FLAG: "back_flip",
	BOSS3_DEFEATED_FLAG: "carving",
}

func _read_slot() -> Dictionary:
	return read_slot(active_slot)


func read_slot(slot: int) -> Dictionary:
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if parsed is Dictionary else {}


# Remember bytes, not live dictionaries: retrying a camp save must not bank
# the rider's later health, purchases, or position. Only one timer is armed.
func _write_slot(data: Dictionary, retry_on_failure := true) -> bool:
	if GameManager.developer_mode_enabled:
		return false
	var snapshot := JSON.stringify(data, "\t").to_utf8_buffer()
	var result := _replace_slot(snapshot)
	if result == OK:
		_finish_write()
		return true
	if _pending.is_empty():
		print("[SaveSystem] Could not update " + SAVE_PATH + ": " + error_string(result))
		if not get_tree().paused and not NotificationManager.is_busy():
			NotificationManager.show_item_acquired("未能存档", "")
	if retry_on_failure:
		_pending = snapshot
		if _retry.is_stopped():
			_retry.start(3.0)
	return false


func _cancel_retry() -> void:
	_retry.stop()
	_pending = PackedByteArray()


func _finish_write() -> void:
	# A bookmark or map update can flush the checkpoint before the timer fires.
	if not _pending.is_empty():
		_cancel_retry()
		save_recovered.emit()


# A manual retry must write the finish-line snapshot, never recapture
# the fading world. A failed button press keeps the existing timer.
func flush_pending() -> bool:
	if _pending.is_empty():
		return true
	if GameManager.developer_mode_enabled or _replace_slot(_pending) != OK:
		return false
	_finish_write()
	return true


func _retry_save() -> void:
	if GameManager.developer_mode_enabled:
		_cancel_retry()
	elif not flush_pending():
		_retry.start(minf(_retry.wait_time * 2, 30.0))


# A partial write must extend the latest checkpoint, even while the disk
# is unavailable. Slot previews and an explicit Continue still read disk.
func _checkpoint() -> Dictionary:
	if _pending.is_empty():
		return _read_slot()
	return JSON.parse_string(_pending.get_string_from_utf8())


func _replace_slot(bytes: PackedByteArray) -> Error:
	return replace_file(SAVE_PATH, bytes)


func replace_file(path: String, bytes: PackedByteArray) -> Error:
	var pending := path + ".pending"
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	var written := file.store_buffer(bytes)
	file.flush()
	var intact := written and file.get_error() == OK and file.get_length() == bytes.size()
	file.close()
	var result := DirAccess.rename_absolute(pending, path) if intact else ERR_FILE_CANT_WRITE
	if result != OK:
		DirAccess.remove_absolute(pending)
	return result


func save_equipment_drops_only(dropped_kit := false) -> void:
	if GameManager.developer_mode_enabled:
		return
	var data := _checkpoint()
	if data.is_empty() and FileAccess.file_exists(SAVE_PATH):
		return
	# Moving the worn kit to the snow is a single transfer. Leave the
	# checkpoint's health, purse, room, and other progress untouched.
	if dropped_kit:
		data["equipment"] = gear_levels(EquipmentManager.equipment_level)
		data["equipment_progress"] = gear_levels(EquipmentManager.unlocked_level)
	data["pending_equipment_drops"] = GameManager.pending_equipment_drops
	if not data.has("current_scene") and get_tree().current_scene:
		data["current_scene"] = get_tree().current_scene.scene_file_path
	_write_slot(data)

# 从存档加载装备掉落列表（不影响其他数据）
func load_equipment_drops_only() -> void:
	if GameManager.developer_mode_enabled: return
	var data := _checkpoint()
	if data.is_empty() or not data.get("pending_equipment_drops", []) is Array:
		return
	_restore_drops(data.get("pending_equipment_drops", []))


func _restore_drops(drops: Array) -> void:
	GameManager.pending_equipment_drops.clear()
	var occupied := {}
	for entry in drops:
		if entry is Dictionary and entry.get("id") is String:
			occupied[entry.id] = true
	var seen := {}
	for entry in drops:
		# Early drops can omit their position and scene. The gear slot
		# must still be valid before a map can instantiate a pickup.
		if not entry is Dictionary or typeof(entry.get("slot")) not in [TYPE_INT, TYPE_FLOAT]:
			continue
		# The sword can be tempered, but never dropped or equipped as a pickup.
		if entry.slot != int(entry.slot) or not GEAR_KEYS.has(int(entry.slot)):
			continue
		if not entry.get("id", "") is String or not entry.get("scene_path", "") is String \
				or not entry.get("label_text", "") is String:
			continue
		if not ["x", "y", "level"].all(func(key): return typeof(entry.get(key, 0)) in [TYPE_INT, TYPE_FLOAT]):
			continue
		var item: Dictionary = entry.duplicate(true)
		# Only a journey scene can host a pickup. Let the same camp fallback
		# as an unlocated drop recover gear with a stale path and coordinates.
		if not _journey_scene(item.get("scene_path", "")):
			item.erase("scene_path")
			item.erase("x")
			item.erase("y")
		var key: String = item.get("id", "")
		# Pickup removes by id. An empty key would respawn forever and a
		# shared key would silently remove a second piece still on the slope.
		if key.strip_edges().is_empty() or seen.has(key):
			key = "legacy-%d" % GameManager.pending_equipment_drops.size()
			while occupied.has(key):
				key += "-"
			item.id = key
		seen[key] = true
		GameManager.pending_equipment_drops.append(item)

const GEAR_KEYS := {
	EquipmentManager.Slot.HELMET: "helmet",
	EquipmentManager.Slot.GOGGLES: "goggles",
	EquipmentManager.Slot.SNOWBOARD: "snowboard",
	EquipmentManager.Slot.SUIT: "suit",
}


func gear_levels(levels: Dictionary) -> Dictionary:
	var ranks := {}
	for slot in GEAR_KEYS:
		ranks[GEAR_KEYS[slot]] = levels[slot]
	return ranks


func capture_progress() -> Dictionary:
	return {
		"player_hp":     GameManager.player_hp,
		"player_max_hp": GameManager.player_max_hp,
		"player_exp":    GameManager.player_exp,
		"growth_version": 2,
		"player_level":  GameManager.player_level,
		"player_attack": GameManager.player_attack,
		"evolution_count": GameManager.evolution_count,
		"has_double_jump": GameManager.has_double_jump,
		"gold": GameManager.gold,
		"has_suit_fragment": GameManager.has_suit_fragment,
		"has_goggles_part":  GameManager.has_goggles_part,
		"story_flags": GameManager.story_flags,
		"discovered_rooms": GameManager.discovered_rooms,
		"charted_tracks": GameManager.charted_tracks,
		"atlas_goal": GameManager.atlas_goal,
		"atlas_room": GameManager.atlas_room,
		"sighted_places": GameManager.sighted_places,
		"equipment": gear_levels(EquipmentManager.equipment_level),
		"equipment_progress": gear_levels(EquipmentManager.unlocked_level),
		"skills":       SkillManager.serialize(),
		"story_log": StoryLogManager.serialize(),
		"snow_oaths": SnowOathManager.serialize(),
		"pending_equipment_drops": GameManager.pending_equipment_drops,
		"current_scene": get_tree().current_scene.scene_file_path,
		"respawn_x":    GameManager.respawn_position.x,
		"respawn_y":    GameManager.respawn_position.y,
		"respawn_scene": GameManager.respawn_scene,
	}

func save(retry_on_failure := true) -> bool:
	# Contact signals can still arrive during the death animation. Only the
	# separate drop ledger is allowed to transfer gear out of this checkpoint.
	if GameManager.developer_mode_enabled or GameManager.death_retry_pending or get_tree().current_scene == null:
		return false
	return _write_slot(capture_progress(), retry_on_failure)


# Commit coins, ingredients and the purchase in one checkpoint. Only
# publish the reward after replacement succeeds. In particular, a
# declined sale cannot replace a queued camp save or trigger its timer.
func purchase(price: int, marks: Array[String], slot := -1, rank := 1, persist := true) -> bool:
	if price < 0 or GameManager.gold < price or GameManager.death_retry_pending:
		return false
	var gear := GEAR_KEYS.has(slot)
	if not gear and marks.is_empty():
		return false
	for key in marks:
		if GameManager.has_story_flag(key):
			return false
	var lining := slot == EquipmentManager.Slot.SUIT
	var lens := slot == EquipmentManager.Slot.GOGGLES
	if persist and not GameManager.developer_mode_enabled:
		if get_tree().current_scene == null:
			return false
		var receipt := capture_progress()
		receipt.gold -= price
		# The rank tables are fresh. The story flags are a live reference.
		receipt.story_flags = GameManager.story_flags.duplicate()
		for key in marks:
			receipt.story_flags[key] = true
		const BLADE := "ice_pulse_blade"
		if SnowOathManager.OATHS[BLADE].source in marks and not SnowOathManager.is_unlocked(BLADE):
			receipt.snow_oaths.unlocked.append(BLADE)
			receipt.story_flags.oath_fire_seen = true
		if gear:
			var part: String = GEAR_KEYS[slot]
			receipt.equipment[part] = rank
			receipt.equipment_progress[part] = maxi(receipt.equipment_progress[part], rank)
			if lining:
				receipt.has_suit_fragment = false
			if lens:
				receipt.has_goggles_part = false
		if not _write_slot(receipt, false):
			return false

	GameManager.gold -= price
	if lining:
		GameManager.has_suit_fragment = false
	if lens:
		GameManager.has_goggles_part = false
	if gear:
		EquipmentManager.equip(slot, rank)
	for key in marks:
		GameManager.set_story_flag(key)
	if price > 0:
		GameManager.gold_changed.emit(GameManager.gold)
	return true


# A fall spends the rope even if the game closes before the next fire.
# Merge just that charge into the latest checkpoint, including a pending write.
func save_rope_use(key: String) -> void:
	if GameManager.developer_mode_enabled:
		return
	var data := _checkpoint()
	if not data.get("snow_oaths") is Dictionary:
		return
	var used := saved_flags(data.snow_oaths.get("room_rescue_used"))
	if used.get(key, false):
		return
	used[key] = true
	data.snow_oaths.room_rescue_used = used
	_write_slot(data)


# A ski camera can fire while the rider is in flight. Keep the pose
# without banking an incidental hit, a pickup or a different camp.
func save_ridge_album(latch := "") -> void:
	_save_trail_effect(latch, true)


# An automatic catch or a bell can fire between two camps. Extend the
# pending snapshot, never the live inventory. Opening a chest by hand
# remains a full transaction so that its payment travels with the seal.
func save_trail_mark(mark: String) -> void:
	_save_trail_effect(mark, false)


func _save_trail_effect(mark: String, photograph: bool) -> void:
	if GameManager.developer_mode_enabled or GameManager.death_retry_pending:
		return
	if not mark.is_empty() and not GameManager.has_story_flag(mark):
		return
	var data := _checkpoint()
	if data.is_empty():
		# A first journey can still be waiting for its initial camp.
		if not mark.is_empty() and not has_save():
			save()
		return
	if not data.get("story_flags", {}) is Dictionary:
		return
	_preserve_early_lock(data)
	if not data.has("story_flags"):
		data.story_flags = {}
	if not mark.is_empty():
		data.story_flags[mark] = true
	if photograph:
		if not data.get("story_log", {}) is Dictionary:
			return
		if not data.has("story_log"):
			data.story_log = {}
		StoryLogManager.ridge_album.write_pictures(data.story_log)
		StoryLogManager.ridge_album.write_lights(data.story_flags)
	_write_slot(data)


# Closing a book must not bank health, purchases or a new spawn point.
func save_bookmark() -> void:
	if GameManager.developer_mode_enabled:
		return
	var data := _checkpoint()
	if not data.get("story_log") is Dictionary:
		return
	if StoryLogManager.write_bookmark(data.story_log, true):
		_write_slot(data)


# A desktop close can fall between two landmarks. Keep the last turns on
# the map without making the rider's current state a new checkpoint.
func _flush_survey_on_close() -> void:
	if GameManager.developer_mode_enabled:
		return
	var scene := get_tree().current_scene
	var rider := SceneManager.current_rider()
	if scene == null or rider == null or not scene.is_ancestor_of(rider) \
			or SceneManager.is_transitioning() or rider.get("_is_dead") == true \
			or GameManager.current_room_scene != scene.scene_file_path:
		if not _pending.is_empty():
			_retry_save()
		return
	var data := _checkpoint()
	if data.is_empty():
		return
	# The slot reader represents integers in a row as JSON numbers (floats).
	# Compare like for like so closing an unchanged map never rewrites it.
	if _pending.is_empty() and (GameManager.charted_tracks.is_empty() or \
			data.get("charted_tracks", {}) == JSON.parse_string(JSON.stringify(GameManager.charted_tracks))):
		return
	_write_survey(data)


func save_room_progress_only() -> void:
	if GameManager.developer_mode_enabled:
		return
	var data := _checkpoint()
	if data.is_empty():
		return
	_write_survey(data)


# Move only the matching camp. Continue heals the rider and rebuilds
# inventory in memory, neither of which belongs in a position repair.
func relocate_camp(scene: String, previous: Vector2, landing: Vector2) -> void:
	if GameManager.developer_mode_enabled:
		return
	var data := _checkpoint()
	if not _can_resume(data) or _resume_scene(data) != scene or not data.has("respawn_x") or not data.has("respawn_y"):
		return
	if Vector2(data.respawn_x, data.respawn_y) != previous:
		return
	data.respawn_x = landing.x
	data.respawn_y = landing.y
	_write_slot(data)


# The first map, mark or picture can change the schema that proves an
# old victory. Determine it from this exact record before adding any keys.
func _preserve_early_lock(data: Dictionary) -> void:
	if BOSS3_DEFEATED_FLAG in legacy_keeper_flags(data):
		if not data.has("story_flags"):
			data.story_flags = {}
		data.story_flags[BOSS3_DEFEATED_FLAG] = true


func _write_survey(data: Dictionary) -> void:
	_preserve_early_lock(data)
	data["discovered_rooms"] = GameManager.discovered_rooms
	data["charted_tracks"] = GameManager.charted_tracks
	data["atlas_goal"] = GameManager.atlas_goal
	data["atlas_room"] = GameManager.atlas_room
	data["sighted_places"] = GameManager.sighted_places
	_write_slot(data)

# Each keeper teaches a permanent move before saving the victory. Some
# earlier records kept the lock or the evolution but no separate skill
# table. Resolve one journey here for Continue, previews and medals alike.
func checkpoint_flags(data: Dictionary) -> Dictionary:
	var flags := saved_flags(data.get("story_flags"))
	for flag in legacy_keeper_flags(data):
		flags[flag] = true
	return flags


func checkpoint_skills(data: Dictionary, flags: Dictionary) -> Dictionary:
	var learned := saved_flags(data.get("skills"))
	if not learned.has("back_flip") and data.get("has_double_jump") is bool and data.has_double_jump:
		learned.back_flip = true
	for flag in KEEPER_SKILLS:
		if flags.get(flag, false):
			learned[KEEPER_SKILLS[flag]] = true
	return learned


func _keeper_turns(data: Dictionary, flags: Dictionary) -> int:
	# Keep the existing level cap even when a newer save lacks the third
	# lock. Only a continuous run of wins may raise a missing count.
	if data.get("evolution_count") == 3:
		return 3
	var turns := 0
	for key in KEEPER_SKILLS:
		if not flags.get(key, false):
			break
		turns += 1
	return turns


func _saved_level(data: Dictionary, turns := -1) -> int:
	if turns < 0:
		turns = _keeper_turns(data, checkpoint_flags(data))
	var cap := GameManager.LEVEL_CAPS[turns]
	var level := int(data.get("player_level",1))
	if data.get("growth_version",1) < 2 or level > 10:
		# Some early saves only recorded a level, with no cumulative XP.
		var milestones := [1,4,7,11,15,20,25,30,35,40]
		var old_level := level
		level = 1
		while level < cap and (old_level >= milestones[level] or int(data.get("player_exp",0)) >= GameManager.EXP_TABLE[level]):
			level += 1
	return clampi(level,1,cap)

# The lab reuses the save schema but not slot migrations, healing, or scene redirects.
# Early saves tracked evolution before they had separate keeper flags.
func legacy_keeper_flags(data: Dictionary) -> Array[String]:
	var count: Variant = data.get("evolution_count")
	var old: Array[String] = []
	if typeof(count) not in [TYPE_INT, TYPE_FLOAT] or (count != 1 and count != 2 and count != 3):
		return old
	if count >= 1:
		old.append(BOSS1_DEFEATED_FLAG)
	if count >= 2:
		old.append(BOSS2_DEFEATED_FLAG)
	if count == 3 and _predates_keeper_flags(data):
		old.append(BOSS3_DEFEATED_FLAG)
	return old


func _predates_keeper_flags(data: Dictionary) -> bool:
	# The journal, oaths and separate lock flags arrived together. A missing
	# or damaged switch in a later edition is not evidence of a victory.
	if data.has("story_log") or data.has("snow_oaths") or data.has("growth_version"):
		return false
	if not data.has("story_flags"):
		return true
	# One edition already recorded the highlands line, but no keeper flags.
	if not data.story_flags is Dictionary or data.story_flags != {"blizzard_highlands_entry_quote": true}:
		return false
	for key in ["discovered_rooms", "charted_tracks", "sighted_places", "atlas_goal", "atlas_room"]:
		if data.has(key):
			return false
	# A pause-menu save records the current map and the previous camp.
	# The two may differ, even immediately after leaving the giant's cave.
	const EARLY_MAPS := ["res://scenes/maps/TestMap.tscn", GLACIER_MAZE_SCENE,
		BLIZZARD_HIGHLANDS_SCENE, ICE_CAVE_SCENE, SNOWY_PEAK_SCENE]
	if data.get("current_scene") not in EARLY_MAPS or data.get("respawn_scene") not in EARLY_MAPS:
		return false
	var skills := saved_flags(data.get("skills"))
	return skills.get("parallel_skiing", false) and skills.get("back_flip", false) and skills.get("carving", false)


func apply_progress(data: Dictionary, from_slot := false) -> void:
	if from_slot:
		_cancel_retry()
	GameManager.story_flags = checkpoint_flags(data) if from_slot else saved_flags(data.get("story_flags"))
	GameManager.player_exp = data.get("player_exp",0)
	GameManager.evolution_count = _keeper_turns(data, GameManager.story_flags) if from_slot \
			else clampi(data.get("evolution_count",0),0,3)
	var level := _saved_level(data, GameManager.evolution_count)
	GameManager.player_level = level
	GameManager.player_exp = maxi(GameManager.player_exp,GameManager.EXP_TABLE[level-1])
	GameManager.player_max_hp = GameManager.expected_max_hp_for_level(level)
	GameManager.player_hp = mini(data.get("player_hp",GameManager.player_max_hp), GameManager.player_max_hp)
	GameManager.player_attack = GameManager.expected_attack_for_level(level)
	GameManager.has_double_jump = data.get("has_double_jump", false)
	GameManager.gold               = data.get("gold", 0)
	GameManager.has_suit_fragment  = data.get("has_suit_fragment", false)
	GameManager.has_goggles_part   = data.get("has_goggles_part",  false)
	GameManager.discovered_rooms = {}
	if data.get("discovered_rooms") is Dictionary:
		for path in data.discovered_rooms:
			if path is String and data.discovered_rooms[path] is Dictionary:
				GameManager.discovered_rooms[path] = saved_flags(data.discovered_rooms[path])
	# Only an absent survey predates partial exploration. A damaged field
	# must not promote every discovered room to a fully inked destination.
	var tracks: Variant = data.get("charted_tracks")
	if data.has("charted_tracks") and not tracks is Dictionary:
		tracks = {}
	GameManager.restore_chart(tracks, data.get("sighted_places"), data.get("atlas_goal", ""), data.get("atlas_room", ""))
	GameManager.current_room_scene = ""
	GameManager.current_room_id = ""
	GameManager.current_room_name = ""
	GameManager.clear_death_retry_state()
	_restore_drops(data.get("pending_equipment_drops", []))

	for skill in SkillManager.unlocked_skills: SkillManager.unlocked_skills[skill] = false
	GameManager.has_ice_blade = false
	if from_slot:
		SkillManager.deserialize(checkpoint_skills(data, GameManager.story_flags))
		GameManager.has_double_jump = SkillManager.can_double_jump()
	else:
		SkillManager.deserialize(saved_flags(data.get("skills")))
	StoryLogManager.deserialize(data.get("story_log", {}))
	SnowOathManager.deserialize(data.get("snow_oaths", {}))

	# JSON turns levels into floats. Equipment bonuses use integer match arms,
	# so a visible level 1 could silently lose its bonuses after continuing.
	var eq: Dictionary = data.get("equipment", {})
	var progress: Dictionary = data.get("equipment_progress", {})
	for slot in GEAR_KEYS:
		var key: String = GEAR_KEYS[slot]
		var rank := int(eq.get(key, 0))
		EquipmentManager.equipment_level[slot] = rank
		EquipmentManager.unlocked_level[slot] = int(progress.get(key, rank))
	if from_slot:
		EquipmentManager.ensure_departure_goggles()

	GameManager.respawn_position = Vector2.ZERO
	if data.has("respawn_x") and data.has("respawn_y"):
		GameManager.respawn_position = Vector2(data["respawn_x"], data["respawn_y"])
	if data.has("respawn_scene"):
		GameManager.respawn_scene = data["respawn_scene"]
	else:
		# 旧存档无 respawn_scene 字段，从 current_scene 推断（存档点必定在存档时所在的场景）
		GameManager.respawn_scene = data.get("current_scene", "")
	if not from_slot:
		GameManager.player_max_hp = data.player_max_hp
		GameManager.player_hp = data.player_hp
		GameManager.player_attack = data.player_attack

func load_save(show_chapter := false) -> bool:
	if GameManager.developer_mode_enabled or SceneManager.is_transitioning():
		return false
	var data := _read_slot()
	if not _can_resume(data):
		return false

	apply_progress(data, true)
	if _is_illegal_peak_post_boss_spawn(GameManager.respawn_scene, GameManager.respawn_position):
		GameManager.respawn_position = Vector2.ZERO

	# 复活时恢复满血，emit 信号让 HUD 刷新
	GameManager.player_hp = GameManager.player_max_hp
	GameManager.hp_changed.emit(GameManager.player_hp, GameManager.player_max_hp)

	# 跳到存档点所在场景；无存档点时回退到当前场景的 DefaultSpawn
	var have_save_point: bool = not GameManager.respawn_scene.is_empty() and GameManager.respawn_position != Vector2.ZERO
	var spawn_target: String = SceneManager.SAVE_RESPAWN_POINT if have_save_point else "DefaultSpawn"
	var route := _resume_route(data)
	var go_scene: String = route.scene
	if not route.entrance.is_empty():
		# Death must not take the skier back behind the lock we just respected.
		GameManager.respawn_scene = go_scene
		GameManager.respawn_position = Vector2.ZERO
		spawn_target = route.entrance
	elif go_scene == BLIZZARD_HIGHLANDS_SCENE and data.get("current_scene") == go_scene \
			and _resume_wind_trial():
		spawn_target = SceneManager.COURT_RETRY
	SceneManager.go_to(go_scene, spawn_target, show_chapter)
	return true


# The abbey drops the rider at the start of the flags, far from the unlocked
# lift. Continue outside the chapel without replacing a chosen rest point.
func _resume_wind_trial() -> bool:
	if not GameManager.has_story_flag("wind_abbey_passed") \
			or not GameManager.has_story_flag("rescue_flag_run_crossed") \
			or GameManager.has_story_flag(BOSS2_DEFEATED_FLAG):
		return false
	var patrol := load("res://scripts/patrol/PatrolLinks.gd")
	return GameManager.respawn_scene == BLIZZARD_HIGHLANDS_SCENE \
			and GameManager.respawn_position.is_equal_approx(patrol.return_position("BlizzardHighlands"))


func _is_illegal_peak_post_boss_spawn(scene_path: String, spawn_position: Vector2) -> bool:
	return scene_path == SNOWY_PEAK_SCENE \
		and spawn_position.x >= PEAK_DESCENT_START_X \
		and not GameManager.has_story_flag(FINAL_BOSS_DEFEATED_FLAG)

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func delete_save() -> void:
	if GameManager.developer_mode_enabled: return
	_cancel_retry()
	for path in [SAVE_PATH, SAVE_PATH + ".pending"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
