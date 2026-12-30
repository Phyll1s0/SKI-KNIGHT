extends "res://scripts/systems/InteractionTarget.gd"
# SavePoint — 复活点/检查点
# 玩家接触后更新最近复活位置，显示短暂提示

const _INTERACTION_VISUALS := preload("res://scripts/systems/InteractionVisualHelper.gd")
const _REST_MENU_SCENE := preload("res://scenes/ui/RestMenu.tscn")
const _CAMP_RADIUS := 88.0

signal activated(rest_id: String)
signal rested

@export var pacing_id: String = ""
@export var quiet_arrival := false
@export var has_bench := false

var _saved_feedback := 0.0
var _player_nearby: CharacterBody2D = null
var _rest_menu: RestMenu = null
var _checked_in := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("savepoint")
	_INTERACTION_VISUALS.expand_collision_shape(self, _CAMP_RADIUS, Vector2(150, 110))
	_rest_menu = _REST_MENU_SCENE.instantiate() as RestMenu
	add_child(_rest_menu)
	_rest_menu.configure(self)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	_refresh_prompt()

func _process(delta: float) -> void:
	if _saved_feedback > 0.0:
		_saved_feedback = maxf(0.0, _saved_feedback - delta)
		if is_zero_approx(_saved_feedback): _refresh_prompt()

func _physics_process(_delta: float) -> void:
	# A wind lift can carry the rider through the area before reaching its ledge.
	if not _checked_in and has_nearby_player() and not get_tree().paused:
		_checked_in = true
		_activate_for_body(_player_nearby)

func can_focus() -> bool:
	return not quiet_arrival and has_nearby_player() and _rest_menu != null and not _rest_menu.is_open()

func use_focused() -> void:
	_rest_menu.open_menu()

func _on_body_entered(body: Node) -> void:
	if body is CharacterBody2D and body.is_in_group("player"):
		_player_nearby = body as CharacterBody2D
		_refresh_prompt()

func _on_body_exited(body: Node) -> void:
	if body == _player_nearby:
		quiet_arrival = false
		_checked_in = false
		_player_nearby = null
		_refresh_prompt()

func _activate_for_body(body: CharacterBody2D) -> void:
	activated.emit(_get_pacing_id())
	var respawn_pos := Vector2(global_position.x, body.global_position.y)
	var current_scene_path := ""
	if get_tree().current_scene != null:
		current_scene_path = String(get_tree().current_scene.scene_file_path)
	# A camp marker and the snow under it need not share a height.
	# Settling at the same fire on Continue is not a new checkpoint.
	var previous := GameManager.respawn_position
	var already_active := current_scene_path == GameManager.respawn_scene and previous != Vector2.ZERO \
		and is_equal_approx(previous.x, respawn_pos.x) and absf(previous.y - respawn_pos.y) <= _CAMP_RADIUS
	if already_active:
		return
	_update_respawn_for_body(body)
	_save_checkpoint()

func has_nearby_player() -> bool:
	return is_instance_valid(_player_nearby) and _player_nearby.is_on_floor() and not GameManager.death_retry_pending

func rest_and_save(persist_progress: bool = true) -> bool:
	if not has_nearby_player():
		return false
	_checked_in = true
	_update_respawn_for_body(_player_nearby)
	activated.emit(_get_pacing_id())
	GameManager.heal(GameManager.player_max_hp)
	SnowOathManager.reset_rest_charges()
	_player_nearby.velocity = Vector2.ZERO
	rested.emit()
	if persist_progress:
		_save_checkpoint()
	else:
		_saved_feedback = 0.0
		_refresh_prompt()
	return true

func _get_pacing_id() -> String:
	return pacing_id.strip_edges() if not pacing_id.strip_edges().is_empty() else String(name)

func _update_respawn_for_body(body: CharacterBody2D) -> void:
	GameManager.respawn_position = Vector2(global_position.x, body.global_position.y)
	if get_tree().current_scene != null and not get_tree().current_scene.scene_file_path.is_empty():
		GameManager.respawn_scene = String(get_tree().current_scene.scene_file_path)

func _save_checkpoint() -> void:
	_saved_feedback = 1.25 if SaveSystem.save() and not quiet_arrival else 0.0
	_refresh_prompt()
	if _saved_feedback > 0.0:
		InteractionFocus.note_checkpoint(self)

func _refresh_prompt() -> void:
	if prompt_label == null:
		return
	prompt_label.text = "已存档" if _saved_feedback > 0 else "休息"

func offers_action() -> bool:
	return _saved_feedback <= 0.0
