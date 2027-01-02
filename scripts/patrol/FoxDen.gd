extends "res://scripts/systems/InteractionTarget.gd"

# The den stays usable after the fox has climbed. The tree can still be
# discovered by jumping or cutting the fruit without reading a single line.
var _grove: Node2D
var _rider: CharacterBody2D
var _above := false
var _grown := ""

const PERCHES := {
	"sled_shop": "种子在匠铺前长出了新枝。往左滑下枝头，就到滑木旁。\n狐狸暖过你的雪板，又把种子送去了上游沉闸和旧担架道。",
	"head_gate": "它从匠铺带来的种子在这里也长出了树枝。\n往右滑下枝头就到闸轮。开过闸，往左回分流塔。",
	"lost_train": "花楸种子一路到了担架道。\n顺着高枝往右跳，可以落到搜救队的门口。",
	"vesper_dam": "狐狸把种子带到了暮水池。\n从树梢向左跳，就能回到上层。",
	"split_bark": "这是凝霜弯的狐狸。\n从最上面的树枝向右跳，去找风里的旗。"
}


static func visit(grove, perch: Vector2, above: bool, grown := "") -> void:
	var trail := new()
	trail.name = "FoxOnBough" if above else "FoxDen"
	trail._grove = grove
	trail._rider = grove._rider
	trail._above = above
	trail._grown = grown
	trail.position = perch
	var label := Label.new()
	label.name = "PromptLabel"
	trail.add_child(label)
	trail.collision_layer = 0
	trail.collision_mask = 0
	grove.add_child(trail)
	trail.refresh()


func refresh() -> void:
	visible = not _grown.is_empty() or not _above or _grove._fed
	if _above or not _grove._fed:
		approach_name = "小狐狸"
		prompt_label.text = "和小狐狸说话"
	else:
		approach_name = "狐狸窝"
		prompt_label.text = "看脚印"


func can_focus() -> bool:
	if not is_instance_valid(_rider) or not is_visible_in_tree() or not _rider.is_on_floor():
		return false
	var gap := _rider.global_position + Vector2.DOWN * 24 - global_position
	return absf(gap.y) < 56 and absf(gap.x) < 151 and within_reach(_rider, 161)


func use_focused() -> void:
	if not can_focus():
		return
	if not _grown.is_empty():
		var line: String = PERCHES[_grown]
		if _grown == "sled_shop" and GameManager.has_story_flag("post_sled_runner"):
			line = "滑木已经在手。往左下坡，穿过红绸门回去修邮橇。"
		read_aloud(_rider, "小狐狸", line)
		return
	var destination: String = _grove.GROVES[_grove._key].destination
	var title := "狐狸窝" if _grove._fed and not _above else "小狐狸"
	var line := "它望着红果。挥剑打下果子，或跳上矮枝。\n跟它上树顶捡种子。" + destination + "会长出能滑的树枝。"
	if _grove._claimed:
		line = "花楸种子已经送去" + destination + "。\n看见那里的红尾巴，试着跳上新长出的树枝。"
	elif _grove._fed:
		line = "脚印通向树顶。沿着亮点折回去，滑过金色果核。\n带上种子，" + destination + "就会长出一条高路。"
	if _grove._key == "timber_cut":
		if _grove._claimed:
			line = "滑木匠铺长出了新枝。进门后，向左跳上石桥。\n从桥尾向左跳到树枝，就能滑到工作台上。"
		elif _grove._fed:
			line = "沿亮点折回树顶，滑过金色果核。\n带上种子，滑木匠铺就会长出一条高路。"
		else:
			line = "它望着红果。挥剑打下果子，或跳上矮枝。\n跟它上树顶捡种子，匠铺会长出一条高路。"
	read_aloud(_rider, title, line)
