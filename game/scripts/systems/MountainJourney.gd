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
