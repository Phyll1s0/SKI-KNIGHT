extends RefCounted

# Page numbers belong to the binding, not to the order a skier happened to
# arrive. Never renumber these slots when appending another set of letters.
const Relay := preload("res://scripts/systems/HandoffBell.gd")
const PAINT := preload("res://assets/generated/backgrounds/bell_chronicle.webp")
const NUMERALS := ["一", "二", "三", "四", "五", "归"]
const VOLUMES := [
	{
		"area": "雪松邮路",
		"title": "半颗星",
		"first": 1,
		"slots":
		[
			"mentor_departure_warning",
			"rescue_knot_sketch",
			"mentor_training_rule",
			"mentor_broken_wind_direction",
			"mentor_route_annotation",
			"viaduct_last_delivery",
			"rescue_mail_record",
			"rail_letter",
			"ash_sleeping",
			"cedar_wax",
			"wood_index",
			"coal_names",
			"undelivered_mail",
			"night_baton",
			"mentor_first_lock_route",
			"plate_post",
			"first_lock_pass_stone"
		],
		"stitch": ["mentor_departure_warning", "mentor_route_annotation", "rescue_mail_record"],
		"letters":
		[
			"我在麻袋里摸到那张回执时，险些扔了它。\n没有名字，只有一枚小手印，\n掌心沾着半颗绿星。\n\n我脱下手套，比了一比。\n手指长了一截。小指还往里弯一点。",
			"小时候，师父准我给药橇盖戳。\n我够不着桌子，就坐在车辕上，\n蘸一掌铜绿，啪地拍下去。\n\n她把回执撕成两半。一半进邮袋，\n另一半裹进围巾，捎给暖炉边的人。\n\n「等两半碰了头，这趟差事才算完。」"
		]
	},
	{
		"area": "冰川迷宫",
		"title": "比药箱重一点",
		"first": 18,
		"slots":
		[
			"white_night_first_warning",
			"winter_pattern",
			"mentor_glacier_beacon_action",
			"glacier_sled_tare",
			"first_lock_patrol_record",
			"rescue_thaw_record",
			"cirque_pilot_log",
			"blue_harbour",
			"rill_race",
			"level_nick",
			"lamp_glove",
			"tidal_clock",
			"three_lock_rhyme",
			"plate_ice",
			"lockkeeper_first_archive",
			"boss_identity_first_lock"
		],
		"stitch": ["mentor_glacier_beacon_action", "glacier_sled_tare", "rescue_thaw_record"],
		"letters":
		[
			"围巾冻在铜管上。我呵了好久的气，\n才敢揭下里面那张纸。\n两半一拼，星星有了五个尖角。\n\n背面是秤房的账。上山的三只药箱，\n和下山的三个孩子，一两也不差。",
			"我在秤底摸到一截银护腕。\n护腕一松，回程的秤盘就翘了起来。\n原来有人把自己的铠甲压在了这边。\n\n银边上有两排牙印。我认得。\n小时候我摔进雪窝，岚爪叼着我的护腕，\n就是这样，一步一步倒着走。\n\n最深的那道印里，夹着一小片红帆布。"
		]
	},
	{
		"area": "风轮修院",
		"title": "反针",
		"first": 34,
		"slots":
		[
			"mentor_highland_watch_action",
			"lockkeeper_second_wind_rule",
			"rescue_sail_record",
			"twin_vanes",
			"tattered_sleeve",
			"spare_lining",
			"woven_shelter",
			"inverted_sails",
			"rescue_kite",
			"boss_identity_second_lock",
			"plate_wind"
		],
		"stitch": ["mentor_highland_watch_action", "rescue_sail_record", "boss_identity_second_lock"],
		"letters":
		[
			"我把那片红布贴到西窗的破口上。\n严丝合缝。风一停，三双小手套\n从帆布后面落下来。\n\n拇指都缝错了边。最小的那双，\n袖口绣着师父的名字，字也反了。",
			"我把手套举到铜盾前。\n盾里映出一行端端正正的字。\n\n盾后有人笑了一声。\n\n「她来借针，说给你补一只。\n等她还针，满屋的孩子都有了。」\n\n风吹得门里的梯子轻轻响。\n一根红线沿着梯脚，一直垂下去。"
		]
	},
	{
		"area": "井下钟班",
		"title": "空的半拍",
		"first": 45,
		"slots":
		[
			"white_night_below_stone",
			"mentor_core_warning",
			"rescue_echo_record",
			"third_lock_chain_truth",
			"organ_stop",
			"handed_notes",
			"ore_shift",
			"bronze_eclipse",
			"forge_witness",
			"lockkeeper_third_chain_map",
			"under_lake_signal",
			"boss_identity_third_lock",
			"plate_forge"
		],
		"stitch": ["rescue_echo_record", "lockkeeper_third_chain_map", "under_lake_signal"],
		"letters":
		[
			"试铃簿上的小圆点，两两之间空着半拍。\n我照着敲了一遍。钟声滚进井里，\n很久才有一声回来。\n\n我又敲了一次，故意抢了半拍。\n\n底下那个人，居然也抢了半拍。",
			"我趴在井沿上笑。\n小时候师父教我敲铃，总嫌我性子急。\n\n链子落进新凿的石槽。\n巨人腾出一只手，用小指推来空篮。\n\n篮底是师父的手套，掌心缝着值班表。\n我翻了十几页。每天的最后一班，\n写的都是同一个名字。"
		]
	},
	{
		"area": "弦月台",
		"title": "换班的人",
		"first": 58,
		"slots":
		[
			"mentor_summit_retreat_action",
			"rescue_crown_record",
			"king_is_last_gate",
			"waxing_dial",
			"two_poles",
			"petal",
			"old_summit",
			"plate_lune",
			"earthshine",
			"star_station",
			"snow_king_last_gate_identity",
			"new_road_marker"
		],
		"stitch": ["mentor_summit_retreat_action", "rescue_crown_record", "snow_king_last_gate_identity"],
		"letters":
		[
			"王冠掉在雪里，额头上留了一圈白印。\n跟我摘下雪镜时的一模一样。\n\n他从怀里取出半截铅笔，\n把值班表最后一格往旁边画宽了一点。\n\n「两个人够吗？」",
			"我把纸铺在雪板上。\n山脚的灯，一盏一盏亮到板刃旁。\n我照着灯火往下分格，\n画到铅笔只剩个头。\n\n山下传来一声铃。他数了数格子，\n从雪里摸出一根红绳，轻轻提了一下。\n\n「行。明早我扫村口。」"
		]
	},
	{
		"area": "山脚村庄",
		"title": "两碗汤",
		"first": 70,
		"slots": ["home_negatives", "firelight_home", "rescue_village_reply"],
		"stitch": ["firelight_home"],
		"letters":
		[
			"我推门时，汤已经热过三回了。\n桌上两只碗，窗边两只旧铜铃。\n\n左边一根短绳，师父坐着就够得着。\n右边那根红的，穿过窗框，\n消失在朝山顶去的雪路上。",
			"「第一声，是我叫你吃饭。」\n「那第二声呢？」\n\n「今天，头一回有人在山顶拉它。」\n\n窗外，那个人正笨手笨脚地扫雪。\n\n我拼好回执，头一回签上自己的名字。\n师父把汤推过来。\n\n「下回趁热。」"
		]
	}
]

