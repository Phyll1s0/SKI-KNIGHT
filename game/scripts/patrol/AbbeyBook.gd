extends "res://scripts/patrol/ExpeditionBook.gd"

const Fittings := preload("res://scripts/systems/TrailHardware.gd").Part
enum Threshold { ROTOR, SAIL, DRUM, BELL }


func _init() -> void:
	chapter = 3
	parent_map = "BlizzardHighlands"
	title = "风轮修院"
	first = "nunatak"
	interchange = "lee_breach"
	last = "wake_arch"
	home_link = "wind_spur"
	completed = "wind_abbey_passed"
	summit_flag = "wake_bell_moving"
	artwork.assign(["wind_abbey.webp", "wind_abutment.webp", "spillway_sails.webp", "leeward_rock_cut.webp"])
	tile = Spans.MASONRY
	var nunatak := trail(
		"nunatak",
		"岩岛避风坪",
		Vector2(0, 3),
		1,
		[
			bend(Land.FAN, POSTS),
			bend(Land.HUMP, SHEPHERD, true),
			bend(Land.TUNNEL, FORK),
			bend(Land.SLIP, GLIDE, true),
			bend(Land.TROUGH, BRIDGE),
			bend(Land.RUNOUT, DRUM),
			bend(Land.MORAINE, CREST)
		],
		MAIN
	)
	var weather_tower := trail(
		"weather_tower",
		"双向风塔",
		Vector2(1, 3),
		0,
		[
			bend(Land.BOWL, SPUR),
			bend(Land.DRUMLIN, TORCH, true),
			bend(Land.FAN, FLUE),
			bend(Land.KNEE, GLIDE),
			bend(Land.WEIR, POSTS, true),
			bend(Land.SPRING, BRIDGE),
			bend(Land.HUMP, FIR)
		],
		MAIN
	)
	# Give both skis a place to stop under the wind wheel.
	weather_tower.ground = _station_sill(weather_tower.ground, weather_tower.sections[3].mid)
	weather_tower.answer = {"key": "abbey_veered", "sills": [12850, 11030, 9560]}
	var lee_breach := trail(
		"lee_breach",
		"缺角风墙",
		Vector2(2, 3),
		1,
		[
			bend(Land.DELTA, HEADWIND),
			bend(Land.NEEDLE, RUSH),
			bend(Land.WEIR, WINCH),
			bend(Land.SLIP, CREST),
			bend(Land.MORAINE, BRIDGE, true),
			bend(Land.TWIN, DRUM),
			bend(Land.RUNOUT, GLIDE, true)
		],
		MAIN
	)
	var slack_hall := trail(
		"slack_hall",
		"静帆中殿",
		Vector2(3, 3),
		2,
		[
			bend(Land.BANK, TORCH, true),
			bend(Land.SHELF, SPUR),
			bend(Land.BEND, POSTS),
			bend(Land.TUNNEL, DIVE),
			bend(Land.TROUGH, BRIDGE),
			bend(Land.NEEDLE, CARVE),
			bend(Land.WEIR, GLIDE)
		],
		MAIN
	)
	var wind_vane_room := trail(
		"wind_vane_room",
		"换叶台",
		Vector2(4, 3),
		0,
		[
			bend(Land.MEADOW, SHEPHERD),
			bend(Land.SWITCH, CREST, true),
			bend(Land.RUNOUT, GLIDE, true),
			bend(Land.FAN, TORCH),
			bend(Land.TUNNEL, SPUR),
			bend(Land.SHELF, DRUM)
		],
		MAIN
	)
	var canvas_gully := trail(
		"canvas_gully",
		"拢帆涧",
		Vector2(4, 2),
		2,
		[
			bend(Land.SLIP, WINCH),
			bend(Land.HUMP, CARVE, true),
			bend(Land.CREVASSE, TORCH),
			bend(Land.RUNOUT, FORK, true),
			bend(Land.WEIR, DIVE),
			bend(Land.SPRING, GLIDE)
		],
		MAIN
	)
	var window_return := trail(
		"window_return",
		"西侧百叶窗",
		Vector2(3, 2),
		0,
		[
			bend(Land.BELL, HEADWIND),
			bend(Land.ICEFALL, CARVE, true),
			bend(Land.DELTA, FORK),
			bend(Land.SHELF, TORCH, true),
			bend(Land.BEND, FIR),
			bend(Land.MEADOW, POSTS),
			bend(Land.FAN, DRUM)
		],
		MAIN
	)
	var sail_spindle := trail(
		"sail_spindle",
		"回转轴廊",
		Vector2(2, 2),
		3,
		[
			bend(Land.TWIN, RUSH, true),
			bend(Land.RUNOUT, DRUM),
			bend(Land.WEIR, BRIDGE),
			bend(Land.SPRING, POSTS, true),
			bend(Land.FAN, SPUR),
			bend(Land.KNEE, SHEPHERD)
		],
		MAIN
	)
	var storm_walk := trail(
		"storm_walk",
		"风轮外环",
		Vector2(1, 2),
		1,
		[
			bend(Land.NARROW, CARVE),
			bend(Land.DELTA, TRAVERSE),
			bend(Land.NEEDLE, HEADWIND, true),
			bend(Land.HUMP, BRIDGE),
			bend(Land.FAN, FLUE),
			bend(Land.SLIP, GLIDE, true),
			bend(Land.WEIR, CARVE)
		],
		MAIN
	)
	var singing_roof := trail(
		"singing_roof",
		"失声的钟顶",
		Vector2(1, 1),
		0,
		[
			bend(Land.TUNNEL, CREST),
			bend(Land.MORAINE, SPUR, true),
			bend(Land.TROUGH, DRUM),
			bend(Land.SWITCH, CARVE, true),
			bend(Land.SPRING, TRAVERSE),
			bend(Land.WEIR, WINCH),
			bend(Land.SHELF, POSTS)
		],
		MAIN
	)
	var wake_arch := trail(
		"wake_arch",
		"旗手回廊",
		Vector2(2, 1),
		3,
		[
			bend(Land.ICEFALL, RUSH),
			bend(Land.TROUGH, TORCH, true),
			bend(Land.NARROW, FIR),
			bend(Land.HEADWALL, SHEPHERD),
			bend(Land.DELTA, GUST),
			bend(Land.SPRING, DRUM),
			bend(Land.FAN, GLIDE, true)
		],
		MAIN
	)
	var fold_closet := trail(
		"fold_closet",
		"叠帆间",
		Vector2(3, 4),
		3,
		[
			bend(Land.BOWL, SPUR),
			bend(Land.SPRING, POSTS),
			bend(Land.SHELF, BRIDGE, true),
			bend(Land.RUNOUT, TORCH),
			bend(Land.TUNNEL, SWITCHBACK)
		],
		HIDDEN
	)
	var blue_transom := trail(
		"blue_transom",
		"青玻璃气窗",
		Vector2(4, 4),
		2,
		[
			bend(Land.BANK, POSTS),
			bend(Land.WEIR, DIVE, true),
			bend(Land.SLIP, FORK),
			bend(Land.SPRING, RUSH),
			bend(Land.TUNNEL, SPUR)
		],
		HIDDEN
	)

	marked_pass(nunatak, weather_tower, Threshold.ROTOR)
	marked_pass(weather_tower, lee_breach, Threshold.SAIL)
	marked_pass(lee_breach, slack_hall, Threshold.DRUM)
	connect_route(slack_hall, 1, fold_closet, LEFT)
	connect_route(fold_closet, RIGHT, blue_transom, LEFT)
	marked_pass(slack_hall, wind_vane_room, Threshold.ROTOR)
	marked_pass(wind_vane_room, canvas_gully, Threshold.SAIL)
	marked_pass(canvas_gully, window_return, Threshold.ROTOR)
	marked_pass(window_return, sail_spindle, Threshold.SAIL)
	connect_route(
		sail_spindle,
		RIGHT,
		weather_tower,
		5,
		"wind_pivot_free",
		"wind_hatch_reached",
		{"part": Parts.VANE, "hint": "帆轴没归位。", "landmark": Threshold.DRUM}
	)
	connect_route(weather_tower, 2, storm_walk, LEFT, "abbey_veered", "",
		{"part": Parts.VANE, "hint": "风还在往下灌。", "landmark": Threshold.BELL})
	marked_pass(storm_walk, singing_roof, Threshold.ROTOR)
	connect_route(singing_roof, RIGHT, wake_arch, LEFT, "wake_bell_moving", "",
		{"hint": "旗手还在听钟。", "landmark": Threshold.SAIL})
	channel(weather_tower, 2, "abbey_veered")
	stop(
		weather_tower,
		3,
		"fan",
		"abbey_veered",
		"东风上行",
		{
			"prop": Fittings.VANE,
			"needs": "wind_pivot_free",
			"part": Parts.VANE,
			"verb": "转动",
			"hint": "帆轴不转了。"
		}
	)
	stop(
		lee_breach,
		2,
		"record",
		"tattered_sleeve",
		"旗手的袖记",
		{"prop": Fittings.POSTMARK, "story": "塔里漏下来的穿堂风里，混着松脂味和撕碎的红帆布线头。\n西窗拆下的叶柄沾满松脂。旗手捧了一路，袖口全粘在了一起。"}
	)
	stop(
		fold_closet,
		4,
		"record",
		"inverted_sails",
		"反向的帆",
		{"story": "「师父，地下冰井里哪来的风？」\n「没有风，但能把上面的光折下去。」\n帆布里衬的折角上，还留着折光棱镜透出的三道细长彩边。", "prop": Fittings.SHUTTLE}
	)
	stop(blue_transom, 4, "relic", "abbey_prism")
	run_to_fork(blue_transom, "abbey_prism", slack_hall, base(slack_hall, 1, 0.63), Passage.SKYLIGHT)
	stop(wind_vane_room, 4, "guard", "vane_sentinel", "", {"actor": "RedSailCaptain", "at": 0.325})
	var vane := stop(wind_vane_room, 4, "relic", "abbey_vane")
	stop(canvas_gully, 3, "medicine", "sail_tin")
	var spindle := stop(
		sail_spindle,
		4,
		"fan",
		"wind_pivot_free",
		"西窗松了",
		{"prop": Fittings.WINCH, "part": Parts.VANE, "needs": "abbey_vane", "verb": "装回", "hint": "轴心空着。"}
	)
	# Only an empty spindle exposes the service passage, below the guarded shelf.
	recall(sail_spindle, spindle, wind_vane_room, vane, "折返")
	stop(
		singing_roof,
		5,
		"fan",
		"wake_bell_moving",
		"背风面也响了一声",
		{"prop": Fittings.FORKS, "needs": "abbey_veered", "verb": "提旗"}
	)
	_twin_vanes()

	_woven_shelter()

	_rescue_kite()

	patrol(routes.spire_knot, 2, 0.5, "RimeIbex")
	patrol(routes.cloud_spokes, 3, 0.4, "KiteHerald")
	patrol(routes.lee_quarry, 3, 0.32, "RimeIbex")
	patrol(routes.east_cloth, 2, 0.5, "SkyWatch")
	patrol(routes.red_card, 3, 0.5, "RimeIbex")
	patrol(routes.spun_walk, 3, 0.5, "KiteHerald")
	patrol(routes.shuttle_hull, 3, 0.5, "SkyWatch")
	patrol(routes.fray_cliff, 5, 0.68, "KiteHerald")
	shelter(routes.camp_cloth, 3, 0.6)
	sentinel(routes.sail_cloister, 1, 0.5, "RedSailCaptain", "cloister_sail_furled")
	staff_paths(["RimeIbex", "KiteHerald", "SkyWatch"])
	watched_purse(routes.lost_train, 0, 0.5, 14, "RimeIbex", -340)
	watched_purse(routes.spire_knot, 3, 0.5, 14, "SkyWatch", -380)
	watched_purse(routes.spun_walk, 6, 0.6, 15, "KiteHerald", -380)
	watched_purse(routes.folded_wing, 5, 0.12, 16, "RimeIbex", -340)
	watched_purse(routes.search_party, 1, 0.12, 15, "KiteHerald", -380)
	watched_purse(routes.lee_quarry, 6, 0.4, 12, "KiteHerald", -380)
	watched_purse(routes.spare_bed, 1, 0.32, 13, "RimeIbex", 320)
	watched_purse(routes.knot_row, 0, 0.6, 14, "SkyWatch", -380)
	stop(routes.bright_loom, 6, "medicine", "weaver_tin", "", {"at": 0.36})
	strongbox(routes.weather_cock, 5, 0.5, 18, "大小小大", "缝帆人的信",
		"两声大钟之间，夹着两声小钟。那是你缝的暗号。")
	strongbox(routes.fold_closet, 3, 0.88, 30, "大大小小", "帆角的针脚",
		"大钟两响，叠帆。小钟也响两下，把绳头藏进折里。")
	strongbox(routes.blue_transom, 3, 0.6, 32, "小大小大", "窗沿的字",
		"我敲小钟，你敲大钟。这样一来一回，走了两趟。")

	run_home("kite_run", "红鸢归坡", Vector2(2.65, 0.05), "rescue_kite", "paper_wing", "wake_arch", 6,
		[bend(Land.WAVE, FLOAT), bend(Land.FAN, TRAVERSE)])
	fit_side_bells()

