extends RefCounted

# Survey stations in side elevation. IDs place rooms, never grant a connection.
# Interior maps live far outside the playable camera: fold each one back over its pass.
const STATIONS := {
	"pack_yard":Vector2(65,341), "pack_basin":Vector2(357,429), "pack_col":Vector2(647,336),
	"pack_crown":Vector2(306,119), "pack_shelf":Vector2(293,275),
	"north_col":Vector2(69,307), "north_fan":Vector2(302,403), "north_foot":Vector2(646,316),
	"north_rail":Vector2(327,93), "north_steps":Vector2(415,245),
	"training_yard":Vector2(60,402), "training_ridge":Vector2(180,297), "snow_shed":Vector2(201,416),
	"mountain_pass":Vector2(300,260), "cedar_valley":Vector2(388,340),
	"bell_shelter":Vector2(489,306), "bell_hill":Vector2(554,205), "lift_gorge":Vector2(650,256),
	"mentor_observatory":Vector2(405,172), "glacier_pass":Vector2(740,325),
	"post_cutting":Vector2(907,400), "mail_viaduct":Vector2(785,215), "east_post":Vector2(1090,330),
	"rescue_mail_hall":Vector2(963,220), "rescue_mail_loft":Vector2(1070,119),
	"rescue_mail_back":Vector2(923,91), "rescue_mail_back_ledge":Vector2(800,50),
	"rescue_post_desk":Vector2(174,92), "rescue_post_sort":Vector2(398,66),
	"rescue_post_basin":Vector2(617,99), "rescue_post_haul":Vector2(564,-18),
	"rescue_post_rail":Vector2(379,-30), "rescue_post_clock":Vector2(194,-8),
	"rescue_post_roof":Vector2(276,-139), "rescue_post_balcony":Vector2(642,-111),

	"melt_camp":Vector2(42,350), "three_ice_tongues":Vector2(251,421),
	"weigh_west_flume":Vector2(146,310), "glacier_weighhouse":Vector2(247,266),
	"weigh_east_flume":Vector2(357,316), "weigh_sorting_loft":Vector2(255,184),
	"nightwatch_gallery":Vector2(332,105), "sealed_ice_archive":Vector2(430,46),
	"first_lock_antechamber":Vector2(466,370), "lynx_lock_room":Vector2(477,192),
	"rescue_haul_bed":Vector2(1264,355), "rescue_haul_trestle":Vector2(1370,271),
	"rescue_haul_winch":Vector2(1516,363), "rescue_haul_loft":Vector2(1631,215),
	"rescue_haul_return":Vector2(1434,155), "rescue_haul_vestibule":Vector2(1264,148),
	"star_vault":Vector2(1321,23),
	"rescue_thaw_hall":Vector2(126,199), "rescue_thaw_loft":Vector2(191,114),
	"rescue_thaw_back":Vector2(55,93), "rescue_thaw_back_ledge":Vector2(141,28),
	"cirque_lock_spur":Vector2(615,135), "cirque_mouth":Vector2(595,344),
	"cirque_moraine":Vector2(688,245), "cirque_core":Vector2(680,405),
	"cirque_bivouac":Vector2(792,333), "cirque_arete":Vector2(796,120),
	"cirque_chimney":Vector2(909,260), "cirque_balloon":Vector2(989,64),
	"cirque_cloud":Vector2(1125,15),
	"cirque_ascent":Vector2(1023,218), "cirque_pass":Vector2(1111,326),

	"buried_watchtower":Vector2(60,347), "crosswind_corridor":Vector2(189,261),
	"wind_column_rift":Vector2(307,182), "guard_antechamber":Vector2(413,334),
	"wind_chapel":Vector2(545,34), "second_lock_wind_gate":Vector2(454,98), "lake_inlet":Vector2(560,358),
	"rescue_flag_run":Vector2(1270,32), "rescue_flag_roost":Vector2(575,-80),
	"rescue_sails_vale":Vector2(692,102), "rescue_sails_gallery":Vector2(797,49),
	"rescue_sails_loft":Vector2(710,0),
	"rescue_sail_hall":Vector2(713,307), "rescue_sail_loft":Vector2(781,215),
	"rescue_sail_back":Vector2(647,207), "rescue_sail_back_ledge":Vector2(586,138),
	"gauge_basin":Vector2(845,412), "gauge_station":Vector2(1096,294), "gauge_traverse":Vector2(951,64),
	"east_lee":Vector2(1262,389), "wind_spur":Vector2(1286,222),
	"rescue_vane_pass":Vector2(1101,95), "rescue_vane_works":Vector2(1117,198),
	"rescue_vane_0":Vector2(954,325), "rescue_vane_1":Vector2(911,232), "rescue_vane_2":Vector2(983,158),

	# Place each gallery under its access shaft. Inside the foundry the
	# lifts still rise, and the return decks still run back to the west.
	"blue_lantern_entrance":Vector2(98,6), "black_square_maze":Vector2(682,62),
	"broken_bridge_well":Vector2(1332,146), "white_night_core_antechamber":Vector2(1705,226),
	"giant_lock_room":Vector2(2214,260), "chain_crucible":Vector2(2670,148),
	"rescue_prism_pass":Vector2(285,82), "rescue_prism_works":Vector2(142,287),
	"rescue_prism_2":Vector2(465,131), "rescue_prism_1":Vector2(433,284),
	"rescue_prism_0":Vector2(328,409), "spillway_turn":Vector2(-48,325),
	"inspection_walk":Vector2(579,396), "buried_river":Vector2(537,667),
	"chain_memory_room":Vector2(1698,35), "rescue_echo_hall":Vector2(1336,-104),
	"rescue_echo_loft":Vector2(1630,-184), "rescue_echo_back":Vector2(1298,-279),
	"rescue_echo_back_ledge":Vector2(1044,-290), "drumhouse":Vector2(1591,560),
	"chain_intake":Vector2(1950,505), "die_bed":Vector2(2148,907),
	# The casting rack is above the trough. Keep the cross-gallery
	# return west of the mine bucket, not on its upward bearing.
	"stamp_walk":Vector2(1903,732), "bell_hollow":Vector2(2517,1007),
	"echo_vault":Vector2(2574,553), "rescue_cast_stove":Vector2(-35,1212),
	"rescue_cast_canal":Vector2(282,1226), "rescue_cast_heel":Vector2(482,1060),
	"rescue_cast_tongue":Vector2(294,970), "rescue_cast_drum":Vector2(23,928),
	"rescue_cast_gallery":Vector2(90,774), "rescue_cast_pour":Vector2(448,846),
	"rescue_cast_pit":Vector2(1054,1129), "rescue_cast_glass":Vector2(810,1221),
	"rescue_cast_copper":Vector2(720,1080), "rescue_cast_cauldron":Vector2(765,946),
	"rescue_cast_etch":Vector2(1281,917), "rescue_cast_dome":Vector2(1635,1023),
	"rescue_cast_choir":Vector2(1560,820), "rescue_cast_scrap":Vector2(1432,1294),
	"rescue_cast_wall":Vector2(1781,1314), "rescue_cast_bath":Vector2(1940,1196),

	"rescue_crown_run":Vector2(696,-39), "rescue_crown_roost":Vector2(840,-68),
	"pilgrimage_ridge":Vector2(55,418), "rescue_lune_0":Vector2(91,291),
	"rescue_lune_pass":Vector2(144,48), "rescue_lune_works":Vector2(41,115),
	"rescue_lune_1":Vector2(151,188), "rescue_lune_2":Vector2(263,121),
	"crown_steps":Vector2(304,340), "rescue_crown_hall":Vector2(435,227),
	"rescue_crown_back":Vector2(402,113), "rescue_crown_back_ledge":Vector2(506,47),
	"rescue_crown_loft":Vector2(545,149), "throne_antechamber":Vector2(643,258),
	"crown_sanctum":Vector2(983,-67), "snow_king_arena":Vector2(784,87), "summit_ribbon":Vector2(1026,209),
	"new_snow_descent":Vector2(1083,394)
}

