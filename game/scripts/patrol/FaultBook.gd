extends "res://scripts/patrol/PassBook.gd"

const Fittings := preload("res://scripts/systems/TrailHardware.gd").Part


func _init() -> void:
	chapter = 4
	parent_map = "IceCave"
	title = "井下钟班"
	first = "chime_shore"
	last = "drawbar"
	home_link = "giant_lock_room"
	completed = "chime_fault_passed"
	summit_flag = "fault_reversed"
	artwork.assign(["chime_cavern.webp", "blue_bell_foundry.webp", "hollow_belfry.webp", "pump_hall.webp"])
	tile = Spans.FOUNDRY
	var chime_shore := trail(
		"chime_shore",
		"回响井底",
		Vector2(0, 3),
		0,
		[
			bend(Land.MEADOW, TORCH, true),
			bend(Land.SHELF, DRUM),
			bend(Land.TWIN, GLIDE),
			bend(Land.TROUGH, OVERLOOK),
			bend(Land.WEIR, TORCH),
			bend(Land.FAN, GLIDE),
			bend(Land.HUMP, CARVE, true)
		],
		MAIN
	)
	var empty_cage := trail(
		"empty_cage",
		"哑钟班房",
		Vector2(1, 3),
		1,
		[
			bend(Land.DELTA, POSTS),
			bend(Land.RUNOUT, TORCH, true),
			bend(Land.BEND, CARVE),
			bend(Land.TUNNEL, FORK),
			bend(Land.TROUGH, WINCH, true),
			bend(Land.BANK, DRUM)
		],
		MAIN
	)
	var east_bearings := trail(
		"east_bearings",
		"承轴暗斜道",
		Vector2(2, 3),
		3,
		[
			bend(Land.TUNNEL, TORCH, true),
			bend(Land.DELTA, FIR),
			bend(Land.CREVASSE, TRESTLE),
			bend(Land.SLIP, RUSH, true),
			bend(Land.BOWL, TORCH),
			bend(Land.HUMP, DRUM),
			bend(Land.FAN, GLIDE)
		],
		MAIN
	)
	var hearth_bend := trail(
		"hearth_bend",
		"地火急弯",
		Vector2(3, 3),
		0,
		[
			bend(Land.ICEFALL, DRUM),
			bend(Land.NEEDLE, TORCH, true),
			bend(Land.FAN, SPUR),
			bend(Land.SHELF, BRIDGE, true),
			bend(Land.RUNOUT, FIR),
			bend(Land.SWITCH, TORCH)
		],
		MAIN
	)
	var tooth_cut := trail(
		"tooth_cut",
		"背齿溜槽",
		Vector2(4, 3),
		1,
		[
			bend(Land.MEADOW, TORCH),
			bend(Land.FAN, FORK),
			bend(Land.DRUMLIN, CREST),
			bend(Land.SERRATE, GLIDE, true),
			bend(Land.WEIR, BRIDGE),
			bend(Land.BEND, TORCH),
			bend(Land.TWIN, RUSH, true)
		],
		MAIN
	)
	var ladle_yard := trail(
		"ladle_yard",
		"铜水街",
		Vector2(4, 2),
		2,
		[
			bend(Land.BOWL, DRUM),
			bend(Land.DELTA, TORCH, true),
			bend(Land.BANK, FIR),
			bend(Land.RUNOUT, GLIDE),
			bend(Land.TUNNEL, SPUR),
			bend(Land.SHELF, DRUM)
		],
		MAIN
	)
	var gear_fall := trail(
		"gear_fall",
		"倒链瀑布",
		Vector2(3, 2),
		0,
		[
			bend(Land.TUNNEL, TORCH),
			bend(Land.SLIP, GLIDE),
			bend(Land.DRUMLIN, BRIDGE, true),
			bend(Land.DELTA, TORCH),
			bend(Land.FAN, SHEPHERD),
			bend(Land.BANK, TORCH),
			bend(Land.MEADOW, GLIDE, true)
		],
		MAIN
	)
	var clockwell := trail(
		"clockwell",
		"井底校音台",
		Vector2(2, 2),
		1,
		[
			bend(Land.FAN, SPUR),
			bend(Land.SPRING, RUSH, true),
			bend(Land.ICEFALL, DRUM),
			bend(Land.BANK, TORCH),
			bend(Land.TWIN, CREST, true),
			bend(Land.TUNNEL, GLIDE)
		],
		MAIN
	)
	var undertone := trail(
		"undertone",
		"底声道",
		Vector2(1, 2),
		2,
		[
			bend(Land.BELL, TORCH),
			bend(Land.TWIN, TRESTLE, true),
			bend(Land.FAN, POSTS),
			bend(Land.TROUGH, WINCH),
			bend(Land.SHELF, FIR),
			bend(Land.WEIR, DRUM, true)
		],
		MAIN
	)
	var strike_walk := trail(
		"strike_walk",
		"裂钟长廊",
		Vector2(1, 1),
		0,
		[
			bend(Land.NEEDLE, RUSH, true),
			bend(Land.BANK, FIR),
			bend(Land.DELTA, GLIDE),
			bend(Land.FAN, TORCH),
			bend(Land.WEIR, FORK),
			bend(Land.CREVASSE, CREST),
			bend(Land.HUMP, DRUM, true)
		],
		MAIN
	)
	var upstroke := trail(
		"upstroke",
		"回锤长坡",
		Vector2(2, 1),
		1,
		[
			bend(Land.TROUGH, DRUM),
			bend(Land.DELTA, GLIDE, true),
			bend(Land.BOWL, SPUR),
			bend(Land.HEADWALL, TORCH),
			bend(Land.NARROW, SHEPHERD),
			bend(Land.FAN, DIVE),
			bend(Land.MEADOW, POSTS, true)
		],
		MAIN
	)
	var drawbar := trail(
		"drawbar",
		"拔销口",
		Vector2(3, 1),
		2,
		[
			bend(Land.SPRING, TORCH),
			bend(Land.BANK, SHEPHERD, true),
			bend(Land.DELTA, TRESTLE),
			bend(Land.KNEE, RUSH),
			bend(Land.TUNNEL, FIR, true),
			bend(Land.MEADOW, GLIDE)
		],
		MAIN
	)
	var lost_headroom := trail(
		"lost_headroom",
		"暗冰折井",
		Vector2(2, 4),
		3,
		[bend(Land.TUNNEL, TORCH), bend(Land.FAN, WINCH), bend(Land.TWIN, TORCH, true), bend(Land.NARROW, GLIDE)],
		SIDE
	)
	var hammer_crypt := trail(
		"hammer_crypt",
		"封炉配重窖",
		Vector2(4, 1),
		0,
		[
			bend(Land.TUNNEL, SPUR, true),
			bend(Land.WEIR, TORCH),
			bend(Land.MORAINE, GLIDE),
			bend(Land.FAN, WINCH, true)
		],
		HIDDEN
	)

	connect_route(chime_shore, RIGHT, empty_cage, LEFT)
	connect_route(empty_cage, RIGHT, east_bearings, LEFT)
	connect_route(east_bearings, RIGHT, hearth_bend, LEFT)
	connect_route(hearth_bend, RIGHT, tooth_cut, LEFT)
	connect_route(
		east_bearings, 2, lost_headroom, LEFT, "prism_throws", "", {"part": Parts.PRISM, "hint": "矿灯的光没落到井里。"}
	)
	connect_route(lost_headroom, RIGHT, tooth_cut, 4, "", "prism_from_below")
	connect_route(tooth_cut, RIGHT, ladle_yard, LEFT)
	connect_route(ladle_yard, RIGHT, gear_fall, LEFT)
	connect_route(gear_fall, RIGHT, clockwell, LEFT)
	connect_route(
		clockwell,
		RIGHT,
		empty_cage,
		3,
		"foundry_test_note",
		"shaft_cleared",
		{"part": Parts.TONGUE, "hint": "校音台还没有回声。"}
	)
	connect_route(
		empty_cage, 4, undertone, LEFT, "fault_reversed", "", {"part": Parts.TONGUE, "hint": "吊钟不响，回链不转。"}
	)
	connect_route(undertone, RIGHT, strike_walk, LEFT)
	connect_route(strike_walk, RIGHT, upstroke, LEFT)
	connect_route(upstroke, RIGHT, drawbar, LEFT)
	connect_route(drawbar, 2, hammer_crypt, LEFT)
	power(empty_cage, 4, "fault_reversed")
	stop(
		empty_cage,
		1,
		"chime",
		"fault_reversed",
		"回链倒转",
		{
			"prop": Fittings.FORKS,
			"part": Parts.TONGUE,
			"needs": "foundry_test_note",
			"hint": "铜水街的工印下，空着一枚钟舌。",
			"verb": "挂钟舌"
		}
	)
	stop(
		east_bearings,
		1,
		"lamp",
		"prism_throws",
		"井底见光",
		{
			"prop": Fittings.BLUE_LAMP,
			"needs": "abbey_prism",
			"part": Parts.PRISM,
			"hint": "灯上的凹口，和青玻璃气窗的颜色一样。",
			"verb": "折光"
		}
	)
	stop(
		hearth_bend,
		2,
		"record",
		"handed_notes",
		"凹进铜里的印子",
		{"story": "手印从小到大，只有第二枚戴着手套。\n煤渣里有一条熟悉的红线。", "prop": Fittings.GAUGE}
	)
	stop(ladle_yard, 4, "guard", "ladle_master", "", {"actor": "MillOverseer", "at": 0.325})
	stop(ladle_yard, 4, "relic", "chime_tongue")
	stop(gear_fall, 4, "medicine", "foundry_tin")
	stop(
		clockwell,
		0,
		"chime",
		"foundry_test_note",
		"对上了",
		{
			"prop": Fittings.FORKS,
			"part": Parts.TONGUE,
			"needs": "chime_tongue",
			"hint": "金属上留着钟舌敲击的凹痕。",
			"verb": "试音"
		}
	)
	stop(
		hammer_crypt,
		3,
		"record",
		"forge_witness",
		"末班钟",
		{"story": "倒链不是为了运矿。\n钟声一到，井下每个吊篮都会往山脚的方向转。", "prop": Fittings.CRYSTAL}
	)
