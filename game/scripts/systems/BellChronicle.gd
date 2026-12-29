extends RefCounted

# Page numbers belong to the binding, not to the order a skier happened to
# arrive. Never renumber these slots when appending another set of letters.
const Relay := preload("res://scripts/systems/HandoffBell.gd")
const PAINT := "res://assets/generated/backgrounds/bell_chronicle.webp"
const NUMERALS := ["一", "二", "三", "四", "五", "归"]
# The portrait is filed on sight. Its final stitch is the keeper's reply,
# which the rider has not heard on entering the hall or retrying a duel.
const REPLIES := {
	"boss_identity_second_lock": "boss2_defeated",
	"boss_identity_third_lock": "boss3_defeated",
	"snow_king_last_gate_identity": "final_boss_defeated",
}
const LAKE_OPENING := "折风岬的岩檐上丢了一把断尺，回声穹桥边落了一支音叉。"
const LAST_GATE := "「他们叫我王。其实，我只是最后一扇门。」"
const CROWN_QUESTION := "「村口那盏灯，还亮着吗？」"
const WIND_SIGHT := "白须巫师把冰杖插进雪里。杖尖一晃，人已经站到风的另一头。"
const WIND_REST := "赫尔岑用冰杖挑开门帘，露出一架垂进井里的铁梯。"
const WIND_LAMP := "他把冰杖往我这边挪了半寸，风就绕过了汤碗。"
const CROWN_SIGHT := "她站在白夜最深的裂口。披风下露出一角结霜的红围巾，和邮袋上的系结一样旧。"
const CROWN_HAND := "她把手搭在结满霜的冠上。"
const CROWN_CRACK := "霜冠裂开，落进深雪。冠下露出一圈熟悉的浅白晒痕——她抬手蹭了蹭眉梢的碎冰，头一回让风从肩头过去。"
const CROWN_SOUP := "师父把旧雪镜推上额头：「走吧，炉上的汤，再不喝就真凉了。」"
const CROWN_CLEAR := "white_night_echo"
const HOMEWARD := "「风真停了。走吧，咱们一起滑下山。」"
const CROWN_DAWN := "极光下，师父把那截铅笔头放进我手心，又把红围巾披在我肩上。\n" + HOMEWARD
const VOLUMES := [
	{
		"area": "雪松邮路",
		"title": "半颗星",
		"first": 1,
		"slots":
		[
			"mentor_departure_warning",
			"rescue_knot_sketch",
			"mentor_broken_wind_direction",
			"mentor_training_rule",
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
			"我从冻硬的麻袋底摸出这张回执时，险些扔了。\n签收栏空着，只按着一枚极小的手印，\n掌心沾满铜绿，正好印出半颗星。\n\n我摘下手套比了比。\n掌纹长开了一截，小指却还往里弯着。",
			"那年大封雪，师父把我塞进药橇带下山。\n我还不会写名字，只够得着车辕，\n蘸一掌铜绿，啪地拍在回执上。\n\n她把纸撕成两半。一半塞进邮袋，\n另一半裹进红围巾，留给山上守炉的人。\n\n「等两半重新碰头，\n山路就算真正接上了。」"
		]
	},
	{
		"area": "冰川引水",
		"title": "比药箱重一点",
		"first": 18,
		"slots":
		[
			"white_night_first_warning",
			"winter_pattern",
			"mentor_glacier_beacon_action",
			"first_lock_patrol_record",
			"glacier_sled_tare",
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
			"红围巾冻在退冰的铜管上。我呵了很久的气，\n才敢把里头那半张纸揭下来。\n两半一拼，铜绿的星终于齐了五个角。\n\n纸背是秤房旧账：上山三只药箱，\n下山三个孩子——总重一两也不差。",
			"我探手摸到秤底，扣出一截银护腕。\n护腕一松，回程的秤盘当即翘了起来。\n当年有人拆下自己的铠甲，压住了回程的秤。\n\n银边上留着两排深牙印，我认得。\n小时候我滚进雪窝，岚爪叼着我的袖口，\n就是这样，一步一步把我倒拖回雪道。\n\n最深那道牙印里，还夹着一小片红帆布。"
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
			"plate_wind",
			"boss_identity_second_lock"
		],
		"stitch": ["mentor_highland_watch_action", "rescue_sail_record", "boss_identity_second_lock"],
		"letters":
		[
			"我把那片红帆布贴上西窗的破口。\n严丝合缝。风一止，三双小小的针织手套\n从帆布暗袋里簌簌落下来。\n\n拇指全缝反了。最小的那双袖口，\n歪歪扭扭绣着师父的名字，字也是反的。",
			"赫尔岑把冰杖横过来。\n杖首的冰镜里，那行字端端正正。\n\n白胡子底下传出一声很轻的笑。\n\n「她摸黑来借针，说只给你补一只。\n等天亮还针时，三个孩子每人都有了。」\n\n风穿过撤开的门，吹得下井的铁梯轻响。\n一根没剪断的红线，顺着梯脚垂进黑暗。"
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
			"plate_forge",
			"boss_identity_third_lock"
		],
		"stitch": ["rescue_echo_record", "lockkeeper_third_chain_map", "boss_identity_third_lock"],
		"letters":
		[
			"试铃簿上每一组圆点，中间都空着半拍。\n我照着敲了一遍。钟声滚进深井，\n过了很久，底下才还来一声。\n\n我又敲了一回，故意抢了半拍。\n\n井底的钟声，居然也抢了半拍。",
			"我趴在井沿上笑出了声。\n小时候师父教我叩铃，总嫌我心急；\n原来这些年，奥尔玛一直记着我的拍子。\n\n锁链落进师父新凿的石槽，卸下了半副重担。\n巨人腾出一只手，用小指推来一只空吊篮。\n\n篮底叠着师父的手套，掌心缝着值班表。\n我连翻十几页——每一夜的最后一班，\n写的都是同一个名字。"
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
			"waxing_dial",
			"two_poles",
			"petal",
			"old_summit",
			"plate_lune",
			"earthshine",
			"star_station",
			"king_is_last_gate",
			"snow_king_last_gate_identity",
			"new_road_marker"
		],
		"stitch": ["mentor_summit_retreat_action", "rescue_crown_record", "snow_king_last_gate_identity"],
		"letters":
		[
			"霜冠滚落雪地，她额上留下一圈浅白印子，\n和我摘下雪镜时的晒痕一模一样——\n也是小时候我伸手去擦、怎么也擦不掉的那一圈。\n\n师父从大衣里摸出半截旧铅笔，\n把值班表最后一格往旁边画宽了一点。\n\n「两个人，守得住吗？」",
			"我把纸铺在雪板上。\n山脚的灯火一盏接一盏，亮到我的板刃边。\n我照着每一扇亮窗往下分格，\n一直画到铅笔只剩木头。\n\n一声铃顺着暖风飘上山脊。\n师父数完那满纸格子，扯了扯雪里的红绳。\n\n「行。明天早班，我先去扫村口。」"
		]
	},
	{
		"area": "山脚村庄",
		"title": "两碗汤",
		"first": 70,
		"slots": ["firelight_home", "rescue_village_reply", "home_negatives"],
		"stitch": ["firelight_home"],
		"letters":
		[
			"推开木门时，炉上的汤已经热过三回了。\n桌上摆着两只碗，窗框悬着两只旧铜铃。\n\n左边一根短绳，师父坐着就能拉响；\n右边那根红的，穿过窗缝，\n沿着新修好的灯线一路通往山脊。",
			"「头一声，叫你吃饭。」「第二声呢？」\n「山腰接早班的。一个打铁，一个盖邮戳。\n当年跟你挤一辆药橇，也这样抢着拉铃。」\n\n炉火晃了晃，她额上那圈浅白印子\n在暖光里淡得几乎看不见了。\n\n我拼好旧回执，头一回签上自己的名字。\n师父把汤推过来：「下回趁热。」"
		]
	}
]

