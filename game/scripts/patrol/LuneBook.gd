extends "res://scripts/patrol/ExpeditionBook.gd"

const Fittings := preload("res://scripts/systems/TrailHardware.gd").Part
enum Arch { ORBIT, ROSE, CRESCENT, BELFRY }
const TWILIGHT := 4


func _init() -> void:
	chapter = 5
	parent_map = "SnowyPeak"
	title = "弦月台"
	first = "eastern_halo"
	interchange = "pale_caldera"
	last = "wane_dock"
	home_link = "snow_king_arena"
	completed = "moon_traverse_passed"
	summit_flag = "moon_descender"
	artwork.assign(["lunar_observatory.webp", "moon_parallax.webp", "crown_daybreak.webp",
			"blue_ladder.webp", "alpenglow.webp"])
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
	_moon_rim(ring_seat)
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
		TWILIGHT,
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
		TWILIGHT,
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
		TWILIGHT,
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
		TWILIGHT,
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
		TWILIGHT,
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
		TWILIGHT,
		[
			bend(Land.WEIR, CREST, true),
			bend(Land.SPRING, TORCH),
			bend(Land.FAN, STAMP),
			bend(Land.KNEE, POSTS),
			bend(Land.SLIP, DRUM)
		],
		HIDDEN
	)
	# The sun clears the rim only in the meridian gallery. Looking back
	# across the bowl reveals the same viaduct and dome in reverse order.
	last_orbit.sunward = true
	shadow_cup.sunward = true
	shadow_box.sunward = true
	for lane in [shadow_cup, brass_ridge, shadow_box, moon_eye]:
		lane.look_back = true
	marked_pass(eastern_halo, ring_seat, Arch.ORBIT)
	marked_pass(ring_seat, blue_ladder, Arch.ROSE)
	marked_pass(blue_ladder, meridian, Arch.CRESCENT)
	marked_pass(meridian, pale_caldera, Arch.BELFRY)
	marked_pass(pale_caldera, last_orbit, Arch.ORBIT)
	connect_route(
		last_orbit, RIGHT, dawn_scope, LEFT, "moon_vernier", "",
		{"part": Parts.SEXTANT, "hint": "刻度旁只剩一道凹痕。", "landmark": Arch.ROSE}
	)
	marked_pass(dawn_scope, shadow_cup, Arch.CRESCENT)
	marked_pass(shadow_cup, brass_ridge, Arch.BELFRY)
	marked_pass(brass_ridge, east_eye, Arch.ORBIT)
	connect_route(
		east_eye,
		RIGHT,
		ring_seat,
		2,
		"focus_halo",
		"halo_inside",
		{"part": Parts.SEXTANT, "hint": "月影还没重合。", "landmark": Arch.CRESCENT}
	)
	connect_route(
		ring_seat, 4, axle_ledge, LEFT, "lunar_drive", "",
		{"part": Parts.SEXTANT, "hint": "月台的刻度停在了东面。", "landmark": Arch.BELFRY}
	)
	marked_pass(axle_ledge, crossbeam, Arch.ROSE)
	marked_pass(crossbeam, wane_dock, Arch.CRESCENT)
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
			"hint": "槽边刻着两弯月。",
			"verb": "合轨"
		}
	)
	stop(
		meridian,
		2,
		"record",
		"two_poles",
		"刻错的星图",
		{"story": "这座石壁上刻的北极，从来不指天顶。\n它稳稳朝向山脚，朝向那扇亮着灯的小窗。\n踩过失准月台那几步时，风把鞋底的拍子一路往山下送了。", "prop": Fittings.HOME_DIAL}
	)
	stop(last_orbit, 4, "guard", "orbit_watcher", "", {"actor": "AstralPriestess", "at": 0.325})
	stop(last_orbit, 4, "relic", "moon_vernier")
	stop(dawn_scope, 1, "medicine", "halo_tin", "", {"at": 0.26})
	stop(moon_eye, 2, "plate", "plate_lune", "月背", {"story": "右下角露出一双扶着相机的手。\n这回雪地够亮，连师父被风吹歪的影子都照进来了。"})
	run_to_fork(moon_eye, "plate_lune", dawn_scope, base(dawn_scope, 3, 0.58), Passage.SKYLIGHT)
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
			"hint": "滑槽是空的。",
			"verb": "对焦"
		}
	)
	stop(
		crossbeam,
		4,
		"record",
		"star_station",
		"一封没寄的请假条",
		{"story": "今夜换班，想早些回家一趟。\n当年抱下山的那个最小的孩子，今天学会用双板刹车了。", "prop": Fittings.MAIL}
	)
	stop(
		wane_dock,
		4,
		"dial",
		"moon_descender",
		"桥影接上了村灯",
		{"prop": Fittings.MOON_PLATE, "needs": "lunar_drive", "hint": "极轴还没转。", "verb": "落桥"}
	)
	_summit_relays(blue_ladder, brass_ridge)
	_waxing_dial()

	_old_summit()

	_earthshine()

	patrol(routes.sidereal_stair, 1, 0.4, "MirrorSkater")
	patrol(routes.two_meridians, 6, 0.4, "GaleFalcon")
	patrol(routes.tilt_yard, 5, 0.5, "MirrorSkater")
	patrol(routes.moss_gate, 2, 0.5, "MirrorSkater")
	patrol(routes.blue_rise, 6, 0.5, "GaleFalcon")
	patrol(routes.split_bark, 3, 0.6, "MirrorSkater")
	patrol(routes.copper_arc, 0, 0.5, "GaleFalcon")
	patrol(routes.white_bow, 5, 0.5, "MirrorSkater")
	patrol(routes.crossing_ears, 4, 0.5, "GaleFalcon")
	shelter(routes.old_mark, 2, 0.5)
	sentinel(routes.evening_glass, 1, 0.5, "AstralPriestess", "dusk_glass_clear")
	staff_paths(["MirrorSkater", "GaleFalcon"])
	# Keep the original patrol flags and the retreat before the dusk duel.
	shelter(routes.morning_glass, 0, 0.38)
	watched_purse(routes.split_bark, 0, 0.5, 18, "GaleFalcon", -380)
	watched_purse(routes.mercury_bowl, 6, 0.4, 18, "MirrorSkater", 480)
	watched_purse(routes.long_gaze, 3, 0.5, 20, "MirrorSkater", -340)
	watched_purse(routes.lens_cell, 4, 0.5, 20, "MirrorSkater", -340)
	watched_purse(routes.crossing_ears, 0, 0.6, 19, "MirrorSkater", -340)
	watched_purse(routes.sidereal_stair, 0, 0.6, 17, "GaleFalcon", -380)
	watched_purse(routes.silver_claw, 1, 0.6, 18, "MirrorSkater", 340)
	watched_purse(routes.white_bow, 6, 0.4, 19, "GaleFalcon", -380)
	strongbox(routes.broken_eye, 5, 0.4, 24, "大小大小大", "最后的值夜信",
		"大钟先响，小钟接上。这样两遍，末了再一声大钟。")
	strongbox(routes.shadow_box, 1, 0.72, 45, "小大小小大", "背月的脚印",
		"小钟领路，大钟跟上。再走两声小钟，一声大钟。")
	strongbox(routes.moon_eye, 0, 0.8, 90, "大大小小大大", "镜背的夹信",
		"来去都是两声大钟。站在镜子跟前，我听见两声小钟。")
	strongbox(routes.return_glow, 1, 0.24, 52, "小大大小大小", "寄往山下",
		"小钟起头，大钟两声。余下三声，小、大、小，是家里的回信。")

	run_home("flag_fall", "旧旗雪脊", Vector2(5.29, 4.84), "old_summit", "old_mark", "pale_caldera", 6,
		[bend(Land.MORAINE, CREST), bend(Land.WAVE, POSTS)])
	fit_side_bells()