func _twin_vanes() -> void:
	season("twin_vanes", 1)
	var wind_mill := reach("wind_mill", "风门阶", Vector2(0,2), -1, [
		bend(Land.SHELF, SHEPHERD),bend(Land.TROUGH, TRESTLE),bend(Land.FAN, GUST),bend(Land.SWITCH, FIR),bend(Land.KNEE, GLIDE,true),bend(Land.WEIR, FLUE),bend(Land.ICEFALL, RUSH)])
	var west_tooth := reach("west_tooth", "西齿界", Vector2(-1,2), 0, [
		bend(Land.BELL, CREST),bend(Land.TWIN, POSTS),bend(Land.NARROW, BRIDGE,true),bend(Land.MEADOW, HEADWIND),bend(Land.HEADWALL, SHEPHERD),bend(Land.RUNOUT, CARVE,true),bend(Land.MORAINE, OVERLOOK),bend(Land.BANK, RUSH)])
	var spire_knot := reach("spire_knot", "绕索塔", Vector2(-2,2), -1, [
		bend(Land.MORAINE, CREST),bend(Land.DELTA, WINCH),bend(Land.BOWL, RUSH),bend(Land.MEADOW, GLIDE),bend(Land.SPRING, FIR),bend(Land.BANK, SWITCHBACK),bend(Land.DRUMLIN, SHEPHERD)])
	var cloud_spokes := reach("cloud_spokes", "拨云西翼", Vector2(-2,1), -1, [
		bend(Land.NEEDLE, CARVE,true),bend(Land.NARROW, DIVE),bend(Land.FAN, TRESTLE),bend(Land.TROUGH, TORCH),bend(Land.SHELF, STAMP),bend(Land.ICEFALL, DRUM),bend(Land.WEIR, GUST)])
	var lee_quarry := reach("lee_quarry", "旧压石场", Vector2(-1,1), 3, [
		bend(Land.SPRING, HEADWIND),bend(Land.SERRATE, TORCH),bend(Land.RUNOUT, POSTS),bend(Land.SWITCH, CREST),bend(Land.KNEE, BRIDGE),bend(Land.DELTA, FIR),bend(Land.ICEFALL, RUSH)])
	var boreal_porch := reach("boreal_porch", "北檐", Vector2(0,1), 1, [
		bend(Land.WAVE, CARVE,true),bend(Land.WEIR, TORCH),bend(Land.BELL, WINCH),bend(Land.SPRING, SHEPHERD),bend(Land.HUMP, TRAVERSE),bend(Land.DELTA, FIR),bend(Land.BANK, GLIDE)])
	var weather_cock := reach("weather_cock", "黄铜轴室", Vector2(0,0), 2, [
		bend(Land.HEADWALL, GLIDE),bend(Land.MEADOW, STAMP),bend(Land.NARROW, DIVE),bend(Land.SERRATE, TORCH),bend(Land.TWIN, CREST),bend(Land.FAN, RUSH,true)],true)
	var sail_cloister := reach("sail_cloister", "折帆回廊", Vector2(-1,0), -1, [
		bend(Land.KNEE, DRUM),bend(Land.FAN, HEADWIND),bend(Land.WEIR, OVERLOOK),bend(Land.SPRING, GLIDE,true),bend(Land.MORAINE, DIVE),bend(Land.BANK, CARVE),bend(Land.NARROW, TRESTLE),bend(Land.DELTA, POSTS)])
	var east_cloth := reach("east_cloth", "日出东翼", Vector2(-2,0), -1, [
		bend(Land.MORAINE, OVERLOOK,true),bend(Land.BOWL, CREST),bend(Land.FAN, HEADWIND),bend(Land.TWIN, CARVE,true),bend(Land.RUNOUT, TUNING),bend(Land.SHELF, GLIDE),bend(Land.DRUMLIN, TORCH)])
	link(routes.nunatak, wind_mill, 2, LEFT)
	link(wind_mill, west_tooth, RIGHT, LEFT)
	link(west_tooth, spire_knot, RIGHT, LEFT)
	link(spire_knot, cloud_spokes, RIGHT, LEFT)
	link(cloud_spokes, lee_quarry, 6, LEFT)
	link(lee_quarry, wind_mill, RIGHT, 2, "", "", "west_rigging")
	link(wind_mill, boreal_porch, 5, LEFT)
	link(boreal_porch, weather_cock, RIGHT, LEFT)
	link(weather_cock, sail_cloister, RIGHT, LEFT)
	link(sail_cloister, east_cloth, RIGHT, LEFT)
	link(east_cloth, spire_knot, RIGHT, 1, "", "", "draper_hoist")
	link(east_cloth, cloud_spokes, 0, 2, "", "", "overlap")
	link(lee_quarry, boreal_porch, 4, 2, "east_wheel", "绳索还松着。", "crosswind_hook")
	relay(cloud_spokes,4,"west_wheel",Objects.SAIL,"拨帆")
	channel(cloud_spokes,6,"west_wheel")
	channel(wind_mill,2,"west_wheel")
	var pin := relay(weather_cock,1,"brass_joint",Objects.GEAR,"取轴销",{"take":true})
	var wheel := relay(east_cloth,4,"east_wheel",Objects.SAIL,"张帆",{"needs":"brass_joint","hint":"轴座上有新磨过的铜痕。"})
	recall(east_cloth, wheel, weather_cock, pin, "折返")
	var mill_walk: PackedVector2Array = wind_mill.sections[1].bridge
	run_to_fork(east_cloth, "east_wheel", wind_mill, Land.foot(mill_walk, wind_mill.sections[1].mid + 339.0))
	power(spire_knot,1,"east_wheel")
	power(boreal_porch,2,"east_wheel")
	reward(wind_mill,1,Objects.SAIL,"合帆","剪开的云","东翼风轮把狂风送进云端，西翼又把残风卷回修院。\n师父总把给孩子们晾药草的布架，支在这两股风交手后恰好安静的空当里。",["west_wheel","east_wheel"],"两股风错开了。")

