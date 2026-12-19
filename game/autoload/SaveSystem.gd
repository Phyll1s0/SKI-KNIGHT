extends Node
# SaveSystem — Autoload
# 使用 user:// 存档，JSON 格式

const SLOT_COUNT := 5
const SLOT_PREF := "user://journey_slot.cfg"
var active_slot := 1
var SAVE_PATH: String:
	get: return slot_path(active_slot)

func _ready() -> void:
	var prefs := ConfigFile.new()
	if prefs.load(SLOT_PREF)==OK:
		active_slot = clampi(int(prefs.get_value("journey","slot",1)),1,SLOT_COUNT)

func slot_path(slot: int) -> String:
	return "user://skiknight_save.json" if slot==1 else "user://skiknight_save_%02d.json"%slot

func select_slot(slot: int) -> void:
	if GameManager.developer_mode_enabled: return
	if slot<1 or slot>SLOT_COUNT: return
	active_slot = slot
	var prefs := ConfigFile.new()
	prefs.set_value("journey","slot",slot)
	prefs.save(SLOT_PREF)

func slot_label(slot: int) -> String:
	var path := slot_path(slot)
	if not FileAccess.file_exists(path): return "空白"
	var data := read_slot(slot)
	if data.is_empty(): return "无法读取"
	var area := String(data.get("current_scene","")).get_file().get_basename()
	return "%s · 等级 %d"%[GameManager.AREA_NAMES.get(area,"山中"),_saved_level(data)]

const GLACIER_MAZE_SCENE := "res://scenes/maps/GlacierMaze.tscn"
const BLIZZARD_HIGHLANDS_SCENE := "res://scenes/maps/BlizzardHighlands.tscn"
const ICE_CAVE_SCENE := "res://scenes/maps/IceCave.tscn"
const SNOWY_PEAK_SCENE := "res://scenes/maps/SnowyPeak.tscn"
const BOSS1_DEFEATED_FLAG := "boss1_defeated"
const BOSS2_DEFEATED_FLAG := "boss2_defeated"
const BOSS3_DEFEATED_FLAG := "boss3_defeated"
const FINAL_BOSS_DEFEATED_FLAG := "final_boss_defeated"
const PEAK_DESCENT_START_X := 4100.0

# A partial save must start from disk, never from the skier's unsaved loadout.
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


# Leave the last complete journey in place if a write stops partway through.
func _write_slot(data: Dictionary) -> void:
	if GameManager.developer_mode_enabled:
		return
	var result := _replace_slot(JSON.stringify(data, "\t").to_utf8_buffer())
	if result != OK:
		push_error("Could not update " + SAVE_PATH + ": " + error_string(result))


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


func save_equipment_drops_only() -> void:
	if GameManager.developer_mode_enabled:
		return
	var data := _read_slot()
	if data.is_empty() and FileAccess.file_exists(SAVE_PATH):
		return
	data["pending_equipment_drops"] = GameManager.pending_equipment_drops
	if not data.has("current_scene") and get_tree().current_scene:
		data["current_scene"] = get_tree().current_scene.scene_file_path
	_write_slot(data)

# 从存档加载装备掉落列表（不影响其他数据）
func load_equipment_drops_only() -> void:
	if GameManager.developer_mode_enabled: return
	print("[SaveSystem] load_equipment_drops_only: memory before clear has %d drops" % GameManager.pending_equipment_drops.size())
	if not FileAccess.file_exists(SAVE_PATH):
		print("[SaveSystem] No save file exists")
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		print("[SaveSystem] Failed to parse save file")
		return
	var data: Dictionary = parsed
	var drops_in_file: Array = data.get("pending_equipment_drops", [])
	print("[SaveSystem] File has %d drops" % drops_in_file.size())
	GameManager.pending_equipment_drops.clear()
	for entry in drops_in_file:
		if entry is Dictionary:
			GameManager.pending_equipment_drops.append(entry)
			print("[SaveSystem] Loaded drop: id=%s slot=%d level=%d" % [entry.get("id", "?"), entry.get("slot", -1), entry.get("level", -1)])
	print("[SaveSystem] Loaded %d drops into memory" % GameManager.pending_equipment_drops.size())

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

func save() -> void:
	if GameManager.developer_mode_enabled or get_tree().current_scene == null:
		return
	_write_slot(capture_progress())


# Closing a book must not bank health, purchases or a new spawn point.
func save_bookmark() -> void:
	if GameManager.developer_mode_enabled:
		return
	var data := _read_slot()
	if not data.get("story_log") is Dictionary:
		return
	var journal: Dictionary = data.story_log
	if not journal.get("entries") is Dictionary or not journal.entries.has(StoryLogManager.bookmark):
		return
	journal.bookmark = StoryLogManager.bookmark
	journal.episode = StoryLogManager.episode
	journal.leaf = StoryLogManager.leaf
	journal.unread = StoryLogManager.unread.duplicate()
	_write_slot(data)


func save_room_progress_only() -> void:
	if GameManager.developer_mode_enabled:
		return
	var data := _read_slot()
	if data.is_empty():
		return
	data["discovered_rooms"] = GameManager.discovered_rooms
	data["charted_tracks"] = GameManager.charted_tracks
	data["atlas_goal"] = GameManager.atlas_goal
	data["atlas_room"] = GameManager.atlas_room
	data["sighted_places"] = GameManager.sighted_places
	_write_slot(data)

