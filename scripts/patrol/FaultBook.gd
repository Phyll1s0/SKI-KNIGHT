extends "res://scripts/patrol/ExpeditionBook.gd"

const Fittings := preload("res://scripts/systems/TrailHardware.gd").Part
enum Arch { ICE, BELL, GEAR, PIPES }


func _init() -> void:
	chapter = 4
	parent_map = "IceCave"
	title = "井下钟班"
	first = "chime_shore"
	interchange = "tooth_cut"
	last = "drawbar"
	home_link = "giant_lock_room"
	completed = "chime_fault_passed"
	summit_flag = "fault_reversed"
	artwork.assign([
		"chime_cavern.webp",
		"blue_bell_foundry.webp",
		"hollow_belfry.webp",
		"pump_hall.webp",
		"ice_cave_painterly_backdrop.png",
		"back_mountain_galleries.webp",
		"return_summit.webp",
		"summit_workshops.png",
		"first_vault.webp",
		"homeward_pairs.webp",
		"mountain_wells.webp",
		"tower_drives.webp"
	])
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
	_counterweight_run(empty_cage)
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
			bend(Land.SHELF, TORCH),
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
			bend(Land.COAL_CHUTE, TORCH),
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
		7,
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
		"井底回声廊",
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
			bend(Land.MEADOW, SPUR, true),
			bend(Land.WEIR, TORCH),
			bend(Land.MORAINE, GLIDE),
			bend(Land.FAN, WINCH, true)
		],
		HIDDEN
	)

	marked_pass(chime_shore, empty_cage, Arch.ICE)
	marked_pass(empty_cage, east_bearings, Arch.GEAR)
	marked_pass(east_bearings, hearth_bend, Arch.BELL)
	marked_pass(hearth_bend, tooth_cut, Arch.ICE)
	connect_route(
		east_bearings, 2, lost_headroom, LEFT, "prism_throws", "", {"part": Parts.PRISM, "hint": "矿灯的光没落到井里。"}
	)
	connect_route(lost_headroom, RIGHT, tooth_cut, 4, "", "prism_from_below")
	const Turns := preload("res://scripts/patrol/FoldedPass.gd")
	Turns.bend(self, ladle_yard, tooth_cut, 1, Arch.PIPES, true)
	connect_route(ladle_yard, LEFT, gear_fall, RIGHT, "", "", {"landmark": Arch.GEAR})
	connect_route(gear_fall, LEFT, clockwell, RIGHT, "", "", {"landmark": Arch.ICE})
	Turns.bend(self, strike_walk, undertone, -1, Arch.BELL, true)
	marked_pass(strike_walk, upstroke, Arch.GEAR)
	marked_pass(upstroke, drawbar, Arch.ICE)
	connect_route(drawbar, 2, hammer_crypt, LEFT)
	power(empty_cage, 4, "fault_reversed")
	var bell := stop(
		empty_cage,
		1,
		"chime",
		"fault_reversed",
		"空篮转向了山脚",
		{
			"prop": Fittings.FORKS,
			"part": Parts.TONGUE,
			"needs": "foundry_test_note",
			"hint": "钟舌的挂钩空着。",
			"verb": "挂起"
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
			"hint": "灯槽里有青玻璃屑。",
			"verb": "折光"
		}
	)
	stop(
		hearth_bend,
		2,
		"record",
		"handed_notes",
		"凹进铜里的印子",
		{"story": Letters.TEXT.handed_notes, "prop": Fittings.GAUGE}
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
			"hint": "铜面有一圈敲痕。",
			"verb": "试音"
		}
	)
	stop(
		hammer_crypt,
		3,
		"record",
		"forge_witness",
		"末班钟",
		{"story": Letters.TEXT.forge_witness, "prop": Fittings.CRYSTAL}
	)
	_organ_stop()

	_ore_shift()

	_bronze_eclipse()

	patrol(routes.lost_headroom, 0, 0.6, "CinderMole")
	patrol(routes.bass_court, 1, 0.4, "EchoShell")
	patrol(routes.prayer_reed, 1, 0.6, "ListeningBell")
	patrol(routes.high_court, 1, 0.5, "EchoShell")
	patrol(routes.spare_axle, 3, 0.5, "CinderMole")
	patrol(routes.heart_rail, 3, 0.6, "EchoShell")
	patrol(routes.sling_room, 3, 0.4, "CinderMole")
	patrol(routes.ore_petal, 3, 0.4, "CinderMole")
	patrol(routes.vesper_dam, 3, 0.6, "ListeningBell")
	shelter(routes.last_cart, 2, 0.5)
	sentinel(routes.bone_scale, 0, 0.6, "MillOverseer", "bone_scale_still")
	watched_purse(routes.heart_rail, 6, 0.4, 16, "CinderMole", -340)
	watched_purse(routes.market_echo, 5, 0.5, 16, "EchoShell", -340)
	watched_purse(routes.stop_box, 0, 0.5, 19, "CinderMole", -340)
	watched_purse(routes.sling_room, 0, 0.6, 16, "EchoShell", -340)
	watched_purse(routes.iris_slit, 4, 0.5, 19, "CinderMole", -340)
	watched_purse(routes.bent_pipe, 4, 0.4, 14, "ListeningBell", 380)
	watched_purse(routes.spare_axle, 5, 0.12, 15, "EchoShell", -340)
	watched_purse(routes.west_heat, 3, 0.5, 16, "ListeningBell", -380)
	strongbox(routes.blue_log, 3, 0.5, 0, "小大大小", "炉边的便条",
		"小钟开工，小钟收工。中间，大钟只敲两下。")
	strongbox(routes.hammer_crypt, 1, 0.12, 38, "大大小大", "锤柄上的纸条",
		"两声大钟落锤，一声小钟翻面。最后那声大钟，是留给你的。")
	strongbox(routes.stop_box, 4, 0.88, 36, "小小大大小", "管工的调子",
		"两声小钟，两声大钟。收工时，最细的那根管子还应了一声小钟。")
	strongbox(routes.iris_slit, 0, 0.72, 72, "大小小大小", "透光的铜片",
		"大钟一响，小钟连答两声。大钟再响，小钟只答一声。")

	run_home("hollow_rail", "空车回线", Vector2(4.32, 4.42), "ore_shift", "last_cart", "tooth_cut", 6,
		[bend(Land.TUNNEL, WINCH), bend(Land.SLIP, DRUM)])
	# The empty cart now balances the cage. The old rail below still runs to the fork.
	var rail: Dictionary = routes.hollow_rail
	power(rail, 0, "ore_shift")
	relief(rail, position(rail, 0), ladle_yard, base(ladle_yard, 2), "ore_shift", "乘梯", "ore_cage_ridden")
	# Stay below the casing after tuning the bell. The old counterweight
	# becomes a two-way ride home, not a loop every skier must climb.
	var drum := trail("chain_drum", "井腰卷筒", Vector2(1.5, 2), 11,
		[bend(Land.MORAINE, TORCH), bend(Land.TROUGH, WINCH, true),
		bend(Land.TUNNEL, TORCH), bend(Land.BEND, DRUM, true)])
	connect_route(clockwell, LEFT, drum, RIGHT, "foundry_test_note", "shaft_cleared",
		{"part": Parts.TONGUE, "hint": "校音台还没有回声。", "landmark": Arch.BELL})
	connect_route(drum, LEFT, undertone, RIGHT, "fault_reversed", "",
		{"part": Parts.TONGUE, "hint": "吊钟不响，回链不转。", "landmark": Arch.PIPES})
	twin_drive(drum, 2, bell, empty_cage, 4, "乘梯")
	staff_paths(["EchoShell", "CinderMole", "ListeningBell"])
	fit_side_bells()
	preload("res://scripts/patrol/OreStair.gd").survey(self)

