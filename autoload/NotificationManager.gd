extends Node
# NotificationManager — Autoload
# 管理全局物品获得通知显示

const HELMET_EFFECT := "碰撞与坠落减伤 30% · 击退减半 · 高速冲撞 ×1.5"
const LENS_EFFECT := "攻击距离 +20% · 伤害 +30% · 照明与斜向冰刃"

const _NOTIFICATION_SCENE := preload("res://scenes/ui/ItemNotification.tscn")

var _notification_instance: CanvasLayer = null
@onready var journal := preload("res://scripts/ui/JournalImprint.gd").new()
var last_entry := ""
var _queue: Array[Dictionary] = []

func _ready() -> void:
	_notification_instance = _NOTIFICATION_SCENE.instantiate()
	add_child(_notification_instance)
	add_child(journal)
	get_tree().scene_changed.connect(_clear_menu_entry)

func _clear_menu_entry() -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path == "res://scenes/ui/MainMenu.tscn":
		last_entry = ""
		_queue.clear()
		_notification_instance.dismiss()
		journal.clear()

func is_busy() -> bool:
	return _notification_instance != null and _notification_instance.is_showing()

# In-map crossings and the fall animation start before a scene transition.
# Keep the margin's reading time until the rider is back on the trail.
func trail_covered() -> bool:
	var rider := SceneManager.current_rider()
	return GameManager.death_retry_pending or (rider != null and rider.has_method("is_traversing_depth") and rider.is_traversing_depth())

func record_entry(item_name: String, description: String) -> void:
	last_entry = item_name if description.is_empty() else "%s：%s" % [item_name, description.strip_edges()]

func show_oath(id: String, description: String, effect := "") -> void:
	const Folio := preload("res://scripts/ui/FieldFolio.gd")
	show_item_acquired(SnowOathManager.OATHS[id].name, description, effect, Folio.pin(id))

func show_cache_acquired(id: String, reward: String, description := "", effect := "") -> void:
	const Pack := preload("res://scripts/systems/TrailPack.gd")
	const Spread := preload("res://scripts/ui/KeepsakeSpread.gd")
	# A refit part has the same sketch in the pack, regardless of its source.
	for slot: EquipmentManager.Slot in EquipmentManager.REFITS:
		if id in EquipmentManager.REFITS[slot].sources:
			id = Pack.PART_ART[slot]
			break
	show_item_acquired(reward, description, effect, Spread.study_icon(id))

func show_item_acquired(item_name: String, description: String, effect := "", illustration: Texture2D = null) -> void:
	record_entry(item_name, description)
	if _notification_instance == null:
		return
	if is_busy():
		_queue.append({"name": item_name, "effect": effect, "icon": illustration})
		return
	_show_now(item_name, effect, illustration)

func _show_now(item_name: String, effect: String, illustration: Texture2D) -> void:
	if _notification_instance != null and _notification_instance.has_method("show_notification"):
		_notification_instance.show_notification(item_name, effect, _on_notification_done, illustration)

func _on_notification_done() -> void:
	if _queue.is_empty():
		return
	var next: Dictionary = _queue.pop_front()
	_show_now(next.name, next.effect, next.icon)

const PATTERN := "旧雪服纸样"
const LENS := "明光镜片"

func get_equipment_description(slot: int, level: int) -> Dictionary:
	match slot:
		EquipmentManager.Slot.HELMET:
			return {"name": "巡山雪盔", "desc": HELMET_EFFECT}
		EquipmentManager.Slot.GOGGLES:
			if level >= 2:
				return {"name": "照夜雪镜", "desc": LENS_EFFECT}
			return {"name": EquipmentManager.FIRST_GOGGLES, "desc": "攻击距离与伤害 +10%"}
		EquipmentManager.Slot.SNOWBOARD:
			return {"name": "乘风双板", "desc": "极速 +150"}
		EquipmentManager.Slot.SUIT:
			return {"name": "星纹雪服", "desc": "抵御严寒"}
	return {"name": "雪具", "desc": ""}


func get_skill_description(skill_id: int) -> Dictionary:
	match skill_id:
		SkillManager.Skill.ICE_BLADE:
			return {"name": "冰刃", "desc": "远程霜刃"}
		SkillManager.Skill.PARALLEL_SKIING:
			return {"name": "平行式", "desc": "极速 +120 · 冰面缓刹"}
		SkillManager.Skill.BACK_FLIP:
			return {"name": "后空翻", "desc": "二段跳"}
		SkillManager.Skill.CARVING:
			return {"name": "卡宾", "desc": "冰雪急停 · 借势疾冲"}
	return {"name": "招式", "desc": ""}
