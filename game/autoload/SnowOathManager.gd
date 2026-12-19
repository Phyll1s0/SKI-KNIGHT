extends Node

signal oath_unlocked(oath_id: String)
signal equipment_changed(equipped: Array[String])
signal capacity_changed(capacity: int)

const MAX_CAPACITY := 11
const SOCKETS := {
	"twin_blue_transom": {"name":"青铜誓扣", "rim":Color("#efad75")},
	"twin_return_glow": {"name":"月银誓扣", "rim":Color("#c5eaff")},
}
const CHAPTERS := ["GlacierMaze", "BlizzardHighlands", "IceCave", "SnowyPeak"]

const OATH_ORDER: Array[String] = [
	"return_edge",
	"light_snow_blade",
	"long_slope_heart",
	"ice_pulse_blade",
	"frost_break_spike",
	"nightwatch_warmth",
	"pathfinding_bell",
	"snow_lamp_wick",
	"camp_return_rope",
	"pine_spur",
	"sail_edge",
	"dusk_spring",
	"swallow_tail",
	"ember_knot",
	"echo_lens",
]

const OATHS := {
	"swallow_tail": {
		"name": "飞羽扣", "category": "控速", "cost": 1,
		"source": "twin_lantern_room", "description": "滑出崖边后，可起跳的时间延长 0.08 秒",
	},
	"ember_knot": {
		"name": "赤心结", "category": "近战", "cost": 2,
		"source": "twin_skiff_hold", "description": "近战命中恢复 3 点生命，格挡无效，每 2 秒一次",
	},
	"echo_lens": {
		"name": "回光镜", "category": "探索", "cost": 1,
		"source": "twin_blue_log", "description": "冰窟可见范围 +20%；远处有宝箱或信件时发光",
	},
	"pine_spur": {
		"name": "松针扣", "category": "控速", "cost": 1,
		"source": "kiln_bell_quiet", "description": "上坡加速度 +18%",
	},
	"sail_edge": {
		"name": "风帆刃", "category": "近战", "cost": 2,
		"source": "cloister_sail_furled", "description": "空中近战伤害 +12%",
	},
	"dusk_spring": {
		"name": "暮星泉", "category": "探索", "cost": 2,
		"source": "dusk_glass_clear", "description": "生命恢复量 +20%",
	},
	"return_edge": {
		"name": "回锋纹", "category": "控速", "cost": 1,
		"source": "training_control_gate_complete",
		"description": "转向加速度 +20%；受击后辅助转向延长 0.1 秒",
	},
	"light_snow_blade": {
		"name": "轻雪刃", "category": "控速", "cost": 2,
		"source": "glacier_speed_route_complete",
		"description": "一档雪势 60% → 54%；二档雪势 85% → 80%",
	},
	"long_slope_heart": {
		"name": "长坡心", "category": "控速", "cost": 2,
		"source": "blizzard_tailwind_trial_complete",
		"description": "下坡加速度 +12%；一档雪势起，平地摩擦力 −20%",
	},
	"ice_pulse_blade": {
		"name": "冰脉刃", "category": "近战", "cost": 2,
		"source": "oath_ice_pulse_purchased",
		"description": "有雪势时近战伤害 +10%",
	},
	"frost_break_spike": {
		"name": "破霜钉", "category": "近战", "cost": 2,
		"source": "armored_bear_hidden_challenge_complete",
		"description": "连击间隔不超过 1.2 秒，第三击将伤害的 35% 追加为架势伤害",
	},
	"nightwatch_warmth": {
		"name": "守夜余温", "category": "近战", "cost": 1,
		"source": "three_lockkeeper_records_complete",
		"description": "首次清空房间；恢复 8% 生命",
	},
	"pathfinding_bell": {
		"name": "寻路铃", "category": "探索", "cost": 1,
		"source": "bell_shelter",
		"description": "看清岔路所需的招式；显出相邻未知房间的轮廓",
	},
	"snow_lamp_wick": {
		"name": "雪灯芯", "category": "探索", "cost": 1,
		"source": "ice_cave_blue_lantern_relit",
		"description": "靠近旧补给或未读信件时发光",
	},
	"camp_return_rope": {
		"name": "回营绳", "category": "探索", "cost": 2,
		"source": "summit_high_snow_line_complete",
		"description": "坠崖后以 35% 生命回到入口；每间一次，休息后恢复",
	},
}

const _TEST_MAP_PATH := "res://scenes/maps/TestMap.tscn"

var unlocked_oaths: Dictionary = {}
var equipped_oaths: Array[String] = []
var cleared_room_rewards: Dictionary = {}
var room_rescue_used: Dictionary = {}
var room_entry_positions: Dictionary = {}

