extends Control
## The main climb, deliberately small. An out-and-back trip shares a single
## landmark in both directions. Selecting a place only previews its clue.
const UI := preload("res://scripts/ui/SummitUI.gd")
const Ink := preload("res://scripts/ui/TrailChartInk.gd")
const Items := preload("res://scripts/systems/TrailRelics.gd")
const Locks := preload("res://scripts/patrol/RimeValve.gd")
const Wheel := preload("res://scripts/patrol/RidgeDrive.gd")
const Corners := preload("res://scripts/systems/AlpineStructures.gd")
const HILLS := preload("res://assets/generated/foregrounds/journey_hamlets.png")
const GOLD := Color("#ffda95")
const PAPER := Color("#abc8d5")
const REGIONS := [
	Rect2(9, 1, 395, 404), Rect2(428, 2, 383, 410), Rect2(839, 15, 411, 390),
	Rect2(10, 422, 369, 399), Rect2(420, 434, 406, 380), Rect2(842, 423, 406, 393),
	Rect2(12, 832, 384, 416), Rect2(418, 828, 402, 422), Rect2(862, 828, 376, 419),
]
const OBJECTS := {
	"mail": [Corners.WORKS, Corners.HUT],
	"scale": [Items.SHEET, Items.PARTS[Items.DIAL]],
	"gate": [Locks.ATLAS, Locks.COLUMN],
	"pool": [Locks.ATLAS, Locks.JUNCTION],
	"vane": [Items.SHEET, Items.PARTS[Items.VANE]],
	"axle": [Wheel.ATLAS, Wheel.MOVER[Wheel.WIND]],
	"bell": [Wheel.ATLAS, Wheel.MOVER[Wheel.BELL]],
}
const PLACES := {
	1: [
		[0, "北岭山口", "出村后一直往右滑。到了苍松口，找第一道红绸门。"],
		[1, "邮橇分拨场", "先查邮橇。拿到滑木后回这里装好，再送去白信坡。"],
		[2, "滑木匠铺", "经横锯林进匠铺。到高台取滑木，向左进门回分拨场。"],
		["mail", "白信坡", "过红绸门后把邮橇送到桥头。交给收信人，再去融冰营地。"],
	],
	2: [
		[3, "探空台", "谷底红帐篷有火柴。搭气球上云端，取绞盘销开井口。"],
		[4, "冰堰分流塔", "先查分流闸。上游来水后，回这里压下闸柄。"],
		["scale", "雪压立管", "从分流塔右边进门，在守水人旁边的冰台取弧尺。"],
		["gate", "上游沉闸", "把弧尺嵌到闸轮里放水。穿红绸门回分流塔。"],
		["pool", "量水环池", "从分流塔向左去环池。搭升降台到高处扳闸。"],
		[5, "运药斜井", "从还流槽回鞍口，再进井。松开绞盘，升上去后折向左。"],
	],
	3: [
		[6, "折风岬", "沿冰湖到尽头，在风柱中起跳。升高后向左找旗门。"],
		[7, "双向风塔", "先查风轮。修好回转轴后，回塔把风送向钟顶。"],
		["vane", "换叶台", "从塔下向右，登上红帆旗手身边的高台取叶柄。"],
		["axle", "回转轴廊", "装好叶柄。向左找红绸门，折回双向风塔。"],
		["bell", "失声的钟顶", "转动风塔后去钟顶提旗，穿过旗手回廊回折风岬。"],
		[8, "风眼礼堂", "从折风岬再进旗门。跳过旗谷，到守风台走最右边的门。"],
	],
}
const CEDARS := [Vector2(126, 174), Vector2(403, 133), Vector2(703, 224), Vector2(1018, 133)]
const LOOPS := [Vector2(109, 173), Vector2(377, 168), Vector2(574, 67),
		Vector2(772, 86), Vector2(665, 256), Vector2(1020, 173)]
