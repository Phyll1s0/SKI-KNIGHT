extends Node

signal oath_unlocked(oath_id: String)
signal equipment_changed(equipped: Array[String])
signal capacity_changed(capacity: int)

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
]

const OATHS := {
	"return_edge": {
		"name": "回锋纹", "category": "控速", "cost": 1,
		"source": "雪山入口·控速穿门",
		"description": "转向辅助加速度+20%；受击操控恢复时长+0.10秒。",
	},
	"light_snow_blade": {
		"name": "轻雪刃", "category": "控速", "cost": 2,
		"source": "冰川迷宫·疾滑道首通",
		"description": "雪势一/二档阈值由60%/85%降至54%/80%。",
	},
	"long_slope_heart": {
		"name": "长坡心", "category": "控速", "cost": 2,
		"source": "暴风雪高地·顺风穿廊",
		"description": "下坡重力加速+12%；平地达到一档雪势后摩擦-20%。",
	},
	"ice_pulse_blade": {
		"name": "冰脉刃", "category": "近战", "cost": 2,
		"source": "击败第一守锁者后从冰川商人购买",
		"description": "雪势状态下近战最终伤害额外+10%，不影响低速攻击。",
	},
	"frost_break_spike": {
		"name": "破霜钉", "category": "近战", "cost": 2,
		"source": "铠甲冰熊·隐藏破甲挑战",
		"description": "1.2秒内第三次近战命中额外造成35%架势伤害。",
	},
	"nightwatch_warmth": {
		"name": "守夜余温", "category": "近战", "cost": 1,
		"source": "读完三位守锁者手记",
		"description": "每个房间首次清空敌人时恢复8%最大生命；重进不重复。",
	},
	"pathfinding_bell": {
		"name": "寻路铃", "category": "探索", "cost": 1,
		"source": "雪山入口·风铃庇护所",
		"description": "未知出口显示能力需求，并预显相邻未知房的一层淡轮廓。",
	},
	"snow_lamp_wick": {
		"name": "雪灯芯", "category": "探索", "cost": 1,
		"source": "地下冰窟·重燃蓝灯支线",
		"description": "260px内隐藏补给与未读手记产生微光脉冲，不显示精确位置。",
	},
	"camp_return_rope": {
		"name": "回营绳", "category": "探索", "cost": 2,
		"source": "雪山顶峰·高雪势线",
		"description": "每房一次，跌入死亡线时返回房间入口并保留35%生命；休息后重置。",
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

func get_capacity() -> int:
	return 3 + clampi(GameManager.evolution_count, 0, 3)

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
		NotificationManager.show_item_acquired(
			"雪誓徽记 · %s" % String(definition["name"]),
			"%s\n可在休息节点装配。" % String(definition["description"])
		)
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
	var unlock_flags := {
		"return_edge": "training_control_gate_complete",
		"light_snow_blade": "glacier_speed_route_complete",
		"long_slope_heart": "blizzard_tailwind_trial_complete",
		"ice_pulse_blade": "oath_ice_pulse_purchased",
		"frost_break_spike": "armored_bear_hidden_challenge_complete",
		"nightwatch_warmth": "three_lockkeeper_records_complete",
		"snow_lamp_wick": "ice_cave_blue_lantern_relit",
		"camp_return_rope": "summit_high_snow_line_complete",
	}
	for oath_id in unlock_flags:
		if GameManager.has_story_flag(String(unlock_flags[oath_id])):
			unlock_oath(String(oath_id), show_notification)
	if GameManager.is_room_discovered(_TEST_MAP_PATH, "bell_shelter"):
		unlock_oath("pathfinding_bell", show_notification)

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

func _on_story_flag_changed(_flag_name: String, value: bool) -> void:
	if value:
		sync_progress_unlocks(true)

func _on_room_discovered(_scene_path: String, _room_id: String) -> void:
	sync_progress_unlocks(true)

func _on_evolved(_evolution_count: int) -> void:
	capacity_changed.emit(get_capacity())
