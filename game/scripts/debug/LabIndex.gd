extends RefCounted

# Only names live in the index. The skier lands on the current terrain, not
# coordinates copied from another revision of the level.
const Journey := preload("res://scripts/systems/MountainJourney.gd")
const ACTS := Journey.ACTS
const KEEPERS := {
	"star_vault": ["岚爪", "boss1_defeated", "IceLynxBoss"],
	"wind_chapel": ["寒冰守卫", "boss2_defeated", "FrozenGuardBoss"],
	"chain_crucible": ["雪崩巨人", "boss3_defeated", "AvalancheGiantBoss"],
	"crown_sanctum": ["雪王", "final_boss_defeated", "SnowKingBoss"]
}
const BOOKS := Journey.BOOKS
const ROOMS := Journey.ROOMS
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
	"PackTraverse": {"TraverseRest": "驮道营火", "SurveyRecord": "驮铃记录", "RelayBell": "鞍口回铃"},
	"NorthTraverse": {"TraverseRest": "北壁营火", "SurveyRecord": "北壁记录", "RelayBell": "踏脊回铃"},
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
