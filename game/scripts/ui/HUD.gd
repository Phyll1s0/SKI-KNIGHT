extends CanvasLayer

const HP_ICON_PATH := "res://assets/sprites/ui/hp_icon.png"
const EXP_ICON_PATH := "res://assets/sprites/ui/exp_icon.png"
const SKILL_ICON_PATH := "res://assets/sprites/ui/skill_cooldown_icon.png"
const SKILL_COOLDOWN: float = 0.8
const EQUIPMENT_ICON_PATHS := {
	EquipmentManager.Slot.HELMET: {
		1: "res://assets/sprites/equipment/helmet.png",
		"fallback": "盔",
		"name": "头盔"
	},
	EquipmentManager.Slot.GOGGLES: {
		1: "res://assets/sprites/equipment/goggles_1.png",
		2: "res://assets/sprites/equipment/goggles_2.png",
		"fallback": "镜",
		"name": "雪镜"
	},
	EquipmentManager.Slot.SNOWBOARD: {
		1: "res://assets/sprites/equipment/snowboard_upgrade.png",
		"fallback": "板",
		"name": "雪板"
	},
	EquipmentManager.Slot.SUIT: {
		1: "res://assets/sprites/equipment/suit.png",
		"fallback": "服",
		"name": "雪服"
	}
}

@onready var hp_bar: ProgressBar = $MarginContainer/VBox/HPRow/HPBarWrap/HPBar
@onready var hp_label: Label = $MarginContainer/VBox/HPRow/HPLabelWrap/HPLabel
@onready var hp_icon: TextureRect = $MarginContainer/VBox/HPRow/HPIcon/Texture
@onready var hp_icon_fallback: Label = $MarginContainer/VBox/HPRow/HPIcon/Fallback
@onready var exp_bar: ProgressBar = $MarginContainer/VBox/EXPRow/EXPBarWrap/EXPBar
@onready var level_label: Label = $MarginContainer/VBox/EXPRow/LevelLabelWrap/LevelLabel
@onready var exp_icon: TextureRect = $MarginContainer/VBox/EXPRow/EXPIcon/Texture
@onready var exp_icon_fallback: Label = $MarginContainer/VBox/EXPRow/EXPIcon/Fallback
@onready var snowflow_bar: ProgressBar = $MarginContainer/VBox/SnowflowRow/SnowflowBarWrap/SnowflowBar
@onready var snowflow_label: Label = $MarginContainer/VBox/SnowflowRow/SnowflowLabel
@onready var skill_bar: ProgressBar = $MarginContainer/VBox/SkillRow/SkillBarWrap/SkillCooldownBar
@onready var skill_slot: PanelContainer = $MarginContainer/VBox/SkillRow/SkillSlot
@onready var skill_icon: TextureRect = $MarginContainer/VBox/SkillRow/SkillSlot/SkillIcon
@onready var skill_icon_fallback: Label = $MarginContainer/VBox/SkillRow/SkillSlot/Fallback
@onready var skill_label: Label = $MarginContainer/VBox/SkillRow/SkillLabel
@onready var gold_label: Label = $MarginContainer/VBox/GoldRow/GoldLabel
@onready var skills_label: Label = $MarginContainer/VBox/SkillsRow/SkillsLabel
@onready var debug_label: Label = $DebugLabel
@onready var respawn_label: Label = $RespawnLabel
@onready var objective_panel: PanelContainer = $ObjectivePanel
@onready var objective_label: Label = $ObjectivePanel/Padding/VBox/Text

var _player: CharacterBody2D = null
var _equipment_ui: Dictionary = {}
var _last_objective_text: String = ""
var _objective_tween: Tween = null

