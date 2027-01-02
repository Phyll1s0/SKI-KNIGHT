extends "res://scripts/systems/InteractionTarget.gd"
class_name RoomShortcut

const _INTERACTION_VISUALS := preload("res://scripts/systems/InteractionVisualHelper.gd")

@export var shortcut_flag: String = ""
@export var display_name: String = "山腹近道"
@export var destination: Vector2 = Vector2.ZERO
@export var can_unlock_here: bool = false
@export var required_skill: int = -1
@export var right_reach := INF

var _player_nearby: CharacterBody2D = null
var _travel_cooldown: float = 0.0

const Passage := preload("res://scripts/systems/TrailProp.gd")
const Structures := preload("res://scripts/systems/AlpineStructures.gd")
var mouth: Passage
var seal_visual: Sprite2D

func _ready() -> void:
	add_to_group("room_shortcut")
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_INTERACTION_VISUALS.expand_collision_shape(self, 120.0, Vector2(170, 130))
	mouth = Passage.new()
	mouth.name = "MaintenanceTunnel"
	mouth.kind = Passage.Kind.ENTRANCE
	mouth.compact = true
	mouth.timbered = true
	mouth.z_index = -3
	add_child(mouth)
	seal_visual = Structures.place(mouth, "Seal", Structures.SERAC, Vector2.ZERO, Vector2(160, 136))
	GameManager.story_flag_changed.connect(_on_flag_changed)
	_apply_visual_state()
	_refresh_prompt()

func _process(delta: float) -> void:
	_travel_cooldown = maxf(_travel_cooldown - delta, 0.0)

func can_focus() -> bool:
	return is_instance_valid(_player_nearby) and _travel_cooldown <= 0.0 \
		and _player_nearby.global_position.x - global_position.x <= right_reach \
		and _player_nearby.is_on_floor() and not _player_nearby.is_traversing_depth()

func use_focused() -> void:
	_interact()

func _interact() -> void:
	if not can_focus():
		return
	if not _is_unlocked():
		if shortcut_flag == "watchtower_frontcourt_shortcut":
			if not can_unlock_here:
				read_aloud(_player_nearby, display_name, "门闩在另一头。沿着下层雪道往右，找竖起的风袋。\n暗道入口就在风袋左边。")
				return
			if not SkillManager.has_skill(SkillManager.Skill.ICE_BLADE):
				read_aloud(_player_nearby, display_name, "回哨塔的近路封住了，冰刃在哨塔顶上。\n要去营地，就在右边的风袋下起跳。")
				return
		try_unlock_shortcut()
		return
	if _player_nearby.enter_depth_passage(global_position, destination):
		SoundManager.play_portal()
		_travel_cooldown = 0.8

func try_unlock_shortcut(
	persist_progress: bool = true,
	show_notification: bool = true
) -> bool:
	if _is_unlocked():
		return true
	if not can_unlock_here:
		if show_notification:
			InteractionFocus.observe(self, "闩在另一侧")
		return false
	if required_skill >= 0 and not SkillManager.has_skill(required_skill as SkillManager.Skill):
		if show_notification:
			InteractionFocus.observe(self, "封冰纹丝不动")
		return false
	return unlock_shortcut(persist_progress, show_notification)

func unlock_shortcut(persist_progress: bool = true, show_notification: bool = true) -> bool:
	if _is_unlocked() or shortcut_flag.strip_edges().is_empty():
		return false
	GameManager.set_story_flag(shortcut_flag, true)
	if show_notification:
		SoundManager.play_ice_crack()
		InteractionFocus.observe(self, "冰裂开了")
	if persist_progress:
		SaveSystem.save()
	return true

func _is_unlocked() -> bool:
	return not shortcut_flag.strip_edges().is_empty() and GameManager.has_story_flag(shortcut_flag)

func _on_flag_changed(flag: String, _value: bool) -> void:
	if flag == shortcut_flag:
		_apply_visual_state()
		_refresh_prompt()

func _apply_visual_state() -> void:
	seal_visual.visible = not _is_unlocked()

func _refresh_prompt() -> void:
	if prompt_label == null:
		return
	var action_name := "穿行" if _is_unlocked() else ("破封" if can_unlock_here else "察看")
	if shortcut_flag == "watchtower_frontcourt_shortcut":
		if _is_unlocked():
			action_name = "回哨塔" if can_unlock_here else "去营地下方"
		elif can_unlock_here:
			action_name = "用冰刃开暗道" if SkillManager.has_skill(SkillManager.Skill.ICE_BLADE) else "查看暗道"
	prompt_label.text = action_name

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player_nearby = body as CharacterBody2D
		_refresh_prompt()

func _on_body_exited(body: Node) -> void:
	if body == _player_nearby:
		_player_nearby = null
		_refresh_prompt()
