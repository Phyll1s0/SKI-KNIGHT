extends "res://scripts/systems/InteractionTarget.gd"

# Skating away never consumes a letter. A bare box can still tell a skier
# who missed the flock where to launch from.
const ROUTES := {
	"fir_line": "向右助滑，到箱边按住跳跃，跟上纸燕。\n落到桥上，滑过信架，把信带给白信坡的收信人。",
	"post_yard": "从信箱边向右跳上棚顶，快到断口时再跳一次。\n越过木架，滑过对面的信袋。",
	"wind_fir": "在信箱边按住跳跃，乘风跳上桥。\n在桥边起跳，往左折回高层的信架。",
}
var _rider: CharacterBody2D
var _hill: String
var _stamp: String


static func fit(post, at: Vector2, key: String) -> void:
	var box := new()
	box._rider = post._rider
	box._hill = key
	box._stamp = post._flag
	box.approach_name = "纸燕信箱"
	box.name = "FlightBox"
	box.position = at
	box.collision_layer = 0
	box.collision_mask = 0
	var hint := Label.new()
	hint.name = "PromptLabel"
	hint.text = "读信箱"
	box.add_child(hint)
	post.add_child(box)


func can_focus() -> bool:
	if not is_instance_valid(_rider) or not _rider.is_on_floor():
		return false
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	return absf(foot.y) < 65 and absf(foot.x) < 120 and within_reach(_rider, 139)


func use_focused() -> void:
	if not can_focus(): return
	var note: String = ROUTES[_hill]
	if GameManager.has_story_flag(_stamp):
		note = "架上的信已经捎走了。白信坡东头，红橇旁边就是收信人。"
		if GameManager.has_story_flag("post_ice_reply"):
			note = "信交到了。冰堰分流塔的水里，有鱼在等你。"
	read_aloud(_rider, approach_name, note)