# The return chain rises gently from the bell and feeds the existing bridge.
# A missed boarding leaves the original two flag gates below unobstructed.
func _counterweight_run(room: Dictionary) -> void:
	var dock_x: float = room.sections[1].mid + 331.0
	room.ground = _station_sill(room.ground, dock_x)
	var platform := Land.foot(room.ground, dock_x)
	var arch: Dictionary = room.sections[3]
	# A skier arriving at Clockwell before the chain runs can still ski
	# off this end. Align it with the shoulder, not the deep trough.
	var upper := Vector2(arch.bridge[0].x - 923.0, platform.y - 98.0)
	room.lifts.append([platform, upper, "fault_reversed"])
	var tie: Vector2 = upper + Vector2.RIGHT * 90
	var profile := PackedVector2Array([tie])
	Land.append_grade(profile, PackedVector2Array([
		tie, tie + Vector2(180, 0), tie + Vector2(477, 49),
		tie + Vector2(729, 119), arch.bridge[0]
	]))
	for deck in room.decks:
		if deck.surface == arch.bridge:
			profile.append_array(arch.bridge.slice(1))
			deck.surface = profile
			arch.bridge = profile
			return
	assert(false, "No clockwell bridge for the return chain")


func _organ_stop() -> void:
	season("organ_stop", 2)
	former_widths.merge({
		"organ_loft": 26650, "market_echo": 25750, "bass_court": 22950,
		"stop_box": 21750, "air_strut": 23350, "high_court": 25550,
		"diapason": 24350
	})
	var organ_loft := reach("organ_loft", "风匣台", Vector2(0,2), -1, [
		bend(Land.DRUMLIN, TORCH), bend(Land.TROUGH, CARVE), bend(Land.WEIR, GUST), bend(Land.FAN, SWITCHBACK)])
	var market_echo := reach("market_echo", "余音栈", Vector2(-1,2), 4, [
		bend(Land.SLIP, DRUM, true), bend(Land.MEADOW, TRAVERSE), bend(Land.RUNOUT, CREST),
		bend(Land.DELTA, SHEPHERD), bend(Land.HUMP, FIELD_CLIMB), bend(Land.BELL, RUSH)])
	var bass_court := reach("bass_court", "低簧堂", Vector2(-2,2), 9, [
		bend(Land.TWIN, DRUM, true), bend(Land.TUNNEL, TORCH), bend(Land.BANK, BRIDGE), bend(Land.KNEE, DRUM), bend(Land.FAN, GUST)])
	var stop_box := reach("stop_box", "哑管暗箱", Vector2(-2,3), 3, [
		bend(Land.SADDLE, TORCH), bend(Land.WEIR, DIVE), bend(Land.SLIP, GLIDE, true), bend(Land.SHELF, TUNING), bend(Land.PIPE_ORGAN, TORCH)],true)
	var prayer_reed := reach("prayer_reed", "祈声道", Vector2(-2,1), 0, [
		bend(Land.NARROW, FIELD_BENCH), bend(Land.SHELF, TORCH), bend(Land.NEEDLE, HEADWIND), bend(Land.BANK, OVERLOOK),
		bend(Land.DRUMLIN, FIR), bend(Land.TUNNEL, DRUM), bend(Land.WEIR, WINCH)])
	var bent_pipe := reach("bent_pipe", "折管阶", Vector2(-1,1), 5, [
		bend(Land.TWIN, DIVE), bend(Land.BELL, TORCH), bend(Land.KNEE, TRAVERSE), bend(Land.HEADWALL, FIELD_CLIMB, true),
		bend(Land.RUNOUT, TORCH), bend(Land.DELTA, SWITCHBACK), bend(Land.SERRATE, FIELD_BENCH)])
	var air_strut := reach("air_strut", "沉气孔", Vector2(-1,0), 10, [
		bend(Land.MORAINE, CREST), bend(Land.FAN, FLUE), bend(Land.TWIN, CARVE, true)])
	var high_court := reach("high_court", "银簧堂", Vector2(0,0), 8, [
		bend(Land.SPRING, GLIDE), bend(Land.WEIR, DIVE), bend(Land.MEADOW, FIELD_BENCH),
		bend(Land.DELTA, DRUM), bend(Land.NEEDLE, HEADWIND, true), bend(Land.SHELF, COVE)])
	var diapason := reach("diapason", "合音廊", Vector2(0,1), 2, [
		bend(Land.WAVE, POSTS, true), bend(Land.SWITCH, FIR), bend(Land.NARROW, DRUM), bend(Land.BANK, TORCH), bend(Land.WEIR, WINCH)])
	link(routes.chime_shore, organ_loft, 3, LEFT)
	link(organ_loft, market_echo, RIGHT, LEFT)
	link(market_echo, bass_court, RIGHT, LEFT)
	link(bass_court, stop_box, 2, LEFT)
	link(bass_court, prayer_reed, 4, LEFT)
	link(prayer_reed, bent_pipe, 6, LEFT)
	link(bent_pipe, air_strut, RIGHT, LEFT)
	link(air_strut, high_court, RIGHT, LEFT)
	link(high_court, diapason, RIGHT, LEFT)
	link(diapason, organ_loft, 4, 2, "", "", "loft_open")
	link(air_strut, market_echo, 1, 3, "", "", "air_spindle")
	link(diapason, bent_pipe, 1, 5, "", "", "reed_bow")
	carillon(bass_court,0,"bronze_one",0)
	carillon(bass_court,3,"bronze_two",1)
	channel(bass_court,4,"bronze_two")
	relay(stop_box,3,"reed_stopper",Objects.PIPE,"抽出",{"take":true})
	carillon(prayer_reed,5,"bronze_three",2)
	power(prayer_reed,6,"bronze_three")
	channel(air_strut,1,"bronze_two")
	carillon(high_court,3,"bronze_four",3)
	relay(high_court,5,"whistle_free",Objects.ORGAN,"装回",{"needs":"reed_stopper","opens":"pipe_relief","hint":"风道里传来一声空响。"})
	# Trying the wind chest from above unseats a relief valve. The low end
	# is before the four steps; the stopper still has to be climbed for.
	var vent := "whistle_free" if GameManager.has_story_flag("whistle_free") else "pipe_relief"
	var sill := _return_lip(high_court, "whistle_free")
	relief(high_court, sill, stop_box, base(stop_box, 3, 0.108), vent, "折返")
	carillon(diapason,2,"organ_air",4)
	power(diapason,4,"organ_air")
	channel(organ_loft,2,"organ_air")
	reward(organ_loft,3,Objects.ORGAN,"送风","空出来的一个音","井下试音时，钟班总在最后一个音落下前停顿半拍。\n他们说，得留出空当，好让背着药箱走在队尾的那个人，也能从深井里答上一声。",["bronze_one","bronze_two","bronze_three","bronze_four","whistle_free","organ_air"],"有根铜管没响。")
	run_to_fork(organ_loft, "organ_stop", routes.empty_cage, base(routes.empty_cage, 0, 0.10))

