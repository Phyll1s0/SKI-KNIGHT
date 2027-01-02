extends RefCounted

# The same silhouettes appear at the source, on the mechanism and in the tailor's book.
const SHEET := preload("res://assets/generated/foregrounds/guide_parts.webp")
const PATROL := "res://assets/generated/foregrounds/patrol_clasp.webp"
const STAR := Rect2(682, 669, 508, 520)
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
# The first line is a tactile response to an attempted interaction. The rest
# belongs to the journal, never the proximity cue.
const SEALS := {
	"moon_vernier": ["orbit_watcher", "游标被压住了", "铜弧上有个拇指印，指腹还在慢慢挪。"],
	"chime_tongue": ["ladle_master", "钳口咬得很紧", "我一碰钟舌，那双工钳就跟着颤了一下。"],
	"abbey_vane": ["vane_sentinel", "红绳绷紧了", "绳梢打着活扣，旗手一收手，叶柄就缩了回去。"],
	"rime_gauge": ["rime_pipe_watch", "扣环冻住了", "守水人的袖口，露出半圈一模一样的铜齿。"],
	MATCH_FLAG: [CLASP_FLAG, "锁眼缺了半枚星", "拂开霜，锁眼边还压着巡山衣襟上的蓝绒。"],
	"post_sled_runner": ["post_courier_relief", "铃绳缠住了", "我拽了拽滑木，守邮人腰间的小铃响了。"],
}
const FABRIC := ["coat_batting", "coat_copper", "coat_oilskin"]
const PILOT_LOG := "第七天。风袋鼓起来了，灯芯却湿得能挤出水。\n\n昨晚在红帐篷里补信封，把火柴盒搁在膝头，\n腾出手去压那滴滚烫的封蜡。\n\n今早摸遍了衣袋，指头上还沾着蜡。"
const PATTERN_TEXT := "袖口的纸样折了两次。展开来，里面还夹着三小块料子。\n\n烘袋绒的旁边画了一朵云，暖铜线绕成了圈。最外头的星纹风布，剪成了半截小袖子。\n\n角上添了一行小字：\n「照旧留两指。那孩子长得快。」"
const FABRIC_TALES := [
	"「那年我在炭窑烘了一宿信。\n天亮一抖邮袋，飞了满屋的绒。」",
	"「融水涨得快，淹过了半把尺。\n露在外头的铜丝还晒得发烫。」",
	"「我坐气球穿过云，头顶全是星星。\n一摸才知道，是风袋上的绣花。」",
]
const STITCH_TALES := [
	"「拿手心捂一捂，绒就蓬起来了。\n针脚太密，反倒存不住热气。」",
	"「铜线得顺着腕子弯。\n线头藏进夹缝，握拳就不扎了。」",
	"「把布斜过来，听，沙沙的。\n顺着这道纹裁，抬胳膊才不紧。」",
]
# These two tools are measured at a bench, then carried to either
# end of one drive. A measurement unlocks the path, never a second part.
const GAUGES := {
	"chime_tongue": {
		"test": "foundry_test_note", "drive": "fault_reversed", "area": "ChimeFault",
		"bench": ["clockwell", "井底校音台"], "ends": [["chain_drum", "井腰卷筒"], ["empty_cage", "哑钟班房"]],
		"first": "试音", "last": "已试音，挂回吊钟。",
	},
	"moon_vernier": {
		"test": "focus_halo", "drive": "lunar_drive", "area": "MoonTraverse",
		"bench": ["east_eye", "东目镜"], "ends": [["axle_ledge", "极轴脊"], ["ring_seat", "失准的月台"]],
		"first": "对焦", "last": "已对焦，装上极轴。",
	},
}
const GOODS := {
	"moon_vernier": [SEXTANT, "月台游标", "铜弧磨得发亮。拇指贴上那块凹痕，\n月牙正好挪了一格。"],
	"chime_tongue": [TONGUE, "吊钟的钟舌", "最底下那圈铜，敲薄了一指。\n指节一弹，余音从手腕走到肘弯。"],
	"abbey_vane": [VANE, "风车叶柄", "剥开黄铜套，里面还缠着帆线。\n断头藏在结里，摸上去不扎手。"],
	"abbey_prism": [PRISM, "折光棱镜", "迎着矿灯歪一点，靴尖就有了光。\n再歪一点，光落到了井底。"],
	"rime_gauge": [DIAL, "水位弧尺", "蓝泥抹上手背，冰得我一缩。\n弧尺的大头朝下，刻线从水底往回数。"],
	CLASP_FLAG: [CLASP, "巡山铜扣", "扣背压着半颗星。\n齿缝里卡了一丝帐篷的红帆布。"],
	MATCH_FLAG: [MATCHES, "封蜡火柴", "掰开锡盒，蜡皮碎了一手。\n盒盖内侧烫了个圆鼓鼓的气球。"],
	PIN_FLAG: [PIN, "绞盘销", "红绳又接过一次，销子上满是黑油。\n东风鞍口的井门上也系着这样的红绳。"],
	"post_sled_runner": [SHOE, "松木滑木", "滑木一头轻轻翘起。两颗铜钉之间，\n正好搁得下我小时候的一只脚。"],
	"post_winch_gear": [GEAR, "回转齿轮", "齿缝里塞满红松屑，抠出来还有点湿。\n绞盘没歇多久。"],
	"coat_batting": [WOOL, "烘袋绒", "我把邮袋的夹层抖开，\n先掉出两片松针，接着是一团暖绒。"],
	"coat_copper": [COPPER, "暖铜线", "从尺柄上退下来的细铜丝，\n绕在指头上，还是原来那个弯。"],
	"coat_oilskin": [CLOTH, "星纹风布", "布边一排细密的针眼。\n对着天举高了，满手背都是星星。"],
}


