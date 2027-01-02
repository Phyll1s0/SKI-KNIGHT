extends RefCounted

# One set of live bearings for the map and the slope. Looking up a route
# neither reveals a secret room nor writes a story or discovery flag.
const Road := preload("res://scripts/patrol/LampRoad.gd")
const WORK := {
	1: [
		["post_sled_runner", "sled_shop", "松木滑木", "跳上木匠的台子，按住取出滑木。"],
		["post_sled_away", "post_yard", "邮橇", "在木架旁装回滑木。"],
	],
	2: [
		["rime_gauge", "standpipe", "水位弧尺", "跳上守水人身旁的冰台，按住取出弧尺。"],
		["rime_inlet", "head_gate", "上游沉闸", "在风柱里起跳，把弧尺嵌入上方的闸轮。"],
		["rime_raised", "horsehead", "分流闸", "回到分流塔，压下闸柄。"],
		["rime_balanced", "loop_pool", "分水闸", "乘升降台到上层，扳开池顶的闸。"],
	],
	3: [
		["abbey_vane", "wind_vane_room", "风车叶柄", "登上旗手身旁的木台，按住取下叶柄。"],
		["wind_pivot_free", "sail_spindle", "回转轴", "跳上木台，把叶柄装进轴心。"],
		["abbey_veered", "weather_tower", "风塔", "转动风塔，把风送到钟顶。"],
		["wake_bell_moving", "singing_roof", "钟顶旗索", "搭升降台上去，提旗撞钟。"],
	],
	4: [
		["chime_tongue", "ladle_yard", "吊钟的钟舌", "按住取出钟舌。击退守卫后，轻按就能拿。"],
		["foundry_test_note", "clockwell", "井底校音台", "把钟舌放到校音台上试音。"],
		["fault_reversed", "chain_drum", "吊钟", "挂起钟舌，让回链转动。"],
	],
	5: [
		["moon_vernier", "last_orbit", "月台游标", "按住取出游标。击退守卫后，轻按就能拿。"],
		["focus_halo", "east_eye", "东目镜", "装上游标，对准月影。"],
		["lunar_drive", "axle_ledge", "极轴刻度盘", "转动刻度盘，让两弯月合轨。"],
		["moon_descender", "wane_dock", "缺月渡", "转动月盘，把桥放下。"],
	]
}
const TO_USE := {
	"post_sled_runner": "按住开箱取滑木。松手会停下，受击后可以重试。",
	"rime_gauge": "按住开箱取弧尺。躲过守水人的一击再开也行。",
	"rime_inlet": "把弧尺嵌入闸轮，放水后向左回分流塔。",
	"rime_balanced": "扳开池顶的闸。",
	"abbey_vane": "按住开箱取叶柄。受击后可以重试。",
	"wind_pivot_free": "把叶柄装进轴心。",
	"wake_bell_moving": "提旗撞钟。"
}
const FIRST_LOOK := {"post_yard": "post_sled_away", "horsehead": "rime_raised", "weather_tower": "abbey_veered"}
const SUMMITS := {
	1: ["融冰营地", "穿过尽头的山门，去找运药的人。"],
	2: ["东风鞍口", "回到气球旁的鞍口，再从井门下去。"],
	3: ["折风岬", "回到折风岬，穿过旗门。"],
	4: ["重链锁室", "回到重链锁室，再进石门就到铸锁炉心。"],
	5: ["雪冠山门", "回到雪冠山门，再从旗门进悬星旗脊。"],
}


static func point(at: Vector2, title: String, tip: String, symbol := "cave", key := "") -> Dictionary:
	return {"at": at, "title": title, "tip": tip, "symbol": symbol, "key": key}


static func _fitting(book, room: Dictionary, job: Array) -> Dictionary:
	for stop in room.stops:
		if stop.flag == job[0]:
			var at: Vector2 = room.origin + book.stop_seat(room, stop).origin
			return point(at, job[2], job[3], "work", job[0])
	return {}


