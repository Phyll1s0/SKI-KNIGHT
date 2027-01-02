extends "res://scripts/systems/InteractionTarget.gd"

signal collected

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
const EDGE_AT := 3
const EDGE_BONUS := 0.15
const HAIR := "晨曦发色"

static func edge_effect() -> String:
	return "刹车蓄势 +%.2f 秒" % EDGE_BONUS

static func trail_label(count: int) -> String:
	return "路标 %d/%d" % [count, _TRAIL_CACHE_IDS.size()]

static func trail_count() -> int:
	var found := 0
	for id in _TRAIL_CACHE_IDS:
		if GameManager.has_story_flag(id): found += 1
	return found

@export var cache_id: String = ""
@export var gold_reward: int = 45
@export var cache_title: String = "旧补给"
@export_multiline var cache_description: String = ""
@export var contributes_to_trail: bool = true
@export var prompt_action_text: String = "打开"
@export var interaction_radius: float = 130.0

const Relics := preload("res://scripts/systems/TrailRelics.gd")
const Finds := preload("res://scripts/systems/TrailFinds.gd")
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
	if Finds.ITEMS.has(_resolved_cache_id):
		var entry: Array = Finds.ITEMS[_resolved_cache_id]
		cache_title = entry[1]
		cache_description = entry[2]
	elif _resolved_cache_id == "cirque_pilot_log":
		cache_description = Relics.PILOT_LOG
	if Relics.SEALS.has(_resolved_cache_id):
		GameManager.story_flag_changed.connect(_catch_released)
	_opened = GameManager.has_story_flag(_resolved_cache_id)
	if _keepsake() != Hardware.Part.CACHE and prompt_action_text == "打开":
		prompt_action_text = "拾取"
	prompt_label.size = Vector2(180.0, 30.0)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_INTERACTION_VISUALS.expand_collision_shape(self, interaction_radius, Vector2(180.0, 120.0))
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
	var rider := SceneManager.current_rider()
	if not _opened and is_instance_valid(rider) and rider.has_method("reach_for_keepsake"):
		rider.reach_for_keepsake(global_position)
	_open_cache()

func _catch_released(key: String, _value: bool) -> void:
	if key == Relics.SEALS[_resolved_cache_id][0]:
		_refresh_prompt()

func _sealed() -> bool:
	return Relics.SEALS.has(_resolved_cache_id) and not GameManager.has_story_flag(Relics.SEALS[_resolved_cache_id][0])

func _open_cache(by_hand := false) -> void:
	if _opened:
		return
	if _sealed() and not by_hand:
		var skier := SceneManager.current_rider()
		preload("res://scripts/systems/WorkingClasp.gd").start(self, skier, interaction_radius, _open_cache.bind(true))
		return
	_opened = true
	approach_name = ""
	GameManager.set_story_flag(_resolved_cache_id, true)
	if gold_reward > 0: GameManager.add_gold(gold_reward)
	if _resolved_cache_id == "cirque_pilot_log":
		StoryLogManager.record_entry(_resolved_cache_id,cache_title,cache_description,"探空台","尾签",false)
	if _resolved_cache_id in ["highland_wind_trace", "foundry_return_chime"] \
			and GameManager.has_story_flag("highland_wind_trace") and GameManager.has_story_flag("foundry_return_chime"):
		const Chronicle := preload("res://scripts/systems/BellChronicle.gd")
		StoryLogManager.record_entry("under_lake_signal", "一长两短",
			Chronicle.LAKE_OPENING + "\n把断尺贴在耳边，轻轻敲一下——\n\n隔着厚厚的雪山，那边干脆地回了两声。", "折风岬 · 回声穹桥", "回音", false)
	_apply_open_visuals()
	var part := EquipmentManager.part_for_cache(_resolved_cache_id)
	var reward := cache_title if part.is_empty() else part
	var effect := ""
	if contributes_to_trail and _resolved_cache_id in _TRAIL_CACHE_IDS:
		var scene := get_tree().current_scene
		var hud := scene.get_node_or_null("HUD") if scene else null
		if hud:
			var page: String = Finds.ITEMS[_resolved_cache_id][2]
			hud.show_echo(page.get_slice("\n\n", 1).replace("\n", ""), "师父")
		var count := trail_count()
		reward = trail_label(count) if part.is_empty() else "%s  ·  %s" % [part, trail_label(count)]
		if count == EDGE_AT:
			effect = edge_effect()
		elif count == _TRAIL_CACHE_IDS.size() and not GameManager.has_story_flag(_TRAIL_COMPLETE_FLAG):
			GameManager.set_story_flag(_TRAIL_COMPLETE_FLAG)
			GameManager.set_story_flag(_BLONDE_SKIN_UNLOCK_FLAG)
			GameManager.add_gold(_TRAIL_COMPLETE_GOLD)
			effect = HAIR
	collected.emit()
	SaveSystem.save()
	if _resolved_cache_id == "cirque_cloud_spurs":
		NotificationManager.record_entry(reward, cache_description)
		preload("res://scripts/ui/GearReveal.gd").play(self, EquipmentManager.Slot.SNOWBOARD, reward, "上坡 +24%")
	else:
		NotificationManager.show_cache_acquired(_resolved_cache_id, reward, cache_description, effect)