const STATIONS := {
	"fir_line": 0, "post_yard": 1, "timber_cut": 2, "sled_shop": 2, "white_mail": 3,
	"rime_tail": 0, "horsehead": 1, "standpipe": 2, "head_gate": 3, "loop_pool": 4, "silt_mouth": 5,
	"nunatak": 0, "weather_tower": 1, "wind_vane_room": 2, "sail_spindle": 3, "singing_roof": 4, "wake_arch": 5,
}
var places: Array = []
var anchors: Array = []
var course: Array = []
var stage := 0
var where := 0
var chosen := 0
var hover := -1
var tip := ""
var label := ""
var section := ""
var _snow: Array[PackedVector2Array] = []
var _here := Vector2.ZERO


func prepare(act: int, scene: String, room: String, ridge: bool, examined: bool) -> void:
	_snow.clear()
	places = PLACES.get(act, []).duplicate(true)
	if scene in ["IntroCabin", "EndingVillage"] and act == 1:
		places[0][1] = "山脚村庄"
	if places.is_empty(): return
	anchors = CEDARS if act == 1 else LOOPS
	course = [0, 1, 2, 1, 3] if act == 1 else [0, 1, 2, 3, 1, 4, 5]
	stage = _progress(act, room, ridge)
	if stage == 1 and examined:
		stage = 2
	where = STATIONS.get(room, -1) if ridge else 0
	if room.begins_with("rescue_") and not ridge:
		where = -1
	if act == 1 and GameManager.has_story_flag("post_sled_delivered"):
		places[3][2] = "邮橇已经送到。沿雪路继续往右，穿过山门去融冰营地。"
	if scene == "GlacierMaze" and (room.begins_with("rescue_haul_") or room == "star_vault"):
		where = 5
	if scene == "BlizzardHighlands" and (room.begins_with("rescue_flag") or room == "wind_chapel"):
		where = 5
	hover = -1
	select(course[stage])


# Unlike a chapter, a saddle has no prescribed order. Lay the exits
# on the actual beds and show the skier on the deck they occupy.
func prepare_saddle(world: Node2D, signs: Array, foot: Vector2, goal: Dictionary) -> void:
	places = []
	anchors = []
	_snow.clear()
	hover = -1
	where = -1
	stage = 0
	var offset := Vector2(87, -17)
	var unit := Vector2((size.x - offset.x * 2) / world.width, 0.319)
	_here = world.to_local(foot) * unit + offset
	for i in range(-1, world.strips.size()):
		var run := PackedVector2Array()
		for p: Vector2 in (world.bed if i < 0 else world.strips[i][2]):
			run.append(p * unit + offset)
		_snow.append(run)
	var first := 0
	for i in signs.size():
		var gate = signs[i]
		var stamp: Sprite2D = gate.post if not gate.survey else gate.survey.get_node("TwinPeaks")
		var name_: String = "日月石门" if gate.survey else gate.destination_name
		var tip_: String = gate.directions()
		if gate.is_open() and gate.name == goal.get("key", ""):
			first = i
			tip_ = goal.tip
		places.append([[stamp.texture, Ink.frame_rect(stamp)], name_, tip_, gate.is_open()])
		anchors.append(gate.position * unit + offset - Vector2(0, 30))
	course = [first]
	select(first)


func _draw_saddle() -> void:
	for run in _snow:
		draw_polyline(run, Color("#0a1824bd"), 7, true)
		draw_polyline(run, Color("#c6ddea"), 3, true)
	for i in places.size():
		var at: Vector2 = anchors[i]
		var bright := i in [chosen, hover]
		var open: bool = places[i][3]
		var tint := Color.WHITE if open else Color("#99aebd")
		var stamp: Array = places[i][0]
		var rect: Rect2 = stamp[1]
		var extent := rect.size * ((62.0 if bright else 54.0) / maxf(rect.size.x, rect.size.y))
		var sign := at
		if absf(at.x - _here.x) < 51 and absf(at.y + 30 - _here.y) < 58:
			sign.x += 45 if _here.x <= at.x else -45
		draw_texture_rect_region(stamp[0], Rect2(sign - extent * 0.5, extent), rect, tint)
		if not open: Ink.glyph(self, "lock", sign + Vector2(16, 11))
		var caption := at + Vector2(0, -43 if at.y < 150 else 72)
		_name(i, caption, bright, UI.IVORY if open else Color("#b6cede"))
	Ink.rider(self, _here - Vector2(0, 23), 1, 1.5)
	draw_line(_here - Vector2(13, 0), _here + Vector2(13, 0), GOLD, 3.5, true)