const COLOPHON := [
	"今晚翻完一整本手记，摸到书背有些鼓。\n拆开折角，里头夹着一张很小的纸。\n\n上面的字歪歪扭扭，几乎辨不清：\n\n「今天我学会刹车了。师父说，\n等我停得住，就能送很近很近的信。」",
	"纸背的收信人栏歪斜地写着：\n能停住的那一天。\n\n我在底下画了一双长长的雪板，\n又郑重补上一行回执：\n\n「信都送到了。\n山路比你想的，还要远一点。」"
]


static func postscribed(id: String) -> bool:
	return id == "under_lake_signal" and Relay.paired()


static func byline(entry: Dictionary) -> String:
	# Early editions used enemy names and arena labels for these places.
	# Show the actual postmark on the page, without rewriting old saves.
	var keeper: bool = entry.type in ["守锁者身份", "最终真相"]
	var source: String = entry.source
	const EARLY_SOURCES := {
		"废弃训练场": "旧试板坪",
		"风铃庇护所": "风铃雪棚",
		"黑方迷道": "墨冰迷廊",
		"白夜核心前庭": "白夜井口",
		"锁链记忆室": "回链石室",
		"王座山门": "雪冠山门",
		"冰川迷宫·守锁工坊": "冰川东营·风雪工棚",
		"风门前庭·装备工坊": "风门前庭·避风匠棚",
	}
	source = EARLY_SOURCES.get(source, source)
	if keeper or entry.id in ["king_is_last_gate", "new_road_marker"]:
		const Journey := preload("res://scripts/systems/MountainJourney.gd")
		var origin: Array = entry.get("origin", [])
		if origin.size() == 2:
			source = Journey.ROOMS.get(origin[0], {}).get(origin[1], source)
	if source.is_empty():
		return entry.type
	return source if keeper else "%s   ·   %s" % [entry.type, source]


