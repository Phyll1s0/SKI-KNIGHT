extends "res://scripts/patrol/PassBook.gd"

const Fittings := preload("res://scripts/systems/TrailHardware.gd").Part


func _init() -> void:
	chapter = 3
	parent_map = "BlizzardHighlands"
	title = "风轮修院"
	first = "nunatak"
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

	connect_route(nunatak, RIGHT, weather_tower, LEFT)
	connect_route(weather_tower, RIGHT, lee_breach, LEFT)
	connect_route(lee_breach, RIGHT, slack_hall, LEFT)
	connect_route(slack_hall, 1, fold_closet, LEFT)
	connect_route(fold_closet, RIGHT, blue_transom, LEFT)
	connect_route(slack_hall, RIGHT, wind_vane_room, LEFT)
	connect_route(wind_vane_room, RIGHT, canvas_gully, LEFT)
	connect_route(canvas_gully, RIGHT, window_return, LEFT)
	connect_route(window_return, RIGHT, sail_spindle, LEFT)
	connect_route(
		sail_spindle,
		RIGHT,
		weather_tower,
		5,
		"wind_pivot_free",
		"wind_hatch_reached",
		{"part": Parts.VANE, "hint": "帆轴没归位。"}
	)
	connect_route(weather_tower, 2, storm_walk, LEFT, "abbey_veered", "", {"part": Parts.VANE, "hint": "风还在往下灌。"})
	connect_route(storm_walk, RIGHT, singing_roof, LEFT)
	connect_route(singing_roof, RIGHT, wake_arch, LEFT, "wake_bell_moving", "", {"hint": "旗手还在听钟。"})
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
			"verb": "翻叶",
			"hint": "西窗外的帆轴不转了。"
		}
	)
	stop(
		lee_breach,
		2,
		"record",
		"tattered_sleeve",
		"旗手的袖记",
		{"prop": Fittings.POSTMARK, "story": "塔里吹下来的风，带着松脂和红布纤维。\n整面西窗的叶柄，都搁在换叶台。"}
	)
	stop(
		fold_closet,
		4,
		"record",
		"inverted_sails",
		"反向的帆",
		{"story": "「师父，井里哪有风？」\n「但有光呀。」\n帆的里衬上留着三道细长的彩边。", "prop": Fittings.SHUTTLE}
	)
	stop(blue_transom, 4, "relic", "abbey_prism")
	stop(wind_vane_room, 4, "guard", "vane_sentinel", "", {"actor": "RedSailCaptain", "at": 0.325})
	stop(wind_vane_room, 4, "relic", "abbey_vane")
	stop(canvas_gully, 3, "medicine", "sail_tin")
	stop(
		sail_spindle,
		4,
		"fan",
		"wind_pivot_free",
		"西窗松了",
		{"prop": Fittings.WINCH, "part": Parts.VANE, "needs": "abbey_vane", "verb": "归轴", "hint": "少了个叶柄。"}
	)
	stop(
		singing_roof,
		5,
		"fan",
		"wake_bell_moving",
		"旗绳绷紧了",
		{"prop": Fittings.FORKS, "needs": "abbey_veered", "verb": "提旗"}
	)
