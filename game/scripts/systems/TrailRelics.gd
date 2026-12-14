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
const PATTERN_TEXT := "针样背面，有三道指甲划过的浅痕。\n\n「贴身那层，用烘袋绒。烘信的人说，\n邮袋拆了线，里头还藏着炉火的味道。\n\n暖铜线缠袖口。照守水人缠尺柄的缠法，\n水再冷，也不冻指头。\n\n外面蒙一层星纹风布。那年在云上，\n风袋吹破了三个，补丁倒还好好的。」"
const FABRIC_TALES := [
	"「替人烘信那晚，我拆开邮袋。\n夹层里的绒，比炉灰还暖。」",
	"「守水人的尺，刻度都是反的。\n怕冻手，尺柄上绕了圈暖铜线。」",
	"「我在云上补过一回风袋。\n剩下那幅布，满是星星。」",
]
const STITCH_TALES := [
	"「搓一搓。还有点松脂香吧？\n邮差的旧袋子里才有这么好的绒。」",
	"「线细得很，绕在袖口不硌手。\n我跟那个刻水尺的学的。」",
	"「风吹得最凶那天，风袋破了。\n那块绣着星星的补丁还好好的。」",
]
const GOODS := {
	"moon_vernier": [SEXTANT, "月台游标", "铜弧磨得发亮。拇指贴上那块凹痕，\n月牙正好挪了一格。"],
	"chime_tongue": [TONGUE, "吊钟的钟舌", "最底下那圈铜，敲薄了一指。\n指节一弹，余音从手腕走到肘弯。"],
	"abbey_vane": [VANE, "风车叶柄", "剥开黄铜套，里面还缠着帆线。\n断头藏在结里，摸上去不扎手。"],
	"abbey_prism": [PRISM, "折光棱镜", "迎着矿灯歪一点，靴尖就有了光。\n再歪一点，光落到了井底。"],
	"rime_gauge": [DIAL, "水位弧尺", "蓝泥抹上手背，冰得我一缩。\n弧尺的大头朝下，刻线从水底往回数。"],
	CLASP_FLAG: [CLASP, "巡山铜扣", "扣背压着半颗星。\n齿缝里卡了一丝帐篷的红帆布。"],
	MATCH_FLAG: [MATCHES, "封蜡火柴", "掰开锡盒，蜡皮碎了一手。\n盒盖内侧烫了个圆鼓鼓的气球。"],
	PIN_FLAG: [PIN, "红绳索销", "满是黑油的销子，握手处干干净净。\n红绳又接过一次。"],
	"post_sled_runner": [SHOE, "松木滑木", "滑木一头轻轻翘起。两颗铜钉之间，\n正好搁得下我小时候的一只脚。"],
	"post_winch_gear": [GEAR, "回转齿轮", "齿缝里塞满红松屑，抠出来还有点湿。\n绞盘没歇多久。"],
	"coat_batting": [WOOL, "烘袋绒", "我把邮袋的夹层抖开，\n先掉出两片松针，接着是一团暖绒。"],
	"coat_copper": [COPPER, "暖铜线", "从尺柄上退下来的细铜丝，\n绕在指头上，还是原来那个弯。"],
	"coat_oilskin": [CLOTH, "星纹风布", "布边一排细密的针眼。\n对着天举高了，满手背都是星星。"],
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
	cache.prompt_action_text = "拾取"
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
