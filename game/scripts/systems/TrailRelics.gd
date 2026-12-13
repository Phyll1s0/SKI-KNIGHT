extends RefCounted

# The same silhouettes appear at the source, on the mechanism and in the tailor's book.
const SHEET := preload("res://assets/generated/foregrounds/guide_parts.webp")
enum {
	MATCHES,
	CLASP,
	PIN,
	GEAR,
	WOOL,
	COPPER,
	CLOTH,
	PATTERN,
	SHOE,
	DIAL,
	VANE,
	FORK,
	SATCHEL,
	PRISM,
	TONGUE,
	SEXTANT
}
const PARTS := [
	Rect2(22, 21, 269, 285),
	Rect2(334, 21, 287, 282),
	Rect2(658, 20, 257, 285),
	Rect2(956, 20, 278, 278),
	Rect2(12, 334, 294, 271),
	Rect2(362, 332, 235, 288),
	Rect2(632, 327, 299, 283),
	Rect2(962, 323, 270, 290),
	Rect2(27, 630, 262, 305),
	Rect2(333, 636, 265, 292),
	Rect2(636, 637, 289, 263),
	Rect2(1030, 629, 140, 304),
	Rect2(14, 956, 289, 267),
	Rect2(370, 945, 200, 293),
	Rect2(690, 946, 161, 291),
	Rect2(944, 943, 298, 292)
]
const MATCH_FLAG := "cirque_matches"
const CLASP_FLAG := "old_gallery_guard_broken"
const PIN_FLAG := "cirque_haul_pin"
# Items still visible before release carry a short diegetic clue, not a route marker.
const SEALS := {
	"moon_vernier": ["orbit_watcher", "察看星盘", "两道月影", "守夜人的手指还压在游标上。"],
	"chime_tongue": ["ladle_master", "察看钟舌", "工钳没有松开", "监工在听炉子里的回声。"],
	"abbey_vane": ["vane_sentinel", "察看铜套", "叶柄仍被红绳牵着", "旗手的手势停在半空。"],
	"rime_gauge": ["rime_pipe_watch", "察看弧尺", "冻在扣环里的弧尺", "水管守卫扣着另一半。"],
	MATCH_FLAG: [CLASP_FLAG, "察看锡盒", "锁着的锡盒", "锁眼是旧巡山廊守卫的徽记。"],
	"post_sled_runner": ["post_courier_relief", "察看滑木", "铃绳缠住了滑木", "另一头系在守邮人腰上。"],
}
const FABRIC := ["coat_batting", "coat_copper", "coat_oilskin"]
const CLUES := ["炭窑烘袋廊", "融水量台", "云上测风所"]
const GOODS := {
	"moon_vernier": [SEXTANT, "月台游标", "游标背面的刻度，在东边的目镜里才看得清。"],
	"chime_tongue": [TONGUE, "吊钟的钟舌", "配重上还铸着校音台的记号。"],
	"abbey_vane": [VANE, "风车叶柄", "黄铜套里缠着细帆绳。"],
	"abbey_prism": [PRISM, "折光棱镜", "朝向矿灯，能把光送进井里。"],
	"rime_gauge": [DIAL, "水位弧尺", "尺背积着上游沉闸的蓝泥。"],
	CLASP_FLAG: [CLASP, "巡山铜扣", "扣背刻着红帐篷。"],
	MATCH_FLAG: [MATCHES, "封蜡火柴", "盒盖上烫着气球的印子。"],
	PIN_FLAG: [PIN, "红绳索销", "铜环上留着斜井的油渍。"],
	"post_sled_runner": [SHOE, "松木滑木", "两枚铜眼，正是药橇底下缺的那副。"],
	"post_winch_gear": [GEAR, "回转齿轮", "齿尖还挂着绞盘上的红松屑。"],
	"coat_batting": [WOOL, "烘袋绒", "邮袋的夹层，抖开还有松香味。"],
	"coat_copper": [COPPER, "暖铜线", "炉工拆下的，能把热送到指尖。"],
	"coat_oilskin": [CLOTH, "星纹风布", "原是测风员挡雪的罩布。"],
}


static func icon(part: int) -> AtlasTexture:
	var result := AtlasTexture.new()
	result.atlas = SHEET
	result.region = PARTS[part]
	result.filter_clip = true
	return result


static func mount(host: Node2D, part: int, point: Vector2, height: float) -> Sprite2D:
	var image := Sprite2D.new()
	image.texture = icon(part)
	image.position = point
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	image.scale = Vector2.ONE * height / image.texture.get_height()
	host.add_child(image)
	return image


static func lay(parent: Node2D, key: String, name: String, sole: Vector2) -> Area2D:
	var cache = load("res://scenes/systems/HiddenCache.tscn").instantiate()
	cache.name = name
	cache.position = sole + Vector2.UP * 23
	cache.cache_id = key
	cache.cache_title = GOODS[key][1]
	cache.cache_description = GOODS[key][2]
	cache.prompt_action_text = cache.cache_title
	cache.interaction_radius = 79
	cache.contributes_to_trail = false
	cache.gold_reward = 0
	parent.add_child(cache)
	return cache


static func owns(key: String) -> bool:
	if key in FABRIC and EquipmentManager.has_unlocked(EquipmentManager.Slot.SUIT):
		return true
	return GameManager.has_story_flag(key)


static func thread_count() -> int:
	var count := 0
	for key: String in FABRIC:
		if owns(key):
			count += 1
	return count
