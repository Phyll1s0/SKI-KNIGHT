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
			"我在麻袋里摸到那张回执时，险些把它扔了。没有名字，只有一枚小手印，掌心沾了半颗绿星。\n\n我把手套脱下来，比了一比。手指长出好大一截，小指却还是那样，往里弯一点。",
			"小时候，师父准我给药橇盖戳。我够不着桌子，就坐在车辕上，蘸一掌铜绿，啪地拍下去。\n\n那天她把回执撕成两半。一半进邮袋，另一半裹进围巾，塞给了要去暖炉那边的人。\n\n「等两半碰了头，这趟差事才算完。」"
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
			"第二张纸冻在铜管上。我用呼气慢慢化开它，半颗星终于有了尖角。\n\n背面是秤房的账。下山的三个孩子，和上山的三只药箱一样重。可我记得最小的那个，轻得连秤针都没动。",
			"秤底卡着一只银护腕。我把它搁上去，针尖轻轻一晃，正好补足第三只药箱的分量。\n\n上面有两排浅浅的牙印。小时候我摔进雪窝，岚爪就是这样叼着我的护腕，一步一步倒着走。\n\n最深的那道印里，还挂着一小片红帆布。"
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
			"我把那片红布贴到西窗上，缺口刚好合拢。风一停，三双小手套从帆布后面落下来。\n\n拇指都缝错了边。最小的那双，袖口绣着师父的名字，字也反了。",
			"我把手套套上，手背贴住盾面。铜里映出一行端端正正的字。\n\n盾后有人笑了一声。\n\n「她第一次来借针，说给你补一只。等她还针的时候，整间屋子的孩子都有了。」\n\n门里的梯子被吹得轻轻作响，红线沿着梯脚一直垂下去。"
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
			"试铃簿上的小圆点，两两之间总空着半拍。我照着敲了一遍。钟声滚进井里，很久才有一声回来。\n\n我又敲了一次，故意抢了半拍。\n\n底下那个人，居然也抢了半拍。",
			"我趴在井沿上笑。小时候师父教我敲铃，总嫌我性子太急。\n\n链子落进新凿的石槽。巨人终于腾出一只手，用小指把空篮推了过来。\n\n篮底躺着师父的手套，掌心缝着一张值班表。翻了十几页，最后一班全是同一个人的名字。"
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
			"王冠掉在雪里的时候，我才看清那人的额头。压出的一圈白印子，跟我摘下雪镜时的一样。\n\n他从怀里取出半截铅笔，把值班表最后一格往旁边画宽了一点。\n\n「两个人够吗？」",
			"我把纸铺在雪板上。山脚的灯，一盏一盏亮到板刃旁。我照着灯火往下分格，画到铅笔只剩个头。\n\n山下传来一声铃。他数了数格子，从雪里摸出一根红绳，轻轻提了一下。\n\n「行。明早我扫村口。」"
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
			"我推门时，汤已经热过三回了。桌上两只碗，窗边两只旧铜铃。\n\n左边一根短绳，师父坐着就够得着。右边那根红的，穿过窗框，消失在朝山顶去的雪路上。",
			"「第一声，是我叫你吃饭。」\n\n「那第二声呢？」\n\n「那只铃啊，今天头一回有人在山顶拉它。」\n\n窗外，那个人正笨手笨脚地扫雪。\n\n我把两半回执贴好，第一次在签收栏里写下自己的名字。师父把汤推过来。\n\n「下回趁热。」"
		]
	}
]

const COLOPHON := [
	"今天翻完了整本手记。书背鼓着，原来还压着一张很小的纸。\n\n上面的字出奇难看。\n\n「今天，我会刹车了。师父说，我可以送很近很近的信。」",
	"纸背上，收信人三个字：明天的我。\n\n我在下面画了一双长长的雪板，又郑重地补了一句：\n\n「送到了。路比你想的远一点。」"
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
