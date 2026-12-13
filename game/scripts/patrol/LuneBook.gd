extends "res://scripts/patrol/PassBook.gd"

const Fittings := preload("res://scripts/systems/TrailHardware.gd").Part


func _init() -> void:
	chapter = 5
	parent_map = "SnowyPeak"
	title = "弦月台"
	first = "eastern_halo"
	last = "wane_dock"
	home_link = "snow_king_arena"
	completed = "moon_traverse_passed"
	summit_flag = "moon_descender"
	artwork.assign(["lunar_observatory.webp", "moon_parallax.webp", "crown_daybreak.webp", "survey_night.webp"])
	tile = Spans.MOON
	var eastern_halo := trail(
		"eastern_halo",
		"东晕雪径",
		Vector2(0, 4),
		1,
		[
			bend(Land.ICEFALL, POSTS),
			bend(Land.BEND, CARVE, true),
			bend(Land.WEIR, TRAVERSE),
			bend(Land.TWIN, DIVE, true),
			bend(Land.HEADWALL, GLIDE),
			bend(Land.SHELF, DRUM)
		],
		MAIN
	)
	var ring_seat := trail(
		"ring_seat",
		"失准的月台",
		Vector2(1, 4),
		0,
		[
			bend(Land.SLIP, CREST, true),
			bend(Land.DELTA, WINCH),
			bend(Land.FAN, TORCH),
			bend(Land.SPRING, SHEPHERD),
			bend(Land.BANK, FLUE),
			bend(Land.BELL, RUSH, true),
			bend(Land.WEIR, FORK)
		],
		MAIN
	)
	var blue_ladder := trail(
		"blue_ladder",
		"蓝砂悬梯",
		Vector2(2, 4),
		3,
		[
			bend(Land.CREVASSE, DRUM),
			bend(Land.SWITCH, HEADWIND),
			bend(Land.WEIR, TRAVERSE),
			bend(Land.NEEDLE, DIVE),
			bend(Land.TROUGH, OVERLOOK),
			bend(Land.SERRATE, RUSH, true),
			bend(Land.FAN, GLIDE)
		],
		MAIN
	)
	var meridian := trail(
		"meridian",
		"子午影壁",
		Vector2(3, 4),
		0,
		[
			bend(Land.SLIP, BRIDGE),
			bend(Land.DRUMLIN, FIR, true),
			bend(Land.DELTA, STAMP),
			bend(Land.NARROW, GLIDE, true),
			bend(Land.SPRING, DRUM),
			bend(Land.WEIR, RUSH, true),
			bend(Land.MEADOW, HEADWIND)
		],
		MAIN
	)
	var pale_caldera := trail(
		"pale_caldera",
		"弦月沉斗",
		Vector2(4, 4),
		2,
		[
			bend(Land.WAVE, TORCH, true),
			bend(Land.TROUGH, TRAVERSE),
			bend(Land.TWIN, CARVE),
			bend(Land.NARROW, GUST),
			bend(Land.BANK, CREST),
			bend(Land.FAN, POSTS, true),
			bend(Land.SPRING, RUSH)
		],
		MAIN
	)
	var last_orbit := trail(
		"last_orbit",
		"外环祭室",
		Vector2(4, 3),
		0,
		[
			bend(Land.SHELF, FIR),
			bend(Land.WEIR, HEADWIND, true),
			bend(Land.KNEE, GLIDE),
			bend(Land.FAN, TORCH),
			bend(Land.TUNNEL, SPUR),
			bend(Land.MORAINE, CARVE, true),
			bend(Land.BELL, DRUM, true)
		],
		MAIN
	)
	var dawn_scope := trail(
		"dawn_scope",
		"拾光廊",
		Vector2(4, 2),
		2,
		[
			bend(Land.SLIP, GLIDE, true),
			bend(Land.HEADWALL, TRAVERSE),
			bend(Land.SPRING, DIVE),
			bend(Land.DELTA, DRUM),
			bend(Land.BELL, CARVE, true),
			bend(Land.FAN, BRIDGE)
		],
		MAIN
	)
	var shadow_cup := trail(
		"shadow_cup",
		"星芒斗",
		Vector2(3, 2),
		1,
		[
			bend(Land.HUMP, HEADWIND),
			bend(Land.WEIR, FORK),
			bend(Land.BANK, RUSH, true),
			bend(Land.SWITCH, GLIDE),
			bend(Land.TROUGH, SPUR),
			bend(Land.KNEE, POSTS),
			bend(Land.SERRATE, DRUM)
		],
		MAIN
	)
	var brass_ridge := trail(
		"brass_ridge",
		"铜弧山脊",
		Vector2(2, 2),
		3,
		[
			bend(Land.DELTA, CREST, true),
			bend(Land.SPRING, GLIDE),
			bend(Land.NARROW, CREST, true),
			bend(Land.MEADOW, OVERLOOK),
			bend(Land.BANK, DRUM, true),
			bend(Land.TUNNEL, POSTS)
		],
		MAIN
	)
	var east_eye := trail(
		"east_eye",
		"东目镜",
		Vector2(1, 2),
		0,
		[
			bend(Land.TWIN, GLIDE),
			bend(Land.ICEFALL, DRUM, true),
			bend(Land.WEIR, STAMP),
			bend(Land.KNEE, HEADWIND, true),
			bend(Land.MEADOW, POSTS),
			bend(Land.BANK, RUSH)
		],
		MAIN
	)
	var axle_ledge := trail(
		"axle_ledge",
		"极轴脊",
		Vector2(1, 3),
		1,
		[
			bend(Land.FAN, TORCH, true),
			bend(Land.SWITCH, CARVE),
			bend(Land.SLIP, FIR, true),
			bend(Land.WEIR, WINCH),
			bend(Land.SHELF, TRAVERSE),
			bend(Land.SPRING, GLIDE)
		],
		MAIN
	)
	var crossbeam := trail(
		"crossbeam",
		"星桥配平道",
		Vector2(2, 3),
		3,
		[
			bend(Land.FAN, BRIDGE),
			bend(Land.BEND, DIVE, true),
			bend(Land.SWITCH, RUSH),
			bend(Land.HUMP, DRUM),
			bend(Land.BOWL, FLUE, true),
			bend(Land.TUNNEL, GLIDE)
		],
		MAIN
	)
	var wane_dock := trail(
		"wane_dock",
		"缺月渡",
		Vector2(3, 3),
		0,
		[
			bend(Land.SLIP, CREST, true),
			bend(Land.WEIR, FORK),
			bend(Land.KNEE, POSTS),
			bend(Land.DELTA, HEADWIND),
			bend(Land.FAN, SHEPHERD),
			bend(Land.ICEFALL, GLIDE)
		],
		MAIN
	)
	var shadow_box := trail(
		"shadow_box",
		"背月箱",
		Vector2(4, 1),
		2,
		[
			bend(Land.NARROW, GLIDE),
			bend(Land.SWITCH, HEADWIND, true),
			bend(Land.FAN, FLUE),
			bend(Land.DRUMLIN, FIR, true),
			bend(Land.MEADOW, POSTS)
		],
		HIDDEN
	)
	var moon_eye := trail(
		"moon_eye",
		"失焦镜室",
		Vector2(3, 1),
		0,
		[
			bend(Land.WEIR, CREST, true),
			bend(Land.SPRING, TORCH),
			bend(Land.FAN, STAMP),
			bend(Land.KNEE, POSTS),
			bend(Land.SLIP, DRUM)
		],
		HIDDEN
	)
	connect_route(eastern_halo, RIGHT, ring_seat, LEFT)
	connect_route(ring_seat, RIGHT, blue_ladder, LEFT)
	connect_route(blue_ladder, RIGHT, meridian, LEFT)
	connect_route(meridian, RIGHT, pale_caldera, LEFT)
	connect_route(pale_caldera, RIGHT, last_orbit, LEFT)
	connect_route(
		last_orbit, RIGHT, dawn_scope, LEFT, "moon_vernier", "", {"part": Parts.SEXTANT, "hint": "轨道上少了一枚铜游标。"}
	)
	connect_route(dawn_scope, RIGHT, shadow_cup, LEFT)
	connect_route(shadow_cup, RIGHT, brass_ridge, LEFT)
	connect_route(brass_ridge, RIGHT, east_eye, LEFT)
	connect_route(
		east_eye,
		RIGHT,
		ring_seat,
		2,
		"focus_halo",
		"halo_inside",
		{"part": Parts.SEXTANT, "hint": "目镜里的两座月台还没重合。"}
	)
	connect_route(
		ring_seat, 4, axle_ledge, LEFT, "lunar_drive", "", {"part": Parts.SEXTANT, "hint": "月台的刻度停在了东面。"}
	)
	connect_route(axle_ledge, RIGHT, crossbeam, LEFT)
	connect_route(crossbeam, RIGHT, wane_dock, LEFT)
	connect_route(dawn_scope, 3, shadow_box, LEFT)
	connect_route(shadow_box, RIGHT, moon_eye, LEFT)
	channel(ring_seat, 4, "lunar_drive")
	stop(
		ring_seat,
		1,
		"dial",
		"lunar_drive",
		"轨道重合",
		{
			"prop": Fittings.ASTROLABE,
			"part": Parts.SEXTANT,
			"needs": "focus_halo",
			"hint": "游标槽外刻着两圈月影。外圈有一道划痕。",
			"verb": "合轨"
		}
	)
	stop(
		meridian,
		2,
		"record",
		"two_poles",
		"刻错的星图",
		{"story": "这里的北，不朝着天。\n它指向山脚，指向你家的窗。", "prop": Fittings.HOME_DIAL}
	)
	stop(last_orbit, 4, "guard", "orbit_watcher", "", {"actor": "AstralPriestess", "at": 0.325})
	stop(last_orbit, 4, "relic", "moon_vernier")
	stop(dawn_scope, 1, "medicine", "halo_tin", "", {"at": 0.26})
	stop(moon_eye, 2, "plate", "plate_lune", "月背", {"story": "五张底片的右下角都有同一双手。\n这回，背后还照进了她的影子。"})
	stop(
		east_eye,
		2,
		"dial",
		"focus_halo",
		"重影消失了",
		{
			"prop": Fittings.GUIDE_DIAL,
			"part": Parts.SEXTANT,
			"needs": "moon_vernier",
			"hint": "空着的滑槽正对着月台。",
			"verb": "对焦"
		}
	)
	stop(
		crossbeam,
		4,
		"record",
		"star_station",
		"一封没寄的请假条",
		{"story": "今夜换班，早些回家。\n小的那个，学会用双板了。", "prop": Fittings.MAIL}
	)
	stop(
		wane_dock,
		4,
		"dial",
		"moon_descender",
		"星桥放下了",
		{"prop": Fittings.MOON_PLATE, "needs": "lunar_drive", "hint": "极轴还没转。", "verb": "落桥"}
	)
