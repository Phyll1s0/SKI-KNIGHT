extends RefCounted

# One spine per act. The desk, atlas and local playtest index must classify
# the two saddles the same way, without changing which routes are open.
const Relay := preload("res://scripts/systems/HandoffBell.gd")
const ACTS := [
	["IntroCabin", "TestMap", "ForestPost", "PackTraverse"],
	["GlacierMaze", "RimeWorks"],
	["BlizzardHighlands", "WindAbbey"],
	["IceCave", "ChimeFault", "NorthTraverse"],
	["SnowyPeak", "MoonTraverse", "EndingVillage"]
]
const SPINE := ["TestMap", "GlacierMaze", "BlizzardHighlands", "IceCave", "SnowyPeak"]
const BOOKS := {
	"ForestPost": "Pine", "RimeWorks": "Rime", "WindAbbey": "Abbey", "ChimeFault": "Fault", "MoonTraverse": "Lune"
}
# The room survey and the testing index share the names of the fixed slopes.
# Interior circuits get their room IDs from the regional books instead.
const ROOMS := {
	"TestMap":
	{
		"training_yard": "废弃训练场",
		"training_ridge": "训练山脊",
		"snow_shed": "山腹防雪棚",
		"mountain_pass": "山口营地",
		"cedar_valley": "松雪谷",
		"bell_shelter": "风铃庇护所",
		"bell_hill": "钟坡",
		"lift_gorge": "旧升降沟",
		"mentor_observatory": "师父瞭望台",
		"glacier_pass": "第一锁山口",
		"post_cutting": "背风邮沟",
		"mail_viaduct": "悬空运邮桥",
		"east_post": "冰川东邮站",
		"rescue_post_desk": "雾间邮局",
		"rescue_post_sort": "分拣滑槽",
		"rescue_post_basin": "接袋湾",
		"rescue_post_haul": "折返索道",
		"rescue_post_rail": "背风拱廊",
		"rescue_post_clock": "报时塔",
		"rescue_post_roof": "赤瓦屋脊",
		"rescue_post_balcony": "朝日投递台",
		"rescue_mail_hall": "挂袋分拣道",
		"rescue_mail_loft": "末班投递窗",
		"rescue_mail_back": "炭窑背道",
		"rescue_mail_back_ledge": "烘袋斜廊"
	},
	"GlacierMaze":
	{
		"melt_camp": "融冰营地",
		"three_ice_tongues": "三段冰舌",
		"nightwatch_gallery": "旧巡山廊",
		"first_lock_antechamber": "第一锁前庭",
		"lynx_lock_room": "风廊换索台",
		"star_vault": "星霜冰窟",
		"sealed_ice_archive": "封冰档案室",
		"weigh_west_flume": "西引雪槽",
		"glacier_weighhouse": "运药秤房",
		"weigh_sorting_loft": "秤盘夹楼",
		"weigh_east_flume": "东送橇道",
		"cirque_cloud": "云上测风所",
		"cirque_mouth": "东冰斗口",
		"cirque_core": "蓝冰取样龛",
		"cirque_moraine": "侧碛长台",
		"cirque_lock_spur": "换索长坡",
		"cirque_arete": "云刃分水脊",
		"cirque_bivouac": "背风宿营地",
		"cirque_chimney": "鸣风井",
		"cirque_balloon": "探空台",
		"cirque_ascent": "冰斗东坡",
		"cirque_pass": "东风鞍口",
		"rescue_haul_bed": "运药斜井",
		"rescue_haul_trestle": "悬橇栈道",
		"rescue_haul_winch": "绞盘井",
		"rescue_haul_return": "回索冰檐",
		"rescue_haul_vestibule": "残星台",
		"rescue_haul_loft": "绞盘暗室",
		"rescue_thaw_hall": "解冻渠",
		"rescue_thaw_loft": "铜炉样本库",
		"rescue_thaw_back": "蓝冰背槽",
		"rescue_thaw_back_ledge": "融水量台"
	},
	"BlizzardHighlands":
	{
		"buried_watchtower": "被埋哨塔",
		"crosswind_corridor": "横风长廊",
		"wind_column_rift": "风柱裂口",
		"guard_antechamber": "守卫前庭",
		"second_lock_wind_gate": "第二锁风门",
		"lake_inlet": "溢洪堤",
		"gauge_basin": "测雪湖盆",
		"gauge_traverse": "北岸标尺廊",
		"gauge_station": "雪尺水房",
		"east_lee": "背风湖岸",
		"wind_spur": "折风岬",
		"rescue_flag_run": "回风旗谷",
		"rescue_flag_roost": "守风台",
		"wind_chapel": "风眼礼堂",
		"rescue_sails_vale": "溢洪引槽",
		"rescue_sails_gallery": "反帆栈桥",
		"rescue_sails_loft": "回风轮室",
		"rescue_sail_hall": "旧风帆绳场",
		"rescue_sail_loft": "缝帆夹楼",
		"rescue_sail_back": "背风折廊",
		"rescue_sail_back_ledge": "收帆横梁",
		"rescue_vane_0": "风车底仓",
		"rescue_vane_1": "回风叶道",
		"rescue_vane_2": "帆轴天窗",
		"rescue_vane_pass": "晾帆坡",
		"rescue_vane_works": "红翼工棚"
	},
	"IceCave":
	{
		"blue_lantern_entrance": "蓝灯洞口",
		"black_square_maze": "黑方迷道",
		"broken_bridge_well": "碎桥深井",
		"white_night_core_antechamber": "白夜核心前庭",
		"giant_lock_room": "巨人锁室",
		"chain_memory_room": "锁链记忆室",
		"spillway_turn": "西井回水弯",
		"inspection_walk": "量冰栈桥",
		"buried_river": "伏冰河床",
		"drumhouse": "东井卷扬房",
		"chain_intake": "卸链巷",
		"die_bed": "冷模沟",
		"stamp_walk": "冲印长栈",
		"bell_hollow": "听冰槽",
		"echo_vault": "回声穹桥",
		"chain_crucible": "铸锁炉心",
		"rescue_cast_stove": "矿钟试音场",
		"rescue_cast_canal": "听风炉沟",
		"rescue_cast_heel": "炉腰",
		"rescue_cast_tongue": "舌簧桥",
		"rescue_cast_drum": "回声鼓楼",
		"rescue_cast_gallery": "烟道屋脊",
		"rescue_cast_pour": "浇口",
		"rescue_cast_pit": "熔炉分水台",
		"rescue_cast_glass": "泄水冷渠",
		"rescue_cast_copper": "重锤房",
		"rescue_cast_cauldron": "铅银渠",
		"rescue_cast_etch": "酸洗廊",
		"rescue_cast_scrap": "弃渣坑",
		"rescue_cast_wall": "快锤房",
		"rescue_cast_bath": "回火桥",
		"rescue_cast_dome": "撞钟穹顶",
		"rescue_cast_choir": "炉心厅",
		"rescue_echo_hall": "回声排水廊",
		"rescue_echo_loft": "听铃暗室",
		"rescue_echo_back": "层岩鸣井",
		"rescue_echo_back_ledge": "第二听音台",
		"rescue_prism_0": "青晶潭",
		"rescue_prism_1": "悬瀑腰洞",
		"rescue_prism_2": "三晶天井",
		"rescue_prism_pass": "引水槽",
		"rescue_prism_works": "水轮炉心"
	},
	"SnowyPeak":
	{
		"pilgrimage_ridge": "朝圣山脊",
		"crown_steps": "王冠阶",
		"throne_antechamber": "王座前庭",
		"snow_king_arena": "王座山门",
		"new_snow_descent": "新雪道下山",
		"summit_ribbon": "归乡旗栈",
		"rescue_crown_run": "悬星旗脊",
		"rescue_crown_roost": "王冠尽头",
		"crown_sanctum": "无冠圣堂",
		"rescue_crown_hall": "避雪巡更线",
		"rescue_crown_loft": "末席瞭望台",
		"rescue_crown_back": "山背观星隙",
		"rescue_crown_back_ledge": "缺月栈",
		"rescue_lune_0": "藏月门",
		"rescue_lune_1": "星仪回廊",
		"rescue_lune_2": "月弧天台",
		"rescue_lune_pass": "子午阶",
		"rescue_lune_works": "旧观星台"
	},
	"PackTraverse":
	{"pack_yard": "驮铃西场", "pack_basin": "石拱沉谷", "pack_col": "枕木鞍口", "pack_crown": "驮铃高架", "pack_shelf": "接橇台"},
	"NorthTraverse":
	{"north_col": "双尖峰北口", "north_fan": "冰碛扇", "north_foot": "望星坡脚", "north_rail": "悬斗冰檐", "north_steps": "矿工踏脊"}
}
const VIEWS := {
	"IntroCabin": "dawn_refuge.png",
	"TestMap": "dawn_refuge.png",
	"GlacierMaze": "glacier_gorge.webp",
	"BlizzardHighlands": "wind_abutment.webp",
	"IceCave": "ice_cave_painterly_backdrop.png",
	"SnowyPeak": "crown_daybreak.webp",
	"EndingVillage": "foothill_homes.webp",
}

