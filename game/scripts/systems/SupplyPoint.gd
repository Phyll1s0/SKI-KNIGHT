extends "res://scripts/systems/InteractionTarget.gd"

const _INTERACTION_VISUALS := preload("res://scripts/systems/InteractionVisualHelper.gd")

@export var display_name: String = "雪地补给点"
@export var prompt_action_text: String = "使用补给"
@export var interaction_radius: float = 115.0
@export var cooldown_seconds: float = 20.0
@export var show_notification: bool = true

@onready var status_label: Label = $StatusLabel
@onready var glow: Polygon2D = $VisualRoot/Glow
@onready var crystal: Polygon2D = $VisualRoot/Crystal
@onready var cross: Label = $VisualRoot/Cross

var _player_nearby: bool = false
var _cooldown_timer: float = 0.0
var _beacon_time: float = 0.0
var _visual_time: float = 0.0
var _status_tween: Tween = null

func _ready() -> void:
	add_to_group("supply_point")
	set_collision_mask_value(1, false)
	set_collision_mask_value(2, true)
	_INTERACTION_VISUALS.expand_collision_shape(self, interaction_radius, Vector2(190.0, 120.0))
	_INTERACTION_VISUALS.ensure_beacon(self, "SupplyBeacon", Color(0.48, 1.0, 0.82, 0.82), 30.0, -48.0, 18)
	status_label.visible = false
	prompt_label.size = Vector2(210.0, 32.0)
	status_label.size = Vector2(210.0, 30.0)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not KeybindManager.prompt_changed.is_connected(_refresh_prompt):
		KeybindManager.prompt_changed.connect(_refresh_prompt)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_refresh_prompt()
	_refresh_player_presence.call_deferred()

func _process(delta: float) -> void:
	_beacon_time += delta
	_visual_time += delta
	if _cooldown_timer > 0.0:
		_cooldown_timer = maxf(_cooldown_timer - delta, 0.0)
	_INTERACTION_VISUALS.animate_beacon(self, "SupplyBeacon", _beacon_time)
	_animate_visuals()
	_refresh_player_presence()
	_refresh_prompt()

func can_focus() -> bool:
	return _player_nearby

func focus_penalty() -> float:
	return 200.0 if _cooldown_timer > 0.0 or GameManager.player_hp >= GameManager.player_max_hp else 0.0

func use_focused() -> void:
	_try_use_supply()

func _try_use_supply() -> void:
	if _cooldown_timer > 0.0:
		_show_status("补给正在恢复")
		return
	var missing_hp: int = GameManager.player_max_hp - GameManager.player_hp
	if missing_hp <= 0:
		_show_status("生命已满")
		return
	GameManager.player_hp = GameManager.player_max_hp
	GameManager.hp_changed.emit(GameManager.player_hp, GameManager.player_max_hp)
	_cooldown_timer = maxf(cooldown_seconds, 0.0)
	_show_status("生命已回满")
	_play_heal_flash()
	if show_notification:
		NotificationManager.show_item_acquired(display_name, "生命恢复至上限")

func _animate_visuals() -> void:
	var pulse := 0.5 + 0.5 * sin(_visual_time * 4.1)
	if glow != null:
		glow.modulate.a = 0.62 + pulse * 0.28
		glow.scale = Vector2.ONE * (1.0 + pulse * 0.05)
	if crystal != null:
		crystal.position.y = -16.0 + sin(_visual_time * 2.3) * 1.8
	if cross != null:
		cross.modulate.a = 0.82 + pulse * 0.18

func _play_heal_flash() -> void:
	if glow == null:
		return
	var tween := create_tween()
	tween.tween_property(glow, "scale", Vector2(1.28, 1.28), 0.12)
	tween.parallel().tween_property(glow, "modulate:a", 1.0, 0.12)
	tween.tween_property(glow, "scale", Vector2.ONE, 0.22)

func _show_status(text: String) -> void:
	if status_label == null:
		return
	status_label.text = text
	status_label.visible = true
	status_label.modulate.a = 1.0
	if _status_tween != null:
		_status_tween.kill()
	_status_tween = create_tween()
	_status_tween.tween_interval(1.2)
	_status_tween.tween_property(status_label, "modulate:a", 0.0, 0.35)
	_status_tween.tween_callback(func() -> void:
		if status_label != null:
			status_label.visible = false
	)

func _refresh_prompt() -> void:
	if prompt_label == null:
		return
	if _cooldown_timer > 0.0:
		prompt_label.text = "补给恢复中 %d" % ceili(_cooldown_timer)
	elif GameManager.player_hp >= GameManager.player_max_hp:
		prompt_label.text = "生命已满"
	else:
		prompt_label.text = "[%s] %s" % [
			KeybindManager.get_prompt_text("interact"),
			prompt_action_text,
		]

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_set_player_nearby(true)

func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_refresh_player_presence.call_deferred()

func _refresh_player_presence() -> void:
	if not is_inside_tree():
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
