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
	"rail_letter": ["候车铃已响过，怎么还有一车的信？", "最后一封信上的小名，我认得。"],
	"cedar_wax": ["旧蜡的气味，像三片不同的松林。", "吊桥下，送药的灯一盏接一盏。"],
	"night_baton": ["交棒的人回来了，湖边的灯怎么还没熄？", "灯留给最后到家的人。"],
	"blue_harbour": ["栈桥的浮索少了一个圈。", "救上来七个人，药一点也没湿。"],
	"rill_race": ["百叶上的红砂，是从上游来的。", "雪底下果真还有一条河。"],
	"tidal_clock": ["两面钟停在同一刻，摆锤却不见了。", "两针相遇的时候，有人在这里等过。"],
	"twin_vanes": ["两股风隔着回廊，谁也推不动那片帆。", "东西两翼的风，终于碰了头。"],
	"woven_shelter": ["穿堂风一吹，织机上就缺了一线。", "布帘暖了，外头的风还在。"],
	"rescue_kite": ["那只红鸢向着山谷，像在找人。", "山背上多了三盏往家走的灯。"],
	"organ_stop": ["折管深处，少了半句曲子。", "空一拍，等井下答铃。"],
	"ore_shift": ["空车和重车的磅单，为什么要钉在一起？", "卸完的空车，正好能载人回去。"],
	"bronze_eclipse": ["河里有一轮碎了的太阳。", "下面换班的人也能看见天亮了。"],
	"waxing_dial": ["星从东边升起，怎么又从西边升了一次？", "两座楼，原来望着同一颗星。"],
	"old_summit": ["旗绳断了，结还在两头。", "旧旗上写的是山脚的门牌。"],
	"earthshine": ["师父说过，夜色最淡时，别只看天上。", "远处亮着一盏等人的灯。"],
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
	if scene.has_method("survey_routes") and is_instance_valid(scene.active):
		var key: String = scene.active.route.get("assignment", "")
		if INSCRIPTIONS.has(key):
			return INSCRIPTIONS[key][int(GameManager.has_story_flag(key))]
		if GameManager.has_story_flag(scene.book.summit_flag):
			return ["邮车已经赶上了前面的药橇。", "水声又回到秤房底下了。", "山口的铃在顺风响。", "吊篮转向了山脚。", "桥面上终于落下了月光。"][
				scene.book.chapter - 1
			]
	match GameManager.current_room_id:
		"rescue_flag_run", "rescue_flag_roost":
			return (
				"师父的滑痕，刻在领滑员的罗盘上。"
				if GameManager.has_story_flag(GameManager.GUIDE_COMPASS)
				else "回风旗谷尽头，埋着领滑员的罗盘。"
			)
		"rescue_crown_run", "rescue_crown_roost":
			return "归途罗盘的针尖指向山脚。" if GameManager.has_story_flag(GameManager.HOME_COMPASS) else "双旗下的刻痕，和归途罗盘的一样。"
		"gauge_station", "gauge_basin", "gauge_traverse":
			return (
				"北岸的尺，为什么在听冰下的声音？"
				if GameManager.has_story_flag("highland_lake_gauge_raised")
				else "北岸的缆绳，一直垂到东边那扇暖窗。"
			)
	match area(scene):
		"IntroCabin", "TestMap":
			return "两声铃响，就回家吃饭。" if GameManager.has_story_flag("final_boss_defeated") else "师父去找药橇了。山上怎么只响了一声铃？"
		"ForestPost":
			return "邮车的滑痕，到横锯林就断了。"
		"GlacierMaze":
			return "药橇空着，秤盘为什么没升起来？" if not GameManager.has_story_flag("boss1_defeated") else "药橇上那缕红线，一直飘向风门。"
		"RimeWorks":
			return "引水渠冻住了，上闸的水尺却一直在动。"
		"BlizzardHighlands":
			return "守卫的盾，为什么朝着山下？" if not GameManager.has_story_flag("boss2_defeated") else "师父没有往上走。盾后是一架下井的梯子。"
		"WindAbbey":
			return "钟还挂在屋脊上，风少了一片叶子。"
		"IceCave":
			return (
				"那第二声铃，是回声，还是有人在答？" if not GameManager.has_story_flag("boss3_defeated") else "锁链松了。换班表上还剩最后一个人。"
			)
		"ChimeFault":
			return "空吊篮还朝着矿井，交班钟少了钟舌。"
		"SnowyPeak":
			return "最后一班，谁来接？" if not GameManager.has_story_flag("final_boss_defeated") else "山脚的灯亮了。汤还热着吗？"
		"MoonTraverse":
			return "月光照在断桥上，刻度却偏了一格。"
		"PackTraverse", "NorthTraverse":
			if Relay.paired():
				return "听清了。一声是我，两声是山那边。"
			if GameManager.has_story_flag(Relay.NORTH):
				return "北壁的铃绳，绷到枕木尽头就断了。"
			if GameManager.has_story_flag(Relay.WEST):
				return "有一截红绳，挂在矿工踩出来的窄脊上。"
			return "三座驿站的驮铃，用的是同一根绳。" if area(scene) == "PackTraverse" else "冰脊的另一侧，传来井下的钟声。"
		"EndingVillage":
			return (
				"门开着。桌上摆了两只碗。" if GameManager.has_story_flag("descent_homecoming_complete") else "村口的板痕一直通到训练坡。"
			)
	return ""
