extends RefCounted

# The saddles join several acts. The skier can open any subset of their
# latches in any order. Use the live signs, including the two-plate door.
const Guide := preload("res://scripts/systems/AscentGuide.gd")
const Ridge := preload("res://scripts/systems/RidgeContour.gd")
const Station := preload("res://scripts/systems/TraverseStation.gd")


static func signs(world: Node) -> Array:
	var result := []
	for child in world.get_children():
		if child is Station:
			result.append(child)
	result.sort_custom(func(a, b): return a.position.x < b.position.x)
	return result


static func _deck(world, foot: Vector2) -> int:
	# The room ID alone does not distinguish the ends of the high deck
	# from the ground. The fifth strip catches a missed jump halfway down.
	for i in world.strips.size():
		var rail := PackedVector2Array(world.strips[i][2])
		if foot.x >= rail[0].x - 9 and foot.x <= rail[-1].x + 9 \
				and foot.y <= Ridge.height_at(rail, foot.x) + 31:
			return i
	return -1


static func _exit(world, foot: Vector2, deck: int) -> Station:
	var origin := SceneManager.get_spawn_point_name()
	var best: Station
	var distance := INF
	for gate: Station in signs(world):
		if not gate.is_open(): continue
		# A fall from the dial has a parallel crossing down in the valley.
		if gate.survey and (deck == -1 or deck == 4): continue
		if gate.landing == origin: return gate
		var cost := absf(foot.x - gate.position.x)
		# After a restart prefer a real connection back to a story area.
		if gate.latch.is_empty(): cost += world.width
		if cost < distance:
			distance = cost
			best = gate
	return best


static func back(world, here: Vector2) -> Dictionary:
	var foot: Vector2 = world.to_local(here) + Vector2.DOWN * 24
	var deck := _deck(world, foot)
	var gate := _exit(world, foot, deck)
	if not gate:
		return Guide.point(world.get_node("TraverseRest").global_position, "谷底营地",
				"沿谷底的雪地去营地。点山口能查看沿途木牌和门闩。", "savepoint", "TraverseRest")
	var target := gate.global_position
	var step := Guide.point(target, gate.destination_name, "沿谷底滑到木牌旁，停稳后穿行。", "cave", gate.name)
	step.crossing = true
	step.beyond = {"title":gate.destination_name, "tip":gate.directions()}
	var top := deck >= 0 and deck < 4
	if gate.landing == "SurveyLinkBlizzardHighlands" and not top:
		# The east lip is low enough for a standing jump from the valley.
		# This route also works from the camp after a reload.
		var rail: Array = world.strips[3][2]
		var x: float = rail[-1].x + 29.0
		step.approach = world.to_global(Vector2(x, world.surface_at(x)))
		step.boarding = "台边起跳"
		step.tip = "到石台最右端的下方，刹住向左长跳。落上高架，往左找木牌。"
		if deck == 4: step.tip = "滑下接橇台，到高架右端下方向左长跳。上去后往左找木牌。"
		step.action = "jump"
	elif top and (gate.survey or gate.landing == "SurveyLinkBlizzardHighlands"):
		var gap: Vector2 = world.strips[1][2][-1]
		var sign_ := "日月石门" if gate.survey else "木牌"
		step.tip = "留在上层，滑到" + sign_ + "旁停稳后穿行。"
		if (foot.x - gap.x) * (gate.position.x - gap.x) < 0:
			step.tip = "留在上层，在断口前起跳。越过缺口就是通往" + sign_ + "的路。"
	elif top or deck == 4:
		var edge: Vector2 = world.strips[deck][2][0] if deck == 4 else world.strips[0][2][0]
		if deck in [2, 3]: edge = world.strips[3][2][-1]
		var side := "右" if edge.x > foot.x else "左"
		step.approach = world.to_global(edge)
		step.boarding = "从这里滑下"
		step.action = ""
		step.tip = "滑下" + side + "端的台沿，落到谷底，再向" + ("左" if gate.position.x < edge.x else "右") + "找木牌。"
		if world.north and deck in [0, 1]:
			step.tip = "从升斗旁的左边滑下。到了谷底，再沿雪地去木牌。"
	return step