const COLOPHON := [
	"今天翻完了整本手记。书背鼓着，\n原来还压着一张很小的纸。\n\n上面的字出奇难看。\n\n「今天，我会刹车了。师父说，\n我可以送很近很近的信。」",
	"纸背上，收信人三个字：明天的我。\n\n我在下面画了一双长长的雪板，\n又郑重地补了一句：\n\n「送到了。路比你想的远一点。」"
]


static func postscribed(id: String) -> bool:
	return id == "under_lake_signal" and Relay.paired()


static func letter_text(entry: Dictionary) -> String:
	if not postscribed(entry.id):
		return entry.body
	return entry.body + "\n\n我敲慢了半拍，山那边也慢了半拍。\n红绳底下有一行歪歪扭扭的小字。\n「今天换我。你先吃。」"


static func illustration(volume: int) -> AtlasTexture:
	var image := AtlasTexture.new()
	image.atlas = PAINT
	var cut := Vector2(768, 341)
	image.region = Rect2(Vector2(volume % 2, floori(volume / 2.0)) * cut + Vector2(4, 4), cut - Vector2(8, 8))
	image.filter_clip = true
	return image


static func ready(volume: int) -> bool:
	if volume < 0 or volume >= VOLUMES.size():
		return false
	if volume == 5:
		for previous in 5:
			if not ready(previous):
				return false
	for id in VOLUMES[volume].stitch:
		if not StoryLogManager.read_entries.has(id):
			return false
	return true


static func complete() -> bool:
	for volume in VOLUMES:
		for id in volume.slots:
			if not StoryLogManager.read_entries.has(id):
				return false
	return true


static func index_of(id: String) -> int:
	for i in VOLUMES.size():
		if VOLUMES[i].slots.has(id):
			return i
	return VOLUMES.size()


static func number(id: String) -> int:
	var group := index_of(id)
	if group >= VOLUMES.size():
		return 0
	var volume: Dictionary = VOLUMES[group]
	return volume.first + volume.slots.find(id)


static func sorted_entries() -> Array[Dictionary]:
	var bound: Array[Dictionary] = []
	for volume in VOLUMES:
		for id in volume.slots:
			if StoryLogManager.read_entries.has(id):
				bound.append(StoryLogManager.get_entry(id))
	# Earlier builds or user-created notes stay available as loose leaves.
	for id in StoryLogManager.read_order:
		if index_of(id) == VOLUMES.size():
			bound.append(StoryLogManager.get_entry(id))
	return bound