func _ore_shift() -> void:
	season("ore_shift", 3)
	former_widths.merge({
		"sorting_gate": 24550, "spare_axle": 24650, "heel_brake": 26250,
		"cup_ring": 25650, "blue_log": 22850, "sling_room": 23950,
		"bone_scale": 25050, "last_cart": 23750
	})
	var sorting_gate := reach("sorting_gate", "换签厅", Vector2(5,3), -1, [
		bend(Land.SPRING, GLIDE, true), bend(Land.WEIR, FORK), bend(Land.TUNNEL, STAMP)])
	var spare_axle := reach("spare_axle", "斜井尾", Vector2(6,3), 4, [
		bend(Land.BELL, TORCH), bend(Land.TWIN, DIVE), bend(Land.WEIR, TRESTLE),
		bend(Land.FAN, TORCH), bend(Land.MEADOW, SHEPHERD), bend(Land.KNEE, HEADWIND)])
	var heel_brake := reach("heel_brake", "旧磅道", Vector2(7,3), 7, [
		bend(Land.DELTA, FIELD_CLIMB), bend(Land.WAVE, RUSH, true), bend(Land.SHELF, OVERLOOK),
		bend(Land.DRUMLIN, HEADWIND), bend(Land.FAN, CARVE), bend(Land.WEIR, WINCH)])
	var cup_ring := reach("cup_ring", "承杯井", Vector2(7,4), 1, [
		bend(Land.TWIN, FIR, true), bend(Land.KNEE, FORK), bend(Land.DRUMLIN, DRUM),
		bend(Land.HEADWALL, CREST), bend(Land.TROUGH, FIELD_CLIMB), bend(Land.DELTA, FLUE)])
	var heart_rail := reach("heart_rail", "矿心轨", Vector2(7,5), 5, [
		bend(Land.RUNOUT, TORCH), bend(Land.MORAINE, GLIDE), bend(Land.NARROW, TRAVERSE), bend(Land.SLIP, DIVE),
		bend(Land.TUNNEL, SWITCHBACK), bend(Land.BANK, FIELD_CLIMB), bend(Land.ICEFALL, CARVE)])
	var blue_log := reach("blue_log", "蓝铜签库", Vector2(6,5), 0, [
		bend(Land.WEIR, DRUM), bend(Land.CREVASSE, TORCH), bend(Land.DELTA, TUNING), bend(Land.BELL, GLIDE)],true)
	var sling_room := reach("sling_room", "吊筐道", Vector2(5,5), 10, [
		bend(Land.BANK, TORCH), bend(Land.NEEDLE, FIR), bend(Land.FAN, TRESTLE),
		bend(Land.DRUMLIN, POSTS), bend(Land.SPRING, FIELD_CLIMB), bend(Land.RUNOUT, WINCH)])
	var bone_scale := reach("bone_scale", "骨衡台", Vector2(5,4), 3, [
		bend(Land.TROUGH, TORCH), bend(Land.HEADWALL, DIVE, true), bend(Land.WEIR, GLIDE), bend(Land.FAN, TORCH), bend(Land.SHELF, WINCH)])
	var last_cart := reach("last_cart", "末班车台", Vector2(6,4), 9, [
		bend(Land.CUTTING, CREST), bend(Land.SPRING, OVERLOOK), bend(Land.BELL, TORCH, true), bend(Land.NARROW, GLIDE), bend(Land.TUNNEL, SWITCHBACK)])
	link(routes.tooth_cut, sorting_gate, 1, LEFT)
	link(sorting_gate, spare_axle, RIGHT, LEFT)
	link(spare_axle, heel_brake, RIGHT, LEFT)
	link(heel_brake, cup_ring, 5, LEFT)
	link(cup_ring, heart_rail, RIGHT, LEFT)
	link(heart_rail, blue_log, RIGHT, LEFT)
	link(blue_log, sling_room, RIGHT, LEFT)
	link(sling_room, bone_scale, 5, LEFT)
	link(bone_scale, last_cart, 4, LEFT)
	link(last_cart, spare_axle, RIGHT, 2, "ore_shift", "装货的车还没来。", "shift_home")
	link(bone_scale, sorting_gate, 2, 1, "", "", "scale_high")
	link(last_cart, cup_ring, 1, 1, "", "", "lap_catch")
	link(last_cart, blue_log, 3, 0, "", "", "kiln_swing")
	dispatch(sorting_gate,2,"cart_chain","ore_shift",Objects.CART,"接车")
	scale_stop(heel_brake,4,"weight_in","cart_chain")
	power(heel_brake,5,"weight_in")
	carillon(cup_ring,2,"cup_motion",0)
	channel(cup_ring,5,"cup_motion")
	relay(heart_rail,4,"foundry_stamp",Objects.GEAR,"取冲头",{"take":true})
	relay(blue_log,2,"ore_tally",Objects.LETTERS,"打号",{"needs":"foundry_stamp","hint":"印台落不下去。"})
	power(sling_room,5,"ore_tally")
	scale_stop(bone_scale,3,"weight_out","cart_chain")
	power(bone_scale,4,"weight_out")
	reward(last_cart,4,Objects.CART,"卸车","空车多重","重车与空车的两张磅单叠在一起，算来算去，总多出一个瘦小孩子的分量。\n大封雪那年偷偷钻进空矿车躲风，原来师父和奥尔玛谁也没点破。",["weight_in","weight_out","ore_tally"],"两张磅单对不上。")

