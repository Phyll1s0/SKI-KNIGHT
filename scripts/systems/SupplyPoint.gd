extends "res://scripts/systems/InteractionTarget.gd"

const _INTERACTION_VISUALS := preload("res://scripts/systems/InteractionVisualHelper.gd")

@export var display_name: String = "雪道药箱"
@export var prompt_action_text: String = "取药"
@export var interaction_radius: float = 115.0
@export var cooldown_seconds: float = 20.0
@export var show_notification: bool = true

@onready var prop := $TrailProp

var _player_nearby := false
var _cooldown_timer := 0.0
var _recovery_feedback := 0.0

func _ready() -> void:
	add_to_group("supply_point")
	set_collision_mask_value(1, false)
	set_collision_mask_value(2, true)
	_INTERACTION_VISUALS.expand_collision_shape(self, interaction_radius, Vector2(190.0, 120.0))
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_refresh_prompt()
	_refresh_player_presence.call_deferred()

func _process(delta: float) -> void:
	if GameManager.player_hp < GameManager.player_max_hp:
		_recovery_feedback = 0.0
	else:
		_recovery_feedback = maxf(0.0, _recovery_feedback - delta)
	if _cooldown_timer > 0.0:
		_cooldown_timer = maxf(_cooldown_timer - delta, 0.0)
		if is_zero_approx(_cooldown_timer):
			prop.set_depleted(false)
	_refresh_player_presence()
	_refresh_prompt()
	# A spent kit never signals an action. Dim the lamp behind the rider
	# so it cannot read as an object held in the sword hand.
	var rider := SceneManager.current_rider()
	prop.modulate = Color.WHITE
	if rider and absf(rider.global_position.y - prop.global_position.y) < 112:
		var gap := absf(rider.global_position.x - prop.global_position.x)
		prop.modulate = Color("#8b9fb4").lerp(Color.WHITE, smoothstep(14, 62, gap))
	prop.warm_corner(rider, signals_to(rider), delta)

# The lamp and its temporary sketch on the map show the same usable kit.
func signals_to(rider: Node2D) -> bool:
	if not is_instance_valid(rider) or approach_radius() <= 0.0:
		return false
	var gap: Vector2 = (rider.global_position - prop.global_position).abs()
	return gap.x < 385 and gap.y < 112 and Lane.share_lane(rider, self, Vector2.UP * 18, countertop)

func approach_radius() -> float:
	return 0.0 if _cooldown_timer > 0.0 or GameManager.player_hp >= GameManager.player_max_hp else interaction_radius

func can_focus() -> bool:
	return _player_nearby and (_recovery_feedback > 0.0 or (
		_cooldown_timer <= 0.0 and GameManager.player_hp < GameManager.player_max_hp))

func focus_penalty() -> float:
	return 200.0 if _cooldown_timer > 0.0 or GameManager.player_hp >= GameManager.player_max_hp else 0.0

func use_focused() -> void:
	var rider := SceneManager.current_rider()
	if not rider or not within_reach(rider, approach_radius()):
		return
	rider.reach_for_keepsake(prop.global_position)
	var roll := preload("res://scripts/effects/InHand.gd").new()
	add_child(roll)
	var pocket: Vector2 = prop.get_rect().position + prop.get_rect().size * Vector2(0.62, 0.47)
	roll.medicine(rider, prop.to_global(pocket))
	GameManager.heal(GameManager.player_max_hp)
	SoundManager.play_clasp()
	_cooldown_timer = maxf(cooldown_seconds, 0.0)
	prop.set_depleted(_cooldown_timer > 0)
	_recovery_feedback = 1.4 if show_notification else 0.0
	_refresh_prompt()

func _refresh_prompt() -> void:
	if prompt_label == null:
		return
	if _recovery_feedback > 0.0:
		prompt_label.text = "气力已满"
	elif _cooldown_timer > 0.0 or GameManager.player_hp >= GameManager.player_max_hp:
		prompt_label.text = ""
	else:
		prompt_label.text = prompt_action_text

func offers_action() -> bool:
	return _recovery_feedback <= 0.0

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_refresh_player_presence()

func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_refresh_player_presence.call_deferred()

func _refresh_player_presence() -> void:
	if not is_inside_tree():
		return
	var player := SceneManager.current_rider()
	if player == null:
		_set_player_nearby(false)
		return
	_set_player_nearby(within_reach(player, interaction_radius))

func _set_player_nearby(is_nearby: bool) -> void:
	_player_nearby = is_nearby
