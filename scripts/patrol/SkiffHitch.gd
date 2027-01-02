extends "res://scripts/systems/InteractionTarget.gd"

# A parked skiff only casts off after the skier makes a move. The same
# ring can be examined again after a failed try or with a locked return.
var _race: Node2D


static func fit(race: Node2D) -> void:
	var ring := new()
	ring.name = "TowRing"
	ring._race = race
	ring.position = race._knot
	ring.approach_name = "冰帆"
	ring.collision_layer = 0
	ring.collision_mask = 0
	var hint := Label.new()
	hint.name = "PromptLabel"
	ring.add_child(hint)
	race.add_child(ring)


func can_focus() -> bool:
	var rider: CharacterBody2D = _race._rider
	if not is_instance_valid(rider) or not rider.is_on_floor() or not is_visible_in_tree():
		return false
	if _race._sailing or _race._casting:
		return false
	var gap := rider.global_position - global_position
	if absf(gap.x) > 121 or absf(gap.y) > 54 or not within_reach(rider, 137):
		return false
	prompt_label.text = "系船索" if _race._ready_to_go() and not _race._tied else "看船索"
	return true


func use_focused() -> void:
	if not can_focus():
		return
	if not _race._ready_to_go():
		read_aloud(_race._rider, "回程冰帆", "浮圈还在右边的高台上。从矮台跳上去，拿回来再系船索。")
		return
	_race._tied = true
	var direction := "向左" if _race._way < 0 else "向右"
	var line := "船索系好了。" + direction + "滑，掉头松索。蓝灯前点刹，金环前起跳。"
	if _race._courier:
		if GameManager.has_story_flag(_race.TOW):
			line += "\n长索已经送到运药斜井了。"
		else:
			line += "\n两处都通过，船工就给运药斜井换根长索。"
	read_aloud(_race._rider, "冰帆", line)
