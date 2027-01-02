extends "res://scripts/systems/InteractionTarget.gd"
class_name WorldInteraction

signal completed(interaction_id: String)

# These landmarks change the route while the skis are moving. Keep the
# action visible at speed until it has actually been used.
const WAYMARKS := {
	"entry_route_marker_repaired": "路标",
	"glacier_melt_beacon_lit": "融冰烽火",
	"highland_wind_vane_calibrated": "风向标",
	"haul_brake_released": "绞盘",
	"glacier_weighbridge_lowered": "秤桥手闸",
}
const Wick := preload("res://scripts/effects/BlueWick.gd")
const Hardware := preload("res://scripts/systems/TrailHardware.gd")
const _INTERACTION_VISUALS := preload("res://scripts/systems/InteractionVisualHelper.gd")

@export var interaction_id: String = ""
@export var display_name: String = "旧机关"
@export var prompt_action_text: String = "拨动"
@export_multiline var completion_text: String = "旧机关重新转了起来。"
@export_enum("ROUTE_MARKER:0", "BEACON:1", "WIND_VANE:2", "BLUE_LANTERN:3", "CABLE_WINCH:4") var visual_style: int = 0
@export var gold_reward: int = 0
@export_range(0.0, 1.0, 0.01) var heal_ratio: float = 0.0
@export_range(80.0, 180.0, 5.0) var interaction_radius: float = 125.0


var _resolved_id := ""
var _is_complete := false
var _player_nearby: CharacterBody2D = null
var _visual_root: Node2D = null
var _flame: Hardware
var _wick: Wick


func _ready() -> void:
	add_to_group("world_interaction")
	collision_layer = 0
	collision_mask = 2
	_resolved_id = _resolve_id()
	_is_complete = GameManager.has_story_flag(_resolved_id)
	GameManager.story_flag_changed.connect(_sync_station)
	_INTERACTION_VISUALS.expand_collision_shape(self, interaction_radius, Vector2(170.0, 120.0))
	_build_visual()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	prompt_label.text = prompt_action_text
	_apply_completion_visual()
	_refresh_player_presence.call_deferred()


func _sync_station(id: String, on: bool) -> void:
	if id == _resolved_id and on != _is_complete:
		_is_complete = on
		_apply_completion_visual()


func _process(_delta: float) -> void:
	if _is_complete:
		return
	_refresh_player_presence()

func approach_radius() -> float:
	return 0.0 if _is_complete else interaction_radius

func calls_ahead() -> bool:
	# The weighing pan hangs between two other ski runs. Only announce
	# the lever at speed when the skier is actually within reach of it.
	if _resolved_id == "glacier_weighbridge_lowered":
		return can_focus() and _player_nearby.is_on_floor()
	return super.calls_ahead()


func can_focus() -> bool:
	return _player_nearby != null and not _is_complete

func use_focused() -> void:
	# A buffered press can enter range between draws. Use this physics
	# step's rider both for the gesture and for the winch lanyard.
	_refresh_player_presence()
	if not can_focus():
		return
	if _player_nearby.has_method("reach_for_keepsake"):
		var gesture: String = ["fit", "fit", "turn", "fit", "haul"][visual_style]
		_player_nearby.reach_for_keepsake(_visual_root.global_position, gesture)
	interact()


func interact(persist_progress: bool = true, give_feedback: bool = true) -> bool:
	if _is_complete:
		return false
	_is_complete = true
	GameManager.set_story_flag(_resolved_id, true)
	if gold_reward > 0:
		GameManager.add_gold(gold_reward)
	if heal_ratio > 0.0:
		GameManager.heal(maxi(1, int(ceil(float(GameManager.player_max_hp) * heal_ratio))))
	_apply_completion_visual(give_feedback)
	if give_feedback:
		if _resolved_id == "summit_cable_winch_started":
			SoundManager.play_clasp()
			# Only the pulled crank rings, never both ends or a restored flag.
			create_tween().tween_callback(_answer).set_delay(0.39)
		else:
			SoundManager.play_narrative_chime()
		NotificationManager.record_entry(completion_text, "")
	if persist_progress:
		SaveSystem.save()
	completed.emit(_resolved_id)
	return true