# Only show the launch while standing below it. Once on the ledge the
# handle, not a place in the valley, is the next action again.
static func _boarding(book, room: Dictionary, here: Vector2, sign: Dictionary) -> void:
	if not TO_USE.has(sign.key):
		return
	var use: String = TO_USE[sign.key]
	var feet: Vector2 = here - room.origin + Vector2.DOWN * 24
	var delta: Vector2 = feet + room.origin - sign.at
	if absf(delta.y) <= 43 and absf(delta.x) <= 99:
		sign.tip = use
		return
	const Seeds := preload("res://scripts/patrol/SaplingPass.gd")
	if sign.key == "post_sled_runner" and Seeds.bench(book, room, feet, sign):
		return
	const Snow := preload("res://scripts/patrol/Relief.gd")
	for stop in room.stops:
		if stop.flag != sign.key or not stop.has("section"):
			continue
		# The far rim of a basin can be as high as the handle across it.
		# Follow the actual floor down to the lift or draft from that rim.
		if feet.y < stop.place.y + 48 and absf(Snow.foot(room.ground, feet.x).y - feet.y) > 16:
			continue
		var slope: Dictionary = room.sections[stop.section]
		if not slope.has("landing") or slope.landing.distance_to(stop.place) > 46:
			continue
		var place: Vector2
		var name_ := ""
		var note := ""
		var press := ""
		if slope.has("steps"):
			var low: Vector2 = slope.steps[0]
			var right: bool = stop.place.x > low.x
			var over := "向右" if right else "向左"
			var side := "左" if right else "右"
			if feet.y < low.y + 46 and absf(feet.x - low.x) < 232:
				sign.tip = "从矮台边" + over + "跳上高台。" + use.get_slice("。", 0) + "。"
				sign.action = "jump"
				sign.second = over
				return
			place = Snow.foot(room.ground, low.x)
			name_ = "矮台下"
			press = "jump"
			note = "到" + sign.title + side + "边的矮台下，刹车跳上去。再" + over + "跳上高台。"
		elif slope.has("lower") and slope.act == book.WINCH:
			place = slope.lower
			name_ = "升降台"
			note = "在下层等升降台。到顶后往右滑，" + use
		elif room.has("weir") and room.weir.flag == sign.key:
			var end: Vector2 = slope.bridge[-1]
			press = "jump"
			if feet.x > end.x - 258:
				place = Snow.foot(room.ground, end.x - 54)
				name_ = "桥头"
				note = "到冰桥右端向左起跳，沿桥面滑到闸轮。落到桥下就去找风柱。"
			else:
				place = room.weir.seat
				name_ = "风柱"
				note = "走到闸轮右下方的风柱里，松开刹车起跳。升高后向左落。"
		else:
			return
		sign.approach = room.origin + place
		sign.boarding = name_
		sign.tip = note
		sign.action = press
		return


# Show which side to approach without opening the map. The mark is stable
# while airborne. A landing on a tread changes it even after a vertical jump.
static func at_foot(world, rider: CharacterBody2D, sign: Dictionary) -> void:
	if not rider.is_on_floor() or not rider.can_take_trail_action():
		return
	var here := rider.global_position
	if sign.has("second"):
		if absf(here.x - sign.at.x) < 683:
			world.lesson.fork(world.active, "jump", sign.second + "跳上高台")
		return
	if not sign.has("approach"):
		return
	var gap: float = sign.approach.x - here.x
	if absf(gap) > (1080 if sign.boarding == "矮台下" else 807):
		return
	var side := "向左" if gap < 0 else "向右"
	match sign.boarding:
		"矮台下":
			if absf(gap) < 99:
				world.lesson.fork(world.active, "brake_jump", "刹车起跳，先上矮台")
			else:
				world.lesson.fork(world.active, "move", side + "到矮台下，刹车起跳")
		"桥头":
			world.lesson.fork(world.active, "jump", "到桥头向左跳，上桥找闸轮")
		"风柱":
			world.lesson.fork(world.active, "jump", "风柱里起跳，向左上桥" if absf(gap) < 122 else side + "找风柱")
		"升降台":
			var riding: bool = here.y + 48 < sign.approach.y and absf(gap) < 136
			if riding or absf(gap) < 102:
				world.lesson.fork(world.active, "brake", "等升降台到顶，再往右")
			else:
				world.lesson.fork(world.active, "move", side + "搭升降台")