func _ready() -> void:
	print("[HUD] _ready start")
	GameManager.hp_changed.connect(_on_hp_changed)
	GameManager.exp_changed.connect(_on_exp_changed)
	GameManager.level_up.connect(_on_level_up)
	GameManager.gold_changed.connect(_on_gold_changed)
	GameManager.evolved.connect(_on_evolved)
	GameManager.story_flag_changed.connect(_on_story_flag_changed)
	GameManager.room_changed.connect(_on_map_room_changed)
	EquipmentManager.equipment_changed.connect(_on_equipment_changed)
	SkillManager.skill_unlocked.connect(_on_skill_unlocked)
	KeybindManager.bindings_changed.connect(_refresh_action_labels)

	_setup_equipment_ui()
	for label: Label in $MarginContainer.find_children("*", "Label", true, false):
		label.add_theme_color_override("font_outline_color", Color(0.04, 0.08, 0.13, 0.90))
		label.add_theme_constant_override("outline_size", 3)
	_apply_static_icons()
	_refresh_equipment_ui()
	_refresh_action_labels()
	_refresh_skill_ui(0.0)
	_refresh_skills_display()
	_on_hp_changed(GameManager.player_hp, GameManager.player_max_hp)
	_on_exp_changed(GameManager.player_exp, GameManager.exp_needed_for_next_level())
	_refresh_level_label()
	gold_label.text = str(GameManager.gold)
	_refresh_objective()

	print("[HUD] ready done")
	call_deferred("_find_player")

func _setup_equipment_ui() -> void:
	_equipment_ui = {
		EquipmentManager.Slot.HELMET: {
			"panel": $MarginContainer/VBox/EquipmentRow/HelmetSlot,
			"icon": $MarginContainer/VBox/EquipmentRow/HelmetSlot/Icon,
			"fallback": $MarginContainer/VBox/EquipmentRow/HelmetSlot/Fallback,
			"level": $MarginContainer/VBox/EquipmentRow/HelmetSlot/LevelLabel
		},
		EquipmentManager.Slot.GOGGLES: {
			"panel": $MarginContainer/VBox/EquipmentRow/GogglesSlot,
			"icon": $MarginContainer/VBox/EquipmentRow/GogglesSlot/Icon,
			"fallback": $MarginContainer/VBox/EquipmentRow/GogglesSlot/Fallback,
			"level": $MarginContainer/VBox/EquipmentRow/GogglesSlot/LevelLabel
		},
		EquipmentManager.Slot.SNOWBOARD: {
			"panel": $MarginContainer/VBox/EquipmentRow/SnowboardSlot,
			"icon": $MarginContainer/VBox/EquipmentRow/SnowboardSlot/Icon,
			"fallback": $MarginContainer/VBox/EquipmentRow/SnowboardSlot/Fallback,
			"level": $MarginContainer/VBox/EquipmentRow/SnowboardSlot/LevelLabel
		},
		EquipmentManager.Slot.SUIT: {
			"panel": $MarginContainer/VBox/EquipmentRow/SuitSlot,
			"icon": $MarginContainer/VBox/EquipmentRow/SuitSlot/Icon,
			"fallback": $MarginContainer/VBox/EquipmentRow/SuitSlot/Fallback,
			"level": $MarginContainer/VBox/EquipmentRow/SuitSlot/LevelLabel
		}
	}

func _apply_static_icons() -> void:
	_set_optional_icon(hp_icon, hp_icon_fallback, HP_ICON_PATH, "HP")
	_set_optional_icon(exp_icon, exp_icon_fallback, EXP_ICON_PATH, "XP")
	_set_optional_icon(skill_icon, skill_icon_fallback, SKILL_ICON_PATH, "K")

func _set_optional_icon(target: TextureRect, fallback: Label, path: String, fallback_text: String) -> void:
	fallback.text = fallback_text
	var texture := _load_optional_texture(path)
	target.texture = texture
	fallback.visible = texture == null

func _load_optional_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	var absolute_path := ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(absolute_path):
		return null
	var image := Image.load_from_file(absolute_path)
	if image != null and not image.is_empty():
		return ImageTexture.create_from_image(image)
	return null