func _answer() -> void:
	if _is_complete:
		SoundManager.play_home_bell(false)


func is_completed() -> bool:
	return _is_complete


func get_interaction_data() -> Dictionary:
	return {
		"id": _resolved_id,
		"name": display_name,
		"style": visual_style,
		"completed": _is_complete,
		"gold": gold_reward,
		"heal_ratio": heal_ratio,
	}


func _resolve_id() -> String:
	if not interaction_id.strip_edges().is_empty():
		return interaction_id.strip_edges()
	var scene_name := "unknown_scene"
	if get_tree().current_scene != null and not get_tree().current_scene.scene_file_path.is_empty():
		scene_name = get_tree().current_scene.scene_file_path.get_file().get_basename().to_snake_case()
	return "world_interaction_%s_%s" % [scene_name, name.to_snake_case()]


func _build_visual() -> void:
	if visual_style == 0:
		var board := preload("res://scripts/systems/TrailProp.gd").new()
		board.kind = board.Kind.SIGN
		_visual_root = board
	else:
		var fixture := Hardware.new()
		fixture.part = [Hardware.Part.BRAZIER, Hardware.Part.VANE, Hardware.Part.BLUE_LAMP, Hardware.Part.WINCH][visual_style - 1]
		fixture.grounded = true
		_visual_root = fixture
	_visual_root.name = "WorldObject"
	_visual_root.z_index = -1
	if visual_style == 3:
		_add_lantern_reflection()
	elif _resolved_id == "summit_cable_winch_started":
		_visual_root.z_index = -3
	add_child(_visual_root)
	if visual_style == 3:
		_wick = Wick.new()
		_wick.mount(_visual_root)
	elif visual_style == 1:
		_flame = Hardware.new()
		_flame.mount_flame(_visual_root)


func _add_lantern_reflection() -> void:
	# Set the stone foot behind the snow crest, clear of the upper fork.
	_visual_root.position.x = -21.0
	_visual_root.z_index = -3
	var falloff := GradientTexture2D.new()
	falloff.gradient = Gradient.new()
	falloff.gradient.colors = PackedColorArray([Color.WHITE, Color.TRANSPARENT])
	falloff.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	falloff.fill = GradientTexture2D.FILL_RADIAL
	falloff.fill_from = Vector2(0.5, 0.5)
	falloff.fill_to = Vector2(1.0, 0.5)
	falloff.width = 258
	falloff.height = 176
	var spill := PointLight2D.new()
	spill.name = "IceReflection"
	spill.position = _visual_root.position + Vector2(0, -5)
	spill.texture = falloff
	spill.color = Color("#8ceaff")
	# Catch the snow only, not the glass, rider or backdrop.
	spill.energy = 0.42
	spill.range_z_min = -2
	spill.range_z_max = -2
	add_child(spill)


func _apply_completion_visual(animate := false) -> void:
	if WAYMARKS.has(_resolved_id):
		approach_name = "" if _is_complete else WAYMARKS[_resolved_id]
	# The cold-glass shader already dims the lantern, without dimming its frame twice.
	_visual_root.self_modulate = Color.WHITE if _is_complete or visual_style == 3 else Color("#b4c2ce")
	if visual_style in [0, 2]:
		_visual_root.rotation = 0.0 if _is_complete else 0.24
	if _flame != null:
		_flame.visible = _is_complete
	if visual_style == 3:
		(_visual_root as Hardware).set_lit(_is_complete)
		$IceReflection.enabled = _is_complete
		_wick.kindle(_is_complete, animate)
	elif visual_style == 4:
		(_visual_root as Hardware).set_winch(_is_complete, animate, _player_nearby)


func _on_body_entered(body: Node) -> void:
	if body is CharacterBody2D and body.is_in_group("player"):
		_refresh_player_presence()


func _on_body_exited(body: Node) -> void:
	if body == _player_nearby:
		_player_nearby = null


func _refresh_player_presence() -> void:
	if not is_inside_tree():
		return
	if _is_complete:
		return
	var player := SceneManager.current_rider()
	_player_nearby = player if player != null and within_reach(player, interaction_radius) else null
