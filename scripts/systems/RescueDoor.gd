extends "res://scripts/systems/InteractionTarget.gd"

var other: Area2D
var unlock_flag := ""
var opens_from_here := false
var missing_part := ""
var locked_reading: Callable
var latch_title := ""
var socket: Sprite2D
var rider: CharacterBody2D
var into_wall := false
var left_reach := 87.0
var right_reach := 87.0
var timber_hatch := false
var wayfinder := false
var depth_marks := 0
var keeper_index := -1
var return_mark := false
var passage_verb := "穿过"
var park_on_arrival := false
const TrailProp := preload("res://scripts/systems/TrailProp.gd")
var mouth: TrailProp
var sill := Vector2.ZERO

func _ready() -> void:
	add_to_group("room_shortcut")
	GameManager.story_flag_changed.connect(_flag_changed)
	if into_wall or timber_hatch:
		z_index = -1
		prompt_label.z_index = 12
		$Bell.position.x = -43.0
		const Art := preload("res://scripts/systems/AlpineStructures.gd")
		for i in depth_marks:
			var silk := Art.place($Bell,"Silk%d"%i,Art.STREAMER,Vector2(-13,-79+12*i),
				Vector2(36,18),Color(1.6,1.4,1.1))
			silk.flip_h = true
			if return_mark:
				silk.self_modulate = Color(1.4,2.3,2.8)
				silk.rotation = -0.65
		if mouth == null:
			fit_mouth(_make_mouth())
		else:
			# A fitted portal already includes its own lamps and door furniture.
			$Bell.hide()
		if keeper_index >= 0 or wayfinder:
			$Bell.hide()
	_refresh()

# Surveying an unmounted map may never call _ready. Own the custom artwork
# as soon as it is fitted so it also goes away with a discarded map.
func fit_mouth(art: TrailProp) -> void:
	mouth = art
	mouth.name = "RecessedMouth"
	mouth.kind = mouth.Kind.ENTRANCE
	mouth.compact = true
	mouth.keeper_index = keeper_index
	mouth.timbered = timber_hatch
	mouth.wayfinder = wayfinder
	mouth.z_as_relative = false
	mouth.z_index = -3
	add_child(mouth)

func _make_mouth() -> TrailProp:
	return TrailProp.new()

func locked() -> bool:
	return not unlock_flag.is_empty() and not GameManager.has_story_flag(unlock_flag)

func can_focus() -> bool:
	if not is_instance_valid(rider) or rider.is_traversing_depth() or (into_wall and not rider.is_on_floor()):
		return false
	var gap := rider.global_position - global_position
	return gap.x > -left_reach and gap.x < right_reach and absf(gap.y) < 85.0

func use_focused() -> void:
	if not can_focus() or not is_instance_valid(other):
		return
	if locked() and not opens_from_here:
		if locked_reading.is_valid():
			read_aloud(rider, latch_title if not latch_title.is_empty() else approach_name, locked_reading.call())
			return
		InteractionFocus.observe(self, "从另一侧闩住了" if missing_part.is_empty() else missing_part)
		return
	if locked():
		GameManager.set_story_flag(unlock_flag,true)
		SaveSystem.save()
	if preload("res://scripts/patrol/PatrolLinks.gd").enter(self):
		return
	if into_wall:
		if rider.enter_depth_passage(global_position, other.global_position + Vector2.UP*24.5, null, park_on_arrival):
			SoundManager.play_portal()
		return
	rider.travel_rescue_passage(other.global_position + Vector2.UP*33)
	if park_on_arrival:
		rider.hold_at_station()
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
	if socket:
		socket.modulate = Color(0.22,0.28,0.35,0.8) if locked() else Color.WHITE
	var barred := locked() and not opens_from_here
	if mouth != null: mouth.set_barred(barred if timber_hatch else locked())
	$Bell.latched = barred
	var action := "察看" if barred else passage_verb
	if barred and not latch_title.is_empty(): action = "看" + latch_title
	if locked() and opens_from_here and not timber_hatch: action = "抬闩"
	prompt_label.text = action
