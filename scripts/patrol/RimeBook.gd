extends "res://scripts/patrol/ExpeditionBook.gd"

const Fittings := preload("res://scripts/systems/TrailHardware.gd").Part


func _init() -> void:
	chapter = 2
	parent_map = "GlacierMaze"
	title = "冰川引水"
	first = "rime_tail"
	interchange = "shingle"
	last = "silt_mouth"
	home_link = "cirque_pass"
	completed = "rime_works_passed"
	summit_flag = "rime_balanced"
	artwork.assign([
		"ice_aqueduct.webp",
		"glacier_gorge.webp",
		"rescue_iceworks.webp",
		"haul_gallery.webp",
		"glacier_maze_painterly_backdrop.png",
		"back_mountain_galleries.webp",
		"return_highlands.webp",
		"first_vault.webp",
		"ice_cave_painterly_backdrop.png",
		"mountain_wells.webp",
		"upper_stations.webp",
		"glacial_rings.png"
	])
	tile = Spans.ICE
	var rime_tail := trail(
		"rime_tail",
		"融雪尾渠",
		Vector2(0, 3),
		4,
		[
			bend(Land.RUNOUT, POSTS, true),
			bend(Land.SHELF, GLIDE),
			bend(Land.MORAINE, SPUR),
			bend(Land.DELTA, HEADWIND, true),
			bend(Land.TWIN, FIR),
			bend(Land.TUNNEL, TORCH),
			bend(Land.KETTLE, RUSH)
		],
		MAIN
	)
	var horsehead := trail(
		"horsehead",
		"冰堰分流塔",
		Vector2(1, 3),
		5,
		[
			bend(Land.WEIR, WINCH),
			bend(Land.NARROW, DRUM),
			bend(Land.FAN, CARVE),
			bend(Land.MORAINE, SPUR),
			bend(Land.SWITCH, BRIDGE),
			bend(Land.RUNOUT, POSTS),
			bend(Land.HEADCUT, RUSH)
		],
		MAIN
	)
	horsehead.answer = {"key": "rime_raised", "sills": [5260, 4720, 3890, 3090, 2530], "bell": 0}
	horsehead.sections[1].bell_stops = [0.28, 0.87]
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
			bend(Land.SPILLWAY, TORCH, true),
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
			bend(Land.RISER, POSTS),
			bend(Land.FAN, SHEPHERD),
			bend(Land.BOWL, TRAVERSE),
			bend(Land.TWIN, HEADWIND, true),
			bend(Land.TUNNEL, SPUR, true),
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
			# Board on the high eastern shoulder. Facing the winch into
			# that slope left an 8 px lip that caught westbound skis.
			bend(Land.SWITCH, WINCH, true),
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
		11,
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
		9,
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
	const Turns := preload("res://scripts/patrol/FoldedPass.gd")
	Turns.bend(self, flood_lamp, standpipe, 1, -1)
	connect_route(standpipe, LEFT, head_gate, RIGHT)
	Turns.bend(self, spill_ice, rime_flume, -1, -1)
	connect_route(rime_flume, RIGHT, vent_gorge, LEFT)
	connect_route(vent_gorge, RIGHT, loop_pool, LEFT)
	connect_route(
		loop_pool, RIGHT, silt_mouth, LEFT, "rime_balanced", "", {"hint": "池里的水还在打转。"}
	)
	power(horsehead, 0, "rime_raised")
	rime_tail.loft = position(rime_tail, 2)
	standpipe.loft = position(standpipe, 4)
	horsehead.loft = position(horsehead, 0)
	head_gate.loft = position(head_gate, 4)
	loop_pool.loft = position(loop_pool, 2)
	# Missing the bridge is recoverable from below. The eddy only
	# catches a jump; it never fires a passing skier into the air.
	var eddy := Land.foot(head_gate.ground, head_gate.loft.x + 186)
	head_gate.drafts.append([eddy, Vector2(eddy.x, head_gate.loft.y + 31)])
	head_gate.weir = {"seat": eddy, "flag": "rime_inlet", "side": -1.0}
	loop_pool.weir = {"seat": loop_pool.sections[2].lower, "flag": "rime_balanced"}
	stop(rime_tail, 2, "medicine", "flume_spare")
	var lever := stop(
		horsehead,
		1,
		"valve",
		"rime_raised",
		"上槽来水",
		{"prop": Fittings.WINCH, "needs": "rime_inlet", "hint": "水口留着一道浪纹。", "verb": "压闸", "camp": true}
	)
	stop(
		shingle,
		5,
		"record",
		"level_nick",
		"矮了一指的水尺",
		{"story": Letters.TEXT.level_nick, "prop": Fittings.GAUGE}
	)
	stop(
		lamp_well,
		3,
		"record",
		"lamp_glove",
		"半只绒手套",
		{"story": Letters.TEXT.lamp_glove, "prop": Fittings.PACK}
	)
	stop(standpipe, 4, "guard", "rime_pipe_watch", "", {"actor": "GlacierGuard", "at": 0.675})
	# The short route climbs this stair from the right. A box beyond
	# the right edge of a leftward landing lost focus before braking.
	stop(standpipe, 4, "relic", "rime_gauge", "", {"camp": true, "approach_from_right": true})
	stop(
		head_gate,
		4,
		"valve",
		"rime_inlet",
		"上游放流",
		{"needs": "rime_gauge", "hint": "铜圈里空着。", "verb": "嵌合", "camp": true}
	)
	stop(spill_ice, 0, "medicine", "spill_tin")
	stop(
		loop_pool,
		2,
		"valve",
		"rime_balanced",
		"水从旧槽流回来了",
		{"needs": "rime_raised", "verb": "分水", "camp": true}
	)
	_blue_harbour()

	_rill_race()

	_tidal_clock()

	patrol(routes.boot_point, 1, 0.5, "SwitchbackScout")
	patrol(routes.signal_hill, 4, 0.5, "SkyWatch")
	patrol(routes.moor_line, 3, 0.5, "SkyWatch")
	patrol(routes.blue_pump, 0, 0.5, "IceCat")
	patrol(routes.spring_sill, 3, 0.4, "SwitchbackScout")
	patrol(routes.pendulum, 6, 0.5, "SkyWatch")
	patrol(routes.clock_cut, 1, 0.4, "SwitchbackScout")
	patrol(routes.colour_pass, 1, 0.12, "SkyWatch")
	shelter(routes.hour_house, 1, 0.5)
	sentinel(routes.fog_hat, 0, 0.5, "GlacierGuard", "fog_hat_clear")
	watched_purse(routes.head_pool, 6, 0.5, 12, "SwitchbackScout", -340)
	watched_purse(routes.moor_line, 0, 0.88, 12, "SwitchbackScout", 340)
	watched_purse(routes.red_pool, 1, 0.5, 15, "IceCat", -340)
	watched_purse(routes.amber_watch, 4, 0.4, 14, "SkyWatch", 380)
	watched_purse(routes.high_tide, 5, 0.12, 13, "SwitchbackScout", -340)
	watched_purse(routes.boot_point, 0, 0.6, 11, "IceCat", -340)
	watched_purse(routes.tube_neck, 3, 0.12, 12, "SkyWatch", -380)
	watched_purse(routes.clock_cut, 6, 0.4, 13, "IceCat", 480)
	strongbox(routes.skiff_hold, 3, 0.4, 0, "小小大", "船工的家书",
		"你的小钟响了两声，雾里才传来一声大钟。")
	strongbox(routes.lamp_well, 1, 0.12, 26, "小大大", "灯芯井的借条",
		"小钟叫我添油。等大钟响过两遍，就该你值夜了。")

	run_home("red_flume", "赤砂水道", Vector2(1.52, 4.47), "rill_race", "press_gate", "shingle", 4,
		[bend(Land.WEIR, BRIDGE), bend(Land.BEND, GLIDE)])
	var wheel := trail("wheel_loft", "上槽水轮", Vector2(1.5, 2), 10,
		[bend(Land.KNEE, POSTS, true), bend(Land.TROUGH, WINCH, true),
		bend(Land.TUNNEL, TORCH), bend(Land.MEADOW, GLIDE, true)])
	connect_route(head_gate, LEFT, wheel, RIGHT, "rime_inlet", "rime_valley_return",
		{"hint": "入水的闸叶没动。"})
	connect_route(wheel, LEFT, spill_ice, RIGHT, "rime_raised", "", {"hint": "水痕已经干了。"})
	twin_drive(wheel, 2, lever, horsehead, 0, "乘梯")
	staff_paths(["IceCat", "SwitchbackScout", "SkyWatch"])
	fit_side_bells()