# Corrections are for display only. Preserve any signatures and later marginalia.
const EARLY_TITLES := {
	"rescue_village_reply": ["明天轮到我", "窗边的铃绳"],
	"mentor_training_rule": ["旧训练坡批注", "镜框上的铜星"],
	"mentor_route_annotation": ["风铃庇护所地图批注", "风铃下的旧图"],
	"mentor_first_lock_route": ["瞭望台测风箱留言", "空橇旁的爪印"],
	"first_lock_pass_stone": ["第一锁山口碑", "磨亮的星徽"],
	"wood_index": ["上料号", "瀑布后的空筐"],
	"white_night_first_warning": ["白夜初霜碑", "笔画里的霜"],
	"mentor_glacier_beacon_action": ["融冰烽火修复记录", "霜又合上了"],
	"first_lock_patrol_record": ["旧巡山道记录", "桥下的深痕"],
	"lockkeeper_first_archive": ["第一守锁者封存档案", "听雪的锁"],
	"level_nick": ["刻痕", "矮了一指的水尺"],
	"boss_identity_first_lock": ["第一守锁者：岚爪", "巡雪的岚爪"],
	"mentor_highland_watch_action": ["逆风哨塔复位记录", "哨塔值夜簿"],
	"lockkeeper_second_wind_rule": ["第二守锁者风门守则", "杖边的灯"],
	"boss_identity_second_lock": ["第二守锁者：赫尔岑", "风口里的赫尔岑"],
	"white_night_below_stone": ["石下白夜碑", "石头还在响"],
	"mentor_core_warning": ["师父的核心警告", "冠下的霜"],
	"third_lock_chain_truth": ["锁链真相碑", "横梁下的刻痕"],
	"lockkeeper_third_chain_map": ["第三守锁者锁链测绘图", "腾出一只手"],
	"boss_identity_third_lock": ["第三守锁者：奥尔玛", "链下的奥尔玛"],
	"mentor_summit_retreat_action": ["守夜人的折返路标", "沿途的火"],
	"king_is_last_gate": ["王座前誓言", "折断的铅笔尖"],
	"snow_king_last_gate_identity": ["最后一扇门：初代守山者", "最后一扇门"],
	"new_road_marker": ["新路标", "夜里也通"],
}

