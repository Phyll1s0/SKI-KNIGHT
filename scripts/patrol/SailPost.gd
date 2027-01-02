extends "res://scripts/systems/InteractionTarget.gd"

# Meet the coloured spar below the gap. A reading never ties a knot.
# The sail itself still takes both steering choices and both landings.
const Land := preload("res://scripts/patrol/Relief.gd")
const Line := preload("res://scripts/patrol/TowerLine.gd")
const Wing := preload("res://scripts/effects/CanvasWing.gd")
const RIM := "迎着红绸，向左跳上桥"
var _spool: Wing
var _ready_to_jump := false
var _from_rim := false
var _tension := 0.0
var _sails: Node2D
var _rider: CharacterBody2D


static func hang(sails) -> void:
	var post := new()
	post.name = "SailPost"
	post._sails = sails
	post._rider = sails._rider
	post.position = sails._seat
	post.collision_layer = 0
	post.collision_mask = 0
	post.approach_name = "接风帆"
	var prompt := Label.new()
	prompt.name = "PromptLabel"
	prompt.text = "看接风帆"
	post.add_child(prompt)
	sails.add_child(post)
	post.process_physics_priority = sails.process_physics_priority + 1
	if sails._key == "weather_tower":
		var edge: PackedVector2Array = sails._decks[1]
		var lip := Land.foot(edge, edge[-1].x - 74)
		post._spool = Wing.new()
		post._spool.position = lip - post.position + Vector2.DOWN * 4
		post._spool.scale.x = -1
		post._spool.rig(Vector2.ZERO, -0.07, true)
		post._spool.z_index = -1
		post._spool.hide()
		post.add_child(post._spool)

func can_focus() -> bool:
	if not is_instance_valid(_rider) or not _rider.is_on_floor(): return false
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	return absf(foot.x) < 134 and absf(foot.y) < 48 and within_reach(_rider, 146)


func _tower() -> bool:
	return _sails._key == "weather_tower" and GameManager.has_story_flag(Line.PIVOT)


func calls_ahead() -> bool:
	if _tower() and is_instance_valid(_rider) and absf(_rider.velocity.x) > 260:
		return false
	return can_focus() or (_tower() and not GameManager.has_story_flag(Line.TOWER)
			and is_instance_valid(_rider) and absf(_rider.global_position.y - global_position.y) < 98)


func note() -> String:
	if _sails.joined(_sails._key):
		if _tower():
			return "风索已经拉紧。在帆下向左跳，落到左边的风车旁。\n按住抓索，沿索回到风塔。松手会落下。"
		return "两边的帆都拴好了。\n从帆下向左或向右跳，沿绸带滑过桥。"
	var start := "从帆下向右跳。落到风车旁，再向左跳。"
	if GameManager.has_story_flag(_sails.mark(_sails._key, 0)):
		start = "左边的帆已经拴好。向右起跳，落到另一台风车旁。"
	elif GameManager.has_story_flag(_sails.mark(_sails._key, 1)):
		start = "右边的帆已经拴好。向左起跳，落到另一台风车旁。"
	return start + ("\n两边都转起来后，在左风车旁按住抓索，滑回风塔。" if _tower()
			else "\n两边都拴好，悬空的绸带就能当桥滑。")


func use_focused() -> void:
	if can_focus():
		read_aloud(_rider, approach_name, note())


func bearing() -> Dictionary:
	if not _tower() or GameManager.has_story_flag(Line.TOWER): return {}
	var line: Line = _sails.get_node("TowerLine")
	var foot := _sails.to_local(_rider.global_position) + Vector2.DOWN * 24
	if line._held or foot.x > _sails._seat.x + 2510 or foot.x < line.position.x - 555:
		return {}
	if _at_rim(foot):
		return {"title":"桥头红绸", "kind":"wind_reel", "at":_spool.global_position, "action":"jump",
				"tip":"向左跳上桥。滑到风车旁再向左跳，落地后抓住风索回塔。"}
	if not line.powered():
		for bank in 2:
			var deck: PackedVector2Array = _sails._decks[bank]
			if foot.x < deck[0].x or foot.x > deck[-1].x or absf(foot.y - Land.foot(deck, foot.x).y) > 10:
				continue
			var step := "滑到右风车旁，向左跳过桥缝。落地后按住风索回塔。"
			if bank == 0: step = "从左风车旁向右跳。绸带拉紧后，滑回左风车搭风索。"
			return {"title":"左风车" if bank == 0 else "右风车", "kind":"bridge_mill", "action":"jump", "bank":bank,
					"at":_sails.to_global(_sails._posts[bank]), "tip":step}
	if line.powered() and foot.y < _sails._seat.y - 127:
		return {"title": Line.LABEL, "kind":"kite_line", "at": line.global_position, "action":"interact",
				"tip":"到左风车旁按住抓索，滑回风塔。落地松手，再按一次转动塔轮。"}
	var tip := "从帆下向右跳，落到风车旁再向左跳。拴好两端就能搭风索。"
	if line.powered() or GameManager.has_story_flag(_sails.mark(_sails._key, 1)):
		tip = "从帆下向左跳，落到左边的风车旁。抓住风索，滑回风塔。"
	elif GameManager.has_story_flag(_sails.mark(_sails._key, 0)):
		tip = "向右起跳，拴好右边的风车。再沿绸带滑回左风车搭风索。"
	return {"title":approach_name, "kind":"wind_spar", "at":global_position, "action":"jump", "tip":tip}