func _shape(edge: Dictionary, i: int) -> void:
	super._shape(edge, i)
	if (edge.id == "narrows" and i == 0) or (edge.id == "moor_line" and i == 2):
		preload("res://scripts/patrol/FrozenFerry.gd").survey(edge, i, edge.id == "narrows")
		return
	if edge.id == "hollow_aqueduct" and edge.sections[i].act == TRAVERSE:
		# Ease both approaches onto the ice. Keep the same toes and the
		# open centre; no invisible catch plane across the water.
		var span: PackedVector2Array = edge.sections[i].bridge
		for j in range(1, span.size() - 1):
			span[j].y += 90.0
		edge.sections[i].bridge = span
		edge.decks[-2].surface = span.slice(0, 3)
		edge.decks[-1].surface = span.slice(3)
		return
	if edge.id != "head_gate" or edge.sections[i].act != BRIDGE:
		return
	# Preserve both take-offs. Lower the spillway crown so the empty
	# dial, the rising pennant and the rider below fit in one view.
	var section: Dictionary = edge.sections[i]
	var deck: PackedVector2Array = section.bridge
	for j in range(1, deck.size() - 1):
		deck[j].y += 95.0
	section.bridge = deck
	section.landing = Land.foot(deck, section.mid)
	edge.decks[-1].surface = deck


