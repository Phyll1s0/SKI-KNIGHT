extends "res://scripts/ui/SlopeLesson.gd"

const Land := preload("res://scripts/patrol/Relief.gd")
const Guide := preload("res://scripts/systems/AscentGuide.gd")
const WON := "boss2_defeated"
const CROSSED := "rescue_flag_run_crossed"
const WEST := "StormCorridorUpdraft"
const EAST := "SurveyLake/EastDraft"
var _west: Node2D
var _east: Node2D


# The lower tunnel, the service shelf and the camp share a room boundary.
# Check the real crest so someone coming from the watchtower roofs is
# never directed back under the ledge to the lift they already cleared.
static func above(world: Node2D, boot: Vector2) -> bool:
	for part in ["BelfrySpur", "HighCorridor", "LeeCrest"]:
		var shelf: Node2D = world.get_node(part)
		var at := shelf.to_local(boot)
		if at.x >= shelf.profile[0].x - 13 and at.x <= shelf.profile[-1].x + 13:
			return at.y <= Land.foot(shelf.profile, at.x).y + 48
	return false


static func launch(world: Node2D, foot: Vector2, home: bool) -> Dictionary:
	var vent: Node2D = world.get_node(WEST if home else EAST)
	var seat: Vector2 = vent.survey_draft()[0]
	if home:
		var tip := "滑到冰封暗道右边的风袋，起跳升到高处的营地。"
		if foot.x > seat.x + 115:
			tip = "沿下层往左回到竖起的风袋，松开刹车起跳，升到营地。"
		elif absf(foot.x - seat.x) < 117:
			tip = "在风袋旁松开刹车起跳，升到营地再向右。"
		return Guide.point(seat, "营地下的风柱", tip, "wind")
	var hint := "向右滑过冰湖，到风袋旁起跳，升高后向左落到旗门前。"
	if foot.x < 4160 and foot.y < 395:
		hint = "滑过匠棚和冰封的山口，沿长坡下到冰湖。湖的尽头有一座风柱。"
	return Guide.point(seat, "折风岬的风柱", hint, "wind")


func _ready() -> void:
	super()
	_west = get_parent().get_node(WEST)
	_east = get_parent().get_node(EAST)


func _physics_process(_dt: float) -> void:
	if not is_instance_valid(rider) or not rider.can_take_trail_action(): return
	var foot := rider.global_position + Vector2.DOWN * 24
	if foot.y < 0:
		var run := get_parent().get_node("FlagRun")
		if run._inside and run.way:
			run.way.on_slope(run, run.to_local(foot), self)
		return
	var home := GameManager.has_story_flag(WON) or GameManager.has_story_flag(CROSSED)
	var west := absf(foot.x - _west.global_position.x) < 696
	if not west and (home or absf(foot.x - _east.global_position.x) > 606): return
	var vent := _west if west else _east
	var gap := foot.x - vent.global_position.x
	var top := 362 if west else 536
	if not rider.is_on_floor():
		if absf(gap) < 175 and foot.y < top and rider.velocity.y < 0:
			if not west: fork(vent, "move_left", "向左落到旗门旁")
			elif not home: fork(vent, "move_right", "向右滑下长坡，去冰湖")
		return
	if foot.y < top:
		if not west and gap > -154:
			fork(vent, "move_left", "左边的旗门通向山谷")
		elif west and not home and gap > 218:
			fork(vent, "move_right", "向右滑下长坡，去冰湖")
		return
	if foot.y > 732 and absf(gap) < vent.column_size.x * 0.45:
		fork(vent, "jump", "松开刹车起跳，升高再向右" if west else "松开刹车起跳，升高转向左")
	elif gap < -90:
		fork(vent, "move_right", "去暗道右边的风袋下起跳" if west else "去湖尾的风袋下起跳")
	elif west and home and gap >= 90:
		fork(vent, "move_left", "营地在上层，回左边风袋起跳")
