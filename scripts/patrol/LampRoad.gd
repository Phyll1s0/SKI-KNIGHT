extends RefCounted

# A return to the same working yard changes which lamp is lit. The longer
# mail, canal and roof runs still reach every old camp and collection route.
const Land := preload("res://scripts/patrol/Relief.gd")
const TRACKS := {
	1: [
		["fir_line", 3790, "post_yard", 9650],
		["timber_cut", 6740, "sled_shop", 18510],
		["sled_shop", 13140, "post_yard", 10260, "post_sled_runner"],
		["post_yard", 15460, "white_mail", 17960, "post_sled_away"],
	],
	2: [
		["rime_tail", 4170, "horsehead", 3175],
		["horsehead", 6480, "standpipe", 18250],
		["standpipe", 13820, "head_gate", 17870, "rime_gauge"],
		["head_gate", 12740, "horsehead", 10010, "rime_inlet"],
		["horsehead", 3760, "loop_pool", 6550, "rime_raised"],
		["loop_pool", 12920, "silt_mouth", 22120, "rime_balanced"],
	],
	3: [
		["nunatak", 3660, "weather_tower", 11140],
		["weather_tower", 14690, "wind_vane_room", 11820],
		["wind_vane_room", 17270, "sail_spindle", 19940, "abbey_vane"],
		["sail_spindle", 14260, "weather_tower", 18450, "wind_pivot_free"],
		["weather_tower", 11910, "singing_roof", 14580, "abbey_veered"],
		["singing_roof", 22850, "wake_arch", 24410, "wake_bell_moving"],
	],
}
const STOPS := {
	"post_sled_runner": "先去滑木匠铺，取回松木滑木。",
	"post_sled_away": "先把滑木装回分拨场的邮橇。",
	"rime_gauge": "缺一把弧尺。在雪压立管的高台上。",
	"rime_inlet": "把弧尺嵌进上游沉闸，放水。",
	"rime_raised": "先去分流塔压闸，给环池送水。",
	"rime_balanced": "环池上方有座分水闸，先把它扳开。",
	"abbey_vane": "先去换叶台的高处拿叶柄。",
	"wind_pivot_free": "先在回转轴廊装上叶柄。",
	"abbey_veered": "先转动双向风塔，给钟顶送风。",
	"wake_bell_moving": "先登上钟顶，提旗撞钟。",
}


# A short answer stays at the fitting until the rider turns the page or
# skis away. Each one names the first real landmark on the way to the part.
const FIXTURES := {
	"post_sled_away": ["邮橇", "装上滑木", "橇底缺根松木滑木。穿过右边的门去横锯林。\n过了狐狸窝，桥下的红绸门就是滑木匠铺。"],
	"rime_inlet": ["上游沉闸", "嵌入弧尺", "闸轮缺一把水位弧尺。去雪压立管，登上守水人旁的冰台。"],
	"rime_raised": ["分流闸", "压下闸柄", "上游还没来水。去雪压立管的高处，先取水位弧尺。\n把弧尺装进上游沉闸，再回来压闸。"],
	"rime_balanced": ["环池水闸", "分水", "水轮没转。先去冰堰分流塔压闸。"],
	"wind_pivot_free": ["回转轴", "装上叶柄", "轴心空了。去换叶台，找旗手看守的风车叶柄。"],
	"abbey_veered": ["风塔", "转向钟顶", "风轮缺了叶柄。去换叶台，找红帆旗手。\n拿到叶柄后，去回转轴廊装好，再回来转动风塔。"],
	"wake_bell_moving": ["钟顶旗索", "提旗撞钟", "帆还是垂着的。先回双向风塔，把风送到钟顶。"],
}


static func check_fitting(device) -> void:
	var key: String = device.data.flag
	var clue: Array = FIXTURES[key]
	var instruction: String = clue[2]
	match key:
		"rime_raised":
			if GameManager.has_story_flag("rime_gauge"):
				instruction = "弧尺已经拿到了。先去上游沉闸把它嵌进闸轮。"
			elif device.get_parent().route.id == "horsehead":
				instruction = "上游还没来水。右手的红绸门通往雪压立管。\n去高处取弧尺，装进上游沉闸，再回来压闸。"
		"abbey_veered":
			if GameManager.has_story_flag("abbey_vane"):
				instruction = "叶柄还在身上。去回转轴廊，把它装进轴心。"
	var hill := device.get_parent() as Node2D
	hill.world.examined[hill.route.id] = true
	hill.world.guide_lamps()
	device.read_aloud(device.rider, clue[0], instruction)


static func install(book) -> void:
	if book.chapter == 1:
		for port in book.routes.post_yard.ports:
			if port.target == "timber_cut":
				port.lantern = true
		for port in book.routes.timber_cut.ports:
			if port.target == "post_yard":
				port.lantern = true
	for row in TRACKS.get(book.chapter, []):
		var a: Dictionary = book.routes[row[0]]
		var b: Dictionary = book.routes[row[2]]
		var first := Land.foot(a.ground, row[1])
		var second := Land.foot(b.ground, row[3])
		var lock: String = row[4] if row.size() > 4 else ""
		_place(book, a, first, b, second, lock, false)
		_place(book, b, second, a, first, lock, true)


# Ports may share a destination with a distant mountain pass. Neither side
# can turn on the other by walking through it. Only the real fitting can.
static func _place(book, source: Dictionary, sill: Vector2, far: Dictionary,
		landing: Vector2, lock: String, returning: bool) -> void:
	var port: Dictionary = book._connection(source, sill, far, landing, lock)
	port.lamp = "lamp_" + far.id
	port.returning = returning
	port.hint = STOPS.get(lock, "")
	var edge: Dictionary = source.exits[-1]
	edge.id += "_lamp"
	edge.lamp = port.lamp
	edge.kind = "shortcut"