func _blue_harbour() -> void:
	season("blue_harbour", 0)
	former_widths.merge({
		"narrows": 29150, "watch_jetty": 24850, "skiff_hold": 26450,
		"boot_point": 28850, "moor_line": 28150, "signal_hill": 26350,
		"fog_hat": 23950, "life_station": 24350
	})
	var narrows := reach("narrows", "冻浦码头", Vector2(-1,3), -1, [
		bend(Land.MEADOW, BRIDGE), bend(Land.SLIP, TORCH, true), bend(Land.TWIN, RUSH), bend(Land.DELTA, FORK)])
	var watch_jetty := reach("watch_jetty", "夜航栈道", Vector2(-2,3), 3, [
		bend(Land.BELL, CARVE), bend(Land.DELTA, TRAVERSE, true), bend(Land.SHELF, FIELD_BENCH),
		bend(Land.FAN, WINCH), bend(Land.SPRING, FIELD_CLIMB), bend(Land.NARROW, TRESTLE)])
	var skiff_hold := reach("skiff_hold", "风帆库", Vector2(-2,4), 2, [
		bend(Land.KNEE, CARVE), bend(Land.BEND, DIVE, true), bend(Land.TROUGH, TORCH, true), bend(Land.ICEFALL, GLIDE), bend(Land.DELTA, SPUR)],true)
	var boot_point := reach("boot_point", "靴印岬", Vector2(-3,3), 4, [
		bend(Land.TUNNEL, TORCH, true), bend(Land.WEIR, CARVE), bend(Land.SWITCH, HEADWIND), bend(Land.SLIP, OVERLOOK), bend(Land.ICE_RAFTS, RUSH)])
	var moor_line := reach("moor_line", "漂木沙岸", Vector2(-3,2), 6, [
		bend(Land.RUNOUT, CARVE), bend(Land.SPRING, WINCH, true), bend(Land.WEIR, BRIDGE), bend(Land.BELL, RUSH),
		bend(Land.DRUMLIN, FIR), bend(Land.WAVE, TRAVERSE, true), bend(Land.SHELF, FORK)])
	var signal_hill := reach("signal_hill", "烟柱坡", Vector2(-3,1), 5, [
		bend(Land.DRUMLIN, FIELD_CLIMB, true), bend(Land.FAN, SPUR), bend(Land.SHELF, BRIDGE),
		bend(Land.CREVASSE, CREST), bend(Land.WEIR, DRUM), bend(Land.TROUGH, WINCH)])
	var ice_pilot := reach("ice_pilot", "领航台", Vector2(-2,1), 8, [
		bend(Land.HEADWALL, HEADWIND), bend(Land.SERRATE, GLIDE), bend(Land.ICEFALL, CREST), bend(Land.BANK, FORK),
		bend(Land.TWIN, RUSH, true), bend(Land.DELTA, DRUM), bend(Land.SWITCH, STAMP)])
	var fog_hat := reach("fog_hat", "白雾岬", Vector2(-2,2), 1, [
		bend(Land.FAN, DRUM), bend(Land.HEADWALL, GLIDE, true), bend(Land.WEIR, SPUR)])
	var life_station := reach("life_station", "蓝湾救生所", Vector2(-1,2), 7, [
		bend(Land.KNEE, DRUM), bend(Land.SPRING, DIVE), bend(Land.WEIR, GUST)])
	link(routes.rime_tail, narrows, 1, LEFT)
	link(narrows, watch_jetty, RIGHT, LEFT)
	link(watch_jetty, skiff_hold, 3, LEFT)
	link(watch_jetty, boot_point, RIGHT, LEFT)
	link(boot_point, moor_line, RIGHT, LEFT)
	link(moor_line, signal_hill, RIGHT, LEFT)
	link(signal_hill, ice_pilot, RIGHT, LEFT)
	link(ice_pilot, fog_hat, RIGHT, LEFT)
	link(fog_hat, life_station, RIGHT, LEFT)
	link(life_station, narrows, RIGHT, 3, "blue_harbour", "碎冰还没让出港口。", "hatchet_lever")
	link(moor_line, fog_hat, 1, 2, "pilot_signal", "船还没离岸。")
	relay(watch_jetty,1,"floating_lever",Objects.SLUICE,"灌舱",{"at":0.74})
	power(watch_jetty,3,"floating_lever")
	dispatch(skiff_hold,4,"lost_buoy","blue_harbour",Objects.BUOY,"拾取")
	relay(signal_hill,1,"coals_glow",Objects.LAMP,"拨亮")
	power(signal_hill,5,"coals_glow")
	relay(signal_hill,5,"lighthouse_sees",Objects.SCOPE,"瞭望",{"needs":"coals_glow"})
	signal_run(ice_pilot,5,"pilot_bells",0)
	relay(ice_pilot,6,"pilot_signal",Objects.LAMP,"回号",{"requires":["lighthouse_sees","pilot_bells"],"hint":"灯亮了，钟没响。"})
	relay(fog_hat,1,"cove_warm",Objects.LAMP,"引火",{"needs":"pilot_signal","hint":"高台的灯没有应答。"})
	channel(life_station,2,"cove_warm")
	reward(life_station,2,Objects.BUOY,"归还","第七个人","救生艇船沿齐刷刷刻着六道记号，那是冰川引水站最后留守的六个人。\n他们把落进冰湾的第七个人拽上来时，她嘴唇冻青，双臂却还高高举着那只不肯沾水的药箱。",["lost_buoy","pilot_signal","cove_warm"],"栈桥下有条断了的浮索。")
	run_to_fork(life_station, "blue_harbour", routes.rime_tail, base(routes.rime_tail, 1, 0.64))

