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

static func trail_count() -> int:
	var found := 0
	for id in _TRAIL_CACHE_IDS:
		if GameManager.has_story_flag(id): found += 1
	return found

@export var cache_id: String = ""
@export var gold_reward: int = 45
@export var cache_title: String = "隐蔽补给箱"
@export_multiline var cache_description: String = "你找到了一处被雪埋住的补给。"
@export var cache_mark_name: String = ""
@export var contributes_to_trail: bool = true
@export var prompt_action_text: String = "打开补给"
@export var interaction_radius: float = 130.0

const Relics := preload("res://scripts/systems/TrailRelics.gd")
const Hardware := preload("res://scripts/systems/TrailHardware.gd")
@onready var visual_root: Hardware = $VisualRoot

var _player_nearby: bool = false
var _opened: bool = false
var _resolved_cache_id: String = ""

func _ready() -> void:
	add_to_group("hidden_cache")
	if GameManager.has_story_flag(_TRAIL_COMPLETE_FLAG):
		GameManager.set_story_flag(_BLONDE_SKIN_UNLOCK_FLAG, true)
	set_collision_mask_value(1, false)
	set_collision_mask_value(2, true)
	_resolved_cache_id = _resolve_cache_id()
	if Relics.SEALS.has(_resolved_cache_id):
		GameManager.story_flag_changed.connect(_catch_released)
	_opened = GameManager.has_story_flag(_resolved_cache_id)
	if _keepsake() != Hardware.Part.CACHE and prompt_action_text == "打开补给":
		prompt_action_text = "拾取"
	prompt_label.size = Vector2(180.0, 30.0)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_INTERACTION_VISUALS.expand_collision_shape(self, interaction_radius, Vector2(180.0, 120.0))
	if not KeybindManager.prompt_changed.is_connected(_refresh_prompt):
		KeybindManager.prompt_changed.connect(_refresh_prompt)
	_refresh_prompt()
	_apply_open_visuals(false)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_refresh_player_presence.call_deferred()

func _process(_delta: float) -> void:
	if _opened:
		return
	_refresh_player_presence()

func approach_radius() -> float:
	return 0.0 if _opened else interaction_radius

func can_focus() -> bool:
	return _player_nearby and not _opened

func allows_airborne_reach() -> bool:
	# The post road's mailbag can be snatched mid-jump. Grounded chests
	# shouldn't steal focus when the rider passes under the floor.
	return _resolved_cache_id == "viaduct_last_mailbag"

func use_focused() -> void:
	var rider := _get_player()
	if not _opened and is_instance_valid(rider) and rider.has_method("reach_for_keepsake"):
		rider.reach_for_keepsake(global_position)
	_open_cache()

func _catch_released(key: String, _value: bool) -> void:
	if key == Relics.SEALS[_resolved_cache_id][0]:
		_refresh_prompt()

func _sealed() -> bool:
	return Relics.SEALS.has(_resolved_cache_id) and not GameManager.has_story_flag(Relics.SEALS[_resolved_cache_id][0])

func _open_cache() -> void:
	if _opened:
		return
	if _sealed():
		var seal: Array = Relics.SEALS[_resolved_cache_id]
		NotificationManager.show_item_acquired(seal[2],seal[3])
		return
	_opened = true
	GameManager.set_story_flag(_resolved_cache_id, true)
	if gold_reward > 0: GameManager.add_gold(gold_reward)
	if _resolved_cache_id == "cirque_pilot_log":
		StoryLogManager.record_entry(_resolved_cache_id,cache_title,cache_description,"探空台","尾签",false)
	if _resolved_cache_id in ["highland_wind_trace", "foundry_return_chime"] \
			and GameManager.has_story_flag("highland_wind_trace") and GameManager.has_story_flag("foundry_return_chime"):
		StoryLogManager.record_entry("under_lake_signal", "一长两短",
			"湖上丢了一把尺，冰下丢了一支音叉。\n把断尺抵在耳边，敲一下。\n\n隔着一座山，师父回了两声。", "折风岬 · 回声穹桥", "回音", false)
	_apply_open_visuals()
	var part := EquipmentManager.part_for_cache(_resolved_cache_id)
	var reward := cache_title if part.is_empty() else "%s ×1  ·  休息点改良" % part
	NotificationManager.show_item_acquired(reward, _make_reward_description())
	_check_trail_completion()
	SaveSystem.save()