# Each machine reads two earlier outings. Neither is a key to the next room.
func _summit_relays(ladder: Dictionary, ridge: Dictionary) -> void:
	var sail := "summit_post_wind"
	var hour := "summit_ore_clock"
	var rise: Dictionary = ladder.sections[1]
	var inlet := base(ladder, 1, 0.68)
	var high := inlet + Vector2.UP * 335
	var lip := high + Vector2(38, 30)
	var span: PackedVector2Array = ladder.sections[2].bridge
	var crest := PackedVector2Array([lip])
	Land.append_grade(crest, PackedVector2Array([
		lip, lip + Vector2(266, 12), lip + Vector2(631, 57), span[0]
	]))
	_deck(ladder, crest)
	rise.tailwind = sail
	rise.lower = inlet
	rise.upper = high
	rise.landing = Land.foot(crest, lip.x + 225)
	ladder.drafts.append([inlet, high, sail])
	relay(ladder, 1, sail, Objects.SAIL, "合帆",
		{"at":0.59, "requires":["night_baton", "twin_vanes"]})
	ladder.answer = {"key":sail, "sills":[inlet.x - 108, inlet.x + 104]}
	var tin := stop(ladder, 2, "medicine", "summit_post_tin")
	tin.place = span[4]

	# Keep the old snow below the inclined haul and land above the next saddle.
	var dock_x: float = ridge.sections[1].mid + 302.0
	ridge.ground = _station_sill(ridge.ground, dock_x)
	var dock := Land.foot(ridge.ground, dock_x)
	var arch: PackedVector2Array = ridge.sections[3].bridge
	var berth := Vector2(arch[0].x - 654, minf(dock.y, arch[0].y) - 203)
	ridge.lifts.append([dock, berth, hour])
	var shoulder := berth + Vector2(90, 0)
	var ramp := PackedVector2Array([shoulder])
	Land.append_grade(ramp, PackedVector2Array([
		shoulder, shoulder + Vector2(178, 4), shoulder + Vector2(408, 85), arch[0]
	]))
	_deck(ridge, ramp)
	relay(ridge, 1, hour, Objects.HOUR, "调钟",
		{"requires":["tidal_clock", "ore_shift"]})
	ridge.answer = {"key":hour, "sills":[dock.x - 128, dock.x + 123]}
	stop(ridge, 3, "medicine", "summit_ore_tin")


