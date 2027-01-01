extends RefCounted

# Work in progress is derived from the two ends of the trip. No new
# inventory counter, completion requirement or save migration.
const Pass := preload("res://scripts/patrol/PassBook.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const FIELD := "res://assets/generated/foregrounds/workshop_stock.png"
const BENCH := "res://assets/generated/foregrounds/workshop_parts.png"
const PUNCH := Rect2(131, 524, 259, 438)
const CAST := Rect2(524, 510, 458, 465)
# Name, installed flag, pickup prompt, illustration.
const PARTS := {
	"north_resin": ["松脂", "winter_wax", "舀松脂", Rect2(11, 71, 429, 341)],
	"heart_oil": ["树油", "winter_wax", "接树油", Rect2(561, 6, 237, 422)],
	"sun_tree_tap": ["树蜡", "winter_wax", "刮树蜡", Rect2(911, 44, 390, 370)],
	"red_pigment": ["朱砂", "rill_race", "取朱砂", Rect2(1339, 38, 419, 374)],
	"brass_joint": ["铜轴销", "east_wheel", "取轴销", Rect2(466, 457, 395, 413)],
	"red_bobbin": ["红纱", "ready_loom", "抽红纱", Goods.SPOOL],
	"ash_shuttle": ["木梭", "ready_loom", "取木梭", Goods.SHUTTLE],
	"cotton_reel": ["鸢线", "rescue_kite", "接鸢线", Goods.REEL],
	"reed_stopper": ["短铜管", "whistle_free", "抽铜管", Goods.PIPE],
	"foundry_stamp": ["冲头", "ore_tally", "取冲头", PUNCH],
	"sun_brace": ["日模", "molten_gold", "起日模", CAST],
	"sun_seed": ["铜瞳", "iris_set", "拾铜瞳", Rect2(27, 451, 391, 416)],
	"gather_brass": ["早星镜", "dawn_light", "取早星镜", Rect2(888, 483, 438, 367)],
	"night_lens": ["裂纹镜片", "dusk_light", "起镜片", Goods.LENS],
	"moon_dust": ["月影镜", "sky_east", "取月影镜", Rect2(1361, 460, 376, 409)],
	"polar_film": ["极光棱镜", "sky_west", "取棱镜", Goods.PRISM],
}
# Leave the address out of the pack until the skier has stood at that
# exact receiver. A second ingredient never puts a second pin on the map.
const PLACES := {
	"winter_wax": ["ForestPost", "long_wick", "蜡线吊桥", "集齐树油、松脂和树蜡，再点炉。"],
	"rill_race": ["RimeWorks", "press_gate", "冰压百叶", "填进浮子的凹槽，再开百叶。"],
	"east_wheel": ["WindAbbey", "east_cloth", "日出东翼", "插回东翼的帆轴。"],
	"ready_loom": ["WindAbbey", "bright_loom", "日织堂", "把红纱穿过木梭，装上织机。"],
	"rescue_kite": ["WindAbbey", "paper_wing", "天灯垭口", "用来放飞救援的纸鸢。"],
	"whistle_free": ["ChimeFault", "high_court", "银簧堂", "装回高音风箱。"],
	"ore_tally": ["ChimeFault", "blue_log", "蓝铜签库", "在矿车的铜签上压出山纹。"],
	"molten_gold": ["ChimeFault", "flame_basin", "融金槽", "放入熔炉，浇铸日轮。"],
	"iris_set": ["ChimeFault", "eclipse_room", "黑日工坊", "嵌进铜镜中央的凹槽。"],
	"dawn_light": ["MoonTraverse", "morning_glass", "早星楼", "装到观测东天的望远镜上。"],
	"dusk_light": ["MoonTraverse", "evening_glass", "昏星楼", "装到观测西天的望远镜上。"],
	"sky_east": ["MoonTraverse", "white_bow", "白虹窗", "给东侧的镜筒遮光。"],
	"sky_west": ["MoonTraverse", "snow_glass", "极光镜架", "装上西侧镜架，合拢两束光。"],
}


static func icon(id: String) -> AtlasTexture:
	var entry: Array = PARTS[id]
	var art := AtlasTexture.new()
	if entry[3] is Rect2:
		art.atlas = load(BENCH if id in ["foundry_stamp", "sun_brace"] else FIELD)
		art.region = entry[3]
	else:
		art.atlas = Goods.WIND if entry[3] >= Goods.FAN else Goods.IMAGE
		art.region = Goods.DETAIL[entry[3]]
	art.filter_clip = true
	return art


static func stamp(job: String) -> String:
	return "fit/" + job


static func description(id: String) -> String:
	var job: String = PARTS[id][1]
	var place: Array = PLACES[job]
	var scene := "res://scenes/maps/%s.tscn" % place[0]
	if GameManager.chart_has_room(scene, place[1]) and GameManager.sighted_places.get(scene, {}).has(stamp(job)):
		return place[2] + "\n" + place[3]
	return place[3]


static func parts_for(item: Dictionary) -> Array[String]:
	var parts: Array[String] = []
	if not PLACES.has(item.flag):
		return parts
	for id: String in PARTS:
		if PARTS[id][1] == item.flag and (item.get("needs", "") == id or id in item.get("requires", [])):
			parts.append(id)
	return parts


# The action line offers one missing piece. It can name the precise
# hillside only if the skier has seen that shelf, never from the floor.
static func missing(item: Dictionary, hill) -> String:
	for id in parts_for(item):
		if GameManager.has_story_flag(id):
			continue
		var scene: String = hill.world.scene_file_path
		for room: Dictionary in hill.book.routes.values():
			if not GameManager.chart_has_room(scene, room.id):
				continue
			for stop in room.stops:
				if stop.flag != id:
					continue
				var seat := Pass.stop_seat(room, stop).origin
				if GameManager.chart_shows(scene, room.id, room.origin + seat):
					return room.name + "　" + PARTS[id][2]
		return "还缺" + PARTS[id][0]
	return ""