# Bends keep longer bypasses clear of intermediate rooms. Ordered west to east.
const BENDS := {
	# Ledges back to the ridge use the gaps between stations, never a through-room.
	"forage:reed_house":[Vector2(644,510),Vector2(890,569),Vector2(1251,546),Vector2(1331,443),Vector2(1319,382)],
	"lamp_oil:post_yard":[Vector2(-471,252),Vector2(-408,401),Vector2(5,467)],
	"rope_floor:timber_cut":[Vector2(-246,169),Vector2(-135,177),Vector2(-107,284),Vector2(93,307)],
	"sled_shop:saw_bridge":[Vector2(431,92),Vector2(534,59),Vector2(637,25)],
	"spout_run:turn_basin":[Vector2(45,43),Vector2(241,49),Vector2(280,183)],
	"wind_fir:short_rise":[Vector2(742,293),Vector2(824,239)],
	"fog_hat:shingle":[Vector2(-189,420),Vector2(148,414)],
	"loop_pool:clock_cut":[Vector2(557,73),Vector2(595,50),Vector2(1023,63)],
	"moor_line:horsehead":[Vector2(-393,179),Vector2(-32,158)],
	"rime_tail:tube_neck":[Vector2(-64,414),Vector2(-53,522)],
	"silt_mouth:ebb_chime":[Vector2(883,181),Vector2(1155,181)],
	"spring_sill:flood_lamp":[Vector2(289,655),Vector2(430,626),Vector2(589,504),Vector2(599,458)],
	"knot_row:wind_vane_room":[Vector2(534,604),Vector2(755,544),Vector2(796,459),Vector2(725,404)],
	"nunatak:shuttle_hull":[Vector2(-32,400),Vector2(-72,468),Vector2(-64,536)],
	"sail_cloister:lee_breach":[Vector2(-76,159),Vector2(53,184),Vector2(68,292),Vector2(289,294)],
	"singing_roof:feather_gap":[Vector2(257,-13),Vector2(493,-190),Vector2(919,-239),Vector2(1163,-167),Vector2(1160,-55)],
	"spire_knot:weather_tower":[Vector2(-309,342),Vector2(59,280)],
	"wake_arch:search_party":[Vector2(430,126),Vector2(585,8)],
	"bass_court:empty_cage":[Vector2(-226,140),Vector2(8,29)],
	"bent_pipe:east_bearings":[Vector2(-155,279),Vector2(38,301),Vector2(147,184),Vector2(316,146)],
	"drawbar:sun_tapper":[Vector2(582,414),Vector2(664,522)],
	"hearth_bend:cup_ring":[Vector2(617,41),Vector2(1017,66),Vector2(1222,38)],
	"ladle_yard:sling_room":[Vector2(785,255),Vector2(1267,216),Vector2(1385,113),Vector2(1386,-123),Vector2(1278,-221),Vector2(995,-207)],
	"strike_walk:vesper_dam":[Vector2(255,431),Vector2(279,622)],
	"brass_ridge:rim_light":[Vector2(394,213),Vector2(597,152),Vector2(606,110),Vector2(495,14),Vector2(470,-130),Vector2(376,-196)],
	"drift_quiet:dawn_scope":[Vector2(392,-39),Vector2(729,-33),Vector2(792,41),Vector2(773,195)],
	"evening_glass:blue_ladder":[Vector2(-69,247),Vector2(218,303)],
	"last_orbit:fire_slope":[Vector2(877,288),Vector2(1205,291)],
	"meridian:blue_rise":[Vector2(583,598),Vector2(789,653),Vector2(1292,611),Vector2(1382,482),Vector2(1392,237),Vector2(1275,130),Vector2(1166,157)],
	"shadow_cup:snow_glass":[Vector2(601,178),Vector2(759,175),Vector2(839,149),Vector2(863,56),Vector2(843,-28),Vector2(780,-93)],
	"morning_glass:mercury_bowl":[Vector2(-485,293),Vector2(-430,406)],
	"sidereal_stair:ring_seat":[Vector2(-367,537),Vector2(-34,557)],
	"night_green:short_rise":[Vector2(960,424),Vector2(975,369),Vector2(900,298)],
	"blue_pump:reflected_dam":[Vector2(-41,692),Vector2(-63,667),Vector2(-62,569)],
	"east_cloth:weather_cock":[Vector2(-290,-53),Vector2(-187,-68),Vector2(-76,-52)],
	"broken_eye:evening_glass":[Vector2(-603,423),Vector2(-608,244),Vector2(-548,171),Vector2(-362,156),Vector2(-239,174)],
	"east_cloth:wind_mill":[Vector2(-450,-3),Vector2(-515,65),Vector2(-515,177),Vector2(-436,303),Vector2(-193,321)],
	"pale_scale:eastern_halo":[Vector2(-291,397), Vector2(-196,406), Vector2(-65,406)],
	"east_cloth:spire_knot":[Vector2(-419,51),Vector2(-462,64),Vector2(-463,117),Vector2(-448,185)],
	"stop_box:high_court":[Vector2(-420,168),Vector2(-425,496),Vector2(-368,543),Vector2(-58,537)],
	"air_strut:market_echo":[Vector2(-118,410),Vector2(-91,323),Vector2(-117,256)],
	"axle_ledge:ring_seat":[Vector2(69,202),Vector2(60,320),Vector2(112,405)],
	"east_eye:return_glow":[Vector2(122,179),Vector2(109,104),Vector2(136,41)],
	"evening_glass:star_lobby":[Vector2(-127,276),Vector2(-106,349),Vector2(-119,411)],
	"kite_run:paper_wing":[Vector2(631,-63),Vector2(836,-52)],
	"camp_cloth:slack_hall":[Vector2(394,575),Vector2(489,417)],
	"ladle_yard:hollow_rail":[Vector2(784,186),Vector2(811,100),Vector2(806,14)],
	"hollow_rail:last_cart":[Vector2(861,-61),Vector2(957,-56),Vector2(1012,-47)],
	"flag_fall:old_mark":[Vector2(981,530),Vector2(997,425)],
	"post_yard:sled_shop":[Vector2(277,303),Vector2(409,286),Vector2(409,186)],
	"turn_basin:saw_cradle":[Vector2(263,78),Vector2(318,55),Vector2(386,58)],
	"lantern_pitch:long_wick":[Vector2(118,158),Vector2(157,153)],
	"rescue_post_balcony:mail_viaduct":[Vector2(713,-34),Vector2(713,128)],
	"rescue_post_clock:bell_hill":[Vector2(252,105),Vector2(315,174),Vector2(394,240),Vector2(465,244)],
	"rescue_post_basin:post_cutting":[Vector2(681,161),Vector2(717,250),Vector2(829,294)],
	"gauge_basin:rescue_vane_pass":[Vector2(889,420),Vector2(974,398),Vector2(1035,331),Vector2(1021,276),Vector2(1056,177)],
	"buried_watchtower:wind_column_rift":[Vector2(293,335),Vector2(317,310)],
	"lake_inlet:gauge_traverse":[Vector2(667,437),Vector2(759,423),Vector2(841,290),Vector2(843,175),Vector2(874,102)],
	"lake_inlet:rescue_sails_vale":[Vector2(580,301),Vector2(521,129),Vector2(556,87)],
	"cirque_mouth:cirque_pass":[Vector2(577,403),Vector2(595,444),Vector2(667,480)],
	"weigh_west_flume:weigh_east_flume":[Vector2(205,351),Vector2(300,351)],
	"three_ice_tongues:nightwatch_gallery":[Vector2(299,423),Vector2(397,377),Vector2(424,318)],
	"melt_camp:rescue_thaw_hall":[Vector2(49,250)],
	"rescue_thaw_hall:nightwatch_gallery":[Vector2(166,209),Vector2(269,101),Vector2(301,86)],
	"lake_inlet:gauge_basin":[Vector2(569,423),Vector2(600,457),Vector2(708,486)],
	"pilgrimage_ridge:crown_steps":[Vector2(199,401)],
	"crown_steps:throne_antechamber":[Vector2(336,372),Vector2(367,376)],
	"snow_king_arena:new_snow_descent":[Vector2(931,289)],
	"rescue_post_basin:rescue_post_balcony":[Vector2(666,23),Vector2(660,-34)],
	"mentor_observatory:glacier_pass":[Vector2(468,204),Vector2(522,260),Vector2(609,326),Vector2(676,343)],
	"mentor_observatory:lift_gorge":[Vector2(470,120),Vector2(539,134),Vector2(637,170)],
	"cirque_balloon:cirque_pass":[Vector2(1129,242),Vector2(1134,273)],
	"second_lock_wind_gate:rescue_flag_roost":[Vector2(450,18),Vector2(474,-48)],
	"gauge_traverse:gauge_station":[Vector2(1094,28),Vector2(1192,71),Vector2(1199,223)],
	"gauge_basin:gauge_station":[Vector2(871,451),Vector2(931,467),Vector2(998,443)],
	# Separate the upper ridge from the quarry steps in both directions.
	"north_rail:north_foot":[Vector2(445,96),Vector2(576,167)],
	"north_fan:north_steps":[Vector2(299,343),Vector2(335,281)],
	# Fan tight forks apart at the mouth, before the next trails cross.
	"guard_antechamber:second_lock_wind_gate":[Vector2(431,294),Vector2(447,153)],
	"gauge_station:wind_spur":[Vector2(1144,298),Vector2(1245,238)],
	"blue_log:last_cart":[Vector2(1073,-77),Vector2(1072,-47)],
	"hearth_bend:tooth_cut":[Vector2(589,135),Vector2(670,135)],
	"organ_loft:empty_cage":[Vector2(43,222),Vector2(121,160),Vector2(157,150)],
	"bass_court:market_echo":[Vector2(-313,243),Vector2(-279,244)],
	"red_platform:post_yard":[Vector2(-130,251),Vector2(-99,252),Vector2(-6,292),Vector2(84,273)],
	"night_green:white_mail":[Vector2(896,420),Vector2(895,387)],
	"racer_gate:short_rise":[Vector2(825,199),Vector2(856,203)],
	"racer_gate:white_mail":[Vector2(776,272),Vector2(868,314)],
	"fir_line:post_yard":[Vector2(71,348),Vector2(122,348)],
	"timber_cut:turn_basin":[Vector2(280,248),Vector2(313,245)],
	"sled_shop:turn_basin":[Vector2(349,158),Vector2(364,193)],
	"rescue_haul_bed:rescue_haul_winch":[Vector2(1301,376),Vector2(1478,383)],
	"three_ice_tongues:first_lock_antechamber":[Vector2(290,445),Vector2(353,444)],
	"cirque_chimney:cirque_ascent":[Vector2(952,255),Vector2(982,243)],
	"flag_base:red_angle":[Vector2(1175,489),Vector2(1205,486)],
	"flag_base:old_mark":[Vector2(1068,433),Vector2(1068,399)],
	"old_mark:red_angle":[Vector2(1132,417),Vector2(1180,453)],
	"old_mark:fire_slope":[Vector2(1123,366),Vector2(1194,362)],
	"moon_eye:dawn_scope":[Vector2(622,130),Vector2(638,191)],
	"blue_rise:red_angle":[Vector2(1158,328),Vector2(1162,408),Vector2(1219,429)],
	"dawn_scope:shadow_box":[Vector2(720,192),Vector2(719,161)],
	"broken_eye:sidereal_stair":[Vector2(-538,422),Vector2(-538,392)],
	"shingle:sluice_house":[Vector2(363,394),Vector2(361,429)],
	"press_gate:hollow_aqueduct":[Vector2(206,612),Vector2(236,618)],
	"hour_house:high_tide":[Vector2(924,182),Vector2(952,204)],
	"tide_face:ebb_chime":[Vector2(1106,97),Vector2(1142,94)],
	"horsehead:shingle":[Vector2(220,360),Vector2(317,331)],
	"rescue_post_desk:mentor_observatory":[Vector2(310,194),Vector2(342,198)],
	"mail_viaduct:post_cutting":[Vector2(794,248),Vector2(904,308)],
	"post_cutting:east_post":[Vector2(971,389),Vector2(1042,362)],
	"wake_arch:kite_yard":[Vector2(383,152),Vector2(429,160)],
	"paper_wing:sky_stair":[Vector2(891,-44),Vector2(891,-77)],
	"sail_spindle:wind_vane_room":[Vector2(386,286),Vector2(673,300)],
	"lee_quarry:wind_mill":[Vector2(-91,186),Vector2(-25,199)],
	"east_cloth:sail_cloister":[Vector2(-311,7),Vector2(-276,8)],
	# The four cage shafts cross trails behind the rock, away from junctions.
	"blue_lantern_entrance:black_square_maze":[Vector2(277,-74),Vector2(513,-33)],
	"blue_lantern_entrance:rescue_cast_tongue":[Vector2(-267,187),Vector2(-275,791),Vector2(-156,1058),Vector2(132,1050)],
	# The lamp doors cross the long routes without adding a stop.
	"post_yard:white_mail":[Vector2(299,481),Vector2(511,542),Vector2(735,557),Vector2(809,466)],
	"horsehead:wheel_loft":[Vector2(196,282),Vector2(227,258)],
	"horsehead:head_gate":[Vector2(246,277),Vector2(318,266)],
	"horsehead:standpipe":[Vector2(264,316),Vector2(420,290),Vector2(512,275)],
	"flood_lamp:standpipe":[Vector2(562,319),Vector2(570,279)],
	"horsehead:loop_pool":[Vector2(134,241),Vector2(139,178),Vector2(446,176),Vector2(500,154)],
	"weather_tower:wind_clutch":[Vector2(214,288),Vector2(243,264)],
	"weather_tower:sail_spindle":[Vector2(231,319),Vector2(301,265)],
	"singing_roof:weather_tower":[Vector2(117,173),Vector2(116,241),Vector2(147,303)],
	"weather_tower:wind_vane_room":[Vector2(245,410),Vector2(552,409),Vector2(665,418)],
	"rescue_cast_stove:rescue_cast_tongue":[Vector2(112,1147),Vector2(194,1100)],
	"rescue_cast_stove:echo_vault":[Vector2(111,1382),Vector2(657,1520),Vector2(2311,1436),Vector2(2772,1167),Vector2(2855,807)],
	"spillway_turn:inspection_walk":[Vector2(117,511),Vector2(321,546),Vector2(455,505)],
	"spillway_turn:buried_river":[Vector2(0,619),Vector2(251,699)],
	"black_square_maze:rescue_cast_pit":[Vector2(775,330),Vector2(832,773),Vector2(970,874)],
	"black_square_maze:die_bed":[Vector2(949,245),Vector2(1290,280),Vector2(1711,360),Vector2(2124,371),Vector2(2279,512),Vector2(2247,702)],
	"inspection_walk:drumhouse":[Vector2(919,404),Vector2(1330,499)],
	"buried_river:drumhouse":[Vector2(886,694),Vector2(1390,739)],
	"broken_bridge_well:white_night_core_antechamber":[Vector2(1471,184),Vector2(1541,224)],
	"chain_intake:die_bed":[Vector2(2105,580),Vector2(2126,767)],
	"rescue_cast_pour:rescue_cast_pit":[Vector2(565,897),Vector2(611,1267),Vector2(808,1354),Vector2(995,1306)],
	"bell_hollow:echo_vault":[Vector2(2576,906),Vector2(2584,739)],
	"die_bed:echo_vault":[Vector2(2395,748),Vector2(2513,635)]
}
const GOLD := Color("#f3cf8e")
const EDGE := Color("#9bc8cf")
const ROCK := Color("#10212c")
const INK := preload("res://scripts/ui/TrailChartInk.gd")