# The dial and the last flue share a second snow line. Each opening is over
# a traversable trough rather than a pit; there is no new key or checkpoint.
func _moon_rim(room: Dictionary) -> void:
	var rim: Array[PackedVector2Array] = []
	var start := _deck_at(room, room.sections[1].landing)
	var finish := _deck_at(room, room.sections[4].upper + Vector2(-248, 238))
	# Leave the shaft clear on the right. Catch early takeoffs on the left
	# and set the last launch far enough back for upgraded runners.
	var shelf: PackedVector2Array = finish.surface
	shelf.insert(0, shelf[0] + Vector2(-153, 21))
	finish.surface = shelf
	rim.append(start.surface)
	var runs := [
		[Vector2(6970, 720), Vector2(7120, 720), Vector2(7540, 805),
			Vector2(7910, 812), Vector2(8160, 801), Vector2(8310, 797)],
		[Vector2(8610, 776), Vector2(8890, 789), Vector2(9490, 815),
			Vector2(10175, 794), Vector2(10820, 796), Vector2(11375, 765)],
		[Vector2(11718, 737), Vector2(12160, 696), Vector2(12620, 651),
			Vector2(13070, 670), Vector2(13490, 747), Vector2(13960, 759), Vector2(14280, 742)],
		[Vector2(14655, 728), Vector2(14810, 727), Vector2(15110, 683),
			Vector2(15380, 675), Vector2(15560, 666)]
	]
	for points in runs:
		var arc := PackedVector2Array([points[0]])
		Land.append_grade(arc, PackedVector2Array(points))
		rim.append(arc)
		_deck(room, arc)
	rim.append(finish.surface)
	room.rim = rim


func _deck_at(room: Dictionary, at: Vector2) -> Dictionary:
	for deck in room.decks:
		var snow: PackedVector2Array = deck.surface
		if at.x >= snow[0].x and at.x <= snow[-1].x and absf(Land.foot(snow, at.x).y - at.y) < 8:
			return deck
	assert(false, "Missing landing at " + str(at))
	return {}


