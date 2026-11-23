extends Area2D
# SavePoint — 复活点/检查点
# 玩家接触后更新最近复活位置，显示短暂提示

const _INTERACTION_VISUALS := preload("res://scripts/systems/InteractionVisualHelper.gd")
const _REST_MENU_SCENE := preload("res://scenes/ui/RestMenu.tscn")

signal activated(rest_id: String)

@export var pacing_id: String = ""

@onready var saved_label: Label = $SavedLabel
@onready var prompt_label: Label = $PromptLabel

var _beacon_time: float = 0.0
var _player_nearby: CharacterBody2D = null
var _rest_menu: RestMenu = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("savepoint")
	_INTERACTION_VISUALS.expand_collision_shape(self, 88.0, Vector2(150, 110))
	_INTERACTION_VISUALS.ensure_beacon(self, "SaveBeacon", Color(1.0, 0.86, 0.28, 0.82), 34.0, -42.0, 18)
	_rest_menu = _REST_MENU_SCENE.instantiate() as RestMenu
	add_child(_rest_menu)
	_rest_menu.configure(self)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	if not KeybindManager.bindings_changed.is_connected(_refresh_prompt):
		KeybindManager.bindings_changed.connect(_refresh_prompt)
	_refresh_prompt()
	_activate_existing_player.call_deferred()

func _process(delta: float) -> void:
	_beacon_time += delta
	_INTERACTION_VISUALS.animate_beacon(self, "SaveBeacon", _beacon_time)
	if not get_tree().paused and _player_nearby != null \
			and (_rest_menu == null or not _rest_menu.is_open()) \
			and Input.is_action_just_pressed("interact"):
		_rest_menu.open_menu()

func _on_body_entered(body: Node) -> void:
	if body is CharacterBody2D and body.is_in_group("player"):
		_player_nearby = body as CharacterBody2D
		_refresh_prompt()
	_activate_for_body(body)

func _on_body_exited(body: Node) -> void:
	if body == _player_nearby:
		_player_nearby = null
		_refresh_prompt()

func _activate_existing_player() -> void:
	await get_tree().physics_frame
	if not monitoring:
		return
	for body in get_overlapping_bodies():
		if body is CharacterBody2D and body.is_in_group("player"):
			_player_nearby = body as CharacterBody2D
			_refresh_prompt()
		_activate_for_body(body)
		return

func _activate_for_body(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	activated.emit(_get_pacing_id())
	var respawn_pos: Vector2 = global_position
	if body is Node2D:
		respawn_pos.y = (body as Node2D).global_position.y
	var current_scene_path := ""
	if get_tree().current_scene != null:
		current_scene_path = String(get_tree().current_scene.scene_file_path)
	var already_active: bool = current_scene_path == GameManager.respawn_scene \
		and GameManager.respawn_position.is_equal_approx(respawn_pos)
	if already_active:
		return
	_update_respawn_for_body(body)
	SaveSystem.save()
	_show_saved_feedback()

func has_nearby_player() -> bool:
	return _player_nearby != null

func rest_and_save(persist_progress: bool = true) -> bool:
	if _player_nearby == null:
		return false
	_update_respawn_for_body(_player_nearby)
	activated.emit(_get_pacing_id())
	GameManager.heal(GameManager.player_max_hp)
	SnowOathManager.reset_rest_charges()
	_player_nearby.velocity = Vector2.ZERO
	if persist_progress:
		SaveSystem.save()
	_show_saved_feedback()
	return true

func _get_pacing_id() -> String:
	return pacing_id.strip_edges() if not pacing_id.strip_edges().is_empty() else String(name)

func _update_respawn_for_body(body: Node) -> void:
	var respawn_pos: Vector2 = global_position
	if body is Node2D:
		respawn_pos.y = (body as Node2D).global_position.y
	GameManager.respawn_position = respawn_pos
	if get_tree().current_scene != null and not get_tree().current_scene.scene_file_path.is_empty():
		GameManager.respawn_scene = String(get_tree().current_scene.scene_file_path)

func _show_saved_feedback() -> void:
	saved_label.visible = true
	var timer: SceneTreeTimer = get_tree().create_timer(2.0)
	timer.timeout.connect(func(): saved_label.visible = false)

func _refresh_prompt() -> void:
	if prompt_label == null:
		return
	prompt_label.text = "[%s] 休息" % KeybindManager.get_combined_display_text("interact")
	prompt_label.visible = _player_nearby != null and (_rest_menu == null or not _rest_menu.is_open())