func _refresh_equipment_ui() -> void:
	var has_equipment := false
	for slot: int in _equipment_ui.keys():
		var node_set: Dictionary = _equipment_ui[slot]
		var panel: PanelContainer = node_set["panel"]
		var icon: TextureRect = node_set["icon"]
		var fallback: Label = node_set["fallback"]
		var level_label: Label = node_set["level"]
		var level: int = EquipmentManager.equipment_level.get(slot, 0)
		var icon_path := _get_equipment_icon_path(slot, level)
		var meta: Dictionary = EQUIPMENT_ICON_PATHS.get(slot, {})
		var texture := _load_optional_texture(icon_path)
		icon.texture = texture
		fallback.text = meta.get("fallback", "?")
		fallback.visible = texture == null
		level_label.visible = level > 1
		level_label.text = str(level)
		var is_active := level > 0
		panel.visible = is_active
		has_equipment = has_equipment or is_active
		panel.modulate = Color(1.0, 1.0, 1.0, 1.0) if is_active else Color(0.78, 0.84, 0.94, 0.74)
		icon.modulate = Color(1.0, 1.0, 1.0, 1.0) if is_active else Color(0.86, 0.9, 0.98, 0.72)
		fallback.modulate = Color(1.0, 1.0, 1.0, 1.0) if is_active else Color(0.8, 0.86, 0.96, 0.82)
		var item_name: String = meta.get("name", "装备")
		panel.tooltip_text = "%s Lv.%d" % [item_name, level] if is_active else "%s 未获得" % item_name
	$MarginContainer/VBox/EquipmentRow.visible = has_equipment

func _refresh_skill_ui(skill_timer: float) -> void:
	skill_bar.value = clampf(1.0 - skill_timer / SKILL_COOLDOWN, 0.0, 1.0)
	var unlocked := GameManager.has_ice_blade
	$MarginContainer/VBox/SkillRow.visible = unlocked
	skill_slot.modulate = Color(1.0, 1.0, 1.0, 1.0) if unlocked else Color(0.82, 0.88, 0.97, 0.76)
	skill_icon.modulate = Color(1.0, 1.0, 1.0, 1.0) if unlocked else Color(0.9, 0.94, 1.0, 0.8)
	skill_icon_fallback.modulate = Color(1.0, 1.0, 1.0, 1.0) if unlocked else Color(0.82, 0.88, 1.0, 0.82)
	skill_label.modulate = Color(0.5, 0.85, 1.0, 1.0) if unlocked else Color(0.72, 0.8, 0.92, 0.9)
	skill_bar.modulate = Color(1.0, 1.0, 1.0, 1.0) if unlocked else Color(0.74, 0.82, 0.94, 0.72)

func _refresh_action_labels() -> void:
	skill_label.text = "[%s]冰刃" % KeybindManager.get_display_text("skill")

func _refresh_skills_display() -> void:
	var skills: Array[String] = []
	if SkillManager.has_skill(SkillManager.Skill.PARALLEL_SKIING):
		skills.append("平行式")
	if SkillManager.has_skill(SkillManager.Skill.CARVING):
		skills.append("卡宾")
	if SkillManager.has_skill(SkillManager.Skill.BACK_FLIP):
		skills.append("后空翻")
	if SkillManager.has_skill(SkillManager.Skill.ICE_BLADE):
		skills.append("冰刃")
	
	$MarginContainer/VBox/SkillsRow.visible = not skills.is_empty()
	if skills.is_empty():
		skills_label.text = "技能: 无"
	else:
		skills_label.text = "技能: " + " | ".join(skills)

func _on_skill_unlocked(_skill: int) -> void:
	_refresh_skills_display()

func _get_equipment_icon_path(slot: int, level: int) -> String:
	var meta: Dictionary = EQUIPMENT_ICON_PATHS.get(slot, {})
	if slot == EquipmentManager.Slot.GOGGLES and level >= 2:
		return meta.get(2, meta.get(1, ""))
	return meta.get(1, "")

func _process(_delta: float) -> void:
	_update_debug()
	_update_snowflow()

func _find_player() -> void:
	_refresh_objective()
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		_player = players[0]
		debug_label.text = "坐标调试已开启"
		_player.respawn_countdown.connect(_on_respawn_countdown)
		_player.respawned.connect(_on_respawned)
		_update_snowflow()
	else:
		debug_label.text = "坐标调试: 未找到玩家"

func _update_debug() -> void:
	if not is_instance_valid(_player):
		debug_label.text = "坐标调试: 未找到玩家"
		return
	
	var scene: Node = get_tree().current_scene
	var scene_name: String = scene.name if scene != null else "Unknown"
	var pos: Vector2 = _player.global_position
	var msg: String = "场景=%s  玩家=(%d, %d)  vx=%d  floor=%s" % [
		scene_name,
		int(round(pos.x)),
		int(round(pos.y)),
		int(round(_player.velocity.x)),
		str(_player.is_on_floor())
	]
	if scene_name == "GlacierMaze":
		msg += "\n右下存档=(3086,836)  商人=(3040,860)  坡起点=(3080,840)"
		msg += "\n中转台=(3240,550)  上层存档=(3320,140)"
		msg += "\n从右下补给点往右上爬第一段，再沿第二段往左上"
	debug_label.text = msg
	var raw: Variant = _player.get("_skill_timer")
	var st: float = float(raw) if raw != null else 0.0
	_refresh_skill_ui(st)