# A concealed entrance has no bearing, icon or preview, even with a survey bell.
static func unseen_secret(scene: String, edge: Dictionary) -> bool:
	if (edge.get("earned_descent", false) or edge.get("concealed_valve", false)) and locked(edge):
		return true
	return edge.get("hidden", false) and not GameManager.chart_has_room(
		edge.get("destination_scene", scene), edge.target_room)

# The thread joins known rooms, even if a skier arrived on a one-way
# chute. An exact mark on snow requires a separate sighting in ChartPlaces.
static func surveyed(scene: String, rooms: Array[Dictionary]) -> Array[Dictionary]:
	var discovered: Array[Dictionary] = []
	for room in rooms:
		if not GameManager.chart_has_room(scene, room.id):
			continue
		var entry := room.duplicate()
		entry.exits = room.exits.filter(func(edge):
			if unseen_secret(scene, edge):
				return false
			if GameManager.chart_shows(scene, room.id, edge.position):
				return true
			if edge.get("survey_at_mouth", false):
				return false
			return SnowOathManager.reveals_unknown_requirements() or (
				not edge.has("destination_scene") and GameManager.chart_has_room(scene, edge.target_room)
			)
		)
		discovered.append(entry)
	return discovered


static func station(room: Dictionary) -> Vector2:
	if room.has("station") and room.station.is_finite():
		return room.station
	return STATIONS.get(room.id, room.rect.get_center() * 0.13)