func _woven_shelter() -> void:
	season("woven_shelter", 2)
	var dyer_hall := reach("dyer_hall", "晒布场", Vector2(2,4), -1, [
		bend(Land.TWIN, CARVE),bend(Land.BANK, BRIDGE),bend(Land.DRUMLIN, TORCH),bend(Land.SLIP, SHEPHERD,true),bend(Land.SPRING, WINCH),bend(Land.TUNNEL, STAMP),bend(Land.ICEFALL, RUSH)])
	var red_card := reach("red_card", "绒梳垛", Vector2(1,4), 0, [
		bend(Land.TWIN, POSTS,true),bend(Land.SPRING, HEADWIND),bend(Land.MEADOW, TRAVERSE),bend(Land.WEIR, DIVE),bend(Land.SERRATE, TORCH),bend(Land.KNEE, RUSH),bend(Land.DELTA, FORK)])
	var spun_walk := reach("spun_walk", "纺线天梯", Vector2(0,4), -1, [
		bend(Land.BANK, CREST),bend(Land.WAVE, TRAVERSE),bend(Land.FAN, SHEPHERD),bend(Land.BELL, GLIDE,true),bend(Land.WEIR, FLUE),bend(Land.NARROW, DRUM),bend(Land.SHELF, GLIDE)])
	var shuttle_hull := reach("shuttle_hull", "悬梭间", Vector2(0,5), 2, [
		bend(Land.MORAINE, TORCH),bend(Land.KNEE, DIVE,true),bend(Land.FAN, POSTS),bend(Land.WEIR, HEADWIND),bend(Land.DELTA, TUNING),bend(Land.DRUMLIN, CREST),bend(Land.BANK, OVERLOOK)])
	var bright_loom := reach("bright_loom", "日织堂", Vector2(1,5), -1, [
		bend(Land.TROUGH, SHEPHERD),bend(Land.SHELF, COVE),bend(Land.WAVE, TORCH),bend(Land.MEADOW, HEADWIND),bend(Land.WEIR, FORK),bend(Land.HUMP, FIR),bend(Land.TWIN, GLIDE)])
	var spare_bed := reach("spare_bed", "旧毡窖", Vector2(0,6), 3, [
		bend(Land.HUMP, TRESTLE),bend(Land.RUNOUT, SHEPHERD),bend(Land.SLIP, DRUM,true),bend(Land.TROUGH, TRAVERSE),bend(Land.FAN, SWITCHBACK),bend(Land.NEEDLE, GLIDE)],true)
	var fray_cliff := reach("fray_cliff", "流苏岩", Vector2(1,6), -1, [
		bend(Land.HEADWALL, DIVE),bend(Land.BANK, GLIDE),bend(Land.TWIN, HEADWIND),bend(Land.MORAINE, DRUM),bend(Land.WEIR, TRESTLE),bend(Land.KNEE, FIR),bend(Land.SPRING, RUSH)])
	var knot_row := reach("knot_row", "百结廊", Vector2(2,6), 1, [
		bend(Land.SERRATE, HEADWIND),bend(Land.SHELF, CREST),bend(Land.WAVE, TORCH),bend(Land.TROUGH, CARVE,true),bend(Land.WEIR, TRAVERSE),bend(Land.BANK, FIR),bend(Land.DELTA, STAMP)])
	var camp_cloth := reach("camp_cloth", "缝雪营", Vector2(2,5), -1, [
		bend(Land.DRUMLIN, GLIDE,true),bend(Land.KNEE, FIR),bend(Land.ICEFALL, OVERLOOK),bend(Land.TUNNEL, HEADWIND),bend(Land.BELL, POSTS),bend(Land.RUNOUT, SWITCHBACK),bend(Land.TWIN, GUST)])
	link(routes.lee_breach, dyer_hall, 4, LEFT)
	link(dyer_hall, red_card, RIGHT, LEFT)
	link(red_card, spun_walk, RIGHT, LEFT)
	link(spun_walk, shuttle_hull, 4, LEFT)
	link(shuttle_hull, bright_loom, RIGHT, LEFT)
	link(shuttle_hull, spare_bed, 6, LEFT)
	link(spare_bed, fray_cliff, RIGHT, 0)
	link(bright_loom, fray_cliff, RIGHT, LEFT)
	link(fray_cliff, knot_row, RIGHT, LEFT)
	link(knot_row, camp_cloth, RIGHT, LEFT)
	link(camp_cloth, dyer_hall, RIGHT, 1, "woven_shelter", "避风帘还在半空。", "cot_opened")
	link(bright_loom, red_card, 1, 6, "", "", "spool_yard")
	link(camp_cloth, bright_loom, 2, 4, "", "", "cloth_west")
	relay(dyer_hall,5,"red_bobbin",Objects.SPOOL,"抽纱",{"take":true})
	channel(spun_walk,4,"red_bobbin")
	power(dyer_hall,4,"red_bobbin")
	link(dyer_hall,bright_loom,4,2,"ready_loom","梭子没落在织机上。","leaving_loom")
	relay(shuttle_hull,4,"ash_shuttle",Objects.SHUTTLE,"取梭",{"take":true})
	relay(spare_bed,4,"spare_lining",Objects.QUILT,"收毡",{"take":true,"story":"掀开这层厚毡衬里，底下整整齐齐压着一双给小孩子织的毛线手套。\n五只指尖各绣着一颗小小的星，针脚虽歪，却密得透不进一丝风。"})
	spare_bed.stops.back().label = "小号的衬里"
	relay(bright_loom,5,"ready_loom",Objects.LOOM,"穿梭",{"requires":["ash_shuttle","red_bobbin"],"hint":"梭眼空着。"})
	signal_run(fray_cliff,3,"braid_weft",0)
	relay(knot_row,6,"strung_warp",Objects.BANNER,"织毯",{"requires":["ready_loom","braid_weft"],"lining":true,"hint":"毯子透风。"})
	reward(camp_cloth,5,Objects.LOOM,"支帐","门帘上多了一道线","傍晚归队的巡山员掀开冻得发硬的红布帘，抖落一身碎雪。\n添了厚绒，孩子们又贴着帘子数星星了。\n老队长把帘子下沿折高一指，说末班回来的人，隔着雪也好看见灯。",["strung_warp"],"帐绳还松着。")

	# The taut cloth catches the updraft. Keep the low exit back to the dyers.
	channel(camp_cloth, 6, "woven_shelter")
	relief(camp_cloth, position(camp_cloth, 6), routes.slack_hall,
		base(routes.slack_hall, 0, 0.55), "woven_shelter", "乘风")

