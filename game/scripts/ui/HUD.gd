extends CanvasLayer

@onready var hp_bar: ProgressBar = $MarginContainer/VBox/HPRow/HPBarWrap/HPBar
@onready var flow: ProgressBar = $MarginContainer/VBox/SnowflowRow/SnowflowBarWrap/SnowflowBar
@onready var cooldown: ProgressBar = $MarginContainer/VBox/SkillRow/SkillBarWrap/SkillCooldownBar
@onready var respawn: Label = $RespawnLabel
var _player: CharacterBody2D

func _ready() -> void:
	GameManager.hp_changed.connect(_on_hp_changed)
	GameManager.room_changed.connect(_on_map_room_changed)
	_on_hp_changed(GameManager.player_hp, GameManager.player_max_hp)
	_find_player.call_deferred()

func _find_player() -> void:
	_player = get_parent().get_node_or_null("Player") as CharacterBody2D
	if _player == null:
		return
	_player.respawn_countdown.connect(_on_respawn_countdown)
	_player.respawned.connect(func(): respawn.text = "")

func _process(_delta: float) -> void:
	if not is_instance_valid(_player):
		return
	flow.value = _player.get_snowflow_ratio()
	$MarginContainer/VBox/SnowflowRow.visible = flow.value > 0.01
	var multiplier: float = _player.get_snowflow_damage_multiplier()
	flow.modulate = Color("#ffcc57") if multiplier >= 1.3 else Color.WHITE
	cooldown.value = clampf(1.0 - _player._skill_timer / maxf(_player.ice_blade_cooldown, 0.01), 0.0, 1.0)
	$MarginContainer/VBox/SkillRow.visible = GameManager.has_ice_blade

func _on_hp_changed(current: int, maximum: int) -> void:
	hp_bar.max_value = maximum
	hp_bar.value = current

func _on_respawn_countdown(seconds_left: int) -> void:
	respawn.text = "复苏  %d" % seconds_left

func _on_map_room_changed(path: String, id: String, _title: String) -> void:
	var map := get_parent()
	if is_instance_valid(map) and map.scene_file_path == path and map.has_node("RescuePassage"):
		$SnowParticles.visible = not id.begins_with("rescue_") and id not in ["snow_shed","spillway_turn","inspection_walk","buried_river","drumhouse"]