func _rill_race() -> void:
	season("rill_race", 2)
	former_widths.merge({
		"sluice_house": 24350, "head_pool": 27650, "reflected_dam": 25250,
		"tube_neck": 26350, "blue_pump": 24450, "spring_sill": 23950,
		"red_pool": 22850, "hollow_aqueduct": 26750, "press_gate": 23850
	})
	var sluice_house := reach("sluice_house", "双槽楼", Vector2(2,4), 3, [
		bend(Land.SHELF, DRUM, true), bend(Land.WEIR, FORK), bend(Land.FAN, WINCH)])
	var head_pool := reach("head_pool", "三岔水碑", Vector2(1,4), 0, [
		bend(Land.ICEFALL, OVERLOOK), bend(Land.WEIR, CREST), bend(Land.MEADOW, DRUM), bend(Land.DRUMLIN, POSTS, true),
		bend(Land.SHELF, FORK), bend(Land.NARROW, HEADWIND), bend(Land.BELL, RUSH)])
	var reflected_dam := reach("reflected_dam", "倒悬堰", Vector2(0,4), -1, [
		bend(Land.WEIR, FIR), bend(Land.DRUMLIN, RUSH), bend(Land.DELTA, SPUR),
		bend(Land.MEADOW, CARVE), bend(Land.HUMP, HEADWIND, true), bend(Land.TWIN, FIELD_BENCH)])
	var tube_neck := reach("tube_neck", "蛇颈管", Vector2(0,5), 2, [
		bend(Land.SIPHON, SHEPHERD), bend(Land.SPRING, TRESTLE), bend(Land.TROUGH, WINCH), bend(Land.BANK, CARVE)])
	var blue_pump := reach("blue_pump", "底井泵房", Vector2(0,6), 5, [
		bend(Land.BOWL, RUSH, true), bend(Land.CREVASSE, DRUM), bend(Land.SHELF, FORK), bend(Land.WEIR, WINCH)])
	var spring_sill := reach("spring_sill", "岩泉坝", Vector2(1,6), 4, [
		bend(Land.NARROW, GLIDE), bend(Land.SHELF, TRAVERSE, true), bend(Land.BEND, SHEPHERD),
		bend(Land.TROUGH, DRUM), bend(Land.TWIN, FIR), bend(Land.SPRING, TRESTLE)])
	var red_pool := reach("red_pool", "朱砂水库", Vector2(2,6), 1, [
		bend(Land.BELL, POSTS), bend(Land.WEIR, TORCH), bend(Land.ICEFALL, GLIDE), bend(Land.HEADWALL, CREST, true), bend(Land.DELTA, SWITCHBACK)],true)
	var hollow_aqueduct := reach("hollow_aqueduct", "中空渡槽", Vector2(2,5), 9, [
		bend(Land.TWIN, FIR), bend(Land.BOWL, TRESTLE), bend(Land.KNEE, CARVE, true), bend(Land.MEADOW, HEADWIND),
		bend(Land.BANK, TRAVERSE), bend(Land.SLIP, FIR), bend(Land.WEIR, FLUE)])
	var press_gate := reach("press_gate", "冰压百叶", Vector2(1,5), 7, [
		bend(Land.SLUICE, RUSH), bend(Land.SPRING, DRUM), bend(Land.MEADOW, STAMP)])
	link(routes.shingle, sluice_house, 2, LEFT)
	link(sluice_house, head_pool, RIGHT, LEFT)
	link(head_pool, reflected_dam, RIGHT, LEFT)
	link(reflected_dam, tube_neck, RIGHT, LEFT)
	link(tube_neck, blue_pump, RIGHT, LEFT)
	link(blue_pump, spring_sill, RIGHT, LEFT)
	link(spring_sill, red_pool, RIGHT, LEFT)
	link(red_pool, hollow_aqueduct, RIGHT, LEFT)
	link(hollow_aqueduct, press_gate, RIGHT, LEFT)
	link(press_gate, head_pool, RIGHT, 4, "rill_race", "下游没水。", "stream_fell")
	link(press_gate, tube_neck, 0, 2, "", "", "press_open")
	link(hollow_aqueduct, sluice_house, 6, 2, "", "", "backwash")
	relay(reflected_dam,2,"upper_weir",Objects.SLUICE,"提闸")
	power(tube_neck,2,"upper_weir")
	relay(blue_pump,2,"deep_pump",Objects.SLUICE,"灌泵",{"needs":"upper_weir","hint":"泵里没水。"})
	power(blue_pump,3,"deep_pump")
	relay(blue_pump,3,"pump_float",Objects.BUOY,"放浮子",{"needs":"deep_pump"})
	relay(red_pool,4,"red_pigment",Objects.SAP,"取砂",{"take":true})
	channel(hollow_aqueduct,6,"pump_float")
	relay(press_gate,1,"check_valve",Objects.SLUICE,"换向",{"needs":"pump_float","hint":"底泵的铜浮子没露出水。"})
	reward(press_gate,2,Objects.SLUICE,"开百叶","第一次化开时","朱砂原是师父用来标记暗河去向的。\n红砂顺着冰压百叶一点点亮过冻渠——大封雪冻住山谷那年，谁也没料到厚冰底下，还藏着一条肯往山下流的活水。",["check_valve","red_pigment"],"浮子上的凹槽沾着朱砂。")
	power(sluice_house,2,"check_valve")