func _waxing_dial() -> void:
	season("waxing_dial", 0)
	var star_lobby := reach("star_lobby", "恒星台", Vector2(-1,4), -1, [
		bend(Land.HEADWALL, POSTS),bend(Land.DRUMLIN, FIR),bend(Land.FAN, BRIDGE),bend(Land.KNEE, HEADWIND,true),bend(Land.TWIN, DRUM),bend(Land.WEIR, WINCH),bend(Land.ICEFALL, GLIDE)])
	var mercury_bowl := reach("mercury_bowl", "水星盏", Vector2(-2,4), 1, [
		bend(Land.TROUGH, HEADWIND),bend(Land.BELL, CREST),bend(Land.SPRING, RUSH),bend(Land.NEEDLE, TRAVERSE,true),bend(Land.TUNNEL, TORCH),bend(Land.SHELF, SWITCHBACK),bend(Land.FAN, POSTS)])
	var broken_eye := reach("broken_eye", "裂镜穴", Vector2(-3,4), 3, [
		bend(Land.TWIN, SHEPHERD),bend(Land.FAN, DIVE),bend(Land.WEIR, POSTS),bend(Land.SWITCH, TRAVERSE),bend(Land.BANK, TUNING),bend(Land.SLIP, GLIDE,true)],true)
	var sidereal_stair := reach("sidereal_stair", "恒时梯", Vector2(-3,3), -1, [
		bend(Land.SLIP, GLIDE),bend(Land.TROUGH, TORCH),bend(Land.FAN, FLUE),bend(Land.NARROW, CREST),bend(Land.DRUMLIN, HEADWIND),bend(Land.BELL, POSTS),bend(Land.DELTA, OVERLOOK)])
	var morning_glass := reach("morning_glass", "早星楼", Vector2(-3,2), -1, [
		bend(Land.WAVE, GLIDE),bend(Land.RUNOUT, TRAVERSE),bend(Land.NEEDLE, HEADWIND),bend(Land.SPRING, CREST),bend(Land.BANK, TORCH),bend(Land.DELTA, DROP),bend(Land.WEIR, GUST)])
	var two_meridians := reach("two_meridians", "子午双道", Vector2(-2,2), 1, [
		bend(Land.BELL, DRUM),bend(Land.MORAINE, CARVE,true),bend(Land.WEIR, FORK),bend(Land.HEADWALL, GLIDE),bend(Land.TWIN, DIVE),bend(Land.NARROW, HEADWIND),bend(Land.TUNNEL, TORCH)])
	var evening_glass := reach("evening_glass", "昏星楼", Vector2(-1,2), -1, [
		bend(Land.BANK, CARVE),bend(Land.FAN, GLIDE),bend(Land.WEIR, WINCH,true),bend(Land.SLIP, TORCH),bend(Land.MEADOW, POSTS),bend(Land.TUNNEL, TUNING),bend(Land.KNEE, GLIDE)])
	var tilt_yard := reach("tilt_yard", "准直庭", Vector2(-1,3), 3, [
		bend(Land.SHELF, DIVE),bend(Land.WEIR, SHEPHERD),bend(Land.TWIN, RUSH),bend(Land.MORAINE, TRAVERSE),bend(Land.ICEFALL, DRUM,true),bend(Land.FAN, TORCH),bend(Land.MEADOW, BRIDGE)])
	var pale_scale := reach("pale_scale", "银弧刻度", Vector2(-2,3), -1, [
		bend(Land.SPRING, GLIDE,true),bend(Land.KNEE, CREST),bend(Land.BANK, OVERLOOK),bend(Land.DELTA, POSTS),bend(Land.WEIR, FLUE),bend(Land.SLIP, HEADWIND),bend(Land.RUNOUT, STAMP)])
	link(routes.eastern_halo, star_lobby, 1, LEFT)
	link(star_lobby, mercury_bowl, RIGHT, LEFT)
	link(mercury_bowl, broken_eye, RIGHT, LEFT)
	link(broken_eye, sidereal_stair, RIGHT, LEFT)
	link(sidereal_stair, morning_glass, RIGHT, LEFT)
	link(morning_glass, two_meridians, 6, LEFT)
	link(two_meridians, evening_glass, RIGHT, LEFT)
	link(evening_glass, tilt_yard, RIGHT, LEFT)
	link(tilt_yard, pale_scale, RIGHT, LEFT)
	link(pale_scale, mercury_bowl, 4, 5, "waxing_dial", "月针正抵着镜框。", "scale_out")
	link(tilt_yard, star_lobby, 6, 5, "", "", "tilt_home")
	link(pale_scale, sidereal_stair, 2, 2, "", "", "long_sighting")
	link(evening_glass, star_lobby, 2, 2, "", "", "star_return")
	relay(star_lobby,4,"gather_brass",Objects.SPYGLASS,"取镜",{"take":true})
	var lens := relay(broken_eye,4,"night_lens",Objects.LENS,"起镜",{"take":true})
	channel(sidereal_stair,2,"night_lens")
	relay(morning_glass,5,"dawn_light",Objects.SCOPE,"观东天",{"needs":"gather_brass","hint":"镜架上空着。","glass":Objects.SUN})
	channel(morning_glass,6,"dawn_light")
	power(evening_glass,2,"dawn_light")
	var dusk := relay(evening_glass,5,"dusk_light",Objects.SCOPE,"观西天",{"needs":"night_lens","hint":"镜里有道裂纹。","glass":Objects.LENS,"turn":true})
	recall(evening_glass, dusk, broken_eye, lens, "折返")
	power(star_lobby,5,"dusk_light")
	signal_run(tilt_yard,2,"starlight",405)
	channel(pale_scale,4,"starlight")
	reward(pale_scale,6,Objects.MOON,"合影","两次星升","东楼测到的那颗星，和西楼守到的那一颗，原是同一颗。\n「你在山脚推窗看见的，和我在山顶守夜看见的，也是。」",["dawn_light","dusk_light","starlight"],"镜面蒙着雪。")
	run_to_fork(pale_scale, "waxing_dial", routes.eastern_halo, base(routes.eastern_halo, 1, 0.65))