# Only the open book has a caption, and only for the trail under the skis.
const INSCRIPTIONS := {
	"rail_letter": ["袋底有封信，邮戳重得透了纸。", "学会刹车那天，整条邮路都知道了。"],
	"cedar_wax": ["一刮旧蜡，满手松香。", "那个歪歪扭扭的圆，是我画的。"],
	"night_baton": ["头名早到了，怎么还亮着灯？", "最后一扇门合上，我才吹灭灯。"],
	"blue_harbour": ["船沿六道刻痕，舱里七双湿手套。", "她的袖子结了冰，药箱却是干的。"],
	"rill_race": ["指尖沾了点红，跟师父砚底的一样。", "雪底下，一线朱砂还在往山下走。"],
	"tidal_clock": ["两只钟，连慢都慢得一样。", "两针一碰，正好遮住那个人的名字。"],
	"twin_vanes": ["风扯着衣角，哪来的药草香？", "两股风挤在一起，药架上一片叶也不动。"],
	"woven_shelter": ["掀开帘子，冻硬的布刮得手疼。", "我趴下来，正好看见帘底那线灯光。"],
	"rescue_kite": ["线轴上缠了根红头发似的细丝。", "三粒灯火，一粒比一粒低。"],
	"organ_stop": ["铜管响到最后，总像是岔了气。", "那半拍，够队尾的人应一声。"],
	"ore_shift": ["空车的磅单，怎么也记了份重量？", "那点分量，我小时候刚刚好。"],
	"bronze_eclipse": ["水面碎成一片，晃得我睁不开眼。", "在井底，我也等到了一回日出。"],
	"waxing_dial": ["这颗星，我今晚见过两回了。", "山脚推开窗，也能看见这一颗。"],
	"old_summit": ["旗角挤满了数字，一行比一行小。", "最后那个门牌，是我家。"],
	"earthshine": ["师父总嫌我只顾着仰头看天。", "极光一退，那点暖黄才露出来。"],
}