func _saved_level(data: Dictionary) -> int:
	var cap := GameManager.LEVEL_CAPS[clampi(data.get("evolution_count",0),0,3)]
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
	if typeof(count) not in [TYPE_INT, TYPE_FLOAT]:
		return old
	if count >= 1:
		old.append(BOSS1_DEFEATED_FLAG)
	if count >= 2:
		old.append(BOSS2_DEFEATED_FLAG)
	if count >= 3 and not data.get("story_flags") is Dictionary:
		old.append(BOSS3_DEFEATED_FLAG)
	return old


func apply_progress(data: Dictionary, from_slot := false) -> void:
	var saved_story_flags: Variant = data.get("story_flags", null)
	GameManager.story_flags = saved_story_flags.duplicate(true) if saved_story_flags is Dictionary else {}
	GameManager.player_exp = data.get("player_exp",0)
	GameManager.evolution_count = clampi(data.get("evolution_count",0),0,3)
	var level := _saved_level(data)
	GameManager.player_level = level
	GameManager.player_exp = maxi(GameManager.player_exp,GameManager.EXP_TABLE[level-1])
	GameManager.player_max_hp = GameManager.expected_max_hp_for_level(level)
	GameManager.player_hp = mini(data.get("player_hp",GameManager.player_max_hp), GameManager.player_max_hp)
	GameManager.player_attack = GameManager.expected_attack_for_level(level)
	GameManager.has_double_jump = data.get("has_double_jump", false)
	GameManager.gold               = data.get("gold", 0)
	GameManager.has_suit_fragment  = data.get("has_suit_fragment", false)
	GameManager.has_goggles_part   = data.get("has_goggles_part",  false)
	var saved_discovered_rooms: Variant = data.get("discovered_rooms", null)
	GameManager.discovered_rooms = saved_discovered_rooms.duplicate(true) if saved_discovered_rooms is Dictionary else {}
	GameManager.restore_chart(
		data.get("charted_tracks"), data.get("sighted_places"), data.get("atlas_goal", ""), data.get("atlas_room", "")
	)
	GameManager.current_room_scene = ""
	GameManager.current_room_id = ""
	GameManager.current_room_name = ""
	if from_slot:
		# Migrate like other saved flags, without simulating a fresh keeper defeat.
		for flag in legacy_keeper_flags(data):
			GameManager.story_flags[flag] = true
	GameManager.clear_death_retry_state()
	GameManager.pending_equipment_drops.clear()
	for entry in data.get("pending_equipment_drops", []):
		if entry is Dictionary:
			GameManager.pending_equipment_drops.append(entry.duplicate(true))

	for skill in SkillManager.unlocked_skills: SkillManager.unlocked_skills[skill] = false
	GameManager.has_ice_blade = false
	SkillManager.deserialize(data.get("skills",{}))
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
	if GameManager.developer_mode_enabled: return false
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		return false
	var data: Dictionary = parsed

	apply_progress(data, true)
	if _is_illegal_peak_post_boss_spawn(GameManager.respawn_scene, GameManager.respawn_position):
		GameManager.respawn_position = Vector2.ZERO

	# 复活时恢复满血，emit 信号让 HUD 刷新
	GameManager.player_hp = GameManager.player_max_hp
	GameManager.hp_changed.emit(GameManager.player_hp, GameManager.player_max_hp)

	# 跳到存档点所在场景；无存档点时回退到当前场景的 DefaultSpawn
	var have_save_point: bool = not GameManager.respawn_scene.is_empty() and GameManager.respawn_position != Vector2.ZERO
	var spawn_target: String = SceneManager.SAVE_RESPAWN_POINT if have_save_point else "DefaultSpawn"
	var go_scene: String = GameManager.respawn_scene
	if go_scene.is_empty():
		go_scene = data.get("current_scene", "")
	if _is_illegal_peak_scene(go_scene):
		go_scene = ICE_CAVE_SCENE
		spawn_target = "FromPeak"
	if _is_illegal_ice_cave_scene(go_scene):
		go_scene = BLIZZARD_HIGHLANDS_SCENE
		spawn_target = "FromIceCave"
	if _is_illegal_blizzard_scene(go_scene):
		go_scene = GLACIER_MAZE_SCENE
		spawn_target = "FromBlizzard"
	elif go_scene == BLIZZARD_HIGHLANDS_SCENE and data.get("current_scene") == go_scene \
			and _resume_wind_trial():
		spawn_target = SceneManager.COURT_RETRY
	if not go_scene.is_empty():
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


func _is_illegal_blizzard_scene(scene_path: String) -> bool:
	return scene_path in [BLIZZARD_HIGHLANDS_SCENE, "res://scenes/maps/WindAbbey.tscn"] and not GameManager.has_story_flag(BOSS1_DEFEATED_FLAG)

func _is_illegal_ice_cave_scene(scene_path: String) -> bool:
	return scene_path in [ICE_CAVE_SCENE, "res://scenes/maps/ChimeFault.tscn"] and not GameManager.has_story_flag(BOSS2_DEFEATED_FLAG)

func _is_illegal_peak_scene(scene_path: String) -> bool:
	return scene_path in [SNOWY_PEAK_SCENE, "res://scenes/maps/MoonTraverse.tscn"] and not GameManager.has_story_flag(BOSS3_DEFEATED_FLAG)

func _is_illegal_peak_post_boss_spawn(scene_path: String, spawn_position: Vector2) -> bool:
	return scene_path == SNOWY_PEAK_SCENE \
		and spawn_position.x >= PEAK_DESCENT_START_X \
		and not GameManager.has_story_flag(FINAL_BOSS_DEFEATED_FLAG)

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func delete_save() -> void:
	if GameManager.developer_mode_enabled: return
	for path in [SAVE_PATH, SAVE_PATH + ".pending"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