static func cursor_cost(offset: Vector2, direction: Vector2) -> float:
	# Use distance along the chosen axis to judge lateral drift. A station
	# almost straight above should be a poor target for a sideways press.
	var forward := offset.dot(direction)
	if forward <= 0.0:
		return INF
	var drift := offset.cross(direction) / forward
	return offset.length() * (1.0 + drift * drift)

static func skill_pass(edge: Dictionary) -> bool:
	# A one-time ice seal is an ordinary shortcut after breaking it.
	if edge.get("kind") == "shortcut" and GameManager.has_story_flag(edge.get("unlock_flag", "")):
		return false
	return edge.get("requirement", "") in ["后空翻", "卡宾", "冰刃"]

static func locked(edge: Dictionary) -> bool:
	for required in edge.get("required_flags", []):
		if not GameManager.has_story_flag(required): return true
	var flag := String(edge.get("unlock_flag",""))
	if not flag.is_empty() and not GameManager.has_story_flag(flag): return true
	return skill_pass(edge) and missing_skill(edge)

static func missing_skill(edge: Dictionary) -> bool:
	match edge.get("requirement",""):
		"后空翻": return not SkillManager.can_double_jump()
		"卡宾": return not SkillManager.has_skill(SkillManager.Skill.CARVING)
		"冰刃": return not SkillManager.has_skill(SkillManager.Skill.ICE_BLADE)
	return false