func _on_hp_changed(current: int, maximum: int) -> void:
	hp_bar.max_value = maximum
	hp_bar.value = current
	hp_label.text = "%d / %d" % [current, maximum]

func _on_exp_changed(current: int, _needed: int) -> void:
	var cap := GameManager._get_level_cap()
	if GameManager.player_level >= cap:
		exp_bar.max_value = 1
		exp_bar.value = 1
		exp_bar.modulate = Color(0.5, 0.5, 0.6, 1.0)
	else:
		var lv := GameManager.player_level
		var prev: int = GameManager.EXP_TABLE[max(lv - 1, 0)]
		var next: int = GameManager.EXP_TABLE[lv]
		exp_bar.max_value = max(next - prev, 1)
		exp_bar.value = current - prev
		exp_bar.modulate = Color(1.0, 1.0, 1.0, 1.0)

func _refresh_level_label() -> void:
	var cap := GameManager._get_level_cap()
	if GameManager.player_level >= cap:
		level_label.text = "Lv.%d" % GameManager.player_level
		level_label.modulate = Color(1.0, 0.8, 0.2, 1.0)
	else:
		level_label.text = "Lv.%d" % GameManager.player_level
		level_label.modulate = Color(1.0, 1.0, 1.0, 1.0)

func _on_level_up(_new_level: int) -> void:
	_refresh_level_label()
	var tween := create_tween()
	tween.tween_property(level_label, "modulate", Color(1, 1, 0), 0.15)
	tween.tween_interval(0.2)
	tween.tween_callback(_refresh_level_label)

func _on_evolved(_evo_count: int) -> void:
	_refresh_level_label()
	_on_exp_changed(GameManager.player_exp, GameManager.exp_needed_for_next_level())
	_refresh_objective()
	var tween := create_tween()
	tween.tween_property(level_label, "modulate", Color(0.4, 0.8, 1.0), 0.2)
	tween.tween_interval(0.3)
	tween.tween_callback(_refresh_level_label)

func _on_respawn_countdown(seconds_left: int) -> void:
	respawn_label.text = "死亡— %d 秒后复活" % seconds_left

func _on_respawned() -> void:
	respawn_label.text = ""

func _on_gold_changed(amount: int) -> void:
	gold_label.text = str(amount)
	var tween := create_tween()
	tween.tween_property(gold_label, "modulate", Color(1.5, 1.3, 0.2, 1.0), 0.1)
	tween.tween_property(gold_label, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.3)

func _on_equipment_changed(_slot: int, _level: int) -> void:
	_refresh_equipment_ui()
	_refresh_objective()

func _on_story_flag_changed(_flag_name: String, _value: bool) -> void:
	_refresh_objective()

func _update_snowflow() -> void:
	if not is_instance_valid(_player) or not _player.has_method("get_snowflow_ratio"):
		snowflow_bar.value = 0.0
		snowflow_label.text = "雪势"
		return
	var ratio: float = float(_player.call("get_snowflow_ratio"))
	var damage_mult: float = float(_player.call("get_snowflow_damage_multiplier"))
	snowflow_bar.value = ratio
	if damage_mult >= 1.30:
		snowflow_label.text = "雪势 ×1.30"
		snowflow_label.modulate = Color(1.0, 0.88, 0.34, 1.0)
		snowflow_bar.modulate = Color(1.0, 0.78, 0.34, 1.0)
	elif damage_mult >= 1.15:
		snowflow_label.text = "雪势 ×1.15"
		snowflow_label.modulate = Color(0.54, 0.94, 1.0, 1.0)
		snowflow_bar.modulate = Color(0.66, 0.94, 1.0, 1.0)
	else:
		snowflow_label.text = "雪势"
		snowflow_label.modulate = Color(0.68, 0.90, 1.0, 0.92)
		snowflow_bar.modulate = Color.WHITE

