extends "res://scripts/systems/InteractionTarget.gd"

# The passage itself is switched off until the keeper falls. This notice
# can be read on either visit without turning the portal's collision on.
const Lantern := preload("res://scripts/systems/PassLantern.gd")
const Art := preload("res://scripts/systems/AlpineStructures.gd")
const Links := preload("res://scripts/patrol/PatrolLinks.gd")
var _rider: CharacterBody2D
var _unseal := ""
var _lamp := Sprite2D.new()
var _light: PointLight2D
var _silk: Sprite2D


static func fit(world: Node2D, at: Vector2, flag: String) -> void:
	var post := new()
	post.name = "PassWatch"
	post.position = at
	post.collision_layer = 0
	post.collision_mask = 0
	post._unseal = flag
	post._rider = world.get_node("Player")
	var label := Label.new()
	label.name = "PromptLabel"
	label.text = "查看封门"
	post.add_child(label)
	world.add_child(post)


func _ready() -> void:
	_lamp.name = "Lantern"
	_lamp.z_index = -2
	Lantern.fit(_lamp, Lantern.BRASS, 101.0, Vector2(106, 579))
	add_child(_lamp)
	_light = Lantern.spill(_lamp, Lantern.glass(_lamp), Vector2(186, 153), Lantern.AMBER, 0.74, -8, -1)
	_silk = Art.place(self, "Streamer", Art.STREAMER, Vector2(-18, -53), Vector2(44, 24), Color(1.16, 0.94, 0.86), -2)
	_silk.flip_h = true
	GameManager.story_flag_changed.connect(_refresh)
	_refresh(_unseal, GameManager.has_story_flag(_unseal))


func _refresh(flag: String, open: bool) -> void:
	if flag != _unseal: return
	_lamp.self_modulate = Color.WHITE if open else Color("#98acc4")
	_light.visible = open
	_silk.visible = open
	approach_name = "" if open else "山口封门"


func can_focus() -> bool:
	if not is_instance_valid(_rider) or not _rider.is_on_floor() or GameManager.has_story_flag(_unseal):
		return false
	var gap := _rider.global_position - global_position
	return absf(gap.y + 24) < 49.0 and within_reach(_rider, 115)


func use_focused() -> void:
	if not can_focus(): return
	if _unseal == "boss1_defeated":
		var hint := "打赢斜井尽头的岚爪，山口才开。\n向左回到蓝门，进运药斜井。"
		if Links.needs_pass("RimeWorks"):
			hint = "山口由岚爪守着。回到左边的蓝门，先去分流塔放水。\n引水后再进同一道门，去运药斜井找岚爪。"
		if get_parent().get_node("SledHatch").locked():
			hint = "山口由岚爪守着。向左找横着木板的井口。\n井门缺的绞盘销，要搭气球去云上取。"
		read_aloud(_rider, "东风鞍口", hint)
	else:
		var hint := "赢过风门巫师，冰窟才开。\n滑过右边的冰湖，在最远的风柱起跳，向左落到旗门旁。"
		if GameManager.has_story_flag("rescue_flag_run_crossed"):
			hint = "穿过左边的木门回守风台。往右走，进石门挑战风门巫师。"
		read_aloud(_rider, "冰窟封门", hint)