const STATIONS := {
	"ForestPost": ["信袋压了一层雪，底下的松木还香。", "木屑还粘在袖口，邮铃已经跑远了。"],
	"RimeWorks": ["水面冻得发白，尺尖却在轻轻颤。", "我把耳朵贴在冰上，听见水又走了。"],
	"WindAbbey": ["风灌满了领口，屋脊上的钟却没响。", "风还这么大，钟声倒能传过山口了。"],
	"ChimeFault": ["空篮碰着井沿，一下，又一下。", "吊篮转向山脚，连铁索都轻了。"],
	"MoonTraverse": ["月亮落在刻度旁，差了指甲那么宽。", "板尖映出了月亮。桥那头也是。"],
}


static func area(scene: Node) -> String:
	if scene == null:
		return ""
	var zone := scene.scene_file_path.get_file().get_basename()
	return zone if GameManager.AREA_NAMES.has(zone) else String(scene.name)


static func view(scene: Node) -> Texture2D:
	var zone := area(scene)
	if scene.has_method("survey_routes") and is_instance_valid(scene.active):
		return scene.active.sky.texture
	if zone in ["PackTraverse", "NorthTraverse"] and is_instance_valid(scene.sky):
		return scene.sky.texture
	if zone in ["IntroCabin", "EndingVillage"]:
		const Foothills := preload("res://scripts/systems/FoothillVista.gd")
		if Foothills.aurora_visible():
			return Foothills.NIGHT
	var image_name: String = VIEWS.get(zone, "survey_night.webp")
	var place := GameManager.current_room_id
	if place.begins_with("rescue_haul"):
		image_name = "haul_gallery.webp"
	elif place.begins_with("rescue_sails"):
		image_name = "spillway_sails.webp"
	elif place == "star_vault":
		image_name = "first_vault.webp"
	elif place == "crown_sanctum":
		image_name = "crown_sanctum.webp"
	return load("res://assets/generated/backgrounds/" + image_name)