func _keepsake() -> Hardware.Part:
	match _resolved_cache_id:
		"viaduct_last_mailbag", "cirque_pilot_log", "highland_survey_fieldbook", "hidden_cache_glacier_archive":
			return Hardware.Part.MAIL
		"cirque_matches", "hidden_cache_training_peak", "hidden_cache_watchtower", "glacier_high_route_patrol_cache", "well_lune_part":
			return Hardware.Part.PACK
		"hidden_cache_glacier_lock", "hidden_cache_summit_shelf", "hidden_cache_entry_observatory":
			return Hardware.Part.CAIRN
		GameManager.GUIDE_COMPASS: return Hardware.Part.GUIDE_DIAL
		GameManager.HOME_COMPASS: return Hardware.Part.HOME_DIAL
		"cirque_blue_core", "well_prism_part":
			return Hardware.Part.CRYSTAL
		"back_mountain_mail": return Hardware.Part.POSTMARK
		"back_mountain_thaw", "highland_wind_trace": return Hardware.Part.GAUGE
		"back_mountain_sail", "well_vane_part": return Hardware.Part.SHUTTLE
		"back_mountain_echo", "foundry_return_chime": return Hardware.Part.FORKS
		"back_mountain_crown": return Hardware.Part.ASTROLABE
		Hardware.SUN_BEARING: return Hardware.Part.SUN_PLATE
		Hardware.MOON_BEARING: return Hardware.Part.MOON_PLATE
	return Hardware.Part.CACHE

func _apply_open_visuals(animate := true) -> void:
	var piece := _keepsake()
	if Relics.GOODS.has(_resolved_cache_id):
		var token := Relics.icon(Relics.GOODS[_resolved_cache_id][0])
		visual_root.texture = token.atlas
		visual_root.region_rect = token.region
		visual_root.scale = Vector2.ONE * 57.0 / token.get_height()
		visual_root.offset = Vector2.UP * token.get_height() * 0.5
		visual_root.visible = not _opened or animate
		if _opened and animate:
			var lift := create_tween().set_parallel()
			lift.tween_property(visual_root, "position:y", -32.0, 0.28).as_relative()
			lift.tween_property(visual_root, "modulate:a", 0.0, 0.32)
		return
	if piece != Hardware.Part.CACHE:
		visual_root.display(piece)
		if piece in [Hardware.Part.GUIDE_DIAL, Hardware.Part.HOME_DIAL]:
			visual_root.set_physics_process(false)
			visual_root.position.y = -14.0
		if piece in [Hardware.Part.SUN_PLATE,Hardware.Part.MOON_PLATE] and _opened:
			# The matching gate takes over the plate in flight.
			visual_root.hide()
		elif _opened and animate:
			var lift := create_tween().set_parallel()
			lift.tween_property(visual_root, "position:y", -18.0, 0.24).as_relative()
			lift.tween_property(visual_root, "modulate:a", 0.0, 0.24)
		else:
			visual_root.visible = not _opened
		return
	visual_root.display(Hardware.Part.EMPTY_CACHE if _opened else Hardware.Part.CACHE)
	visual_root.self_modulate = Color("#8d9ba8") if _opened else Color.WHITE

func _refresh_prompt() -> void:
	prompt_label.text = "[%s] %s" % [
		KeybindManager.get_prompt_text("interact"),
		Relics.SEALS[_resolved_cache_id][1] if _sealed() else prompt_action_text,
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
	if contributes_to_trail and _resolved_cache_id in _TRAIL_CACHE_IDS:
		description += "\n路标碎片 %d/5  %s" % [trail_count(),cache_mark_name]
		if trail_count() == 3:
			description += "  ·  刹车蓄势 +0.15 秒"
	if gold_reward > 0: description += "\n+%d G" % gold_reward
	return description

func _check_trail_completion() -> void:
	if not contributes_to_trail:
		return
	if GameManager.has_story_flag(_TRAIL_COMPLETE_FLAG):
		return
	if trail_count() < _TRAIL_CACHE_IDS.size(): return
	GameManager.set_story_flag(_TRAIL_COMPLETE_FLAG, true)
	GameManager.set_story_flag(_BLONDE_SKIN_UNLOCK_FLAG, true)
	GameManager.add_gold(_TRAIL_COMPLETE_GOLD)
	NotificationManager.show_item_acquired(
		"开路人徽记与晨曦发色",
		"五处旧补给里的路标碎片拼成了一枚徽记。\n淡金发外观已解锁，可在休息节点切换。\n隐藏支线完成，+%d G" % _TRAIL_COMPLETE_GOLD
	)

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_refresh_player_presence()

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
	_set_player_nearby(within_reach(player, interaction_radius))

func _get_player() -> Node2D:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return null
	return players[0] as Node2D

func _set_player_nearby(is_nearby: bool) -> void:
	_player_nearby = is_nearby
