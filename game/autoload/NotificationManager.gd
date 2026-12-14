extends Node
# NotificationManager — Autoload
# 管理全局物品获得通知显示

const _NOTIFICATION_SCENE := preload("res://scenes/ui/ItemNotification.tscn")

var _notification_instance: CanvasLayer = null
var last_entry := ""
var _queue: Array = []  # 排队中的通知 [{name, desc}, ...]

func _ready() -> void:
	_notification_instance = _NOTIFICATION_SCENE.instantiate()
	add_child(_notification_instance)
	get_tree().scene_changed.connect(_clear_menu_entry)

func _clear_menu_entry() -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path == "res://scenes/ui/MainMenu.tscn":
		last_entry = ""
		_queue.clear()

func is_busy() -> bool:
	return _notification_instance != null and _notification_instance.is_showing()

func record_entry(item_name: String, description: String) -> void:
	last_entry = item_name if description.is_empty() else "%s：%s" % [item_name, description.strip_edges()]

func show_item_acquired(item_name: String, description: String) -> void:
	record_entry(item_name, description)
	if _notification_instance == null:
		return
	if is_busy():
		_queue.append({"name": item_name, "desc": description})
		return
	_show_now(item_name, description)

func _show_now(item_name: String, description: String) -> void:
	if _notification_instance != null and _notification_instance.has_method("show_notification"):
		_notification_instance.show_notification(item_name, description, _on_notification_done)

func _on_notification_done() -> void:
	if _queue.is_empty():
		return
	var next: Dictionary = _queue.pop_front()
	_show_now(String(next["name"]), String(next["desc"]))

# 装备获得提示文本
func get_equipment_description(slot: int, level: int) -> Dictionary:
	match slot:
		0:  # HELMET
			match level:
				1: return {"name": "头盔 Lv1", "desc": "减少30%冲撞伤害和坠落伤害\n减少50%击退效果"}
				2: return {"name": "头盔 Lv2", "desc": "减少50%冲撞伤害和坠落伤害\n完全免疫击退"}
		1:  # GOGGLES
			match level:
				1: return {"name": "雪镜 Lv1", "desc": "增加10%攻击距离和伤害"}
				2: return {"name": "雪镜 Lv2", "desc": "增加20%攻击距离和伤害\n提供照明效果"}
		2:  # SNOWBOARD
			match level:
				1: return {"name": "雪板 Lv1", "desc": "提高滑行极速，适合疾滑支路"}
				2: return {"name": "雪板 Lv2", "desc": "解锁高级区域通行"}
		3:  # SUIT
			match level:
				1: return {"name": "雪服 Lv1", "desc": "防寒保护，抵御寒冷伤害"}
	return {"name": "装备", "desc": "获得新装备"}

# 技能获得提示文本
func get_skill_description(skill_id: int) -> Dictionary:
	match skill_id:
		0:  # ICE_BLADE
			return {"name": "冰刃投掷", "desc": "按 K 投掷冰刃进行远程攻击"}
		1:  # PARALLEL_SKIING
			return {"name": "平行式滑雪", "desc": "按 S 可以在雪面上快速刹车\n增加最快滑雪速度和陡坡通过能力"}
		2:  # BACK_FLIP
			return {"name": "后空翻", "desc": "空中可以使用二段跳跃"}
		3:  # CARVING
			return {"name": "卡宾技术", "desc": "在任何表面都可以刹车（按 S）\n提升转向灵活性，适应复杂路线"}
	return {"name": "新技能", "desc": "获得新技能"}
