extends RefCounted

# Shared by the pickup and the optional keepsake spread. Entries use the
# existing story flag, so old saves need no new inventory or migration.
const Relics := preload("res://scripts/systems/TrailRelics.gd")
const Hardware := preload("res://scripts/systems/TrailHardware.gd")
const State := preload("res://autoload/GameManager.gd")
const Part := Hardware.Part

# In reading order, not the order in which the skier found them.
# [art, title, inscription]; guide parts keep their own atlas.
const ITEMS := {
	"hidden_cache_training_peak": [Part.PACK, "训练场旧背包", "袋底的松脂蜡裹着一片木头。\n师父在上面刻了两道弧。\n\n「第一课。先学会停，再比谁快。」"],
	"hidden_cache_entry_valley_upper": [Part.CACHE, "旧升降架工具箱", "扳手底下压着一块蜡，捏一下就软了。\n原来修升降架的人也得自己滑着回去。"],
	"hidden_cache_entry_observatory": [Part.CAIRN, "师父的测风罗盘", "盘背刻满密密的短线。\n师父每来一次就添一笔，\n最后两笔挤到了背带底下。"],
	"viaduct_last_mailbag": [Part.MAIL, "末班邮袋", "车资还缝在夹层里。\n收件人写着「桥下值班房」，\n信封背面画了一扇亮窗。"],
	"back_mountain_mail": [Part.POSTMARK, "熏黑的邮戳", "烘信人最后盖的一戳，煤黑印在信封背面。\n正面朝着火烘，墨水一点没花。"],
	"coat_batting": Relics.GOODS.coat_batting,
	"post_sled_runner": Relics.GOODS.post_sled_runner,
	"post_winch_gear": Relics.GOODS.post_winch_gear,
	Hardware.SUN_BEARING: [Part.SUN_PLATE, "向阳面的测绘片", "小小的日轮下刻着旧骑士团的换班道。\n一笔横穿山腰，避开了四道锁。"],

	"hidden_cache_glacier_lock": [Part.CAIRN, "守夜人暗格", "一片星纹木牌，裹在头盔的旧绒里。\n\n「第二课。雪印上积了几粒新雪？\n猜猜我走了多久。」"],
	"glacier_high_route_patrol_cache": [Part.PACK, "旧巡山人的腰包", "系口用了两截红布。一个结打得紧，\n另一个小得只够套住孩子的手腕。"],
	"hidden_cache_glacier_archive": [Part.MAIL, "第一锁测绘袋", "把透晶片压在图上，山腹多出一行细字。\n「今夜替岚爪巡半圈。」"],
	"cirque_blue_core": [Part.CRYSTAL, "蓝冰层样", "隔着一掌厚的蓝冰，我认出师父的红线。\n大封雪那年，雪一下子盖过了整根路桩。"],
	Relics.CLASP_FLAG: Relics.GOODS[Relics.CLASP_FLAG],
	Relics.MATCH_FLAG: Relics.GOODS[Relics.MATCH_FLAG],
	Relics.PIN_FLAG: Relics.GOODS[Relics.PIN_FLAG],
	"cirque_cloud_spurs": [Part.CACHE, "逆风齿蜡", "顺着板底摸过去，平平的。\n倒着一摸，蜡纹轻轻咬住了指肚。\n难怪上坡蹬得住。"],
	"coat_copper": Relics.GOODS.coat_copper,
	"coat_oilskin": Relics.GOODS.coat_oilskin,
	"back_mountain_thaw": [Part.GAUGE, "第一枚水尺", "守水人临走把尺翻了个面。\n背上的数倒着排，冰每薄一寸，\n离开闸便近一寸。"],
	"rime_gauge": Relics.GOODS.rime_gauge,

	"hidden_cache_watchtower": [Part.PACK, "哨塔夹层补给", "小风标裹着软绒。迎风的木纹磨平了。\n\n「第三课。风大的时候，\n看看雪往哪儿落。」"],
	"highland_survey_fieldbook": [Part.MAIL, "北岸水位手簿", "末页一团水渍。师父先画了渡绳，\n水涨一截，她就往上挪一笔。\n最上面，三个孩子已经到了岸边。"],
	"highland_wind_trace": [Part.GAUGE, "浮冰上的刻痕", "断尺背上一长两短。\n我用指甲刮过那三道槽，\n冰底下也响了三下。"],
	"back_mountain_sail": [Part.SHUTTLE, "收帆梭", "帆工收起最后一幅帆，没卷上桅杆。\n梭眼里那根红线，把帆角缝在了担架上。"],
	"well_vane_part": [Part.SHUTTLE, "帆里的银衬", "拆开帆角，银线贴在指尖上，\n过了好一会儿才凉。"],
	State.GUIDE_COMPASS: [Part.GUIDE_DIAL, "领滑员的罗盘", "盘背两道滑痕，和师父的板刃一样宽。\n\n生命上限 +%d" % State.GUIDE_VITALITY],
	"abbey_vane": Relics.GOODS.abbey_vane,
	"abbey_prism": Relics.GOODS.abbey_prism,

	"hidden_cache_upper_cave": [Part.CACHE, "钟乳石廊道暗箱", "木片上结的冰化开了，\n第三道刻线比前两道短。\n\n「第四课。敲完别急，等人家答。」"],
	"hidden_cache_chain_memory": [Part.CACHE, "锁链测绘匣", "纸上原来画着一条绷直的链。\n师父划掉一截，添了道石槽。\n铅笔下得重，纸背也凸了起来。"],
	"underice_inspection_box": [Part.CACHE, "检修员的铁匣", "检修员用黄铜铸了枚交班筹。\n巨人的掌印缩得这样小，\n我一握拳，就把它藏住了。"],
	"foundry_third_impression": [Part.CACHE, "第三锁的空印模", "锁面三道杠，翻过来却是半个掌印。\n那天浇铸时，他的手还托在下面。"],
	"foundry_return_chime": [Part.FORKS, "报平安的音叉", "矿工把叉柄抵在冰壁上。一长，两短。\n远在湖面的人听见，\n就知道这一班都回来了。"],
	"back_mountain_echo": [Part.FORKS, "一对听音叉", "听铃人下班前，把一支留在井口，\n另一支递给了接班的姑娘。两支靠拢，\n我连袖口的颤动都听得见。"],
	"well_prism_part": [Part.CRYSTAL, "冰瀑透晶片", "冰瀑磨圆了镜片的棱角。往眼前一遮，\n水花分成了千万颗亮晶晶的珠子。"],
	"chime_tongue": Relics.GOODS.chime_tongue,
	Hardware.MOON_BEARING: [Part.MOON_PLATE, "背面的测绘片", "月牙下有道磨亮的绳槽。交班簿上写着：\n「两头各守一班。红绳就这一根。」"],

	"hidden_cache_summit_shelf": [Part.CAIRN, "王座后方的路费", "拼上最后一片木牌。我小时候\n只认得背面那行字的头两个。\n\n「第五课。回头看看，谁还没跟上？」"],
	"back_mountain_crown": [Part.ASTROLABE, "不指王座的星盘", "观星人封窗前，把盘座转了半圈。\n铜线上头一颗是星，\n底下那一排全是村里的窗。"],
	"well_lune_part": [Part.PACK, "月台旧银衬", "外衣已经磨破，拆下来的衬子却完好。\n翻到里面，每一针都借了一点月光。"],
	State.HOME_COMPASS: [Part.HOME_DIAL, "归途罗盘", "针尖指着山脚。「这次换你领路。」\n\n守锁者收招时，首次命中恢复 3% 生命。"],
	"moon_vernier": Relics.GOODS.moon_vernier,
}


static func collected() -> Array[String]:
	var found: Array[String] = []
	for id: String in ITEMS:
		if GameManager.has_story_flag(id):
			found.append(id)
	return found