func _at_rim(foot: Vector2) -> bool:
	var dx: float = foot.x - _sails._posts[1].x
	return dx > 360 and dx <= 1440 and absf(foot.y - Land.foot(_sails._bed, foot.x).y) < 11


# The repaired pivot feeds a crosswind from the door. Skis still have
# to touch the eastern bank and meet its spindle before the second leap.
func rim(dt: float, foot: Vector2, live: bool) -> void:
	_spool.visible = _tower()
	var dx: float = foot.x - _sails._posts[1].x
	if not live or not _spool.visible or dx < -250 or dx > 1550 or _sails._flying:
		_tension = 0.0
		_ready_to_jump = false
		_from_rim = false
		return
	var steer := Input.get_axis("move_left", "move_right")
	var on_rim := _rider.is_on_floor() and _at_rim(foot)
	_spool.trim(dt, Vector2.INF, Vector2.ZERO, on_rim, -1)
	if _rider.is_on_floor():
		_ready_to_jump = on_rim
		var deck: PackedVector2Array = _sails._decks[1]
		if foot.x > deck[-1].x or absf(foot.y - Land.foot(deck, foot.x).y) > 10:
			_from_rim = false
		elif _sails._near(foot) != 1:
			_from_rim = dx > 0
		elif _from_rim and steer < -0.1 and _rider.velocity.x < -15:
			_from_rim = false
			_sails._tie(1, RIM)
			if not _sails.joined(_sails._key): _tension = 0.54
		if _tension > 0.0:
			# The loaded cloth takes up slack once, leaving enough time
			# for the second jump. It must never push a skier at rest.
			if steer > 0.1 or _sails._near(foot) != 1:
				_tension = 0.0
			else:
				_tension -= dt
				_rider.velocity.x = maxf(-158, _rider.velocity.x)
	else:
		_tension = 0.0
		if not _ready_to_jump: return
		_ready_to_jump = false
		if _rider.snow_takeoff and steer < -0.1 and not _rider._is_attacking and not _rider._brake_held:
			var lift := sqrt(2.0 * _rider.gravity * (foot.y - _sails._posts[1].y + 74))
			var run := clampf(-_rider.velocity.x, 268.0, clampf(dx * 0.76, 268.0, 526.0))
			_rider.launch_from_sling(Vector2(-run, -lift))
			_rider.trail_imprint.take_wind(_rider)
			_from_rim = true
			SoundManager.play_clasp()


func _physics_process(_dt: float) -> void:
	if not is_instance_valid(_rider) or not _rider.is_on_floor() or not _tower() \
			or not _rider.can_take_trail_action() or GameManager.has_story_flag(Line.TOWER):
		return
	var foot := _sails.to_local(_rider.global_position) + Vector2.DOWN * 24
	var lesson = _sails.get_parent().world.lesson
	var gap: float = foot.x - _sails._seat.x
	if _at_rim(foot):
		lesson.fork(self, "jump", RIM)
		return
	if absf(gap) > 997: return
	var joined: bool = _sails.joined(_sails._key)
	if absf(foot.y - Land.foot(_sails._bed, foot.x).y) < 11:
		if absf(gap) < 789:
			var east: bool = not GameManager.has_story_flag(_sails.mark(_sails._key, 1))
			lesson.fork(self, "jump", "到帆下向右跳，接住风" if east else "到帆下向左跳，接住风")
	elif gap > 440 and not joined and _sails._near(foot) != 1:
		lesson.fork(self, "move_left", "滑到风车旁，再向左跳")
	elif joined:
		if gap > -315:
			lesson.fork(self, "move_left", "往左滑到风车，搭风索")
	else:
		lesson.fork(self, "jump", "在风车旁向左跳，拉紧绸带" if gap > 0 else "在风车旁向右跳，拉紧绸带")
