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
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary: return "无法读取"
	var area := String(data.get("current_scene","")).get_file().get_basename()
	return "%s · Lv.%d"%[GameManager.AREA_NAMES.get(area,"山中"),_saved_level(data)]

const GLACIER_MAZE_SCENE := "res://scenes/maps/GlacierMaze.tscn"
const BLIZZARD_HIGHLANDS_SCENE := "res://scenes/maps/BlizzardHighlands.tscn"
const ICE_CAVE_SCENE := "res://scenes/maps/IceCave.tscn"
const SNOWY_PEAK_SCENE := "res://scenes/maps/SnowyPeak.tscn"
const BOSS1_DEFEATED_FLAG := "boss1_defeated"
const BOSS2_DEFEATED_FLAG := "boss2_defeated"
const BOSS3_DEFEATED_FLAG := "boss3_defeated"
const FINAL_BOSS_DEFEATED_FLAG := "final_boss_defeated"
const PEAK_DESCENT_START_X := 4100.0

# 保存装备掉落，不更新复活点（供死亡时调用）
func save_equipment_drops_only() -> void:
	if GameManager.developer_mode_enabled: return
	print("[SaveSystem] save_equipment_drops_only: current memory has %d drops" % GameManager.pending_equipment_drops.size())
	var data: Dictionary = {}
	
	# 如果有现有存档，读取并保持其他字段不变
	if FileAccess.file_exists(SAVE_PATH):
		var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
		var text := file.get_as_text()
		file.close()
		var parsed: Variant = JSON.parse_string(text)
		if parsed is Dictionary:
			data = parsed
			print("[SaveSystem] Loaded existing save, had %d drops" % data.get("pending_equipment_drops", []).size())
	
	# 更新 pending_equipment_drops
	data["pending_equipment_drops"] = GameManager.pending_equipment_drops
	print("[SaveSystem] Saving %d drops to file" % GameManager.pending_equipment_drops.size())
	
	# 如果是新存档，至少保存当前场景信息
	if not data.has("current_scene"):
		var current_scene: Node = get_tree().current_scene
		if current_scene != null:
			data["current_scene"] = current_scene.scene_file_path
	
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "\t"))
	file.close()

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
		"sighted_places": GameManager.sighted_places,
		"equipment": {
			"helmet":    EquipmentManager.equipment_level[EquipmentManager.Slot.HELMET],
			"goggles":   EquipmentManager.equipment_level[EquipmentManager.Slot.GOGGLES],
			"snowboard": EquipmentManager.equipment_level[EquipmentManager.Slot.SNOWBOARD],
			"suit":      EquipmentManager.equipment_level[EquipmentManager.Slot.SUIT],
		},
		"equipment_progress": {
			"helmet":    EquipmentManager.unlocked_level[EquipmentManager.Slot.HELMET],
			"goggles":   EquipmentManager.unlocked_level[EquipmentManager.Slot.GOGGLES],
			"snowboard": EquipmentManager.unlocked_level[EquipmentManager.Slot.SNOWBOARD],
			"suit":      EquipmentManager.unlocked_level[EquipmentManager.Slot.SUIT],
		},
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
	if GameManager.developer_mode_enabled or get_tree().current_scene == null: return
	var data := capture_progress()
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "\t"))
	file.close()

# Closing a book must not bank health, purchases or a new spawn point.
func save_bookmark() -> void:
	if GameManager.developer_mode_enabled or not FileAccess.file_exists(SAVE_PATH):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not data is Dictionary or not data.get("story_log") is Dictionary:
		return
	var journal: Dictionary = data.story_log
	if not journal.get("entries") is Dictionary or not journal.entries.has(StoryLogManager.bookmark):
		return
	journal.bookmark = StoryLogManager.bookmark
	journal.episode = StoryLogManager.episode
	journal.leaf = StoryLogManager.leaf
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data, "\t"))
		file.close()


func save_room_progress_only() -> void:
	if GameManager.developer_mode_enabled: return
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var read_file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if read_file == null:
		return
	var parsed: Variant = JSON.parse_string(read_file.get_as_text())
	read_file.close()
	if not parsed is Dictionary:
		return
	var data: Dictionary = parsed
	data["discovered_rooms"] = GameManager.discovered_rooms
	data["charted_tracks"] = GameManager.charted_tracks
	data["atlas_goal"] = GameManager.atlas_goal
	data["sighted_places"] = GameManager.sighted_places
	var write_file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if write_file == null:
		return
	write_file.store_string(JSON.stringify(data, "\t"))
	write_file.close()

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
	GameManager.restore_chart(data.get("charted_tracks"), data.get("sighted_places"), data.get("atlas_goal"))
	GameManager.current_room_scene = ""
	GameManager.current_room_id = ""
	GameManager.current_room_name = ""
	if from_slot and GameManager.evolution_count >= 1:
		GameManager.set_story_flag(BOSS1_DEFEATED_FLAG, true)
	if from_slot and GameManager.evolution_count >= 2:
		GameManager.set_story_flag(BOSS2_DEFEATED_FLAG, true)
	if from_slot and not saved_story_flags is Dictionary and GameManager.evolution_count >= 3:
		GameManager.set_story_flag(BOSS3_DEFEATED_FLAG, true)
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

	var eq: Dictionary = data.get("equipment",{})
	EquipmentManager.equipment_level[EquipmentManager.Slot.HELMET]    = eq.get("helmet",    0)
	EquipmentManager.equipment_level[EquipmentManager.Slot.GOGGLES]   = eq.get("goggles",   0)
	EquipmentManager.equipment_level[EquipmentManager.Slot.SNOWBOARD] = eq.get("snowboard", 0)
	EquipmentManager.equipment_level[EquipmentManager.Slot.SUIT]      = eq.get("suit",      0)

	if data.has("equipment_progress"):
		var progress: Dictionary = data["equipment_progress"]
		EquipmentManager.unlocked_level[EquipmentManager.Slot.HELMET]    = progress.get("helmet", EquipmentManager.equipment_level[EquipmentManager.Slot.HELMET])
		EquipmentManager.unlocked_level[EquipmentManager.Slot.GOGGLES]   = progress.get("goggles", EquipmentManager.equipment_level[EquipmentManager.Slot.GOGGLES])
		EquipmentManager.unlocked_level[EquipmentManager.Slot.SNOWBOARD] = progress.get("snowboard", EquipmentManager.equipment_level[EquipmentManager.Slot.SNOWBOARD])
		EquipmentManager.unlocked_level[EquipmentManager.Slot.SUIT]      = progress.get("suit", EquipmentManager.equipment_level[EquipmentManager.Slot.SUIT])
	else:
		EquipmentManager.unlocked_level[EquipmentManager.Slot.HELMET]    = EquipmentManager.equipment_level[EquipmentManager.Slot.HELMET]
		EquipmentManager.unlocked_level[EquipmentManager.Slot.GOGGLES]   = EquipmentManager.equipment_level[EquipmentManager.Slot.GOGGLES]
		EquipmentManager.unlocked_level[EquipmentManager.Slot.SNOWBOARD] = EquipmentManager.equipment_level[EquipmentManager.Slot.SNOWBOARD]
		EquipmentManager.unlocked_level[EquipmentManager.Slot.SUIT]      = EquipmentManager.equipment_level[EquipmentManager.Slot.SUIT]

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
	if not go_scene.is_empty():
		SceneManager.go_to(go_scene, spawn_target, show_chapter)
	return true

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
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