func _bronze_eclipse() -> void:
	season("bronze_eclipse", 1)
	former_widths.merge({
		"casting_sun": 27050, "west_heat": 22450, "iris_slit": 21050,
		"vesper_dam": 25950, "flame_basin": 24250, "sun_tapper": 25250,
		"eclipse_room": 24250
	})
	var casting_sun := reach("casting_sun", "日铸井", Vector2(2,0), -1, [
		bend(Land.ICEFALL, TORCH), bend(Land.FAN, CARVE), bend(Land.WEIR, WINCH)])
	var west_heat := reach("west_heat", "西炉肩", Vector2(1,0), 3, [
		bend(Land.KNEE, GLIDE, true), bend(Land.SPRING, TRAVERSE), bend(Land.TUNNEL, DRUM), bend(Land.HEADWALL, RUSH)])
	var ore_petal := reach("ore_petal", "冻莲锻台", Vector2(1,-1), 7, [
		bend(Land.BANK, TORCH), bend(Land.MEADOW, FIELD_BENCH), bend(Land.WAVE, CREST, true), bend(Land.TROUGH, TORCH),
		bend(Land.RUNOUT, DROP), bend(Land.DRUMLIN, TRESTLE), bend(Land.LOTUS_CUP, FIELD_CLIMB)])
	var iris_slit := reach("iris_slit", "铜瞳暗格", Vector2(1,-2), 2, [
		bend(Land.WEIR, TORCH), bend(Land.TWIN, POSTS), bend(Land.BANK, SWITCHBACK), bend(Land.BELL, DRUM), bend(Land.FAN, TORCH, true)],true)
	var vesper_dam := reach("vesper_dam", "暮水池", Vector2(2,-2), 3, [
		bend(Land.KNEE, TORCH, true), bend(Land.BANK, FIR), bend(Land.WEIR, FLUE),
		bend(Land.TROUGH, GLIDE), bend(Land.BELL, TRESTLE), bend(Land.SHELF, DRUM)])
	var bell_water := reach("bell_water", "水钟架", Vector2(3,-2), 0, [
		bend(Land.MEADOW, DRUM), bend(Land.NARROW, TORCH), bend(Land.DRUMLIN, FIELD_CLIMB, true), bend(Land.FAN, OVERLOOK),
		bend(Land.WAVE, FIELD_BENCH), bend(Land.SPRING, TORCH), bend(Land.RUNOUT, WINCH)])
	var flame_basin := reach("flame_basin", "融金槽", Vector2(4,-2), 5, [
		bend(Land.SERRATE, TORCH), bend(Land.FAN, CARVE), bend(Land.TROUGH, BRIDGE), bend(Land.WAVE, SHEPHERD, true), bend(Land.BELL, TORCH)])
	# Jump from either pennant to the inspection walk. Its two foundry spans
	# share a pier clear of the climb bell on the wet line below.
	_deck(flame_basin, PackedVector2Array([
		Vector2(4600, 976), Vector2(4800, 941), Vector2(5020, 913), Vector2(5350, 909),
		Vector2(5710, 918), Vector2(5910, 945), Vector2(6100, 977)
	]))
	var sun_tapper := reach("sun_tapper", "守锣台", Vector2(4,-1), 9, [
		bend(Land.DELTA, DRUM), bend(Land.SPRING, HEADWIND), bend(Land.ICEFALL, GLIDE, true), bend(Land.TUNNEL, TUNING), bend(Land.HAMMER_FALL, FIELD_CLIMB)])
	var eclipse_room := reach("eclipse_room", "黑日工坊", Vector2(3,-1), 8, [
		bend(Land.HEADWALL, DIVE, true), bend(Land.BANK, TORCH), bend(Land.WEIR, WINCH), bend(Land.SHELF, DRUM), bend(Land.SLIP, GLIDE)])
	var melt_nave := reach("melt_nave", "火轮中轴", Vector2(2,-1), 6, [
		bend(Land.FAN, TORCH), bend(Land.DRUMLIN, POSTS), bend(Land.TROUGH, TRAVERSE), bend(Land.DELTA, FIELD_BENCH),
		bend(Land.SHELF, FIELD_CLIMB), bend(Land.TUNNEL, STAMP), bend(Land.WEIR, GUST)])
	link(routes.upstroke, casting_sun, 2, LEFT)
	link(casting_sun, west_heat, RIGHT, LEFT)
	link(west_heat, ore_petal, RIGHT, LEFT)
	link(ore_petal, iris_slit, RIGHT, LEFT)
	link(iris_slit, vesper_dam, RIGHT, LEFT)
	link(vesper_dam, bell_water, RIGHT, LEFT)
	link(bell_water, flame_basin, 6, LEFT)
	link(flame_basin, sun_tapper, RIGHT, LEFT)
	link(sun_tapper, eclipse_room, RIGHT, LEFT)
	link(eclipse_room, melt_nave, RIGHT, LEFT)
	link(melt_nave, casting_sun, 6, 2, "bronze_eclipse", "铜轴凉透了。", "sun_lock")
	link(melt_nave, ore_petal, 1, 5, "", "", "sun_walk")
	link(vesper_dam, melt_nave, 2, 0, "", "", "sun_float")
	link(eclipse_room, bell_water, 4, 3, "", "", "high_mould")
	relay(ore_petal,4,"sun_brace",Objects.SUN,"起模",{"take":true})
	relay(iris_slit,2,"sun_seed",Objects.LENS,"拾铜瞳",{"take":true})
	channel(vesper_dam,2,"sun_seed")
	carillon(bell_water,0,"water_echo",2)
	stop(bell_water,0,"patrol","rain_watch","",{"actor":"ListeningBell","at":0.49})
	power(bell_water,6,"water_echo")
	relay(flame_basin,2,"molten_gold",Objects.FIRE,"熔金",{"needs":"sun_brace","hint":"模子还空着。"})
	carillon(sun_tapper,0,"sun_rings",3)
	relay(sun_tapper,3,"sun_knocker",Objects.GONG,"落锤",{"requires":["molten_gold","sun_rings"],"hint":"铜锣还没热。"})
	power(eclipse_room,2,"sun_knocker")
	relay(eclipse_room,2,"iris_set",Objects.SUN,"嵌瞳",{"needs":"sun_seed","hint":"铜镜里没有光。"})
	reward(melt_nave,5,Objects.GONG,"起转","井底的太阳","钟匠们用碎铜镜与回流水，在暗井中央映出了一轮不落的太阳。\n井下换班的人不必等上井，只要抬起头，就能看见山脚村里的日出。",["iris_set","sun_knocker","water_echo"],"水面上的倒影还在晃。")
	channel(melt_nave,6,"bronze_eclipse")
	power(casting_sun,2,"bronze_eclipse")
