extends RefCounted

const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Slate := preload("res://scripts/systems/WindwardSlate.gd")
const Lamp := preload("res://scripts/systems/WindLamp.gd")
const Line := preload("res://scripts/systems/SkyStrand.gd")
const Organ := preload("res://scripts/systems/WindOrgan.gd")
const Instrument := preload("res://scripts/patrol/WindInstrument.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const LAMPS := {2: 151, 5: 136, 6: 163}
const BRIDGES := {2: Span.TIMBER, 4: Span.GRANITE, 5: Span.MASONRY, 6: Span.TRESTLE}
const LINES := {2: [1476, Vector2(3920, 465), 97, 0.42], 5: [4226, Vector2(6760, 393), 86, 0.24]}
var organ: Organ
var _pipes: Instrument
var stations := {}
var lines := {}
var last := -1
var gust := preload("res://scripts/systems/FlagWind.gd").new()


static func deck(i: int, width: float) -> PackedVector2Array:
	var edge := PackedVector2Array([Vector2.ZERO])
	if i in BRIDGES:
		var grade: float = {2: -16, 4: 49, 5: -12, 6: 24}[i]
		for point in [Vector2(0.21,0), Vector2(0.30,0.23), Vector2(0.44,0.89),
				Vector2(0.50,1), Vector2(0.56,0.94), Vector2(0.7,0.29), Vector2(0.79,0)]:
			edge.append(point * Vector2(width, grade))
	edge.append(Vector2(width, 0))
	return edge


func span(ridge: Node2D, index: int) -> void:
	var bed: PackedVector2Array = ridge.profile
	var depth := 1110.0 - ridge.position.y
	var base := PackedVector2Array([Vector2(0, depth), Vector2(bed[-1].x, depth)])
	Span.span(ridge, BRIDGES[index], bed, base, -5, index == 6)
	if index in LAMPS:
		var kind := LAMPS.keys().find(index)
		stations[index] = Lamp.fit(ridge, kind, Land.foot(bed, LAMPS[index]))
	match index:
		2:
			Slate.bed(ridge, bed, 693, Slate.PINE, 280)
		4:
			Slate.bed(ridge, bed, 562, Slate.STRATA, 532, true)
			_pipes = Instrument.fit(ridge, bed, 198, Instrument.PIPES)
		5:
			Slate.bed(ridge, bed, 688, Slate.RUIN, 212)
		6:
			Instrument.fit(ridge, bed, 560, Instrument.BANNER)
			Slate.bed(ridge, bed, 393, Slate.PINE, 217, true)


func rig(run: Node2D) -> void:
	run.add_child(gust)
	for i in LINES:
		lines[i] = Line.rig_valley(run, i, LINES[i])
	organ = Organ.fit(run, _pipes, lines[5])


func reset() -> void:
	organ.reset()
	for lamp in stations.values():
		lamp.light(false)
	last = -1


func landed(i: int) -> void:
	if i in stations and not stations[i].lit:
		stations[i].light(true)
		last = maxi(last, i)


func restart() -> Vector2:
	return stations[last].global_position + Vector2(24, -30.5)


func flying() -> Line:
	for line in lines.values():
		if line._held: return line
	return null


# Use the actual moving deck while the rider is on it. Passing over a
# flag in mid-air does not advance the directions by another jump.
func _leg(run: Node2D, foot: Vector2) -> int:
	for lift in run._lifts:
		var i: int = String(lift.name).trim_prefix("Saddle").to_int()
		var platform: Vector3 = run.course[i]
		if absf(lift.position.x - foot.x) < platform.z * 0.5 + 8 and absf(lift.position.y - 10 - foot.y) < 9:
			return i
	if run.lit >= 0:
		return run.lit
	for i in range(run.course.size() - 1, 0, -1):
		if foot.x >= run.course[i].x: return i
	return 0


func _line_on(i: int, at: Vector2) -> bool:
	return lines.has(i) and lines[i].ready_to_fly() and at.x <= lines[i]._spool.x + 89


func course_goal(run: Node2D, here: Vector2) -> Dictionary:
	const Guide := preload("res://scripts/systems/AscentGuide.gd")
	var foot := run.to_local(here) + Vector2.DOWN * 24
	var line := flying()
	if line:
		var aim := Guide.point(run.to_global(line._end), "跟着纸龙", "按住跳跃飞到尽头，松手就会落下。", "reel")
		aim.action = "jump"
		if not line._hit and foot.x < line._halo.x:
			aim = Guide.point(run.to_global(line._halo), "金环", "别松跳跃，按住刹车收线升高，穿过金环。", "reel")
			aim.action = "brake"
		return aim
	var i := _leg(run, foot)
	if i == 4 and foot.x <= organ.position.x + 145 and not organ.line.ready_to_fly():
		var note := Guide.point(organ.global_position, "风管", "吹响风管，日轮灯旁就能搭纸龙。也能从桥尾继续跳。", "work")
		note.picture = [Instrument.Plate, Instrument.CROPS[Instrument.PIPES]]
		return note
	if _line_on(i, foot):
		var tip := "在线轴边按住跳跃，借纸龙去日轮灯。也能沿桥向右，从旗边跳到升降台。"
		if i == 5:
			tip = "跳起抓纸龙，刹车升高穿金环可直达守风台。走桥也能向右跳到白鹤灯。"
		var post := Guide.point(lines[i].to_global(lines[i]._spool), "纸龙线轴", tip, "reel")
		post.action = "jump"
		return post
	var n := mini(i + 1, run.course.size() - 1)
	var next: Vector3 = run.course[n]
	var site := Vector2(next.x + next.z * 0.36, next.y)
	var label := "下一面旗"
	var hint := "在青旗旁向右长跳，落地就刹车。"
	var icon := "flag"
	if run._moving(n):
		site = run.get_node("Saddle%d" % n).position + Vector2.UP * 10
		label = "升降台"
		hint = "在青旗旁向右长跳，落到升降台就刹车。"
		icon = "lift"
	elif n in LAMPS:
		label = Lamp.LABELS[LAMPS.keys().find(n)]
		hint = "向右跳到灯架旁的长桥。落稳后灯亮，失足就能从这里重试。"
		site = run.to_local(stations[n].global_position) + Vector2.UP * 6
	elif run._moving(i):
		hint = "从升降台右侧起跳，向右落到雪台。"
	elif n == run.course.size() - 1:
		label = "守风台"
		hint = "从青旗向右跳。木门回营地，最右的石门通往巫师的礼堂。"
	var step := Guide.point(run.to_global(site), label, hint, icon)
	if n in LAMPS:
		step.picture = [Lamp.PLATE, Lamp.FRAMES[LAMPS.keys().find(n)]]
	return step


func on_slope(run: Node2D, foot: Vector2, guide: Node) -> void:
	var line := flying()
	if line:
		if not line._hit and foot.x < line._halo.x:
			guide.fork(line, "brake", "别松跳跃，刹车升高穿金环")
		elif line._hit:
			guide.fork(line, "jump", "抓紧纸龙，直达守风台" if line._long else "抓紧纸龙，到日轮灯换线")
		return
	if not run.rider.is_on_floor(): return
	var i := _leg(run, foot)
	var d: Vector3 = run.course[i]
	if i == run.course.size() - 1:
		if not GameManager.has_story_flag("boss2_defeated"):
			guide.fork(run, "move_right", "向右进石门，挑战风门巫师")
		return
	if i in LAMPS and absf(foot.x - d.x - LAMPS[i]) < 96 and run._started:
		guide.fork(run, "move_right", "灯亮了，失足就回到这里")
	elif _line_on(i, foot):
		if foot.x < lines[i]._spool.x - 118:
			guide.fork(run, "move_right", "前方的线轴能搭纸龙")
		else:
			guide.fork(run, "jump", "按住跳跃抓纸龙，或沿桥向右")
	elif i == 4 and absf(foot.x - organ.position.x) < 368 and organ.line.ready_to_fly():
		guide.fork(run, "move_right", "下一座桥上能搭纸龙")
	elif run._moving(i):
		guide.fork(run, "jump", "到台面右侧，向右长跳")
	elif run._moving(i + 1):
		guide.fork(run, "jump", "从青旗向右长跳上升降台")
	elif i <= 1:
		guide.fork(run, "jump", "青旗边向右长跳，落地刹车")
	elif i == 6:
		guide.fork(run, "move_right", "过桥到青旗，向右跳")
