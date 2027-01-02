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

# The same short answer stays open at the sign and appears on its map
# pin. A story lock and a latch on the far side are different jobs.
func directions() -> String:
	if boss_closed():
		match boss:
			"boss1_defeated":
				return "先过冰川的岚爪这一关，再来走这条路。"
			"boss2_defeated":
				return "先去风眼礼堂，打败风门巫师后这条路才能通。"
			"boss3_defeated":
				return "先去铸链厂打败奥尔玛，才能走这条路。"
	if survey and not is_open():
		if survey.paired(): return "等拱门上的日月亮起再穿行。"
		return "在两边高架各取一块测绘片，点亮石门上的日月。"
	if not is_open():
		return "门闩在对面。先从" + destination_name + "的木牌穿过来，才能从这里返回。"
	if from_home:
		return "通往" + destination_name + "。走过一次就能沿原路回来，留在这里也能继续主线。"
	match landing:
		"SurveyLinkTestMap":
			return "回到邮桥上层。向右跳过断口，再滑下木桥去山门。"
		"SurveyLinkGlacierMaze":
			if not GameManager.has_story_flag("cirque_matches") and not GameManager.has_story_flag("cirque_burner_lit"):
				return "回冰斗谷底。往左到红帐篷前，打开铁箱取火柴。"
			return "回冰斗谷底。向右到风柱，在风中起跳，升上去再向右。"
		"SurveyLinkBlizzardHighlands":
			return "回到北岸栈桥。向右滑到风柱，在风里起跳。"
		"SurveyLinkIceCave":
			return "回铸链厂的冷模沟，沿谷底继续探索。"
		"SurveyLinkSnowyPeak":
			return "回朝圣山脊。从这里向右滑上雪山。"
	return "从" + ("高架石门" if survey else "谷底木牌") + "穿过去，到" + destination_name + "。"


func can_focus() -> bool:
	if survey and not is_open(): return false
	return is_instance_valid(rider) and rider.is_on_floor() and not rider.is_traversing_depth() and absf(rider.global_position.x-global_position.x)<78 and absf(rider.global_position.y-global_position.y)<63

func use_focused() -> void:
	if not can_focus() or SceneManager.is_world_input_blocked(): return
	if not is_open():
		read_aloud(rider, destination_name, directions())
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
	approach_name = "岔路 · " + destination_name if is_open() else ""
	post.set_depleted(not is_open())
