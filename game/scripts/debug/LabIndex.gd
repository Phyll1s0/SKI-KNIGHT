extends RefCounted

# Only names live in the index. The skier lands on the current terrain, not
# coordinates copied from another revision of the level.
const ACTS := [
	["IntroCabin", "TestMap", "ForestPost", "PackTraverse"],
	["GlacierMaze", "RimeWorks"],
	["BlizzardHighlands", "WindAbbey"],
	["IceCave", "ChimeFault", "NorthTraverse"],
	["SnowyPeak", "MoonTraverse", "EndingVillage"]
]
const KEEPERS := {
	"star_vault": ["岚爪", "boss1_defeated", "IceLynxBoss"],
	"wind_chapel": ["寒冰守卫", "boss2_defeated", "FrozenGuardBoss"],
	"chain_crucible": ["雪崩巨人", "boss3_defeated", "AvalancheGiantBoss"],
	"crown_sanctum": ["雪王", "final_boss_defeated", "SnowKingBoss"]
}
const BOOKS := {
	"ForestPost": "Pine", "RimeWorks": "Rime", "WindAbbey": "Abbey", "ChimeFault": "Fault", "MoonTraverse": "Lune"
}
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
const STOPS := {
	"IntroCabin": {"SavePointStart": "木屋存档"},
	"TestMap":
	{
		"SavePoint1": "训练营",
		"SupplyPointTraining": "训练坡补给",
		"SavePointBellShelter": "风铃休息点",
		"PostHouseRest": "邮局休息点",
		"PatrolPost": "雪松邮路入口",
		"HiddenCacheTrainingPeak": "训练峰宝箱",
		"WoolRoll": "烘袋绒",
		"Mailbag": "旧信袋"
	},
	"GlacierMaze":
	{
		"SavePoint1": "冰川营火",
		"ShopMerchant": "营地商人",
		"ShopMerchantRight": "东侧商人",
		"Matches": "火柴",
		"SoundingBalloon": "热气球",
		"WeatherCloth": "星纹风布",
		"CopperSpool": "铜线轴",
		"ReleaseBeam": "横梁机关",
		"LiftBrake": "升降机制动器",
		"HaulPin": "橇销",
		"SledHatch": "运药井口",
		"PatrolPost": "引水线入口",
		"VaultMouth": "岚爪门前",
		"BivouacRest": "背风营火",
		"CloudWax": "上坡蜡"
	},
	"BlizzardHighlands":
	{
		"SavePoint1": "高地营火",
		"WorkshopMerchant": "工坊商人",
		"WorkshopMerchantBossApproach": "前庭商人",
		"RunMouth": "风旗起点",
		"RunFinish": "风旗终点",
		"CourtMouth": "寒冰守卫门前",
		"RaiseLakeGauge": "水尺机关",
		"CalibrateWatchtowerWindVane": "风向仪",
		"PatrolPost": "修院入口",
		"RefitCache": "雪具配件",
		"Prize": "旗阵奖品"
	},
	"IceCave":
	{
		"SavePoint1": "洞口营火",
		"SavePoint2": "上层营火",
		"SavePoint3": "深井营火",
		"SavePoint4": "锁室营火",
		"CourtMouth": "雪崩巨人门前",
		"DrumClutch": "卷筒机关",
		"InspectionBox": "检修箱",
		"CastMark": "旧印模",
		"ReturnChime": "回声钟",
		"Ingot": "铸锭",
		"PatrolPost": "井下钟班入口",
		"RefitCache": "雪具配件"
	},
	"SnowyPeak":
	{
		"SavePoint1": "雪峰营火",
		"SavePoint3": "王座营火",
		"CourtMouth": "雪王门前",
		"RunMouth": "星旗起点",
		"RunFinish": "星旗终点",
		"StartDescentCableWinch": "下山缆车",
		"PatrolPost": "弦月台入口",
		"RefitCache": "雪具配件",
		"Prize": "旗阵奖品"
	},
	"PackTraverse": {"TraverseRest": "驮道营火", "SurveyRecord": "驮铃记录"},
	"NorthTraverse": {"TraverseRest": "北壁营火", "SurveyRecord": "北壁记录"},
	"EndingVillage": {"GuideNpc": "村口向导", "SmithNpc": "铁匠", "ChildNpc": "村里的孩子"}
}
const WARDENS := {
	"GlacierGuard": "冰川卫兵",
	"BellCourier": "铃使",
	"RedSailCaptain": "红帆长",
	"MillOverseer": "磨坊监工",
	"AstralPriestess": "司曜巫女"
}

var destinations: Dictionary = {}


func _put(act: int, zone: String, kind: String, id: String, title: String, room := "") -> void:
	var uid := zone + ":" + kind + ":" + id
	destinations[uid] = {
		"key": uid,
		"act": act,
		"zone": zone,
		"kind": kind,
		"id": id,
		"title": title,
		"room": room,
		"area": GameManager.AREA_NAMES[zone]
	}


func catalogue() -> Dictionary:
	if not destinations.is_empty():
		return destinations
	for i in ACTS.size():
		for zone: String in ACTS[i]:
			var act := i + 1
			_put(act, zone, "起点", zone, GameManager.AREA_NAMES[zone])
			var rooms: Dictionary = ROOMS.get(zone, {})
			for id: String in rooms:
				if KEEPERS.has(id):
					_put(act, zone, "首领", id, KEEPERS[id][0] + " · " + rooms[id], id)
				else:
					_put(act, zone, "房间", id, rooms[id], id)
			for id: String in STOPS.get(zone, {}):
				_put(act, zone, "地标", id, STOPS[zone][id])
			if not BOOKS.has(zone):
				continue
			var book = load("res://scripts/patrol/%sBook.gd" % BOOKS[zone]).new()
			for r in book.routes.values():
				_put(act, zone, "房间", r.id, r.name, r.id)
				for item in r.stops:
					var label: String = item.label
					var kind := "地标"
					if item.kind == "guard":
						label = WARDENS.get(item.actor, item.actor)
						kind = "精英"
					elif item.kind == "medicine":
						label = "补给"
					elif item.kind == "scale":
						label = "秤台"
					elif label.is_empty():
						label = item.get("verb", "")
					if label.is_empty():
						continue
					_put(act, zone, kind, item.flag, r.name + " · " + label, r.id)
	return destinations


static func path(zone: String) -> String:
	return "res://scenes/maps/" + zone + ".tscn"