func _progress(act: int, room: String, ridge: bool) -> int:
	if act == 1:
		if GameManager.has_story_flag("post_sled_away"): return 4
		if GameManager.has_story_flag("post_sled_runner"): return 3
		if not ridge: return 0
		return 1 if room in ["fir_line", "post_yard"] else 2
	var jobs := preload("res://scripts/systems/AscentGuide.gd").WORK
	var work: Array = jobs[act]
	for i in range(work.size() - 1, -1, -1):
		if GameManager.has_story_flag(work[i][0]):
			return i + 3
	if not ridge: return 0
	return 1 if room in ["rime_tail", "horsehead", "nunatak", "weather_tower"] else 2


func pick(at: Vector2) -> int:
	for i in anchors.size():
		if Rect2(anchors[i] - Vector2(90, 77), Vector2(180, 180)).has_point(at):
			return i
	return -1


func select(index: int) -> void:
	if places.is_empty() or index < 0: return
	chosen = posmod(index, places.size())
	label = places[chosen][1]
	tip = places[chosen][2]
	section = "眼下" if chosen == course[stage] else "路书"
	if not _snow.is_empty():
		section = "通行" if places[chosen][3] else "未通"
	queue_redraw()


func browse(by: int) -> void:
	select(posmod(chosen + by, places.size()))


func _draw() -> void:
	if places.is_empty(): return
	if not _snow.is_empty():
		_draw_saddle()
		return
	for i in range(1, course.size()):
		var a: Vector2 = anchors[course[i - 1]]
		var b: Vector2 = anchors[course[i]]
		var bend := 20.0
		if course.size() == 5:
			bend = [-1, 28, -47, 140, -104][i]
		elif i == 4:
			bend = 32.0
		_thread(a, b, bend, i)
	for i in places.size():
		var at: Vector2 = anchors[i]
		var bright := i in [chosen, hover]
		var current: bool = i == course[stage]
		var tile = places[i][0]
		var icon := tile is String
		var sheet: Texture2D = OBJECTS[tile][0] if icon else HILLS
		var frame: Rect2 = OBJECTS[tile][1] if icon else REGIONS[tile]
		var height := 77.0 if icon else 142.0
		if bright: height += 12
		var extent := frame.size * height / maxf(frame.size.x, frame.size.y)
		var dim := Color.WHITE if bright or current or i == where else Color("#b8c8d7e3")
		draw_texture_rect_region(sheet, Rect2(at - extent * 0.5, extent), frame, dim)
		if where == i:
			Ink.rider(self, at + Vector2(-extent.x * 0.43, extent.y * 0.24), 1, 1.5)
		if bright or i == where or current:
			_name(i, at + Vector2(0, 77 if icon else 104), bright, UI.IVORY)


func _name(i: int, at: Vector2, bright: bool, tint: Color) -> void:
	var name_: String = places[i][1]
	var font := UI.title_face(name_)
	var px := 26 if bright else 23
	var width := font.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var baseline := (at + Vector2(-width * 0.5, 0)).round()
	draw_string_outline(font, baseline, name_, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color("#0c1b29"))
	draw_string(font, baseline, name_, HORIZONTAL_ALIGNMENT_LEFT, -1, px, GOLD if bright else tint)
	if chosen == i:
		draw_line(baseline + Vector2(6, 9), baseline + Vector2(width - 6, 9), GOLD, 1.5, true)


func _thread(a: Vector2, b: Vector2, bend: float, i: int) -> void:
	var points := PackedVector2Array()
	var pivot := a.lerp(b, 0.5) + Vector2.DOWN * bend * 2.0
	for j in range(2, 39):
		var f := j / 40.0
		points.append(a.lerp(pivot, f).lerp(pivot.lerp(b, f), f))
	draw_polyline(points, Color("#182734df"), 5.5, true)
	if i <= stage:
		draw_polyline(points, GOLD if i == stage else Color("#d7b985ae"), 2.5, true)
	else:
		for p in range(0, points.size(), 2):
			draw_circle(points[p], 1.8, Color(PAPER, 0.72), true, -1, true)
