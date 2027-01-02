extends "res://scripts/patrol/ExpeditionBook.gd"

const Fittings := preload("res://scripts/systems/TrailHardware.gd").Part
const Arch := preload("res://scripts/patrol/Timber.gd").Arch


func _init() -> void:
	chapter = 1
	parent_map = "TestMap"
	title = "雪松邮路"
	first = "fir_line"
	interchange = "timber_cut"
	last = "white_mail"
	home_link = "east_post"
	completed = "forest_post_passed"
	summit_flag = "post_sled_away"
	artwork.assign([
		"fir_hospice.webp",
		"postal_sunrise.webp",
		"snow_mountain_parallax_dawn.png",
		"charcoal_hearths.webp",
		"sawmill_valley.webp",
		"cedar_mill.webp",
		"sled_district.webp",
		"timber_lampworks.webp",
		"postal_vaults.webp",
		"rescue_depot.webp",
		"mountain_wells.webp",
		"back_mountain_galleries.webp",
		"postal_divide.webp",
		"return_highlands.webp",
		"white_post_lake.png"
	])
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
			bend(Land.POST_BANK, DRUM),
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
		5,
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
		5,
		[
			bend(Land.SAW_TOOTH, GLIDE, true),
			bend(Land.BEND, FIR),
			bend(Land.SHELF, POSTS),
			bend(Land.NARROW, SPUR),
			bend(Land.TROUGH, OVERLOOK),
			bend(Land.DRUMLIN, RUSH, true),
			bend(Land.RUNOUT, GLIDE)
		],
		MAIN
	)
	var sled_shop := trail(
		"sled_shop",
		"滑木匠铺",
		Vector2(2, 1),
		6,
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
		6,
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
			bend(Land.RUNOUT, RUSH),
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
		14,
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
	# Returning from the shop also sets the berth for older repaired-sled saves.
	post_yard.ground = _station_sill(post_yard.ground, post_yard.sections[1].mid)
	# The gear goes into the winch on the moraine, before the lift.
	# A rider checking the map here must still be in reach on return.
	post_incline.ground = _station_sill(post_incline.ground, post_incline.sections[1].mid + STOP_SHIFT)
	# Hook and crest measured along each bend. Leave the approach to
	# the stalled mail, the loft fight and the departure buffers quiet.
	fir_line.sections[0].rise = Vector2(1850, 2820)
	fir_line.sections[3].rise = Vector2(2100, 3240)
	fir_line.sections[4].rise = Vector2(2490, 3140)
	_fir_crossings(fir_line)
	post_yard.sections[2].rise = Vector2(1970, 2820)
	post_yard.sections[4].rise = Vector2(2000, 3420)
	timber_cut.sections[0].rise = Vector2(1060, 2220)
	timber_cut.sections[2].rise = Vector2(1370, 2250)
	timber_cut.sections[6].rise = Vector2(1880, 3330)
	turn_basin.sections[0].rise = Vector2(810, 2150)
	turn_basin.sections[4].rise = Vector2(2840, 4090)
	sled_shop.sections[0].rise = Vector2(2070, 3220)
	sled_shop.sections[2].rise = Vector2(1830, 2810)
	post_incline.sections[0].rise = Vector2(1000, 2050)
	post_incline.sections[2].rise = Vector2(2080, 3240)
	post_incline.sections[5].rise = Vector2(2780, 4030)
	forage.sections[1].rise = Vector2(2170, 3340)
	forage.sections[2].rise = Vector2(2800, 4030)
	wind_fir.sections[1].rise = Vector2(1950, 3440)
	wind_fir.sections[3].rise = Vector2(46, 1240)
	wind_fir.sections[5].rise = Vector2(1230, 2040)
	white_mail.sections[0].rise = Vector2(190, 1510)
	white_mail.sections[2].rise = Vector2(2360, 3230)
	white_mail.sections[4].rise = Vector2(750, 2160)
	# These three handoffs use the actual lift, bridge and thermal. The
	# rack is on the upper snow, never in the sightline of a gate.
	var lift: Dictionary = post_incline.sections[2]
	var wind: Dictionary = wind_fir.sections[4]
	var bridge: PackedVector2Array = forage.sections[2].bridge
	# A skier can continue here after taking the bag. Give the trestle a
	# level plinth on the same polyline used by the deck and the map.
	var rack := Land.foot(bridge, bridge[0].x + 275)
	bridge.insert(1, rack + Vector2.RIGHT * 72)
	bridge.insert(1, rack + Vector2.LEFT * 72)
	_pouch(post_incline, lift.lower, lift.upper.x + 258)
	_pouch(forage, Land.foot(forage.ground, bridge[0].x), rack.x)
	_pouch(wind_fir, wind.lower, wind.upper.x + 202)
	white_mail.outgoing = Land.foot(white_mail.ground, white_mail.width - 894.0)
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
			bend(Land.BOWL, COAST),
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
		7,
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
			bend(Land.RUNOUT, COAST),
			bend(Land.FAN, SPUR),
			bend(Land.SWITCH, GLIDE)
		],
		SIDE
	)
	var resin_stacks := trail(
		"resin_stacks",
		"冻木堆场",
		Vector2(4, 1),
		5,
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
		7,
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

	marked_pass(fir_line, post_yard, Arch.HORN)
	# The mill now opens at the rowan crest. The climb bell and the
	# mail-coach berth remain on the west spur, in their saved positions.
	connect_landings(post_yard, position(post_yard, 3), timber_cut, Land.foot(timber_cut.ground, 2925), "", "",
			{"landmark": Arch.MILL, "buffer_until": "post_sled_away"})
	marked_pass(timber_cut, turn_basin, Arch.LARCH)
	preload("res://scripts/patrol/FoldedPass.gd").bend(self, turn_basin, sled_shop, 1, Arch.SHOP)
	connect_route(
		sled_shop,
		LEFT,
		post_yard,
		1,
		"post_sled_runner",
		"post_chute_open",
		{"part": Parts.SHOE, "hint": "橇底悬着。", "landmark": Arch.POST}
	)
	connect_route(
		post_yard, RIGHT, post_incline, LEFT, "post_sled_away", "",
		{"part": Parts.SHOE, "hint": "车辙断了。", "landmark": Arch.PULLEY, "travelling_standard": true}
	)
	marked_pass(post_incline, forage, Arch.HERB)
	marked_pass(forage, wind_fir, Arch.WIND)
	marked_pass(wind_fir, white_mail, Arch.CLOCK)
	connect_route(timber_cut, 4, pine_cellar, RIGHT)
	stop(
		post_yard,
		3,
		"sled",
		"post_sled_away",
		"空橇也留了座",
		{
			"at": 0.40,
			"camp": true,
			"needs": "post_sled_runner",
			"part": Parts.SHOE,
			"hint": "橇底空着两排钉眼。",
			"verb": "装回",
			"seat": Vector2(0, -20),
			"height": 125
		}
	)
	stop(sled_shop, 4, "guard", "post_courier_relief", "", {"actor": "BellCourier", "at": 0.675})
	stop(sled_shop, 4, "relic", "post_sled_runner", "", {"camp": true})
	stop(
		forage,
		2,
		"record",
		"undelivered_mail",
		"被退回的药签",
		{"prop": Fittings.PACK, "story": Letters.TEXT.undelivered_mail}
	)
	stop(post_incline, 3, "medicine", "post_incline_remedy")
	stop(pine_cellar, 0, "record", "ash_sleeping", "炭纸上的星号", {"story": Letters.TEXT.ash_sleeping})

	connect_route(turn_basin, 3, saw_cradle, LEFT)
	connect_route(saw_cradle, RIGHT, lantern_crane, LEFT)
	connect_route(lantern_crane, RIGHT, kerf, LEFT)
	connect_route(kerf, RIGHT, saw_bridge, LEFT)
	connect_route(saw_bridge, RIGHT, resin_stacks, LEFT)
	connect_route(resin_stacks, RIGHT, saw_cradle, 1, "", "mill_log_drop")
	connect_route(resin_stacks, 3, lantern_room, LEFT)
	connect_route(
		post_incline, 2, saw_apron, LEFT, "post_winch_live", "", {"part": Parts.GEAR, "hint": "绞盘空转。"}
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
	stop(saw_cradle, 2, "record", "wood_index", "瀑布后的空筐", {"story": Letters.TEXT.wood_index})
	stop(saw_bridge, 4, "relic", "post_winch_gear")
	stop(
		lantern_room,
		4,
		"record",
		"coal_names",
		"灯下的旧名册",
		{"story": Letters.TEXT.coal_names, "prop": Fittings.PENDANT}
	)
	_rail_letter()

	_cedar_wax()

	_night_baton()

	patrol(routes.saw_bridge, 2, 0.5, "SnowmanSoldier")
	patrol(routes.resin_stacks, 1, 0.6, "SnowmanSoldier")
	patrol(routes.siding, 0, 0.5, "SnowmanSoldier")
	patrol(routes.lamp_oil, 2, 0.5, "ConeRoller")
	patrol(routes.bore_round, 2, 0.77, "ConeRoller")
	patrol(routes.stamp_sort, 0, 0.6, "ConeRoller")
	patrol(routes.spout_run, 2, 0.4, "ConeRoller")
	patrol(routes.turn_apron, 2, 0.4, "SnowmanSoldier")
	patrol(routes.lantern_tarn, 6, 0.4, "ConeRoller")
	shelter(routes.siding, 2, 0.5)
	sentinel(routes.steam_house, 0, 0.55, "BellCourier", "kiln_bell_quiet")
	watched_purse(routes.sun_tree, 4, 0.5, 10, "ConeRoller", -340)
	watched_purse(routes.mail_pit, 0, 0.56, 12, "ConeRoller", -340)
	watched_purse(routes.blue_pith, 4, 0.5, 13, "SnowmanSoldier", -340)
	watched_purse(routes.lantern_crane, 2, 0.6, 10, "SnowmanSoldier", -540)
	watched_purse(routes.bell_cap, 1, 0.5, 13, "SnowmanSoldier", -340)
	watched_purse(routes.saw_bridge, 3, 0.32, 10, "ConeRoller", 320)
	watched_purse(routes.bore_round, 0, 0.77, 11, "SnowmanSoldier", -340)
	watched_purse(routes.long_wick, 0, 0.5, 12, "ConeRoller", 340)
	strongbox(routes.lantern_room, 0, 0.6, 0, "大小大", "守灯人的信",
		"大钟送我出门，小钟喊我回头。大钟又响，我才走。")
	staff_paths(["SnowmanSoldier", "ConeRoller"])
	_branches_above_the_post()

	run_home("lantern_pitch", "灯火滑槽", Vector2(0.54, 1.56), "cedar_wax", "long_wick", "timber_cut", 6,
		[bend(Land.SLIP, RUSH), bend(Land.MEADOW, DRUM)])
	fit_side_bells()


func _branches_above_the_post() -> void:
	# The bag is the ticket. The empty platform in the culvert cannot send
	# a player upstream, and the unmarked hatch still works in either direction.
	var pit: Dictionary = routes.mail_pit
	pit.siding = Land.shelf(pit, Spans.POST, PackedVector2Array([
		Vector2(9465, 703), Vector2(9710, 684), Vector2(10350, 684),
		Vector2(10710, 753), Vector2(11180, 860)]))
	var platform := Land.foot(pit.siding, 9730)
	var culvert: Dictionary = routes.bore_round
	var car := _connection(pit, platform, culvert, Land.foot(culvert.ground, 1335), "take_canvas")
	car.tram = true
	car.hint = "邮袋还没上车。"
	pit.exits[-1].kind = "shortcut"
	pit.exits[-1].concealed_valve = true
	pit.vistas = PackedVector2Array([platform])

	# Take the empty basket uphill, then choose the timber yard or the
	# descending rail back into the original saw run. No automatic pickup.
	var pine: Dictionary = routes.lantern_crane
	var yard: Dictionary = routes.resin_stacks
	var top := Vector2(14880, 554)
	pine.lifts.append([Land.foot(pine.ground, 14020), top])
	pine.crane_run = Land.shelf(pine, Spans.TIMBER, PackedVector2Array([
		top + Vector2.RIGHT * 99, Vector2(15570, 549), Vector2(15950, 624),
		Vector2(16650, 893), Vector2(17010, 858)]))
	var landing := Land.foot(pine.crane_run, 15570)
	pine.vistas = PackedVector2Array([top, landing, Land.foot(pine.crane_run, 15950)])
	connect_landings(pine, landing, yard, Land.foot(yard.ground, 11125), "", "pine_cable_back")
	for room in [pine, yard]:
		room.ports[-1].facade = Arch.POST
		room.exits[-1].kind = "shortcut"


func _fir_crossings(edge: Dictionary) -> void:
	# A missed jump drops onto the log run. Neither line changes the
	# position of the old siding mouth or a returning skier's save.
	var launch := PackedVector2Array([
		base(edge, 1, 0.08) + Vector2.UP * 54, Vector2(4600, 720),
		Vector2(5060, 635), Vector2(5510, 608)
	])
	var depot := PackedVector2Array([
		Vector2(5700, 652), Vector2(5980, 640), Vector2(6470, 640),
		Vector2(6900, 722), base(edge, 2, 0.16) + Vector2.UP * 52
	])
	_deck(edge, launch, Spans.TIMBER)
	_deck(edge, depot, Spans.TIMBER)
	stop(edge, 1, "medicine", "fir_runner_kit", "", {"place": Land.foot(depot, 6190)})
	stop(edge, 1, "patrol", "fir_log_watch", "", {"actor": "ConeRoller", "at": 0.81})

	# The last hollow has a fast uninterrupted line over the patrol.
	var high := PackedVector2Array([
		base(edge, 5, 0.07) + Vector2.UP * 57, Vector2(17700, 651),
		Vector2(18180, 574), Vector2(18600, 580), Vector2(19180, 694),
		Vector2(19660, 827), base(edge, 5, 0.93) + Vector2.UP * 55
	])
	_deck(edge, high, Spans.TRESTLE)
	edge.sections[5].high_run = high
	stop(edge, 5, "patrol", "fir_basin_watch", "", {"actor": "SnowmanSoldier", "at": 0.64})


func _pouch(edge: Dictionary, takeoff: Vector2, x: float) -> void:
	for rail in edge.decks:
		var snow: PackedVector2Array = rail.surface
		if x >= snow[0].x and x <= snow[-1].x:
			edge.pouch = Land.foot(snow, x)
			edge.standard = Land.foot(edge.ground, takeoff.x - 154.0)
			edge.loft = takeoff.lerp(edge.pouch, 0.77)
			return
	assert(false, "Mail must have an upper shelf: " + edge.id)


func _shape(edge: Dictionary, i: int) -> void:
	if edge.id != "sled_shop" or edge.sections[i].act != SPUR:
		super._shape(edge, i)
		return
	# Keep the two jumps over the courier's snow lane, but make room for
	# the workbench, its runner and a safe landing on the same boards.
	var lower := base(edge, i, 0.41) + Vector2.UP * 93.0
	var upper := Vector2(edge.sections[i].mid, lower.y - 93.0)
	var bench := Land.span(upper + Vector2(-148, -3), upper + Vector2(392, 3))
	_deck(edge, Land.span(lower - Vector2(133, 3), lower + Vector2(133, 3)), Spans.TIMBER)
	_deck(edge, bench, Spans.TIMBER)
	edge.sections[i].steps = [lower, upper]
	edge.loft = Land.foot(bench, upper.x)
	edge.sections[i].landing = edge.loft


func _rail_letter() -> void:
	season("rail_letter", 0)
	former_widths = {
		"siding": 23250, "red_intake": 25150, "mail_pit": 23050,
		"bore_round": 26450, "lamp_oil": 22550, "steam_house": 25750,
		"stamp_sort": 24050, "rope_floor": 22950, "red_platform": 26150
	}
	# One recognisable job and silhouette per stop. Keep the station order:
	# old saves, pins and the book index address these rooms independently.
	var siding := reach("siding", "铜铃岔口", Vector2(-1,3), -1, [
		bend(Land.BELL, DRUM), bend(Land.NARROW, SPUR), bend(Land.MEADOW, GLIDE)])
	var red_intake := reach("red_intake", "岩松分拣线", Vector2(-2,3), 9, [
		bend(Land.HUMP, SHEPHERD, true), bend(Land.SLIP, SPUR)])
	var mail_pit := reach("mail_pit", "无名取件间", Vector2(-2,4), 8, [
		bend(Land.SHELF, FIELD_CLIMB), bend(Land.TWIN, BRIDGE, true), bend(Land.DELTA, SPUR)], true)
	var bore_round := reach("bore_round", "雪道涵洞", Vector2(-3,3), 10, [
		bend(Land.SHELF, COAST), bend(Land.NARROW, BRIDGE), bend(Land.WEIR, FIR)])
	var lamp_oil := reach("lamp_oil", "灯油坡", Vector2(-3,2), 5, [
		bend(Land.SWITCH, TORCH), bend(Land.MEADOW, WINCH), bend(Land.BELL, TRAVERSE)])
	var steam_house := reach("steam_house", "司炉小屋", Vector2(-3,1), 3, [
		bend(Land.TROUGH, COAST), bend(Land.TWIN, STAMP, true), bend(Land.RUNOUT, FIELD_HOLLOW)])
	var stamp_sort := reach("stamp_sort", "退信浮桥", Vector2(-2,1), 1, [
		bend(Land.DRUMLIN, FIR, true), bend(Land.ICEFALL, TRAVERSE, true)])
	var rope_floor := reach("rope_floor", "铁索层", Vector2(-2,2), 6, [
		bend(Land.MORAINE, CREST), bend(Land.BANK, SHEPHERD), bend(Land.SHELF, WINCH)])
	var red_platform := reach("red_platform", "回信月台", Vector2(-1,2), 8, [
		bend(Land.BOWL, DRUM, true), bend(Land.MEADOW, SPUR)])
	link(routes.fir_line, siding, 3, LEFT)
	link(siding, red_intake, RIGHT, LEFT)
	link(red_intake, mail_pit, 1, LEFT)
	link(red_intake, bore_round, RIGHT, LEFT, "take_canvas", "袋架上只剩条皮带。")
	link(bore_round, lamp_oil, RIGHT, LEFT)
	link(lamp_oil, steam_house, RIGHT, LEFT, "lamp_fed", "炉火熄了。")
	link(steam_house, stamp_sort, RIGHT, LEFT, "cancelled_mail", "邮戳还没落下。")
	link(stamp_sort, rope_floor, RIGHT, LEFT)
	link(rope_floor, red_platform, RIGHT, LEFT)
	# The stamped receipt also lifts the shutter at the siding. Riding the
	# post car instead of walking out should not strand the return latch.
	connect_route(red_platform, RIGHT, siding, 1, "rail_letter", "rail_letter", {"hint": "邮车还停在台边。"})
	for room in [red_platform, siding]:
		room.ports[-1].return_line = "rail_letter"
	dispatch(mail_pit,2,"take_canvas","rail_letter",Objects.BAG,"背起")
	relay(lamp_oil,1,"lamp_fed",Objects.LAMP,"添灯油")
	relay(steam_house,1,"cancelled_mail",Objects.BOX,"盖戳",{"needs":"take_canvas","hint":"皮带印还在。"})
	relay(rope_floor,2,"brass_cord",Objects.BANNER,"拉索")
	reward(red_platform,1,Objects.BOX,"交信","最后一趟邮车","整袋积信里最旧的那一封，收件人栏只写着我的小名。\n拆开才看明白——大封雪过后，我头一回学会刹车。那天，师父给整条邮路的每个值班房都寄了信。",["brass_cord","cancelled_mail"],"候车铃没响。")
	run_to_fork(red_platform, "rail_letter", routes.post_yard, position(routes.post_yard, 0), Passage.MAIL_CAR)
	# Someone who slips under the mail hatch ends up at the empty bag
	# rack. Turn back and the uphill rail leads straight onto the landing.
	_return_bank(red_intake, 1180.0)
	_return_bank(red_platform, 335.0)


func _return_bank(room: Dictionary, reach_x: float) -> void:
	var platform: Dictionary = room.decks[-1]
	var edge: Vector2 = platform.surface[-1]
	var merge := Land.foot(room.ground, edge.x + reach_x)
	platform.surface.append_array(Land.span(edge, merge).slice(1))

func _cedar_wax() -> void:
	season("cedar_wax", 4)
	former_widths.merge({
		"sap_kiln": 25150, "amber_west": 23150, "blue_pith": 21250,
		"spout_run": 27150, "steamer": 24650, "pink_pitch": 24850,
		"sun_tree": 28650, "turn_apron": 25650, "long_wick": 26250
	})
	var sap_kiln := reach("sap_kiln", "炭窑后墙", Vector2(0,1), 3, [
		bend(Land.MEADOW, TORCH), bend(Land.RUNOUT, SPUR), bend(Land.SHELF, OVERLOOK, true)])
	var amber_west := reach("amber_west", "背阴松坡", Vector2(-1,1), -1, [
		bend(Land.FAN, FIELD_HOLLOW, true), bend(Land.SWITCH, FIR), bend(Land.HEADWALL, DIVE),
		bend(Land.SHELF, BRIDGE), bend(Land.TWIN, FIELD_CLIMB), bend(Land.SLIP, SPUR)])
	var blue_pith := reach("blue_pith", "树心空井", Vector2(-1,0), 5, [
		bend(Land.KNEE, GLIDE), bend(Land.SPRING, TORCH, true), bend(Land.MORAINE, TRESTLE), bend(Land.BOWL, GUST), bend(Land.FAN, CARVE, true)],true)
	var spout_run := reach("spout_run", "树梢流道", Vector2(0,0), 12, [
		bend(Land.SERRATE, TORCH, true), bend(Land.DELTA, SWITCHBACK), bend(Land.TROUGH, HEADWIND), bend(Land.RESIN_DITCH, CREST),
		bend(Land.RUNOUT, DRUM, true), bend(Land.NARROW, FORK), bend(Land.SWITCH, GLIDE)])
	var steamer := reach("steamer", "移桶台", Vector2(1,0), 4, [
		bend(Land.BOWL, OVERLOOK), bend(Land.MEADOW, WINCH), bend(Land.TWIN, CARVE, true), bend(Land.BANK, TRAVERSE)])
	var pink_pitch := reach("pink_pitch", "晨脂林", Vector2(1,-1), 0, [
		bend(Land.HEADWALL, FIR), bend(Land.FAN, FIELD_CLIMB), bend(Land.SPRING, FORK, true), bend(Land.WAVE, DIVE), bend(Land.SHELF, FIELD_HOLLOW)])
	var sun_tree := reach("sun_tree", "向阳树脊", Vector2(2,-1), 2, [
		bend(Land.ICEFALL, BRIDGE), bend(Land.SWITCH, FIR),
		bend(Land.NARROW, TRAVERSE), bend(Land.SLIP, STAMP, true), bend(Land.FAN, CARVE)])
	var turn_apron := reach("turn_apron", "锅炉护墙", Vector2(2,0), 11, [
		bend(Land.BELL, SWITCHBACK), bend(Land.HEADWALL, TORCH), bend(Land.TROUGH, RUSH, true)])
	var long_wick := reach("long_wick", "蜡线吊桥", Vector2(1,1), 6, [
		bend(Land.WEIR, CARVE, true), bend(Land.DELTA, TRAVERSE), bend(Land.SPRING, DRUM), bend(Land.WAVE, SPUR)])
	link(routes.pine_cellar, sap_kiln, LEFT, LEFT)
	link(sap_kiln, amber_west, RIGHT, LEFT)
	link(sap_kiln,spout_run,2,0)
	link(amber_west, blue_pith, RIGHT, LEFT)
	link(blue_pith, spout_run, RIGHT, LEFT)
	link(spout_run, steamer, RIGHT, LEFT)
	link(steamer, pink_pitch, 1, LEFT)
	link(pink_pitch, sun_tree, RIGHT, LEFT)
	link(sun_tree, turn_apron, RIGHT, LEFT)
	link(turn_apron, long_wick, RIGHT, LEFT)
	link(long_wick, sap_kiln, RIGHT, 1, "cedar_wax", "桶上有三色蜡印。", "spirit_seal")
	link(steamer, turn_apron, RIGHT, 0, "sun_tree_tap", "桶架空了一格。", "turned_resin")
	relay(amber_west,5,"north_resin",Objects.SAP,"舀松脂",{"take":true})
	relay(blue_pith,3,"heart_oil",Objects.SAP,"接树油",{"take":true})
	relay(steamer,0,"tank_switch",Objects.SLUICE,"开阀")
	power(steamer,1,"tank_switch")
	relay(sun_tree,3,"sun_tree_tap",Objects.SAP,"刮树蜡",{"take":true})
	relay(long_wick,2,"winter_wax",Objects.LAMP,"点炉",{"requires":["heart_oil","north_resin","sun_tree_tap"],"hint":"锅里的蜡还结着块。"})
	reward(long_wick,3,Objects.SAP,"收蜡","一枚暖手的蜡","小时候她教我把雪板翻过来，拿松脂蜡在板底画小小的圆。\n今天刮开积了一冬的旧蜡，最贴木纹的那一层，还留着我当年歪歪扭扭的圆圈。",["winter_wax"],"炉膛还是凉的。")

func _night_baton() -> void:
	season("night_baton", 0)
	former_widths.merge({
		"night_green": 24450, "thin_span": 24550, "reed_house": 25950,
		"bell_cap": 20550, "short_rise": 26950, "racer_gate": 24650
	})
	var night_green := reach("night_green", "起铃坪", Vector2(5,4), 6, [
		bend(Land.SHELF, CARVE), bend(Land.SPRING, DRUM), bend(Land.TWIN, BRIDGE, true),
		bend(Land.BELL, RUSH), bend(Land.MORAINE, FIR, true), bend(Land.SWITCH, FIELD_CLIMB)])
	var lantern_mile := reach("lantern_mile", "长灯岭", Vector2(6,4), -1, [
		bend(Land.BELL, CARVE), bend(Land.CREVASSE, TRAVERSE), bend(Land.DRUMLIN, CREST, true), bend(Land.SWITCH, POSTS),
		bend(Land.BANK, FIELD_CLIMB), bend(Land.WEIR, OVERLOOK), bend(Land.MEADOW, TORCH, true)])
	var thin_span := reach("thin_span", "狭湾门", Vector2(7,4), 12, [
		bend(Land.SWITCH, HEADWIND), bend(Land.WEIR, TRAVERSE, true), bend(Land.DELTA, RUSH), bend(Land.SLIP, BRIDGE)])
	var reed_house := reach("reed_house", "旧试速台", Vector2(7,3), 1, [
		bend(Land.FAN, DRUM), bend(Land.SPRING, FIR), bend(Land.KNEE, COAST, true),
		bend(Land.SHELF, SPUR), bend(Land.FAN, FIELD_CLIMB), bend(Land.BOWL, FORK, true)])
	var frost_hand := reach("frost_hand", "凝霜弯", Vector2(7,2), 2, [
		bend(Land.MEADOW, CARVE), bend(Land.WEIR, HEADWIND, true), bend(Land.HUMP, BRIDGE, true), bend(Land.SWITCH, FIR),
		bend(Land.DELTA, FIELD_HOLLOW), bend(Land.BELL, RUSH), bend(Land.FAN, TRAVERSE)])
	var bell_cap := reach("bell_cap", "织铃工坊", Vector2(6,2), 7, [
		bend(Land.BELL_MOUTH, GLIDE), bend(Land.FAN, TORCH, true), bend(Land.MORAINE, POSTS), bend(Land.NARROW, SPUR)],true)
	var lantern_tarn := reach("lantern_tarn", "望月湖肩", Vector2(6,3), 13, [
		bend(Land.BANK, RUSH), bend(Land.TROUGH, BRIDGE, true), bend(Land.SHELF, DIVE), bend(Land.SPRING, FIELD_CLIMB, true),
		bend(Land.FAN, CARVE), bend(Land.BEND, TRESTLE), bend(Land.TUNNEL, GLIDE)])
	var short_rise := reach("short_rise", "薄暮折线", Vector2(5,2), 0, [
		bend(Land.FAN, CREST), bend(Land.DELTA, DRUM, true), bend(Land.DRUMLIN, CARVE),
		bend(Land.SWITCH, OVERLOOK), bend(Land.MEADOW, FIR), bend(Land.TROUGH, GLIDE)])
	var racer_gate := reach("racer_gate", "听铃屋", Vector2(4,2), 8, [
		bend(Land.RELAY_DROP, GLIDE), bend(Land.MEADOW, DRUM), bend(Land.SWITCH, SPUR)])
	link(routes.white_mail, night_green, 3, LEFT)
	link(night_green, lantern_mile, RIGHT, LEFT)
	link(lantern_mile, thin_span, RIGHT, LEFT, "", "")
	link(thin_span, reed_house, RIGHT, LEFT)
	link(reed_house, frost_hand, RIGHT, LEFT)
	link(frost_hand, bell_cap, RIGHT, LEFT)
	link(bell_cap, lantern_tarn, RIGHT, LEFT)
	link(lantern_tarn, short_rise, RIGHT, LEFT)
	link(short_rise, racer_gate, RIGHT, LEFT)
	link(racer_gate, routes.white_mail, RIGHT, 1, "night_baton", "铃声还没传到。", "night_shuttle")
	link(lantern_mile, lantern_tarn, 5, 1, "", "")
	signal_run(night_green,0,"race_start",242)
	signal_run(lantern_mile,3,"race_coast",265)
	signal_run(thin_span,2,"race_wide",284)
	signal_run(reed_house,0,"race_bells",0)
	relay(reed_house,3,"night_relay",Objects.BANNER,"接旗",{"requires":["race_start","race_coast","race_wide","race_bells"],"hint":"铃声断了。"})
	signal_run(frost_hand,5,"race_turn",318)
	relay(bell_cap,3,"bell_twine",Objects.LOOM,"编带")
	signal_run(lantern_tarn,4,"race_water",304)
	signal_run(short_rise,1,"race_end",0)
	reward(racer_gate,2,Objects.BANNER,"系铃","山路上的星星","旧邮路的规矩是跑头名的人去熄沿途的灯。\n后来所有人都记得前半句，唯独师父在屋梁上刻了后半句：灯要亮到最后一个人进门。",["night_relay","race_turn","bell_twine","race_water","race_end"],"灯火断了几处。")
