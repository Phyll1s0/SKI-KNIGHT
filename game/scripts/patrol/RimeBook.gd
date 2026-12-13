extends "res://scripts/patrol/PassBook.gd"

const Fittings := preload("res://scripts/systems/TrailHardware.gd").Part


func _init() -> void:
	chapter = 2
	parent_map = "GlacierMaze"
	title = "冰川引水"
	first = "rime_tail"
	last = "silt_mouth"
	home_link = "cirque_pass"
	completed = "rime_works_passed"
	summit_flag = "rime_balanced"
	artwork.assign(["ice_aqueduct.webp", "glacier_gorge.webp", "rescue_iceworks.webp", "haul_gallery.webp"])
	tile = Spans.ICE
	var rime_tail := trail(
		"rime_tail",
		"融雪尾渠",
		Vector2(0, 3),
		1,
		[
			bend(Land.RUNOUT, POSTS, true),
			bend(Land.SHELF, GLIDE),
			bend(Land.MORAINE, SPUR),
			bend(Land.DELTA, HEADWIND, true),
			bend(Land.TWIN, FIR),
			bend(Land.TUNNEL, TORCH),
			bend(Land.BOWL, RUSH)
		],
		MAIN
	)
	var horsehead := trail(
		"horsehead",
		"水马分流塔",
		Vector2(1, 3),
		0,
		[
			bend(Land.WEIR, WINCH),
			bend(Land.NARROW, DRUM),
			bend(Land.FAN, CARVE),
			bend(Land.MORAINE, SPUR),
			bend(Land.SWITCH, BRIDGE),
			bend(Land.RUNOUT, POSTS),
			bend(Land.WEIR, RUSH)
		],
		MAIN
	)
	var shingle := trail(
		"shingle",
		"台阶石滩",
		Vector2(2, 3),
		1,
		[
			bend(Land.SHELF, GLIDE, true),
			bend(Land.BEND, CREST),
			bend(Land.DELTA, FORK),
			bend(Land.TROUGH, DIVE),
			bend(Land.RUNOUT, CARVE),
			bend(Land.FAN, WINCH),
			bend(Land.MORAINE, TRAVERSE)
		],
		MAIN
	)
	var flood_lamp := trail(
		"flood_lamp",
		"白浪灯壁",
		Vector2(3, 3),
		2,
		[
			bend(Land.TUNNEL, TORCH, true),
			bend(Land.WEIR, SPUR),
			bend(Land.KNEE, FIR),
			bend(Land.CREVASSE, GLIDE),
			bend(Land.DELTA, BRIDGE, true),
			bend(Land.MEADOW, SHEPHERD),
			bend(Land.SWITCH, POSTS)
		],
		MAIN
	)
	var standpipe := trail(
		"standpipe",
		"雪压立管",
		Vector2(3, 2),
		0,
		[
			bend(Land.SPRING, POSTS),
			bend(Land.FAN, SHEPHERD),
			bend(Land.BOWL, TRAVERSE),
			bend(Land.TWIN, HEADWIND, true),
			bend(Land.TUNNEL, SPUR),
			bend(Land.SPRING, DRUM)
		],
		MAIN
	)
	var head_gate := trail(
		"head_gate",
		"上游沉闸",
		Vector2(2, 2),
		3,
		[
			bend(Land.WEIR, RUSH),
			bend(Land.SLIP, FIR, true),
			bend(Land.SHELF, POSTS),
			bend(Land.HEADWALL, GLIDE, true),
			bend(Land.BOWL, BRIDGE),
			bend(Land.DELTA, TORCH),
			bend(Land.MORAINE, GLIDE)
		],
		MAIN
	)
	var spill_ice := trail(
		"spill_ice",
		"泄水冰廊",
		Vector2(1, 2),
		0,
		[
			bend(Land.MORAINE, SHEPHERD, true),
			bend(Land.SWITCH, WINCH),
			bend(Land.CREVASSE, RUSH),
			bend(Land.WEIR, GUST),
			bend(Land.MEADOW, FIR),
			bend(Land.SPRING, POSTS)
		],
		MAIN
	)
	var rime_flume := trail(
		"rime_flume",
		"钴蓝飞渠",
		Vector2(1, 1),
		2,
		[
			bend(Land.DRUMLIN, GLIDE, true),
			bend(Land.BEND, DRUM),
			bend(Land.MORAINE, TRAVERSE, true),
			bend(Land.WEIR, TORCH),
			bend(Land.DELTA, HEADWIND),
			bend(Land.ICEFALL, CARVE),
			bend(Land.HUMP, BRIDGE, true)
		],
		MAIN
	)
	var vent_gorge := trail(
		"vent_gorge",
		"冻雾风峡",
		Vector2(2, 1),
		1,
		[
			bend(Land.RUNOUT, DIVE),
			bend(Land.HEADWALL, GLIDE),
			bend(Land.WEIR, GUST),
			bend(Land.KNEE, CREST, true),
			bend(Land.SLIP, FORK),
			bend(Land.SPRING, DRUM),
			bend(Land.MEADOW, RUSH)
		],
		MAIN
	)
	var loop_pool := trail(
		"loop_pool",
		"量水环池",
		Vector2(3, 1),
		0,
		[
			bend(Land.MORAINE, POSTS),
			bend(Land.TUNNEL, BRIDGE, true),
			bend(Land.DELTA, WINCH),
			bend(Land.KNEE, GLIDE),
			bend(Land.MEADOW, CARVE),
			bend(Land.TROUGH, FIR, true),
			bend(Land.FAN, POSTS)
		],
		MAIN
	)
	var silt_mouth := trail(
		"silt_mouth",
		"还流槽",
		Vector2(4, 1),
		3,
		[
			bend(Land.WEIR, GLIDE, true),
			bend(Land.BANK, BRIDGE),
			bend(Land.FAN, SHEPHERD),
			bend(Land.MORAINE, DRUM, true),
			bend(Land.SPRING, TRAVERSE),
			bend(Land.DELTA, FIR),
			bend(Land.MEADOW, RUSH)
		],
		MAIN
	)
	var lamp_well := trail(
		"lamp_well",
		"灯芯井",
		Vector2(3, 4),
		2,
		[
			bend(Land.BEND, POSTS, true),
			bend(Land.WEIR, FIR),
			bend(Land.MEADOW, TORCH, true),
			bend(Land.FAN, SPUR)
		],
		HIDDEN
	)

	connect_route(rime_tail, RIGHT, horsehead, LEFT)
	connect_route(horsehead, RIGHT, shingle, LEFT)
	connect_route(shingle, RIGHT, flood_lamp, LEFT)
	connect_route(flood_lamp, 4, lamp_well, LEFT)
	connect_route(flood_lamp, RIGHT, standpipe, LEFT)
	connect_route(standpipe, RIGHT, head_gate, LEFT)
	connect_route(
		head_gate,
		RIGHT,
		horsehead,
		2,
		"rime_inlet",
		"rime_valley_return",
		{"part": Parts.DIAL, "hint": "入水的闸叶没动。"}
	)
	connect_route(horsehead, 0, spill_ice, LEFT, "rime_raised", "", {"hint": "旧马蹄下，一道干涸的水线。"})
	connect_route(spill_ice, RIGHT, rime_flume, LEFT)
	connect_route(rime_flume, RIGHT, vent_gorge, LEFT)
	connect_route(vent_gorge, RIGHT, loop_pool, LEFT)
	connect_route(
		loop_pool, RIGHT, silt_mouth, LEFT, "rime_balanced", "", {"part": Parts.DIAL, "hint": "池里的水还在打转。"}
	)
	power(horsehead, 0, "rime_raised")
	stop(rime_tail, 2, "medicine", "flume_spare")
	stop(
		horsehead,
		1,
		"valve",
		"rime_raised",
		"上槽来水",
		{"prop": Fittings.WINCH, "needs": "rime_inlet", "part": Parts.DIAL, "hint": "进水端压着白浪灯壁的石印。", "verb": "压水"}
	)
	stop(
		shingle,
		5,
		"record",
		"level_nick",
		"刻痕",
		{"story": "上游的刻度又矮了一指。\n那头巡雪者绕到立管背后，舔干了最后一滴水。", "prop": Fittings.GAUGE}
	)
	stop(
		lamp_well,
		3,
		"record",
		"lamp_glove",
		"半只绒手套",
		{"story": "手套里缝着一把鱼刺。\n刚来这儿的时候，我以为那是师父的绣花针。", "prop": Fittings.PACK}
	)
	stop(standpipe, 4, "guard", "rime_pipe_watch", "", {"actor": "GlacierGuard", "at": 0.325})
	stop(standpipe, 4, "relic", "rime_gauge")
	stop(
		head_gate,
		4,
		"valve",
		"rime_inlet",
		"上游放流",
		{"prop": Fittings.GAUGE, "needs": "rime_gauge", "part": Parts.DIAL, "hint": "轴上缺了片弧形铜片。", "verb": "嵌上弧尺"}
	)
	stop(spill_ice, 0, "medicine", "spill_tin")
	stop(
		loop_pool,
		2,
		"valve",
		"rime_balanced",
		"冰下的回流声",
		{"prop": Fittings.SHUTTLE, "needs": "rime_raised", "verb": "转动分水梭"}
	)