static func node_radius(room: Dictionary) -> float:
	return clampf(27+room.rect.size.x*0.009,30,46)

static func symbol_scale(view: Transform2D) -> float:
	return clampf(view.x.length() / 0.86, 0.5, 1.0)

static func frame(rooms: Array[Dictionary], size: Vector2, zoom: float, focus: String, compact: bool,
		ink: Array[Dictionary] = []) -> Transform2D:
	var box := Rect2(station(rooms[0]),Vector2.ZERO)
	for room in rooms: box = box.expand(station(room))
	# An outer return can swing well past both stations. Only fit strokes
	# that will be drawn: unseen galleries must not move the chart.
	for link in ink:
		for corner: Vector2 in link.line:
			box = box.expand(corner)
	var margin := Vector2(13,11) if compact else Vector2(75,57)
	var span := (size - margin*2) / box.size.max(Vector2(1,1))
	var factor := minf(minf(span.x,span.y),0.52 if compact else 1.65) * zoom
	var center := box.get_center()
	if zoom > 1.01:
		for room in rooms:
			if room.id == focus:
				center = station(room)
				break
	return Transform2D(0,Vector2.ONE*factor,0,size*0.5-center*factor)

# Resolve a directed hop before joining the two sides into a stroke.
# Both halls have a shutter that can be opened from the inside.
static func departure(room: Dictionary, target: String, from := Vector2.INF) -> Dictionary:
	var chosen := {}
	var distance := INF
	for edge in room.exits:
		if edge.target_room != target or edge.has("destination_scene") or locked(edge):
			continue
		if not from.is_finite():
			return edge
		var gap := from.distance_squared_to(edge.get("position", Vector2.INF))
		if chosen.is_empty() or gap < distance:
			chosen = edge
			distance = gap
	return chosen


