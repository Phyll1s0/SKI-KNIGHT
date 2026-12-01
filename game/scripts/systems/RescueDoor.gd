extends "res://scripts/systems/InteractionTarget.gd"

var other: Area2D
var unlock_flag := ""
var opens_from_here := false
var caption := ""
var rider: CharacterBody2D

func _ready() -> void:
	add_to_group("room_shortcut")
	GameManager.story_flag_changed.connect(_flag_changed)
	KeybindManager.bindings_changed.connect(_refresh)
	_refresh()

func locked() -> bool:
	return not unlock_flag.is_empty() and not GameManager.has_story_flag(unlock_flag)

func can_focus() -> bool:
	return is_instance_valid(rider) and absf(rider.global_position.x-global_position.x) < 87 and absf(rider.global_position.y-global_position.y) < 85

func use_focused() -> void:
	if not can_focus() or not is_instance_valid(other):
		return
	if locked() and not opens_from_here:
		NotificationManager.show_item_acquired(caption,"木闩在另一面。沿主路走，不用在这里等。")
		return
	if locked():
		GameManager.set_story_flag(unlock_flag,true)
		SaveSystem.save()
	rider.travel_rescue_passage(other.global_position + Vector2.UP*33)
	var map := rider.get_parent()
	map._refresh_room_membership()
	var camera := rider.get_node_or_null("Camera2D") as Camera2D
	if camera:
		camera.reset_smoothing()
		camera.force_update_scroll()

func _flag_changed(flag: String, _value: bool) -> void:
	if flag == unlock_flag:
		_refresh()

func _refresh() -> void:
	$Bell.latched = locked() and not opens_from_here
	var action := "解闩并穿过" if locked() and opens_from_here else ("检查木闩" if locked() else "穿过")
	prompt_label.text = "[%s] %s · %s" % [KeybindManager.get_display_text("interact"),action,caption]
