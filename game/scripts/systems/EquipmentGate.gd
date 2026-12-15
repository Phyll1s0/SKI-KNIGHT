extends Node2D
# EquipmentGate — 装备锁门
# 放在地图区域边界，根据装备条件决定是否通行

@export_enum("HELMET:0", "GOGGLES:1", "SNOWBOARD:2", "SUIT:3") var required_slot: int = 2
@export var required_level: int = 1

# 通行后跳转的场景路径（空=仅解锁碰撞体）
@export var target_scene: String = ""

var _is_open: bool = false

@onready var blocker: StaticBody2D = $Blocker

func _ready() -> void:
	_check_open()
	EquipmentManager.equipment_changed.connect(func(_s, _l): _check_open())

func _check_open() -> void:
	var eq_slot: EquipmentManager.Slot = required_slot as EquipmentManager.Slot
	_is_open = EquipmentManager.has_equipment(eq_slot, required_level)
	blocker.get_node("CollisionShape2D").disabled = _is_open
	# 视觉：开门变透明
	blocker.modulate.a = 0.0 if _is_open else 1.0

func _on_trigger_area_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if _is_open and not target_scene.is_empty():
		get_tree().change_scene_to_file(target_scene)