func _old_summit() -> void:
	season("old_summit", 2)
	var moss_gate := reach("moss_gate", "旧界栅", Vector2(5,4), -1, [
		bend(Land.BELL, CREST,true),bend(Land.DRUMLIN, GLIDE),bend(Land.WEIR, HEADWIND),bend(Land.MEADOW, DRUM),bend(Land.NARROW, RUSH),bend(Land.DELTA, FORK),bend(Land.SPRING, TORCH)])
	var flag_base := reach("flag_base", "低旗阵", Vector2(6,4), -1, [
		bend(Land.TWIN, POSTS),bend(Land.HUMP, CREST),bend(Land.SHELF, CARVE),bend(Land.FAN, TRAVERSE),bend(Land.WAVE, TORCH),bend(Land.SPRING, GLIDE,true),bend(Land.RUNOUT, DRUM)])
	var red_angle := reach("red_angle", "折旗陉", Vector2(7,4), TWILIGHT, [
		bend(Land.KNEE, FIR),bend(Land.BANK, OVERLOOK),bend(Land.ICEFALL, GLIDE),bend(Land.WEIR, FLUE),bend(Land.SHELF, DIVE),bend(Land.NEEDLE, RUSH),bend(Land.TWIN, CARVE)])
	var fire_slope := reach("fire_slope", "折返火线", Vector2(7,3), -1, [
		bend(Land.MORAINE, CREST),bend(Land.DRUMLIN, HEADWIND),bend(Land.SWITCH, POSTS,true),bend(Land.TWIN, TORCH),bend(Land.FAN, STAMP),bend(Land.BELL, GLIDE),bend(Land.WEIR, WINCH)])
	var long_gaze := reach("long_gaze", "干花台", Vector2(7,2), TWILIGHT, [
		bend(Land.SLIP, HEADWIND,true),bend(Land.BELL, OVERLOOK),bend(Land.TUNNEL, DRUM),bend(Land.WEIR, TORCH),bend(Land.SHELF, TUNING),bend(Land.CREVASSE, GLIDE,true)],true)
	var blue_rise := reach("blue_rise", "蓝旗阵", Vector2(6,2), -1, [
		bend(Land.BEND, CREST),bend(Land.TWIN, POSTS),bend(Land.SPRING, CREST),bend(Land.BOWL, TRAVERSE,true),bend(Land.BANK, HEADWIND),bend(Land.NEEDLE, TORCH),bend(Land.FAN, RUSH)])
	var split_bark := reach("split_bark", "风倒栈", Vector2(5,2), 2, [
		bend(Land.HEADWALL, RUSH),bend(Land.NARROW, SHEPHERD),bend(Land.BANK, TRAVERSE),bend(Land.SLIP, DIVE),bend(Land.KNEE, TORCH),bend(Land.MEADOW, CARVE),bend(Land.WEIR, FLUE)])
	var last_banner := reach("last_banner", "上弦旗", Vector2(5,3), -1, [
		bend(Land.BANK, FIR,true),bend(Land.ICEFALL, POSTS),bend(Land.WAVE, HEADWIND),bend(Land.FAN, TRAVERSE),bend(Land.NARROW, TORCH),bend(Land.TWIN, DRUM),bend(Land.SWITCH, GLIDE,true)])
	var old_mark := reach("old_mark", "无名峰", Vector2(6,3), -1, [
		bend(Land.TROUGH, CREST),bend(Land.SPRING, OVERLOOK),bend(Land.FAN, RUSH),bend(Land.WEIR, TORCH),bend(Land.DELTA, DROP),bend(Land.DRUMLIN, POSTS),bend(Land.BELL, GLIDE)])
	red_angle.sunward = true
	long_gaze.sunward = true
	long_gaze.look_back = true
	link(routes.pale_caldera, moss_gate, 3, LEFT)
	link(moss_gate, flag_base, RIGHT, LEFT)
	link(flag_base, red_angle, RIGHT, LEFT)
	link(red_angle, fire_slope, RIGHT, LEFT)
	link(fire_slope, long_gaze, 6, LEFT)
	link(long_gaze, blue_rise, RIGHT, LEFT)
	link(blue_rise, split_bark, RIGHT, LEFT)
	link(split_bark, last_banner, 6, LEFT)
	link(last_banner, old_mark, RIGHT, LEFT)
	link(old_mark, flag_base, RIGHT, 5, "old_summit", "山脊上还缺一条绳。", "double_fold")
	link(old_mark, fire_slope, 1, 4, "", "", "high_flag")
	link(last_banner, moss_gate, 4, 5, "", "", "near_flag")
	link(old_mark, red_angle, 3, 3, "", "", "grey_step")
	leap(flag_base,3,"rise_one")
	channel(red_angle,3,"rise_one")
	signal_run(fire_slope,2,"cross_slope",338)
	power(fire_slope,6,"cross_slope")
	relay(long_gaze,4,"petal",Objects.LETTERS,"取拓片",{"take":true,"story":"冰冷的石缝里压着半朵干透的雪绒花。\n大封雪过后，师父替我缝在袖口遮补丁的那朵花，和它一模一样。"})
	long_gaze.stops.back().label = "石缝里的花"
	leap(blue_rise,3,"rise_two")
	channel(split_bark,6,"rise_two")
	leap(last_banner,3,"rise_three")
	reward(old_mark,4,Objects.PENNANT,"举旗","没有名字的峰","师父留在雪脊上的旧旗，密密麻麻排着一串我不认得的名字。\n顺着山势回头一望才明白——那全是山脚村里挨家挨户的门牌。",["rise_one","rise_two","rise_three"],"两面旗错开了。")