func _rescue_kite() -> void:
	season("rescue_kite", 0)
	var kite_yard := reach("kite_yard", "放缆坪", Vector2(3,1), -1, [
		bend(Land.TWIN, GLIDE),bend(Land.CREVASSE, TORCH),bend(Land.HUMP, BRIDGE,true),bend(Land.SHELF, DRUM),bend(Land.HEADWALL, FIR),bend(Land.WEIR, GUST),bend(Land.KNEE, POSTS)])
	var lost_train := reach("lost_train", "旧担架道", Vector2(4,1), 1, [
		bend(Land.WEIR, CARVE),bend(Land.SPRING, SHEPHERD),bend(Land.SWITCH, FORK,true),bend(Land.DRUMLIN, POSTS),bend(Land.BANK, DIVE),bend(Land.TWIN, TORCH),bend(Land.FAN, FLUE)])
	var folded_wing := reach("folded_wing", "红翅暗仓", Vector2(5,1), -1, [
		bend(Land.NARROW, TORCH),bend(Land.DELTA, SWITCHBACK),bend(Land.TROUGH, HEADWIND),bend(Land.SLIP, CREST,true),bend(Land.BELL, TRAVERSE),bend(Land.BANK, RUSH)],true)
	var reel_cave := reach("reel_cave", "卷线穴", Vector2(6,1), 3, [
		bend(Land.CREVASSE, DIVE,true),bend(Land.WEIR, WINCH),bend(Land.WAVE, RUSH),bend(Land.KNEE, SHEPHERD),bend(Land.FAN, STAMP),bend(Land.HEADWALL, POSTS),bend(Land.TUNNEL, FIR)])
	var feather_gap := reach("feather_gap", "羽缝", Vector2(6,0), 2, [
		bend(Land.KNEE, FIR),bend(Land.BELL, RUSH),bend(Land.BANK, OVERLOOK,true),bend(Land.NEEDLE, TORCH),bend(Land.WEIR, GLIDE),bend(Land.RUNOUT, CREST),bend(Land.SPRING, FLUE)])
	var shrine_drum := reach("shrine_drum", "报风鼓", Vector2(6,-1), -1, [
		bend(Land.BELL, CARVE,true),bend(Land.RUNOUT, FIR),bend(Land.TWIN, POSTS),bend(Land.SPRING, TORCH),bend(Land.TROUGH, DRUM),bend(Land.NARROW, RUSH),bend(Land.WEIR, GUST)])
	var sky_stair := reach("sky_stair", "寄风石阶", Vector2(5,-1), -1, [
		bend(Land.DRUMLIN, GLIDE),bend(Land.WEIR, DIVE),bend(Land.MORAINE, TRAVERSE),bend(Land.DELTA, TORCH),bend(Land.KNEE, CARVE),bend(Land.TUNNEL, TUNING),bend(Land.SWITCH, HEADWIND)])
	var tie_light := reach("tie_light", "寻人火", Vector2(4,-1), 0, [
		bend(Land.HUMP, FORK,true),bend(Land.BELL, HEADWIND),bend(Land.ICEFALL, CREST),bend(Land.FAN, SHEPHERD),bend(Land.SLIP, POSTS),bend(Land.WEIR, DRUM),bend(Land.MEADOW, WINCH)])
	var search_party := reach("search_party", "空营房", Vector2(4,0), 2, [
		bend(Land.NARROW, CARVE),bend(Land.BANK, TORCH),bend(Land.HEADWALL, DIVE),bend(Land.TROUGH, OVERLOOK,true),bend(Land.FAN, SHEPHERD),bend(Land.KNEE, CREST),bend(Land.RUNOUT, GLIDE)])
	var paper_wing := reach("paper_wing", "天灯垭口", Vector2(5,0), -1, [
		bend(Land.SWITCH, CREST,true),bend(Land.DELTA, TRAVERSE),bend(Land.FAN, DRUM),bend(Land.WEIR, TORCH),bend(Land.HUMP, RUSH),bend(Land.SHELF, FLUE),bend(Land.BANK, GLIDE)])
	link(routes.wake_arch, kite_yard, 4, LEFT)
	link(kite_yard, lost_train, RIGHT, LEFT)
	link(lost_train, folded_wing, RIGHT, LEFT)
	link(folded_wing, reel_cave, RIGHT, LEFT)
	link(reel_cave, feather_gap, RIGHT, LEFT)
	link(feather_gap, shrine_drum, 6, LEFT)
	link(shrine_drum, sky_stair, 6, LEFT)
	link(sky_stair, tie_light, RIGHT, LEFT)
	link(tie_light, search_party, RIGHT, LEFT)
	link(search_party, paper_wing, RIGHT, LEFT)
	link(paper_wing, folded_wing, RIGHT, 1, "rescue_kite", "伞绳还没升起。", "paper_cross")
	link(paper_wing, feather_gap, 0, 2, "", "", "paper_dive")
	link(search_party, lost_train, 3, 6, "", "", "party_snow")
	link(tie_light, kite_yard, 0, 5, "", "", "hill_dawn")
	dispatch(folded_wing,2,"swallow_haul","rescue_kite",Objects.KITE,"系紧")
	power(reel_cave,1,"swallow_haul")
	relay(reel_cave,4,"cotton_reel",Objects.REEL,"接绳",{"needs":"swallow_haul","hint":"绳子还短一截。","take":true})
	channel(feather_gap,6,"cotton_reel")
	signal_run(shrine_drum,4,"sound_for_help",0)
	channel(shrine_drum,6,"sound_for_help")
	relay(sky_stair,5,"cut_frost",Objects.PENNANT,"解旗")
	power(tie_light,6,"cut_frost")
	relay(tie_light,6,"light_for_help",Objects.FIRE,"拢火")
	channel(lost_train,6,"light_for_help")
	signal_run(paper_wing,4,"gather_wind",376)
	channel(paper_wing,5,"gather_wind")
	reward(paper_wing,5,Objects.REEL,"放飞","从坡下看","乘风升起来的不是家书，是修院旗手亲手缝制的红鸢。\n风鸢刚越过雪脊，远处暗谷里便依次亮起三粒灯火——一粒比一粒低，稳稳沿着山背滑回了家。",["light_for_help","sound_for_help","cotton_reel","cut_frost"],"鸢尾还垂着。")