static func paths(rooms: Array[Dictionary], route_ids: Array[String] = [], skier := Vector2.INF) -> Array[Dictionary]:
	var known := {}
	var links: Array[Dictionary] = []
	for room in rooms: known[room.id] = station(room)
	var seen := {}
	for room in rooms:
		var hop := route_ids.find(room.id)
		var chosen := {}
		if hop >= 0 and hop + 1 < route_ids.size():
			chosen = departure(room, route_ids[hop + 1], skier if hop == 0 else Vector2.INF)
		for edge in room.exits:
			var target: String = edge.target_room
			if edge.has("destination_scene") or not known.has(target) or target==room.id: continue
			var a: String = room.id
			var b := target
			if known[a].x > known[b].x or (known[a].x == known[b].x and a>b):
				a = target
				b = room.id
			var key := a+":"+b
			# Different latches on the two sides still share one ink stroke.
			# Only a separate, physically parallel shortcut gets a second line.
			var kind := String(edge.get("kind","main"))
			var parallel := key in ["broken_bridge_well:rescue_echo_hall","crown_steps:rescue_crown_hall"]
			var pair := key + (":shortcut" if parallel and kind == "shortcut" else "")
			if seen.has(pair):
				var other: Dictionary = seen[pair]
				other.on_route = other.on_route or is_same(edge, chosen)
				other.cave = other.cave or edge.has("passage_peer")
				other.kinds[kind] = true
				continue
			var line := PackedVector2Array([known[a]])
			var delta: Vector2 = known[b]-known[a]
			var bends: Array = BENDS.get(key,[])
			if not bends.is_empty():
				line.append_array(PackedVector2Array(bends))
			else:
				var side := 1 if (key.hash() % 2 == 0) else -1
				var bend := delta.normalized().orthogonal() * side * minf(16,delta.length()*0.13)
				if parallel:
					# In both halls the return shutter is east of the open door.
					bend = delta.normalized().orthogonal() * (-43 if kind=="shortcut" else 43)
				line.append(known[a] + delta*0.31 + bend)
				line.append(known[a] + delta*0.71 + bend*0.7)
			line.append(known[b])
			var link := {"a":a,"b":b,"line":line,"on_route":is_same(edge, chosen),
				"cave":edge.has("passage_peer"),"kind":kind,"kinds":{kind:true}}
			links.append(link)
			seen[pair] = link
	return links