static func _door(world, gate: Dictionary, job: Dictionary) -> Dictionary:
	var room: Dictionary = world.active.route
	var dest: Dictionary = world.book.routes[gate.target]
	var lit: bool = gate.has("lamp") or gate.has("lantern")
	var label: String = dest.name
	var tip := "穿过红绸门，去" + label + "。" if lit else "从这里去" + label + "。"
	if gate.has("turn"):
		tip = "沿台阶折回，上层的门通往" + label + "。"
	if gate.target == "timber_cut" and lit:
		tip = "从这里进横锯林，在狐狸窝右边找红绸门。"
	elif gate.target == "post_yard" and room.id == "fir_line" and lit and not GameManager.has_story_flag("post_sled_away"):
		tip = "进红绸门，到分拨场查看邮橇。"
	elif gate.target == "sled_shop" and lit:
		tip = "走桥下的红绸门去匠铺。进门后往左滑。"
	elif gate.target == "white_mail" and lit and not GameManager.has_story_flag("post_sled_delivered") \
			and not GameManager.has_story_flag("forest_post_passed"):
		tip = "牵着邮橇往右滑，穿红绸门去白信坡。"
	elif gate.target == "horsehead" and room.id == "rime_tail" and lit and not GameManager.has_story_flag("rime_raised"):
		tip = "进红绸门，到分流塔查看闸柄。"
	elif gate.target == "weather_tower" and room.id == "nunatak" and lit and not GameManager.has_story_flag("abbey_veered"):
		tip = "进红绸门，去塔下看风轮。"
	elif gate.returning:
		tip = "从这里折回" + label + "，再去找" + job.title + "。"
	var result := point(room.origin + gate.place, label, tip, "lamp" if lit else "cave", gate.get("lamp", gate.target))
	result.target = gate.target
	result.job = job.key
	return result


# Travel time depends mostly on which landing you arrive at. A room-only
# shortest path chooses the far end of a valley over a nearby return door.
static func _first_pass(world, here: Vector2, goal: String, job: Dictionary) -> Dictionary:
	var book = world.book
	var start: Dictionary = world.active.route
	var frontier := [{"room": start.id, "at": here, "cost": 0.0, "entry": {}, "onward": {}}]
	var best := {}
	var finish := INF
	var result := {}
	while not frontier.is_empty():
		var i := 0
		for j in range(1, frontier.size()):
			if frontier[j].cost < frontier[i].cost: i = j
		var step: Dictionary = frontier.pop_at(i)
		if step.cost >= finish:
			break
		if step.room == goal:
			var end: float = step.cost + step.at.distance_to(job.at)
			if end < finish:
				finish = end
				result = step
			continue
		var source: Dictionary = book.routes[step.room]
		for gate in source.ports:
			if not book.routes.has(gate.target) or not gate.has("peer"):
				continue
			if not gate.lock.is_empty() and not GameManager.has_story_flag(gate.lock):
				continue
			var dest: Dictionary = book.routes[gate.target]
			if dest.hidden and not GameManager.is_room_discovered(world.scene_file_path, dest.id):
				continue
			if source.category == book.MAIN and dest.category != book.MAIN:
				continue
			if source.id == start.id:
				var door = world.active.gates.get(gate.get("lamp", gate.target))
				if not is_instance_valid(door) or not door.visible or door.locked():
					continue
			var cost: float = step.cost + step.at.distance_to(source.origin + gate.place) + 625
			var key := Vector2(gate.peer)
			if cost >= best.get(key, INF) or cost >= finish:
				continue
			best[key] = cost
			frontier.append({"room": gate.target, "at": gate.peer, "cost": cost,
					"entry": gate if step.entry.is_empty() else step.entry,
					"onward": gate if not step.entry.is_empty() and step.onward.is_empty() else step.onward})
	return result


