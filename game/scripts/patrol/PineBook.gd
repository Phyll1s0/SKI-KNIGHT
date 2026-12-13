extends "res://scripts/patrol/PassBook.gd"

const Fittings := preload("res://scripts/systems/TrailHardware.gd").Part


func _init() -> void:
	chapter = 1
	parent_map = "TestMap"
	title = "雪松邮路"
	first = "fir_line"
	last = "white_mail"
	home_link = "east_post"
	completed = "forest_post_passed"
	summit_flag = "post_sled_away"
	artwork.assign(
		[
			"fir_hospice.webp",
			"postal_sunrise.webp",
			"snow_mountain_parallax_dawn.png",
			"rescue_depot.webp",
			"sawmill_valley.webp"
		]
	)
	tile = Spans.POST
	var fir_line := trail(
		"fir_line",
		"苍松口",
		Vector2(0, 3),
		0,
		[
			bend(Land.MEADOW, POSTS),
			bend(Land.HUMP, FIR),
			bend(Land.SHELF, CARVE),
			bend(Land.FAN, BRIDGE),
			bend(Land.SPRING, DRUM),
			bend(Land.SWITCH, GLIDE, true)
		],
		MAIN
	)
	var post_yard := trail(
		"post_yard",
		"邮橇分拨场",
		Vector2(1, 3),
		1,
		[
			bend(Land.MORAINE, OVERLOOK, true),
			bend(Land.SHELF, CARVE),
			bend(Land.TUNNEL, CARVE),
			bend(Land.RUNOUT, GLIDE),
			bend(Land.BOWL, OVERLOOK),
			bend(Land.WEIR, GLIDE)
		],
		MAIN
	)
	var timber_cut := trail(
		"timber_cut",
		"横锯林",
		Vector2(1, 2),
		0,
		[
			bend(Land.SWITCH, DRUM),
			bend(Land.DELTA, BRIDGE, true),
			bend(Land.TWIN, CARVE),
			bend(Land.MEADOW, FIR, true),
			bend(Land.FAN, SPUR),
			bend(Land.HUMP, COVE),
			bend(Land.SLIP, POSTS)
		],
		MAIN
	)
	var turn_basin := trail(
		"turn_basin",
		"采脂斗",
		Vector2(2, 2),
		2,
		[
			bend(Land.SPRING, GLIDE, true),
			bend(Land.BEND, FIR),
			bend(Land.SHELF, POSTS),
			bend(Land.NARROW, SPUR),
			bend(Land.TROUGH, OVERLOOK),
			bend(Land.DRUMLIN, RUSH, true),
			bend(Land.RUNOUT, DRUM)
		],
		MAIN
	)
	var sled_shop := trail(
		"sled_shop",
		"滑木匠铺",
		Vector2(2, 1),
		1,
		[
			bend(Land.FAN, BRIDGE),
			bend(Land.KNEE, RUSH, true),
			bend(Land.MEADOW, POSTS),
			bend(Land.MORAINE, SHEPHERD),
			bend(Land.TUNNEL, SPUR),
			bend(Land.WEIR, RUSH)
		],
		MAIN
	)
	var post_incline := trail(
		"post_incline",
		"空筐斜道",
		Vector2(2, 3),
		3,
		[
			bend(Land.KNEE, POSTS),
			bend(Land.MORAINE, CARVE, true),
			bend(Land.FAN, WINCH),
			bend(Land.DELTA, FIR),
			bend(Land.MEADOW, SWITCHBACK),
			bend(Land.TROUGH, OVERLOOK, true)
		],
		MAIN
	)
	var forage := trail(
		"forage",
		"曲木围场",
		Vector2(3, 3),
		0,
		[
			bend(Land.RUNOUT, DRUM),
			bend(Land.SLIP, CREST),
			bend(Land.TROUGH, BRIDGE),
			bend(Land.SPRING, SHEPHERD),
			bend(Land.TWIN, DIVE),
			bend(Land.MEADOW, RUSH, true),
			bend(Land.MORAINE, CARVE)
		],
		MAIN
	)
	var wind_fir := trail(
		"wind_fir",
		"松涛垭口",
		Vector2(4, 3),
		2,
		[
			bend(Land.HUMP, RUSH),
			bend(Land.BOWL, TRAVERSE),
			bend(Land.BEND, FIR),
			bend(Land.HEADWALL, GLIDE),
			bend(Land.FAN, GUST),
			bend(Land.SHELF, DRUM, true),
			bend(Land.SLIP, RUSH)
		],
		MAIN
	)
	var white_mail := trail(
		"white_mail",
		"白信坡",
		Vector2(5, 3),
		1,
		[
			bend(Land.BELL, CARVE, true),
			bend(Land.TUNNEL, POSTS),
			bend(Land.WAVE, FIR),
			bend(Land.DELTA, BRIDGE),
			bend(Land.SPRING, SHEPHERD, true),
			bend(Land.MEADOW, GLIDE)
		],
		MAIN
	)
	var pine_cellar := trail(
		"pine_cellar",
		"暖灰暗仓",
		Vector2(0, 2),
		3,
		[bend(Land.BEND, SPUR), bend(Land.NARROW, FIR, true), bend(Land.BOWL, OVERLOOK)],
		HIDDEN
	)

	var saw_cradle := trail(
		"saw_cradle",
		"森梭谷",
		Vector2(3, 2),
		0,
		[
			bend(Land.CREVASSE, CARVE, true),
			bend(Land.BOWL, HANDOFF),
			bend(Land.DELTA, TRAVERSE),
			bend(Land.NARROW, SHEPHERD, true),
			bend(Land.DRUMLIN, POSTS),
			bend(Land.TUNNEL, GLIDE, true)
		],
		SIDE
	)
	var lantern_crane := trail(
		"lantern_crane",
		"林梢吊台",
		Vector2(3, 1),
		1,
		[
			bend(Land.SLIP, BRIDGE),
			bend(Land.MORAINE, CREST),
			bend(Land.RUNOUT, POSTS, true),
			bend(Land.WEIR, TRAVERSE),
			bend(Land.SWITCH, GLIDE, true),
			bend(Land.KNEE, SPUR)
		],
		SIDE
	)
	var kerf := trail(
		"kerf",
		"枕木缝",
		Vector2(3, 0),
		3,
		[
			bend(Land.FAN, WINCH),
			bend(Land.MEADOW, FIR),
			bend(Land.TUNNEL, SPUR, true),
			bend(Land.BEND, DRUM),
			bend(Land.BANK, BRIDGE)
		],
		SIDE
	)
	var saw_bridge := trail(
		"saw_bridge",
		"锯齿瀑布",
		Vector2(4, 0),
		4,
		[
			bend(Land.SPRING, TRESTLE),
			bend(Land.MORAINE, SHEPHERD),
			bend(Land.WEIR, CARVE),
			bend(Land.RUNOUT, SHEPHERD),
			bend(Land.FAN, SPUR),
			bend(Land.SWITCH, GLIDE)
		],
		SIDE
	)
	var resin_stacks := trail(
		"resin_stacks",
		"冻木堆场",
		Vector2(4, 1),
		4,
		[
			bend(Land.WEIR, GLIDE, true),
			bend(Land.TUNNEL, FIR),
			bend(Land.SPRING, POSTS),
			bend(Land.DELTA, WINCH),
			bend(Land.MEADOW, DRUM),
			bend(Land.HUMP, BRIDGE, true)
		],
		SIDE
	)
	var lantern_room := trail(
		"lantern_room",
		"煤油灯室",
		Vector2(5, 1),
		3,
		[
			bend(Land.FAN, POSTS, true),
			bend(Land.SHELF, RUSH),
			bend(Land.TUNNEL, SPUR),
			bend(Land.SWITCH, FIR, true),
			bend(Land.BOWL, OVERLOOK)
		],
		HIDDEN
	)
	var saw_apron := trail(
		"saw_apron",
		"锯坊回索",
		Vector2(3, 4),
		4,
		[bend(Land.BELL, CARVE, true), bend(Land.KNEE, WINCH), bend(Land.SPRING, GLIDE)],
		SIDE
	)

	connect_route(fir_line, RIGHT, post_yard, LEFT)
	connect_route(post_yard, 3, timber_cut, LEFT)
	connect_route(timber_cut, RIGHT, turn_basin, LEFT)
	connect_route(turn_basin, RIGHT, sled_shop, LEFT)
	connect_route(
		sled_shop,
		RIGHT,
		post_yard,
		1,
		"post_sled_runner",
		"post_chute_open",
		{"part": Parts.SHOE, "hint": "滑木没上车。"}
	)
	connect_route(
		post_yard, RIGHT, post_incline, LEFT, "post_sled_away", "", {"part": Parts.SHOE, "hint": "邮橇还没出场。"}
	)
	connect_route(post_incline, RIGHT, forage, LEFT)
	connect_route(forage, RIGHT, wind_fir, LEFT)
	connect_route(wind_fir, RIGHT, white_mail, LEFT)
	connect_route(timber_cut, 4, pine_cellar, RIGHT)
	stop(
		post_yard,
		2,
		"sled",
		"post_sled_away",
		"邮橇上路",
		{
			"needs": "post_sled_runner",
			"part": Parts.SHOE,
			"hint": "车底少副滑木，木屑沾着松脂。",
			"verb": "装回滑木",
			"seat": Vector2(14, -17),
			"height": 36
		}
	)
	stop(sled_shop, 4, "guard", "post_courier_relief", "", {"actor": "BellCourier", "at": 0.325})
	stop(sled_shop, 4, "relic", "post_sled_runner")
	stop(
		forage,
		2,
		"record",
		"undelivered_mail",
		"被退回的药签",
		{"prop": Fittings.PACK, "story": "投递地点那一栏被划掉了。\n草草补了两个字：风下。"}
	)
	stop(post_incline, 3, "medicine", "post_incline_remedy")
	stop(pine_cellar, 0, "record", "ash_sleeping", "炭纸上的星号", {"story": "木炭堆后有双小脚印。\n一排向着门，一排向着炉子。炉门里塞着封给巡山人的信。"})

	connect_route(turn_basin, 3, saw_cradle, LEFT)
	connect_route(saw_cradle, RIGHT, lantern_crane, LEFT)
	connect_route(lantern_crane, RIGHT, kerf, LEFT)
	connect_route(kerf, RIGHT, saw_bridge, LEFT)
	connect_route(saw_bridge, RIGHT, resin_stacks, LEFT)
	connect_route(resin_stacks, RIGHT, saw_cradle, 1, "", "mill_log_drop")
	connect_route(resin_stacks, 3, lantern_room, LEFT)
	connect_route(
		post_incline, 2, saw_apron, LEFT, "post_winch_live", "", {"part": Parts.GEAR, "hint": "绞盘缺了半圈齿。"}
	)
	connect_route(saw_apron, RIGHT, wind_fir, 2, "", "mill_return_raised")
	stop(
		post_incline,
		1,
		"set",
		"post_winch_live",
		"回索转了",
		{
			"prop": Fittings.WINCH,
			"part": Parts.GEAR,
			"seat": Vector2(-12, -54),
			"needs": "post_winch_gear",
			"hint": "齿槽嵌着锯屑和松脂。",
			"verb": "合齿"
		}
	)
	stop(saw_cradle, 2, "record", "wood_index", "上料号", {"story": "送往空筐斜道的齿轮少了一枚。\n昨晚锯坊收了工，瀑布边还在响。"})
	stop(saw_bridge, 4, "relic", "post_winch_gear")
	stop(
		lantern_room,
		4,
		"record",
		"coal_names",
		"灯下的旧名册",
		{"story": "我第一次跟师父进山，就是她替我在这里签的名。\n她的名字下面，有四个淡淡的指印。", "prop": Fittings.PENDANT}
	)