# Follow actual directed exits. Drawing both directions of a pass only once must
# not make a one-way drop or a closed latch available to the route finder.
static func route(rooms: Array[Dictionary], start: String, goal: String) -> Array[String]:
	var index := {}
	for room in rooms: index[room.id] = room
	if not index.has(goal): return []
	return nearest(index, start, {goal: true})


# One breadth-first search for the whole ridge. In a tie follow the same
# cloth the skier sees on the snow, regardless of the atlas drawing order.
static func nearest(index: Dictionary, start: String, goals: Dictionary) -> Array[String]:
	if not index.has(start) or goals.is_empty(): return []
	var parent := {start: ""}
	var queue := [start]
	var cursor := 0
	var goal := ""
	while cursor < queue.size():
		var id: String = queue[cursor]
		cursor += 1
		if goals.has(id):
			goal = id
			break
		for marked in [true, false]:
			for exit in index[id].exits:
				if exit.get("homeward", false) != marked: continue
				var to: String = exit.target_room
				if not index.has(to) or parent.has(to) or exit.has("destination_scene") or locked(exit): continue
				parent[to] = id
				queue.append(to)
	var result: Array[String] = []
	while goal != "":
		result.push_front(goal)
		goal = parent[goal]
	return result

static func curve(link: Dictionary, view: Transform2D, compact := false) -> PackedVector2Array:
	return INK.PROFILE.curved(view * link.line, 7.0 if compact else 26.0)