static func question(scene: Node) -> String:
	if scene == null:
		return ""
	var zone := area(scene)
	var shop = scene.get_node_or_null("SummitWorkshop")
	if shop:
		var thought: String = shop.memory(GameManager.current_room_id)
		if not thought.is_empty():
			return thought
	if scene.has_method("survey_routes") and is_instance_valid(scene.active):
		var key: String = scene.active.route.get("assignment", "")
		if INSCRIPTIONS.has(key):
			return INSCRIPTIONS[key][int(GameManager.has_story_flag(key))]
		if STATIONS.has(zone):
			return STATIONS[zone][int(GameManager.has_story_flag(scene.book.summit_flag))]
	if STATIONS.has(zone):
		return STATIONS[zone][0]
	match GameManager.current_room_id:
		"rescue_flag_run", "rescue_flag_roost":
			return (
				"罗盘背面两条细痕，正好合上她的板刃。"
				if GameManager.has_story_flag(GameManager.GUIDE_COMPASS)
				else "旗杆下的双痕，我在师父的旧罗盘上见过。"
			)
		"rescue_crown_run", "rescue_crown_roost":
			return "罗盘的针只认山脚。" if GameManager.has_story_flag(GameManager.HOME_COMPASS) else "两道旗影，像罗盘上合拢的双针。"
		"gauge_station", "gauge_basin", "gauge_traverse":
			return (
				"我松开手，尺背还在一下一下震。"
				if GameManager.has_story_flag("highland_lake_gauge_raised")
				else "冰下那一声闷响，震掉了缆绳上的雪。"
			)
	match zone:
		"IntroCabin", "TestMap":
			return "这回两声都听清了。" if GameManager.has_story_flag("final_boss_defeated") else "炉上的汤还冒着气。怎么只响了一声铃？"
		"GlacierMaze":
			return "岚爪松开嘴，牵绳上还沾着热气。" if GameManager.has_story_flag("boss1_defeated") else "橇上明明空着，秤盘却还坠着。"
		"BlizzardHighlands":
			return "师父的红线挂在铁梯上，往下垂。" if GameManager.has_story_flag("boss2_defeated") else "盾上积的雪，全朝着我来的那一面。"
		"IceCave":
			return "锁链一松，我才听见他喘气。" if GameManager.has_story_flag("boss3_defeated") else "我敲快了半拍。回声也会抢拍子吗？"
		"SnowyPeak":
			return "铅笔屑吹了一袖子。汤还热着吗？" if GameManager.has_story_flag("final_boss_defeated") else "风把值班表翻到了最后一格。"
		"PackTraverse", "NorthTraverse":
			if Relay.paired():
				return "我只拉了一下。隔着山，有人还了两声。"
			if GameManager.has_story_flag(Relay.NORTH) or GameManager.has_story_flag(Relay.WEST):
				return "松开手，绳子还在往山那边收。"
			return "旧骑士团的换班道。走了这么久，一道锁也没见着。" if zone == "PackTraverse" else "枕木上的绳槽，磨得跟驮铃下的一样深。"
		"EndingVillage":
			return (
				"两只碗沿都烫手。" if GameManager.has_story_flag("descent_homecoming_complete") else "村口有道歪歪扭扭的刹车印。"
			)
	return ""