# Follow one more landing only when the player asks for a map. A gate
# can have two mouths on different levels, so use its actual peer rather
# than the centre of the destination or the closest door back.
static func _beyond(world, gate: Dictionary, onward: Dictionary, job: Dictionary) -> Dictionary:
	var book = world.book
	var room: Dictionary = book.routes[gate.target]
	var here: Vector2 = gate.peer
	var task := job.duplicate()
	if not onward.is_empty():
		task = point(room.origin + onward.place, book.routes[onward.target].name, "穿过下一道门。", "cave")
		if onward.has("lamp") or onward.has("lantern"):
			task.tip = "沿雪道找发亮的红绸门。"
	var initial: String = FIRST_LOOK.get(room.id, "")
	if not initial.is_empty() and not world.examined.has(room.id) and not GameManager.has_story_flag(initial) \
			and not GameManager.has_story_flag(WORK[book.chapter][0][0]):
		var name_: String = Road.FIXTURES[initial][0]
		var stop := _fitting(book, room, [initial, room.id, name_, "先查看" + name_ + "，弄清缺什么。"])
		if not stop.is_empty() and here.x <= stop.at.x + 206:
			task = stop
	if room.id == "white_mail" and gate.has("lamp") and not GameManager.has_story_flag("post_sled_delivered") \
			and not GameManager.has_story_flag("forest_post_passed"):
		return {"title":"收信人", "tip":"向右牵橇到桥头。想取信，就在两段断桥前连跳。"}
	_boarding(book, room, here - Vector2.DOWN * 24, task)
	var next: Vector2 = task.get("approach", task.at)
	var go := "就在落脚处。" if absf(next.x - here.x) < 116 else ("向左。" if next.x < here.x else "向右。")
	return {"title":task.title, "tip":go + task.tip}


static func ridge(world, here: Vector2, preview := false) -> Dictionary:
	var book = world.book
	if not is_instance_valid(world.active) or not WORK.has(book.chapter):
		return {}
	var room: Dictionary = world.active.route
	var row: Array = WORK[book.chapter]
	if FIRST_LOOK.has(room.id) and not world.examined.has(room.id) \
			and not GameManager.has_story_flag(row[0][0]) and not GameManager.has_story_flag(FIRST_LOOK[room.id]):
		var key: String = FIRST_LOOK[room.id]
		var name_: String = Road.FIXTURES[key][0]
		var local := _fitting(book, room, [key, room.id, name_, "先查看" + name_ + "，弄清缺什么。"])
		if not local.is_empty() and here.x <= local.at.x + 206:
			return local
	const Handover := preload("res://scripts/patrol/FirstDelivery.gd")
	if room.id == "white_mail" and Handover.underway():
		var post := world.active.get_node_or_null("Postmistress") as Node2D
		if post:
			return point(post.global_position, "收信人", "牵着红橇滑到桥头。上桥取信，或沿桥下直接送橇。", "work", "post_delivery")
	var goal: String = book.last
	var sign := point(book.routes[goal].origin + book.base(book.routes[goal], book.RIGHT),
			SUMMITS[book.chapter][0], SUMMITS[book.chapter][1], "lamp", "east")
	if not GameManager.has_story_flag(book.summit_flag):
		for part: Array in row:
			if GameManager.has_story_flag(part[0]):
				continue
			goal = part[1]
			if room.id in ["wheel_loft", "wind_clutch", "empty_cage", "ring_seat"] and world.active.marks.has(part[0]):
				goal = room.id
			sign = _fitting(book, book.routes[goal], part)
			if room.id == "horsehead" and part[0] == "rime_raised":
				var water := world.active.get_node_or_null("SluiceReturn") as Node2D
				var crossing: Dictionary = water.crossing(here + Vector2.DOWN * 24) if water else {}
				if crossing.get("kind") == "press" or crossing.get("aboard", false):
					sign.tip = crossing.tip
					sign.action = crossing.action
				elif here.x < sign.at.x - 90:
					sign.tip = "分流闸在右边，回到轮子旁扳动闸柄。"
				elif not crossing.is_empty() and here.x >= crossing.at.x - 196:
					sign.tip = "沿地面向左压闸。也可以试试" + crossing.title + "。"
				else:
					sign.tip = "沿地面向左滑，到大轮子旁扳动闸柄。"
			break
	if sign.is_empty():
		return sign
	if goal == room.id:
		_boarding(book, room, here, sign)
		if sign.key == "abbey_veered":
			var cable := world.active.get_node_or_null("TwinSails/TowerLine") as Node2D
			if cable: cable.guide(sign, preview)
		if sign.key == "wake_bell_moving":
			var duet := world.active.get_node_or_null("RoofDuet") as Node2D
			if duet: duet.guide(sign, preview)
		return sign
	var turn := _first_pass(world, here, goal, sign)
	if turn.is_empty(): return {}
	var direction := _door(world, turn.entry, sign)
	if preview:
		direction.beyond = _beyond(world, turn.entry, turn.onward, sign)
	return direction