# Stop a locked highlight at its clasp, measured along the actual curve.
static func to_gate(line: PackedVector2Array) -> PackedVector2Array:
	var distance := 0.0
	for i in range(1, line.size()):
		distance += line[i - 1].distance_to(line[i])
	distance *= 0.5
	for i in range(1, line.size()):
		var span := line[i - 1].distance_to(line[i])
		if distance <= span:
			var part := line.slice(0, i)
			part.append(line[i - 1].move_toward(line[i], distance))
			return part
		distance -= span
	return line


static func stroke(c: Control, links: Array[Dictionary], view: Transform2D, compact: bool) -> Array[PackedVector2Array]:
	var ordered: Array[PackedVector2Array] = []
	var trunk := []
	var highlights := []
	for link in links:
		var line := curve(link, view, compact)
		if not compact and link.on_route:
			highlights.append(line)
		elif not compact and link.get("ridge", false):
			trunk.append(line)
		else:
			ordered.append(line)
	# Finish every bridge before inking the next. A dark break at a crossing
	# means grade separation; only a station circle joins different trails.
	var plain := ordered.size()
	ordered.append_array(trunk)
	var unlit := ordered.size()
	ordered.append_array(highlights)
	for i in ordered.size():
		var line: PackedVector2Array = ordered[i]
		var width := 2.6 if compact else 3.6
		var color := INK.PROFILE.SNOW if compact else Color("#8fb6c3")
		if i >= unlit:
			color = GOLD
			width = 5.8
		elif i >= plain:
			color = INK.PROFILE.SNOW
			width = 4.6
		elif not highlights.is_empty():
			color = Color("#7195a7")
		INK.PROFILE.stroke(c, line, INK.PROFILE.SHADE, width + (3.5 if compact else 6.0))
		INK.PROFILE.stroke(c, line, color, width)
	return ordered


# Reserve full rings for places where the skier makes a decision.
static func stop(c: Control, pos: Vector2, scale: float, junction: bool, lit: bool, on_route: bool) -> void:
	var radius := (6.0 + 4.0 * scale) if junction else (3.4 + 2.2 * scale)
	var color := GOLD if on_route else INK.PROFILE.SNOW
	if not lit:
		color = INK.FADED
	c.draw_circle(pos, radius + 2.4, INK.PROFILE.SHADE, true, -1, true)
	if junction:
		c.draw_circle(pos, radius - 1.4, color, false, 3.0, true)
	else:
		c.draw_circle(pos, radius, color, true, -1, true)


static func relief(c: Control, pos: Vector2, selected: bool, match_filter: bool, width: float, preview := false) -> void:
	var radius := clampf(width*0.45,10.0,17.0)
	var ring := GOLD if selected else INK.PROFILE.SNOW
	if not match_filter: ring = INK.FADED
	if preview:
		c.draw_arc(pos,radius,0.2,PI-0.2,20,Color(ring,0.6),1.8,true)
		c.draw_arc(pos,radius,PI+0.2,TAU-0.2,20,Color(ring,0.6),1.8,true)
		return
	c.draw_circle(pos,radius+1.8,INK.PROFILE.SHADE,true,-1,true)
	c.draw_circle(pos,radius-1,ROCK,true,-1,true)
	c.draw_circle(pos,radius-1,ring,false,2.0,true)