func _earthshine() -> void:
	season("earthshine", 3)
	var return_glow := reach("return_glow", "地照夹室", Vector2(1,1), -1, [
		bend(Land.SWITCH, GLIDE,true),bend(Land.SHELF, SHEPHERD),bend(Land.FAN, OVERLOOK),bend(Land.TWIN, CREST),bend(Land.BANK, TORCH),bend(Land.WEIR, FLUE),bend(Land.DRUMLIN, RUSH)],true)
	var copper_arc := reach("copper_arc", "黄道弧", Vector2(1,0), 0, [
		bend(Land.WEIR, TORCH),bend(Land.FAN, FIR),bend(Land.SLIP, CARVE,true),bend(Land.NEEDLE, TRAVERSE),bend(Land.DELTA, SWITCHBACK),bend(Land.BELL, GLIDE),bend(Land.TWIN, HEADWIND)])
	var silver_claw := reach("silver_claw", "银爪岬", Vector2(1,-1), 1, [
		bend(Land.SPRING, RUSH),bend(Land.SHELF, TORCH),bend(Land.HEADWALL, GLIDE),bend(Land.RUNOUT, FIR),bend(Land.TWIN, CARVE,true),bend(Land.MORAINE, OVERLOOK),bend(Land.DRUMLIN, DIVE)])
	var rim_light := reach("rim_light", "北弦", Vector2(2,-1), -1, [
		bend(Land.KNEE, HEADWIND),bend(Land.BANK, POSTS),bend(Land.WAVE, TORCH,true),bend(Land.FAN, TRAVERSE),bend(Land.SLIP, SHEPHERD),bend(Land.CREVASSE, DRUM),bend(Land.WEIR, WINCH)])
	var lens_cell := reach("lens_cell", "寒光匣", Vector2(3,-1), 3, [
		bend(Land.DRUMLIN, CREST,true),bend(Land.TROUGH, TRESTLE),bend(Land.FAN, HEADWIND),bend(Land.TUNNEL, TUNING),bend(Land.BELL, TORCH),bend(Land.SPRING, GLIDE)],true)
	var white_bow := reach("white_bow", "白虹窗", Vector2(4,-1), -1, [
		bend(Land.HEADWALL, SHEPHERD),bend(Land.WAVE, FIR),bend(Land.NEEDLE, GLIDE,true),bend(Land.MEADOW, DRUM),bend(Land.DELTA, FORK),bend(Land.WEIR, TORCH),bend(Land.ICEFALL, RUSH)])
	var snow_glass := reach("snow_glass", "极光镜架", Vector2(4,0), -1, [
		bend(Land.TROUGH, DIVE),bend(Land.BANK, CARVE),bend(Land.HUMP, OVERLOOK),bend(Land.TWIN, CREST,true),bend(Land.SHELF, HEADWIND),bend(Land.RUNOUT, SWITCHBACK),bend(Land.BELL, TORCH)])
	var crossing_ears := reach("crossing_ears", "双隙", Vector2(3,0), 0, [
		bend(Land.DRUMLIN, GLIDE,true),bend(Land.KNEE, CREST),bend(Land.FAN, TORCH),bend(Land.BOWL, TRAVERSE),bend(Land.WEIR, HEADWIND),bend(Land.SHELF, DRUM),bend(Land.FAN, RUSH)])
	var earthrise := reach("earthrise", "望乡原", Vector2(2,0), -1, [
		bend(Land.SWITCH, DIVE),bend(Land.RUNOUT, TORCH),bend(Land.FAN, OVERLOOK),bend(Land.TWIN, DRUM),bend(Land.MEADOW, HEADWIND),bend(Land.BANK, TUNING),bend(Land.WEIR, FLUE)])
	var drift_quiet := reach("drift_quiet", "白夜回廊", Vector2(2,1), -1, [
		bend(Land.NARROW, GLIDE,true),bend(Land.TWIN, SHEPHERD),bend(Land.WAVE, HEADWIND),bend(Land.ICEFALL, TRESTLE),bend(Land.BANK, FIR),bend(Land.DRUMLIN, DRUM),bend(Land.SHELF, POSTS)])
	link(routes.east_eye, return_glow, 4, LEFT)
	link(return_glow, copper_arc, RIGHT, LEFT)
	link(copper_arc, silver_claw, RIGHT, LEFT)
	link(silver_claw, rim_light, RIGHT, LEFT)
	link(rim_light, lens_cell, 6, LEFT)
	link(lens_cell, white_bow, RIGHT, LEFT)
	link(white_bow, snow_glass, RIGHT, LEFT)
	link(snow_glass, crossing_ears, RIGHT, LEFT)
	link(crossing_ears, earthrise, RIGHT, LEFT)
	link(earthrise, drift_quiet, 6, LEFT)
	link(drift_quiet, return_glow, RIGHT, 5, "", "", "seen_home")
	link(drift_quiet, routes.moon_eye, 3, 3, "earthshine", "雪光没有折回来。", "home_reflection")
	link(lens_cell, crossing_ears, 1, 2, "", "", "prism_swing")
	link(earthrise, copper_arc, 2, 4, "", "", "rim_home")
	relay(return_glow,2,"moon_dust",Objects.SPYGLASS,"取镜",{"take":true})
	stop(silver_claw,2,"patrol","rim_sentry","",{"actor":"GaleFalcon","at":0.385})
	leap(rim_light,3,"night_vault")
	power(rim_light,6,"night_vault")
	relay(lens_cell,3,"polar_film",Objects.PRISM,"取镜",{"take":true})
	relay(white_bow,4,"sky_east",Objects.SCOPE,"对焦",{"glass":Objects.PRISM,"needs":"moon_dust","hint":"镜面太晃眼了。"})
	relay(snow_glass,5,"sky_west",Objects.SCOPE,"合光",{"glass":Objects.SUN,"turn":true,"needs":"polar_film","hint":"只漏进一线光。"})
	leap(crossing_ears,3,"night_arc")
	signal_run(crossing_ears,6,"night_lap",413)
	reward(earthrise,5,Objects.MOON,"留影","白夜里的一盏灯","极光褪得最淡的那一瞬，山脚雪原里亮起了一点微黄的灯火。\n「若你先滑回村，替后面还在路上的人留一盏灯——哪怕只剩一盏。」",["sky_east","sky_west","night_arc","night_lap"],"镜里的月亮还有重影。")
	channel(earthrise,6,"earthshine")
	channel(return_glow,5,"earthshine")