func _ready() -> void:
	GameManager.story_flag_changed.connect(_on_story_flag_changed)
	GameManager.room_discovered.connect(_on_room_discovered)
	GameManager.evolved.connect(_on_evolved)
	GameManager.level_up.connect(_on_level)
	sync_progress_unlocks(false)

func reset() -> void:
	unlocked_oaths.clear()
	equipped_oaths.clear()
	cleared_room_rewards.clear()
	room_rescue_used.clear()
	room_entry_positions.clear()
	equipment_changed.emit(equipped_oaths.duplicate())
	capacity_changed.emit(get_capacity())

func get_definitions() -> Array[Dictionary]:
	var definitions: Array[Dictionary] = []
	for oath_id in OATH_ORDER:
		var definition: Dictionary = OATHS[oath_id].duplicate(true)
		definition["id"] = oath_id
		definitions.append(definition)
	return definitions

func get_definition(oath_id: String) -> Dictionary:
	if not OATHS.has(oath_id):
		return {}
	var definition: Dictionary = OATHS[oath_id].duplicate(true)
	definition["id"] = oath_id
	return definition

func earned_clasps() -> Array[Dictionary]:
	var clasps: Array[Dictionary] = []
	for flag in SOCKETS:
		if GameManager.has_story_flag(flag):
			clasps.append(SOCKETS[flag])
	return clasps

func get_capacity() -> int:
	# Old slots may predate the room chart. Preserve their earned sockets.
	var depth := clampi(GameManager.evolution_count, 0, 3)
	for i in CHAPTERS.size():
		var rooms: Variant = GameManager.discovered_rooms.get("res://scenes/maps/%s.tscn" % CHAPTERS[i])
		if rooms is Dictionary and rooms.values().has(true):
			depth = maxi(depth, i + 1)
	var levels := clampi(floori(GameManager.player_level / 5.0), 0, 2)
	return mini(MAX_CAPACITY, 3 + depth + levels + earned_clasps().size())

func get_used_capacity(loadout: Array = equipped_oaths) -> int:
	var used := 0
	var counted: Dictionary = {}
	for oath_value in loadout:
		var oath_id := String(oath_value)
		if counted.has(oath_id) or not OATHS.has(oath_id):
			continue
		counted[oath_id] = true
		used += int(OATHS[oath_id]["cost"])
	return used

func get_remaining_capacity(loadout: Array = equipped_oaths) -> int:
	return get_capacity() - get_used_capacity(loadout)

func is_unlocked(oath_id: String) -> bool:
	return bool(unlocked_oaths.get(oath_id, false))

func is_equipped(oath_id: String) -> bool:
	return oath_id in equipped_oaths

func unlock_oath(oath_id: String, show_notification: bool = true) -> bool:
	if not OATHS.has(oath_id) or is_unlocked(oath_id):
		return false
	unlocked_oaths[oath_id] = true
	oath_unlocked.emit(oath_id)
	if show_notification:
		var definition: Dictionary = OATHS[oath_id]
		var first := not GameManager.has_story_flag("oath_fire_seen")
		if first:
			GameManager.set_story_flag("oath_fire_seen")
		NotificationManager.show_item_acquired(definition.name, definition.description, "营火旁装配" if first else "")
	return true

func set_loadout(requested: Array) -> bool:
	var normalized: Array[String] = []
	for oath_value in requested:
		var oath_id := String(oath_value)
		if not OATHS.has(oath_id) or not is_unlocked(oath_id) or oath_id in normalized:
			continue
		normalized.append(oath_id)
	if get_used_capacity(normalized) > get_capacity():
		return false
	equipped_oaths = normalized
	equipment_changed.emit(equipped_oaths.duplicate())
	return true

func sync_progress_unlocks(show_notification: bool = true) -> void:
	for oath_id in OATH_ORDER:
		var source: String = OATHS[oath_id].source
		var found := GameManager.is_room_discovered(_TEST_MAP_PATH, source) if oath_id == "pathfinding_bell" else GameManager.has_story_flag(source)
		if oath_id == "camp_return_rope":
			found = found or GameManager.has_story_flag("forest_post_passed")
		elif oath_id == "nightwatch_warmth":
			found = found or GameManager.has_story_flag("rime_works_passed")
		elif oath_id == "frost_break_spike":
			found = found or GameManager.has_story_flag("glacier_high_route_patrol_cache")
		if found:
			unlock_oath(oath_id, show_notification)


func serialize() -> Dictionary:
	var unlocked: Array[String] = []
	for oath_id in OATH_ORDER:
		if is_unlocked(oath_id):
			unlocked.append(oath_id)
	return {
		"unlocked": unlocked,
		"equipped": equipped_oaths.duplicate(),
		"cleared_room_rewards": cleared_room_rewards.duplicate(true),
		"room_rescue_used": room_rescue_used.duplicate(true),
	}