const EARLY_LINES := {
	"glacier_sled_tare": ["去程：药箱三只。回程：孩子三名。\n两行秤码一两不差——不是孩子太轻，是有人卸下自己的银护腕，悄悄压在了回程的秤底。", "秤房存根　冬字第十七号\n去程　药箱三只，净重一百二十斤。\n回程　货名处有刮痕，净重一百二十斤。\n交班附记：秤底卡着一截银边，卸不下来，暂记在我账上。"],
	"mentor_route_annotation": ["今早去翻袋口，霜里多了一枚小小的掌印——和我多年前抱下山的那双一样。", "今早霜一化，旧回执上露出一枚铜绿的小手印。\n小指还是弯的，和十年前我抱她下山时一样。"],
	"mentor_broken_wind_direction": ["沿着风折断的方向往上。", "风从断口往山里吹。"],
	"mentor_training_rule": ["\n别急着冲顶——先学会停住，再谈上山。", ""],
	"mentor_highland_watch_action": ["\n不必去撞风门。先把狂风读顺了，后来的人才回得去。", ""],
	"lockkeeper_second_wind_rule": ["她举起铜盾时，千万别硬顶——顺着风势绕到她背后，风眼自己会为你让出一条窄路。", "杖尖一动，风拐了弯，灯火便不晃了。"],
	"mentor_core_warning": ["上回见他，冠沿的霜已经冻住了眉毛。\n我喊了好几声，他都没应。直到霜裂开一线，他才认出我来。\n他问，山脚的灯还亮着吗？", "越往高处走，白夜的霜爬得越快。这回轮到我的眉梢也结了冰。\n若等会儿连我也忘了怎么松手，别喊名字——先震裂我额上的霜。\n记得告诉我，山脚的灯还亮着吗？"],
	"viaduct_last_delivery": ["请告诉驾橇的姐姐，", "请告诉驾橇的人，"],
	"lockkeeper_third_chain_map": ["山顶那人我认得。", "山顶那扇门，总得有人先顶住。"],
	"rescue_crown_record": ["那支冻僵的笔自己把格子往旁画宽了一寸。\n师父在格边补了一行：「先留两个位子；山下的灯亮起来，就会有人上来接班。」", "那支冻僵的铅笔把格子往旁画宽了一寸。\n格边还留着师父熟悉的小字：「先留两个位子；山下的灯亮起来，就再也不用一个人守到天亮了。」"],
	"mentor_summit_retreat_action": ["\n看见最后一扇门以后——先替山下留一条能回去的路。", ""],
}


const EARLY_SLIPS := {
	"rescue_mail_record": ["TestMap", "药橇的签收栏一直空着。"],
	"rescue_thaw_record": ["GlacierMaze", "冻在铜管上的旧围巾里，"],
	"rescue_sail_record": ["BlizzardHighlands", "风门巫师那双旧手套"],
	"rescue_echo_record": ["IceCave", "试铃簿的墨点每两拍"],
	"rescue_crown_record": ["SnowyPeak", "值班簿前几十页，"],
}

static func display_title(entry: Dictionary) -> String:
	var title: String = entry.get("title", "")
	var id: String = entry.get("id", "")
	if id == "lockkeeper_second_wind_rule" and title == "盾后的灯":
		return "杖边的灯"
	if id == "rescue_echo_record" and title == "第二声并不是回声":
		return "试铃簿上的小圆点"
	if id == "rescue_sail_record" and title == "反缝的一针":
		return "借针条"
	if EARLY_TITLES.has(id) and title == EARLY_TITLES[id][0]:
		return EARLY_TITLES[id][1]
	return title