func _keepsake() -> Hardware.Part:
	if _resolved_cache_id == "cirque_pilot_log":
		return Hardware.Part.MAIL
	if Finds.ITEMS.has(_resolved_cache_id) and not Relics.GOODS.has(_resolved_cache_id):
		return Finds.ITEMS[_resolved_cache_id][0]
	return Hardware.Part.CACHE

func _apply_open_visuals(animate := true) -> void:
	var piece := _keepsake()
	if Relics.GOODS.has(_resolved_cache_id):
		var token := Relics.icon(Relics.GOODS[_resolved_cache_id][0])
		visual_root.texture = token.atlas
		visual_root.region_rect = token.region
		if not animate or not _opened:
			visual_root.scale = Vector2.ONE * 57.0 / token.get_height()
			visual_root.offset = Vector2.UP * token.get_height() * 0.5
		visual_root.visible = not _opened or animate
		if _opened and animate and (_resolved_cache_id in Relics.GAUGES or _resolved_cache_id == Relics.PIN_FLAG):
			var rider := SceneManager.current_rider()
			if is_instance_valid(rider):
				var transfer := preload("res://scripts/effects/InHand.gd").new()
				add_child(transfer)
				transfer.collect(rider, visual_root, Color("#ffd78e"))
			visual_root.hide()
			return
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
	prompt_label.text = "察看" if _sealed() else prompt_action_text
	if _resolved_cache_id == "cirque_cloud_spurs":
		approach_name = "" if _opened else "风塔木箱"
		prompt_label.text = "开风塔木箱"
	elif Relics.SEALS.has(_resolved_cache_id) or _resolved_cache_id == Relics.PIN_FLAG or _resolved_cache_id in Relics.FABRIC:
		approach_name = "" if _opened else cache_title
		prompt_label.text = ("按住取出" if _sealed() else "拾取") + cache_title

func _resolve_cache_id() -> String:
	var cleaned_id := cache_id.strip_edges()
	if not cleaned_id.is_empty():
		return cleaned_id
	var scene_name := "unknown_scene"
	if get_tree().current_scene != null and not get_tree().current_scene.scene_file_path.is_empty():
		scene_name = get_tree().current_scene.scene_file_path.get_file().get_basename()
	return "hidden_cache_%s_%s" % [scene_name, name]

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
	var player := SceneManager.current_rider()
	if player == null:
		_set_player_nearby(false)
		return
	_set_player_nearby(within_reach(player, interaction_radius))

func _set_player_nearby(is_nearby: bool) -> void:
	_player_nearby = is_nearby
