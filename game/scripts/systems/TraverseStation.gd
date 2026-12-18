extends "res://scripts/systems/InteractionTarget.gd"

var destination := ""
var landing := ""
var destination_name := ""
var latch := ""
var boss := ""
var from_home := false
var rider: CharacterBody2D

const TrailProp := preload("res://scripts/systems/TrailProp.gd")
var post: TrailProp
const Dial := preload("res://scripts/systems/SurveyPass.gd")
var survey: Dial

func _ready() -> void:
	add_to_group("chart_gate")
	if survey:
		add_child(survey)
	else:
		post = TrailProp.new()
		post.kind = TrailProp.Kind.SIGN
		post.sign_kind = 1
		post.flip_h = destination.ends_with("PackTraverse.tscn")
		post.z_index = -1
		add_child(post)
	GameManager.story_flag_changed.connect(_changed)
	_refresh()

func boss_closed() -> bool:
	return not boss.is_empty() and not GameManager.has_story_flag(boss)

func is_open() -> bool:
	if survey: return survey.passable()
	return not boss_closed() and (from_home or latch.is_empty() or GameManager.has_story_flag(latch))

func can_focus() -> bool:
	if survey and not is_open(): return false
	return is_instance_valid(rider) and rider.is_on_floor() and not rider.is_traversing_depth() and absf(rider.global_position.x-global_position.x)<78 and absf(rider.global_position.y-global_position.y)<63

func use_focused() -> void:
	if not can_focus() or SceneManager.is_world_input_blocked(): return
	if not is_open():
		InteractionFocus.observe(self, "锁上结了霜" if boss_closed() else "门闩在另一侧")
		return
	if from_home and not GameManager.has_story_flag(latch):
		GameManager.set_story_flag(latch,true)
		SaveSystem.save()
	SoundManager.play_portal()
	SceneManager.go_to(destination,landing,not from_home)

func _changed(flag: String, _on: bool) -> void:
	if flag==latch or flag==boss: _refresh()

func _refresh() -> void:
	if survey:
		prompt_label.text = "穿过"
		return
	prompt_label.text = ("穿行 · " + destination_name if destination_name else "穿行") if is_open() else "察看"
	post.set_depleted(not is_open())