func _tidal_clock() -> void:
	season("tidal_clock", 0)
	former_widths.merge({
		"hour_house": 25150, "low_tide": 22250, "amber_watch": 20950,
		"clock_cut": 28050, "colour_pass": 25250, "slack_tide": 23750,
		"high_tide": 26450, "tide_face": 25050
	})
	var hour_house := reach("hour_house", "落砂站", Vector2(5,1), -1, [
		bend(Land.MEADOW, DRUM), bend(Land.FAN, TORCH), bend(Land.TWIN, BRIDGE, true), bend(Land.SLIP, RUSH), bend(Land.WEIR, WINCH)])
	var low_tide := reach("low_tide", "退水槽", Vector2(5,0), 1, [
		bend(Land.MORAINE, COVE), bend(Land.CREVASSE, HEADWIND), bend(Land.SHELF, CARVE)])
	var pendulum := reach("pendulum", "摆针堤", Vector2(5,-1), 5, [
		bend(Land.TUNNEL, SHEPHERD), bend(Land.SERRATE, DIVE), bend(Land.TROUGH, TRESTLE), bend(Land.HUMP, GLIDE),
		bend(Land.TIDE_RACE, RUSH, true), bend(Land.BELL, FIELD_BENCH), bend(Land.WEIR, DRUM)])
	var amber_watch := reach("amber_watch", "冰封的摆锤", Vector2(6,-1), 8, [
		bend(Land.TIDE_LEDGE, CREST), bend(Land.WEIR, POSTS), bend(Land.MORAINE, OVERLOOK, true), bend(Land.MEADOW, STAMP), bend(Land.DRUMLIN, TORCH)],true)
	var clock_cut := reach("clock_cut", "偏心桥", Vector2(6,0), 3, [
		bend(Land.SHELF, FIELD_HOLLOW), bend(Land.TROUGH, DRUM, true), bend(Land.WEIR, GUST), bend(Land.HEADWALL, SHEPHERD),
		bend(Land.TWIN, TRAVERSE), bend(Land.SLIP, HEADWIND), bend(Land.FAN, POSTS)])
	var colour_pass := reach("colour_pass", "橘光脊", Vector2(7,0), 4, [
		bend(Land.SPRING, RUSH, true), bend(Land.KNEE, GLIDE), bend(Land.DRUMLIN, FIR),
		bend(Land.TROUGH, TRAVERSE), bend(Land.MORAINE, HEADWIND), bend(Land.MEADOW, FORK)])
	var ebb_chime := reach("ebb_chime", "回流线", Vector2(7,1), 6, [
		bend(Land.DELTA, DRUM), bend(Land.WEIR, SHEPHERD), bend(Land.NEEDLE, OVERLOOK), bend(Land.ICEFALL, FIR),
		bend(Land.BELL, DRUM), bend(Land.WAVE, DIVE, true), bend(Land.BANK, FLUE)])
	var slack_tide := reach("slack_tide", "过水台", Vector2(7,2), 2, [
		bend(Land.HUMP, BRIDGE, true), bend(Land.WEIR, HEADWIND), bend(Land.KNEE, DRUM), bend(Land.DELTA, SWITCHBACK)])
	var high_tide := reach("high_tide", "满潮口", Vector2(6,2), 0, [
		bend(Land.ICEFALL, FIELD_BENCH), bend(Land.MEADOW, TRAVERSE), bend(Land.TROUGH, CREST),
		bend(Land.WEIR, TORCH), bend(Land.SPRING, TRESTLE), bend(Land.BANK, POSTS)])
	var tide_face := reach("tide_face", "半潮钟盘", Vector2(6,1), 7, [
		bend(Land.MORAINE, GLIDE), bend(Land.TUNNEL, OVERLOOK), bend(Land.DELTA, STAMP)])
	link(routes.silt_mouth, hour_house, 1, LEFT)
	link(hour_house, low_tide, RIGHT, LEFT)
	link(low_tide, pendulum, RIGHT, LEFT)
	link(pendulum, amber_watch, RIGHT, LEFT)
	link(amber_watch, clock_cut, RIGHT, LEFT)
	link(clock_cut, colour_pass, RIGHT, LEFT)
	link(colour_pass, ebb_chime, RIGHT, LEFT)
	link(ebb_chime, slack_tide, RIGHT, LEFT)
	link(slack_tide, high_tide, RIGHT, LEFT)
	link(high_tide, tide_face, RIGHT, LEFT)
	# The dial returns to the other end of the very same clock bench.
	var walk: PackedVector2Array = hour_house.sections[2].bridge
	connect_landings(
		tide_face, base(tide_face, RIGHT), hour_house, Land.foot(walk, hour_house.sections[2].mid + 386.0),
		"clock_hour", "needle_home", {"hint": "钟面只剩一半。"}
	)
	link(clock_cut, low_tide, 2, 0, "", "", "inlet_freed")
	link(ebb_chime, tide_face, 6, 1, "", "", "gap_tide")
	link(high_tide, hour_house, 4, 4, "", "", "tide_return")
	var face := relay(tide_face,2,"clock_hour",Objects.HOUR,"合钟盘",{"requires":["fast_catch","slow_catch"],"hint":"两针错开了。"})
	signal_run(pendulum,4,"open_hour",310)
	relay(amber_watch,3,"fast_catch",Objects.HOUR,"松开",{"needs":"open_hour","hint":"旗子还垂着。"})
	channel(clock_cut,2,"fast_catch")
	signal_run(ebb_chime,0,"first_wave",0)
	signal_run(ebb_chime,4,"last_wave",0)
	channel(ebb_chime,6,"last_wave")
	var slow := relay(slack_tide,3,"slow_catch",Objects.HOUR,"提起",{"requires":["first_wave","last_wave"],"hint":"钟声一轻一重。"})
	recall(tide_face, face, slack_tide, slow, "折返")
	power(hour_house,4,"slow_catch")
	reward(hour_house,2,Objects.HOUR,"调钟","潮水的刻度","两面潮钟都慢了半刻。守水人没拨快它们。\n她只在两根铜针重合的刻度上，轻轻刻下最后那个还没下山的人的名字。",["clock_hour"],"钟摆只响了一边。")