static func letter_text(entry: Dictionary) -> String:
	# Read early editions without the old route lists; leave saved letters intact.
	const Relics := preload("res://scripts/systems/TrailRelics.gd")
	const Letters := preload("res://scripts/patrol/PatrolLetters.gd")
	if Letters.TEXT.has(entry.id):
		return Letters.read(entry.id, entry.body)
	if EARLY_SLIPS.has(entry.id):
		var original: Array = EARLY_SLIPS[entry.id]
		if entry.body.begins_with(original[1]):
			const Routes := preload("res://scripts/systems/RescueRouteData.gd")
			var signature := String(entry.body).find("\n\n")
			var slip: String = Routes.ROUTES[original[0]].letter
			return slip + (String(entry.body).substr(signature) if signature >= 0 else "")
	if entry.id == "winter_pattern" and ("工坊压缝" in entry.body or entry.body.begins_with("针样背面，有三道")):
		return Relics.PATTERN_TEXT
	if entry.id == "plate_lune" and preload("res://scripts/systems/GlassPlate.gd").can_develop():
		var note := "叠起来，露出了峰顶那道断冠的轮廓。"
		if GameManager.has_story_flag("ending_aurora"):
			note = "第六张里，窗子和极光一同亮着。"
		elif GameManager.has_story_flag("aurora_homecoming"):
			note = "炉边那架相机，还留着最后一格。"
		return entry.body + "\n五道底片槽都齐了。" + note
	if entry.id == "mentor_core_warning" and "若你终究走到尽头——先裂其冠，再问其名。" in entry.body:
		return entry.body.replace("若你终究走到尽头——先裂其冠，再问其名。", "若等会儿连我也忘了怎么松手，别喊名字——先震裂我额上的霜。")
	if entry.id == "lockkeeper_second_wind_rule" and "他拿杖柄把铜盾" in entry.body:
		return entry.body.replace("他拿杖柄把铜盾往我这边拨了拨，还怪我手不稳。", WIND_LAMP)
	if entry.id == "lockkeeper_second_wind_rule" and "她那头连灯火都没晃" in entry.body:
		return entry.body.replace("她那头连灯火都没晃", "他那头连灯火都没晃").replace("她把铜盾往我这边挪了挪，还怪我手不稳。",WIND_LAMP)
	if entry.id == "boss_identity_second_lock":
		var page: String = entry.body
		page = page.replace("西窗补上了？","门帘添了绒？")
		page = page.replace("蓝袍巫师把铜盾钉进风口。","白须巫师把冰杖插进雪里。")
		page = page.replace("盾面内侧刻着：风门卫长","冰杖上刻着：风门巫师")
		page = page.replace("赫尔岑收起冰杖，放平铜盾，露出一架垂进井里的铁梯。", WIND_REST)
		page = page.replace("他把铜盾放平，露出铁梯","他用冰杖挑开门帘，露出铁梯")
		page = page.replace("她背向王座，面朝来路，把盾钉进了风口。",WIND_SIGHT)
		page = page.replace("她放平铜盾露出一架铁梯，","他用冰杖挑开门帘，露出铁梯，")
		page = page.replace("霜从盾缘碎下来。赫尔岑把铜盾放平，露出一道垂进井里的铁梯。",WIND_REST)
		return page.replace("她放平铜盾，露出一架垂进井里的铁梯。",WIND_REST)
	if entry.id == "snow_king_last_gate_identity":
		var page: String = entry.body
		page = page.replace("他站在白夜最深的裂口。披风里露出一角旧袖章，和邮袋上的落款一样淡。", CROWN_SIGHT)
		page = page.replace("他把手搭在结满霜的冠上。", CROWN_HAND)
		page = page.replace("王冠裂开，落进深雪。守了半生门的人，头一回让风从肩头过去。", CROWN_CRACK)
		page = page.replace("炉上的汤，不知道师父热到第几回了。", CROWN_SOUP)
		# One farewell per edition. Keep a legacy signature in its original place.
		if GameManager.has_story_flag(CROWN_CLEAR):
			page = page.replace(CROWN_CRACK, "霜冠落进雪里，露出师父眼边那圈熟悉的晒痕。")
			if CROWN_SOUP in page:
				return page.replace(CROWN_SOUP, CROWN_DAWN)
			if CROWN_DAWN not in page:
				page += "\n\n" + CROWN_DAWN
		return page
	if EARLY_LINES.has(entry.id):
		var change: Array = EARLY_LINES[entry.id]
		return entry.body.replace(change[0], change[1])
	if entry.id == "cirque_pilot_log" and entry.body.trim_prefix("云上").begins_with("测风所失联第七天。"):
		return Relics.PILOT_LOG
	if entry.id == "under_lake_signal":
		# An earlier printing named a lake that isn't on the route. Keep
		# any inscription and the two-bell reply on the corrected page.
		const OLD := "测风湖边丢了一把断尺，冰井深处落了一支音叉。"
		var page: String = entry.body
		if page.begins_with(OLD):
			page = LAKE_OPENING + page.trim_prefix(OLD)
		if postscribed(entry.id):
			page += "\n\n我故意慢了半拍。山那边也慢了半拍。\n红绳下压着一行字：「今天我值班。你先吃。」"
		return page
	return entry.body


static func illustration(volume: int) -> AtlasTexture:
	var image := AtlasTexture.new()
	image.atlas = load(PAINT)
	var cut := Vector2(768, 341)
	image.region = Rect2(Vector2(volume % 2, floori(volume / 2.0)) * cut + Vector2(4, 4), cut - Vector2(8, 8))
	image.filter_clip = true
	return image


static func stitched(id: String) -> bool:
	return StoryLogManager.read_entries.has(id) and (
		not REPLIES.has(id) or GameManager.has_story_flag(REPLIES[id])
	)


static func ready(volume: int) -> bool:
	if volume < 0 or volume >= VOLUMES.size():
		return false
	if volume == 5:
		for previous in 5:
			if not ready(previous):
				return false
	for id in VOLUMES[volume].stitch:
		if not stitched(id):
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