static func gauge_for(job: String) -> String:
	for id: String in GAUGES:
		if job == GAUGES[id].test or job == GAUGES[id].drive:
			return id
	return ""


# Preserve the old visit key for the first stop. Each drive end has its
# own visit. Standing at the bottom must not reveal the upper landing.
static func stamp(id: String, room: String) -> String:
	if id in GAUGES and room != GAUGES[id].bench[0]:
		return "fit/" + id + "/" + room
	return "fit/" + id


static func gauge_note(id: String) -> String:
	var plan: Dictionary = GAUGES[id]
	var tested := GameManager.has_story_flag(plan.test)
	var scene := "res://scenes/maps/%s.tscn" % plan.area
	var visited: Dictionary = GameManager.sighted_places.get(scene, {})
	var address: PackedStringArray = []
	for place in plan.ends if tested else [plan.bench]:
		if visited.has(stamp(id, place[0])) and GameManager.chart_has_room(scene, place[0]):
			address.append(place[1])
	if tested:
		return plan.last if address.is_empty() else " · ".join(address) + "\n" + plan.last
	return GOODS[id][2] if address.is_empty() else address[0] + "　" + plan.first


static func icon(part: int) -> AtlasTexture:
	var result := AtlasTexture.new()
	if part == SHOE:
		result.atlas = load("res://assets/generated/foregrounds/pine_runner.webp")
		result.region = Rect2(Vector2.ZERO, result.atlas.get_size())
	elif part == CLASP:
		result.atlas = load(PATROL)
		result.region = STAR
	else:
		result.atlas = SHEET
		result.region = PARTS[part]
	result.filter_clip = true
	return result


static func mount(host: Node2D, part: int, point: Vector2, height: float) -> Sprite2D:
	var image := Sprite2D.new()
	image.texture = icon(part)
	image.position = point
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if part == SHOE else CanvasItem.TEXTURE_FILTER_LINEAR
	image.scale = Vector2.ONE * height / image.texture.get_height()
	host.add_child(image)
	return image


static func lay(parent: Node2D, key: String, name: String, sole: Vector2) -> Area2D:
	var cache = load("res://scenes/systems/HiddenCache.tscn").instantiate()
	cache.name = name
	cache.position = sole + Vector2.UP * 23
	cache.cache_id = key
	cache.prompt_action_text = "拾取"
	cache.interaction_radius = 94 if key in GAUGES else 79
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
