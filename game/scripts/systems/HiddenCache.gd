extends "res://scripts/systems/InteractionTarget.gd"

const _INTERACTION_VISUALS := preload("res://scripts/systems/InteractionVisualHelper.gd")
const _TRAIL_CACHE_IDS: Array[String] = [
	"hidden_cache_training_peak",
	"hidden_cache_glacier_lock",
	"hidden_cache_watchtower",
	"hidden_cache_upper_cave",
	"hidden_cache_summit_shelf",
]
const _TRAIL_COMPLETE_FLAG := "hidden_cache_trail_complete"
const _BLONDE_SKIN_UNLOCK_FLAG := "heroine_blonde_skin_unlocked"
const _TRAIL_COMPLETE_GOLD := 180

@export var cache_id: String = ""
@export var gold_reward: int = 45
@export var cache_title: String = "隐蔽补给箱"
@export_multiline var cache_description: String = "你找到了一处被雪埋住的补给。"
@export var cache_mark_name: String = ""
@export var contributes_to_trail: bool = true
@export var prompt_action_text: String = "打开补给"
@export var interaction_radius: float = 130.0

@onready var visual_root: Node2D = $VisualRoot
@onready var lid: Polygon2D = $VisualRoot/Lid
@onready var glow: Polygon2D = $VisualRoot/Glow
@onready var seal_shard: Polygon2D = $VisualRoot/SealShard

var _player_nearby: bool = false
var _opened: bool = false
var _beacon_time: float = 0.0
var _resolved_cache_id: String = ""

func _ready() -> void:
	add_to_group("hidden_cache")
	if GameManager.has_story_flag(_TRAIL_COMPLETE_FLAG):
		GameManager.set_story_flag(_BLONDE_SKIN_UNLOCK_FLAG, true)
	set_collision_mask_value(1, false)
	set_collision_mask_value(2, true)
	_resolved_cache_id = _resolve_cache_id()
	_opened = GameManager.has_story_flag(_resolved_cache_id)
	prompt_label.size = Vector2(180.0, 30.0)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_INTERACTION_VISUALS.expand_collision_shape(self, interaction_radius, Vector2(180.0, 120.0))
	if not _opened:
		_INTERACTION_VISUALS.ensure_beacon(self, "CacheBeacon", Color(1.0, 0.86, 0.36, 0.82), 28.0, -46.0, 14)
	if not KeybindManager.prompt_changed.is_connected(_refresh_prompt):
		KeybindManager.prompt_changed.connect(_refresh_prompt)
	_refresh_prompt()
	_apply_open_visuals()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_refresh_player_presence.call_deferred()

func _process(delta: float) -> void:
	if _opened:
		return
	_beacon_time += delta
	_INTERACTION_VISUALS.animate_beacon(self, "CacheBeacon", _beacon_time)
	_refresh_player_presence()

func can_focus() -> bool:
	return _player_nearby and not _opened

func use_focused() -> void:
	var rider := _get_player()
	if not _opened and is_instance_valid(rider) and rider.has_method("reach_for_keepsake"):
		rider.reach_for_keepsake(global_position)
	_open_cache()

func _open_cache() -> void:
	if _opened:
		return
	_opened = true
	GameManager.set_story_flag(_resolved_cache_id, true)
	GameManager.add_gold(max(gold_reward, 1))
	_apply_open_visuals()
	var part := EquipmentManager.part_for_cache(_resolved_cache_id)
	var reward := cache_title if part.is_empty() else "%s ×1  ·  休息点改良" % part
	NotificationManager.show_item_acquired(reward, _make_reward_description())
	_check_trail_completion()
	if not part.is_empty():
		SaveSystem.save()

func _apply_open_visuals() -> void:
	if glow != null:
		glow.visible = not _opened
	if seal_shard != null:
		seal_shard.visible = not _opened and contributes_to_trail
	if lid != null:
		lid.position.y = -12.0 if _opened else 0.0
		lid.rotation_degrees = -12.0 if _opened else 0.0
	if visual_root != null:
		visual_root.modulate = Color(0.66, 0.72, 0.82, 0.78) if _opened else Color.WHITE

func _refresh_prompt() -> void:
	prompt_label.text = "[%s] %s" % [
		KeybindManager.get_prompt_text("interact"),
		prompt_action_text,
	]

func _resolve_cache_id() -> String:
	var cleaned_id := cache_id.strip_edges()
	if not cleaned_id.is_empty():
		return cleaned_id
	var scene_name := "unknown_scene"
	if get_tree().current_scene != null and not get_tree().current_scene.scene_file_path.is_empty():
		scene_name = get_tree().current_scene.scene_file_path.get_file().get_basename()
	return "hidden_cache_%s_%s" % [scene_name, name]

func _make_reward_description() -> String:
	var description := cache_description
	if contributes_to_trail and not cache_mark_name.strip_edges().is_empty():
		description += "\n路标碎片：%s" % cache_mark_name
	description += "\n+%d G" % max(gold_reward, 1)
	return description

func _check_trail_completion() -> void:
	if not contributes_to_trail:
		return
	if GameManager.has_story_flag(_TRAIL_COMPLETE_FLAG):
		return
	for trail_cache_id in _TRAIL_CACHE_IDS:
		if not GameManager.has_story_flag(trail_cache_id):
			return
	GameManager.set_story_flag(_TRAIL_COMPLETE_FLAG, true)
	GameManager.set_story_flag(_BLONDE_SKIN_UNLOCK_FLAG, true)
	GameManager.add_gold(_TRAIL_COMPLETE_GOLD)
	NotificationManager.show_item_acquired(
		"开路人徽记与晨曦发色",
		"五处旧补给里的路标碎片拼成了一枚徽记。\n淡金发外观已解锁，可在休息节点切换。\n隐藏支线完成，+%d G" % _TRAIL_COMPLETE_GOLD
	)

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_set_player_nearby(true)

func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_refresh_player_presence.call_deferred()

func _refresh_player_presence() -> void:
	if not is_inside_tree():
		return
	if _opened:
		_set_player_nearby(false)
		return
	var player := _get_player()
	if player == null:
		_set_player_nearby(false)
		return
	_set_player_nearby(global_position.distance_to(player.global_position) <= interaction_radius)

func _get_player() -> Node2D:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return null
	return players[0] as Node2D

func _set_player_nearby(is_nearby: bool) -> void:
	_player_nearby = is_nearby
