extends Area2D
# 装备拾取物：放在地图中，玩家进入触发区域自动获得装备

const Contact := preload("res://scripts/systems/SnowContact.gd")
const REACH_SQUARED := 40.0 * 40.0

@export_enum("HELMET:0", "GOGGLES:1", "SNOWBOARD:2", "SUIT:3") var slot: int = 0
@export var level: int = 1
@export var label_text: String = "装备"
@export var runtime_drop: bool = false
@export var drop_id: String = ""
@export var pickup_delay: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D

var _needs_grounding := false
var _can_pickup: bool = true
var _collected: bool = false
var _require_player_reenter: bool = false

func _ready() -> void:
	add_to_group("equipment_pickup")
	set_collision_mask_value(1, false)
	set_collision_mask_value(2, true)
	var eq_slot: int = slot
	if not runtime_drop and SaveSystem.has_save() and EquipmentManager.has_unlocked(eq_slot, level):
		queue_free()
		return
	if label_text == "装备":
		label_text = EquipmentManager.get_label_text(eq_slot, level)
	# Death drops wait for the skier to leave. Restored drops can be reclaimed immediately.
	if runtime_drop and pickup_delay > 0.0:
		_require_player_reenter = _within_reach(SceneManager.current_rider())
	_sync_visuals()
	_needs_grounding = not runtime_drop
	if pickup_delay > 0.0:
		_set_pickup_enabled(false)
		get_tree().create_timer(pickup_delay).timeout.connect(_set_pickup_enabled.bind(true))
	else:
		_set_pickup_enabled(true)

func _physics_process(_delta: float) -> void:
	if is_queued_for_deletion(): return
	if _needs_grounding:
		_needs_grounding = false
		# Atlas cells have different amounts of clear space beneath the gear.
		sprite.offset.y = sprite.texture.get_height() * 0.5 - [581,443,604,596][slot]
		Contact.seat(sprite, 42, true)
	if _collected or not _can_pickup:
		return
	var player := SceneManager.current_rider()
	if player == null:
		return
	if not _within_reach(player):
		_require_player_reenter = false
	elif not _require_player_reenter:
		_try_collect(player)

func _sync_visuals() -> void:
	var eq_slot: int = slot
	sprite.texture = EquipmentManager.gear_icon(eq_slot)
	sprite.scale = Vector2.ONE * (48.0 / sprite.texture.get_width())
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _on_body_entered(body: Node) -> void:
	_try_collect(body)

func _set_pickup_enabled(enabled: bool) -> void:
	_can_pickup = enabled
	set_deferred("monitoring", enabled)
	set_deferred("monitorable", enabled)

func _within_reach(player: Node2D) -> bool:
	return player != null and global_position.distance_squared_to(player.global_position) <= REACH_SQUARED

func _try_collect(body: Node) -> void:
	if _collected or not _can_pickup:
		return

	if runtime_drop and (GameManager.death_retry_pending or SceneManager.is_transitioning()):
		return

	if runtime_drop and _require_player_reenter:
		return

	if not body.is_in_group("player"):
		return

	if body.get("_is_dead") == true:
		return

	_collected = true
	var eq_slot: int = slot
	var cur_level: int = int(EquipmentManager.equipment_level.get(eq_slot, 0))
	var unlocked_level: int = int(EquipmentManager.unlocked_level.get(eq_slot, 0))

	# 只有装备等级高于当前已装备等级时才装备
	if level > cur_level:
		EquipmentManager.equip(eq_slot, level)

		# 只有首次获得（等级高于曾经解锁的等级）时才显示通知
		if level > unlocked_level:
			var notif: Dictionary = NotificationManager.get_equipment_description(eq_slot, level)
			NotificationManager.show_item_acquired(notif["name"], notif["desc"], "", EquipmentManager.gear_icon(eq_slot))

	if runtime_drop and not drop_id.is_empty():
		GameManager.remove_pending_equipment_drop(drop_id)
	SaveSystem.save()
	queue_free()