func _on_map_room_changed(path: String, id: String, _title: String) -> void:
	var map := get_parent()
	if is_instance_valid(map) and map.scene_file_path == path and map.has_node("RescuePassage"):
		$SnowParticles.visible = not id.begins_with("rescue_")
	_refresh_objective()

func _refresh_objective() -> void:
	var next_objective := _get_current_objective()
	objective_panel.visible = not next_objective.is_empty()
	if next_objective.is_empty() or next_objective == _last_objective_text:
		return
	_last_objective_text = next_objective
	objective_label.text = next_objective
	if _objective_tween != null:
		_objective_tween.kill()
	objective_panel.modulate = Color(0.72, 0.96, 1.0, 1.0)
	_objective_tween = create_tween()
	_objective_tween.tween_property(objective_panel, "modulate", Color.WHITE, 0.42)

func _get_current_objective() -> String:
	var scene := get_tree().current_scene
	if scene == null:
		return ""
	if GameManager.current_room_id.begins_with("rescue_") and GameManager.current_room_scene == scene.scene_file_path:
		var room := scene.get_node_or_null("MapRooms/Room_" + GameManager.current_room_id)
		if room != null:
			if GameManager.has_story_flag(room.challenge_flag):
				return "回路已通，可由两端返回主路" if GameManager.current_room_id.ends_with("_hall") else "记录已收好；落回雪道，从铜铃处返回"
			return room.challenge_name
	match String(scene.name):
		"IntroCabin":
			return "出门往冰川营地去；师父的留言在桌上"
		"TestMap":
			if GameManager.current_room_id == "post_cutting":
				if GameManager.has_story_flag("viaduct_last_mailbag") and not GameManager.has_story_flag("viaduct_mail_delivered"):
					return "可在暖窗驿站休息交信，或沿邮沟向东进冰川"
				return "沿暖窗走低道，或搭西侧升降台上运邮桥"
			if GameManager.current_room_id == "mail_viaduct":
				return "取回信号臂旁的邮袋，沿东引桥滑下山" if not GameManager.has_story_flag("viaduct_last_mailbag") else "邮袋已取回；沿东引桥前往冰川"
			if GameManager.current_room_id in ["glacier_pass", "east_post"]:
				return "沿旧邮路向东，进入冰川营地"
			if GameManager.current_room_id in ["training_yard", "training_ridge"]:
				return "沿雪窝向右；金色训练门可以绕过"
			return "越过风铃庇护所，到山口找冰川营地"
		"GlacierMaze":
			if not GameManager.has_story_flag("boss1_defeated"):
				if GameManager.current_room_id == "melt_camp":
					return "去第一锁；点燃坡顶铜炉能化开低道冰刺"
				if GameManager.has_story_flag("glacier_melt_beacon_lit") and GameManager.current_room_id == "three_ice_tongues":
					return "循亮灯穿过低道，在前庭乘缆车上锁室"
				return "选择营地道、疾滑道或旧巡山道，抵达第一锁门"
			return "从第一锁门进入暴风雪高地"
		"BlizzardHighlands":
			match GameManager.current_room_id:
				"lake_inlet": return "向东下到测雪湖；向西返回守卫前庭"
				"gauge_basin": return "沿冻湖去东岸水房，栈桥下可以补给"
				"gauge_station": return "乘索道上北岸，向西滑回前庭" if GameManager.has_story_flag("highland_lake_gauge_raised") else "在暖窗旁收紧索绳，接通北岸回路"
				"gauge_traverse": return "沿栈桥向西，雪舌尽头落回溢洪堤" if GameManager.has_story_flag("highland_survey_fieldbook") else "在北岸找巡山手簿，再顺雪舌向西滑回"
			if not GameManager.has_story_flag("boss2_defeated"):
				return "低谷避寒，高脊借风；到风门找守卫"
			return "从风门进入地下冰窟"
		"IceCave":
			if not GameManager.has_story_flag("boss3_defeated"):
				return "循蓝灯深入山腹，找看守锁链的巨人"
			return "沿解封冰道前往雪山顶峰"
		"SnowyPeak":
			if not GameManager.has_story_flag("final_boss_defeated"):
				return "登上王座，击败雪山之王"
			return "沿新雪道下山"
		"EndingVillage":
			return "和村民交谈，看看风停之后的山脚"
		_:
			return ""