func deserialize(data: Variant) -> void:
	unlocked_oaths.clear()
	equipped_oaths.clear()
	cleared_room_rewards.clear()
	room_rescue_used.clear()
	room_entry_positions.clear()
	if data is Dictionary:
		var saved: Dictionary = data
		var unlocked_value: Variant = saved.get("unlocked", [])
		if unlocked_value is Dictionary:
			for oath_id in unlocked_value:
				if bool(unlocked_value[oath_id]) and OATHS.has(String(oath_id)):
					unlocked_oaths[String(oath_id)] = true
		elif unlocked_value is Array:
			for oath_value in unlocked_value:
				var oath_id := String(oath_value)
				if OATHS.has(oath_id):
					unlocked_oaths[oath_id] = true
		var requested: Array = saved.get("equipped", []) if saved.get("equipped", []) is Array else []
		set_loadout(requested)
		var cleared: Variant = saved.get("cleared_room_rewards", {})
		if cleared is Dictionary:
			cleared_room_rewards = cleared.duplicate(true)
		var rescue: Variant = saved.get("room_rescue_used", {})
		if rescue is Dictionary:
			room_rescue_used = rescue.duplicate(true)
	sync_progress_unlocks(false)
	equipment_changed.emit(equipped_oaths.duplicate())
	capacity_changed.emit(get_capacity())

func get_turn_assist_multiplier() -> float:
	return 1.20 if is_equipped("return_edge") else 1.0

func get_hit_control_recovery_bonus() -> float:
	return 0.10 if is_equipped("return_edge") else 0.0

func get_snowflow_tier_one_ratio() -> float:
	return 0.54 if is_equipped("light_snow_blade") else 0.60

func get_snowflow_tier_two_ratio() -> float:
	return 0.80 if is_equipped("light_snow_blade") else 0.85

func get_downhill_accel_multiplier() -> float:
	return 1.12 if is_equipped("long_slope_heart") else 1.0

func get_tier_one_friction_multiplier() -> float:
	return 0.80 if is_equipped("long_slope_heart") else 1.0

func get_snowflow_melee_multiplier() -> float:
	return 1.10 if is_equipped("ice_pulse_blade") else 1.0

func get_third_hit_posture_multiplier() -> float:
	return 1.35 if is_equipped("frost_break_spike") else 1.0

func get_room_clear_heal_ratio() -> float:
	return 0.08 if is_equipped("nightwatch_warmth") else 0.0

func reveals_unknown_requirements() -> bool:
	return is_equipped("pathfinding_bell")

func get_hidden_pulse_radius() -> float:
	if is_equipped("echo_lens"):
		return 660.0 if is_equipped("snow_lamp_wick") else 480.0
	return 260.0 if is_equipped("snow_lamp_wick") else 0.0

func has_fall_rescue() -> bool:
	return is_equipped("camp_return_rope")

func claim_room_clear_heal(scene_path: String, room_id: String) -> bool:
	if not is_equipped("nightwatch_warmth"):
		return false
	var key := _room_key(scene_path, room_id)
	if bool(cleared_room_rewards.get(key, false)):
		return false
	cleared_room_rewards[key] = true
	GameManager.heal(maxi(1, int(round(GameManager.player_max_hp * get_room_clear_heal_ratio()))))
	return true

func register_room_entry(scene_path: String, room_id: String, world_position: Vector2) -> void:
	if scene_path.is_empty() or room_id.is_empty():
		return
	room_entry_positions[_room_key(scene_path, room_id)] = world_position

func try_consume_fall_rescue(scene_path: String, room_id: String) -> Dictionary:
	if not has_fall_rescue():
		return {"success": false}
	var key := _room_key(scene_path, room_id)
	if bool(room_rescue_used.get(key, false)) or not room_entry_positions.has(key):
		return {"success": false}
	room_rescue_used[key] = true
	return {"success": true, "position": room_entry_positions[key]}

func reset_rest_charges() -> void:
	room_rescue_used.clear()

func _room_key(scene_path: String, room_id: String) -> String:
	return "%s::%s" % [scene_path, room_id]

func _on_story_flag_changed(flag_name: String, value: bool) -> void:
	if flag_name in SOCKETS:
		capacity_changed.emit(get_capacity())
	if value:
		sync_progress_unlocks(true)

func _on_room_discovered(scene_path: String, _room_id: String) -> void:
	sync_progress_unlocks(true)
	if scene_path.get_file().get_basename() in CHAPTERS and GameManager.discovered_rooms[scene_path].size() == 1:
		capacity_changed.emit(get_capacity())

func _on_level(level: int) -> void:
	if level in [5, 10]:
		capacity_changed.emit(get_capacity())

func _on_evolved(_evolution_count: int) -> void:
	capacity_changed.emit(get_capacity())
