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
	"blue_lantern_entrance":Vector2(19,56), "black_square_maze":Vector2(508,110),
	"broken_bridge_well":Vector2(925,178), "white_night_core_antechamber":Vector2(1199,262),
	"giant_lock_room":Vector2(1499,319), "chain_crucible":Vector2(1670,184),
	"rescue_prism_pass":Vector2(146,171), "rescue_prism_works":Vector2(113,298),
	"rescue_prism_2":Vector2(363,198), "rescue_prism_1":Vector2(381,315),
	"rescue_prism_0":Vector2(247,381), "spillway_turn":Vector2(25,439),
	"inspection_walk":Vector2(473,331), "buried_river":Vector2(452,581),
	"chain_memory_room":Vector2(729,15), "rescue_echo_hall":Vector2(1092,60),
	"rescue_echo_loft":Vector2(1283,2), "rescue_echo_back":Vector2(1060,-85),
	"rescue_echo_back_ledge":Vector2(847,-146), "drumhouse":Vector2(960,485),
	"chain_intake":Vector2(1138,498), "die_bed":Vector2(1350,679),
	# The casting rack is above the trough. Keep the cross-gallery
	# return west of the mine bucket, not on its upward bearing.
	"stamp_walk":Vector2(1413,464), "bell_hollow":Vector2(1579,720),
	"echo_vault":Vector2(1633,494), "rescue_cast_stove":Vector2(33,1045),
	"rescue_cast_canal":Vector2(319,1092), "rescue_cast_heel":Vector2(386,961),
	"rescue_cast_tongue":Vector2(249,878), "rescue_cast_drum":Vector2(56,827),
	"rescue_cast_gallery":Vector2(109,607), "rescue_cast_pour":Vector2(392,690),
	"rescue_cast_pit":Vector2(874,1079), "rescue_cast_glass":Vector2(711,1101),
	"rescue_cast_copper":Vector2(578,1020), "rescue_cast_cauldron":Vector2(608,871),
	"rescue_cast_etch":Vector2(810,873), "rescue_cast_dome":Vector2(1005,850),
	"rescue_cast_choir":Vector2(1012,679), "rescue_cast_scrap":Vector2(1143,1113),
	"rescue_cast_wall":Vector2(1429,1057), "rescue_cast_bath":Vector2(1343,898),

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
	"forage:reed_house":[Vector2(684,415),Vector2(890,410),Vector2(1096,404)],
	"lamp_oil:post_yard":[Vector2(-410,413),Vector2(-198,417),Vector2(13,421)],
	"rope_floor:timber_cut":[Vector2(-290,168),Vector2(-147,155),Vector2(-84,286),Vector2(43,297)],
	"sled_shop:saw_bridge":[Vector2(431,92),Vector2(534,59),Vector2(637,25)],
	"spout_run:turn_basin":[Vector2(75,49),Vector2(218,57),Vector2(299,158)],
	"wind_fir:short_rise":[Vector2(742,293),Vector2(824,239)],
	"fog_hat:shingle":[Vector2(-189,420),Vector2(148,414)],
	"loop_pool:clock_cut":[Vector2(698,48),Vector2(989,72)],
	"moor_line:horsehead":[Vector2(-393,179),Vector2(-32,158)],
	"rime_tail:tube_neck":[Vector2(-64,414),Vector2(-53,522)],
	"silt_mouth:ebb_chime":[Vector2(883,181),Vector2(1155,181)],
	"spring_sill:flood_lamp":[Vector2(261,694),Vector2(601,504)],
	"knot_row:wind_vane_room":[Vector2(492,612),Vector2(651,411)],
	"nunatak:shuttle_hull":[Vector2(-32,400),Vector2(-72,468),Vector2(-64,536)],
	"sail_cloister:lee_breach":[Vector2(-76,159),Vector2(53,184),Vector2(117,283),Vector2(289,293)],
	"singing_roof:feather_gap":[Vector2(290,55),Vector2(487,-60),Vector2(802,-62),Vector2(969,-58)],
	"spire_knot:weather_tower":[Vector2(-192,303),Vector2(94,300)],
	"wake_arch:search_party":[Vector2(430,126),Vector2(585,8)],
	"bass_court:empty_cage":[Vector2(-226,140),Vector2(8,29)],
	"bent_pipe:east_bearings":[Vector2(-80,310),Vector2(53,291),Vector2(110,190),Vector2(285,172)],
	"drawbar:sun_tapper":[Vector2(582,414),Vector2(664,522)],
	"hearth_bend:cup_ring":[Vector2(652,51),Vector2(806,57),Vector2(1010,66),Vector2(1159,63)],
	"ladle_yard:sling_room":[Vector2(804,223),Vector2(840,-89)],
	"strike_walk:vesper_dam":[Vector2(255,431),Vector2(279,622)],
	"brass_ridge:rim_light":[Vector2(475,176),Vector2(593,172),Vector2(676,85),Vector2(663,-23),Vector2(457,-44),Vector2(422,-162)],
	"drift_quiet:dawn_scope":[Vector2(466,20),Vector2(559,52),Vector2(642,174)],
	"evening_glass:blue_ladder":[Vector2(-69,247),Vector2(218,303)],
	"last_orbit:fire_slope":[Vector2(883,298),Vector2(1155,287)],
	"meridian:blue_rise":[Vector2(653,535),Vector2(794,524),Vector2(800,410),Vector2(810,305),Vector2(928,293)],
	"shadow_cup:snow_glass":[Vector2(596,190),Vector2(616,127),Vector2(715,42)],
	"sidereal_stair:ring_seat":[Vector2(-367,537),Vector2(-34,557)],
	"night_green:short_rise":[Vector2(838,407),Vector2(821,352),Vector2(837,297)],
	"blue_pump:reflected_dam":[Vector2(-62,646),Vector2(-76,584),Vector2(-62,525)],
	"east_cloth:weather_cock":[Vector2(-290,-53),Vector2(-187,-68),Vector2(-76,-52)],
	"broken_eye:evening_glass":[Vector2(-603,423),Vector2(-608,244),Vector2(-548,171),Vector2(-362,156),Vector2(-239,174)],
	"east_cloth:wind_mill":[Vector2(-463,31), Vector2(-510,165), Vector2(-437,301), Vector2(-208,326), Vector2(-88,305)],
	"pale_scale:eastern_halo":[Vector2(-291,397), Vector2(-196,406), Vector2(-65,406)],
	"east_cloth:spire_knot":[Vector2(-413,49),Vector2(-431,113),Vector2(-421,183)],
	"stop_box:high_court":[Vector2(-420,168),Vector2(-425,496),Vector2(-368,543),Vector2(-58,537)],
	"air_strut:market_echo":[Vector2(-118,410),Vector2(-102,323),Vector2(-132,261)],
	"axle_ledge:ring_seat":[Vector2(69,202),Vector2(60,320),Vector2(112,405)],
	"east_eye:return_glow":[Vector2(122,179),Vector2(109,104),Vector2(136,41)],
	"evening_glass:star_lobby":[Vector2(-127,276),Vector2(-106,349),Vector2(-119,411)],
	"kite_run:paper_wing":[Vector2(543,-28),Vector2(600,-55),Vector2(748,-62),Vector2(832,-37)],
	"camp_cloth:slack_hall":[Vector2(411,539),Vector2(446,462),Vector2(477,397)],
	"ladle_yard:hollow_rail":[Vector2(784,186),Vector2(811,100),Vector2(806,14)],
	"hollow_rail:last_cart":[Vector2(861,-76),Vector2(957,-69),Vector2(1012,-47)],
	"flag_fall:old_mark":[Vector2(981,530),Vector2(997,425)],
	"post_yard:sled_shop":[Vector2(277,303),Vector2(409,286),Vector2(409,186)],
	"turn_basin:saw_cradle":[Vector2(305,163),Vector2(312,75),Vector2(390,66),Vector2(462,136)],
	"lantern_pitch:long_wick":[Vector2(110,163),Vector2(131,124)],
	"rescue_post_balcony:mail_viaduct":[Vector2(713,-34),Vector2(713,128)],
	"rescue_post_clock:bell_hill":[Vector2(252,105),Vector2(315,174),Vector2(394,240),Vector2(465,244)],
	"rescue_post_basin:post_cutting":[Vector2(681,161),Vector2(717,250),Vector2(829,294)],
	"gauge_basin:rescue_vane_pass":[Vector2(910,401),Vector2(972,382),Vector2(1031,320),Vector2(1043,235),Vector2(1047,135)],
	"buried_watchtower:wind_column_rift":[Vector2(149,405),Vector2(254,402)],
	"lake_inlet:gauge_traverse":[Vector2(667,437),Vector2(759,423),Vector2(841,290),Vector2(843,175),Vector2(874,102)],
	"lake_inlet:rescue_sails_vale":[Vector2(537,231),Vector2(514,143),Vector2(551,90)],
	"cirque_mouth:cirque_pass":[Vector2(610,452),Vector2(928,452),Vector2(1098,404)],
	"weigh_west_flume:weigh_east_flume":[Vector2(205,351),Vector2(300,351)],
	"three_ice_tongues:nightwatch_gallery":[Vector2(392,382),Vector2(424,318),Vector2(411,210),Vector2(393,154)],
	"melt_camp:rescue_thaw_hall":[Vector2(49,250)],
	"rescue_thaw_hall:nightwatch_gallery":[Vector2(183,169),Vector2(230,146),Vector2(271,124)],
	"lake_inlet:gauge_basin":[Vector2(664,426)],
	"pilgrimage_ridge:crown_steps":[Vector2(199,401)],
	"crown_steps:throne_antechamber":[Vector2(518,339)],
	"snow_king_arena:new_snow_descent":[Vector2(931,289)],
	"rescue_post_basin:rescue_post_balcony":[Vector2(666,23),Vector2(660,-34)],
	"mentor_observatory:lift_gorge":[Vector2(470,120),Vector2(539,134),Vector2(637,170)],
	"cirque_balloon:cirque_pass":[Vector2(1090,113),Vector2(1139,205),Vector2(1136,260)],
	"second_lock_wind_gate:rescue_flag_roost":[Vector2(450,18),Vector2(474,-48)],
	"gauge_traverse:gauge_station":[Vector2(1094,28),Vector2(1192,71),Vector2(1199,223)],
	"gauge_basin:gauge_station":[Vector2(957,406),Vector2(1049,370)],
	# The four cage shafts cross trails behind the rock, away from junctions.
	"blue_lantern_entrance:rescue_cast_tongue":[Vector2(-76,283),Vector2(-85,716),Vector2(-19,902),Vector2(109,953)],
	"black_square_maze:rescue_cast_pit":[Vector2(571,280),Vector2(562,530),Vector2(623,673),Vector2(856,762),Vector2(921,924)],
	"black_square_maze:die_bed":[Vector2(665,221),Vector2(1042,316),Vector2(1281,408)],
	"rescue_cast_etch:broken_bridge_well":[Vector2(723,632),Vector2(748,429),Vector2(868,279)],
	"rescue_cast_stove:echo_vault":[Vector2(103,1184),Vector2(336,1243),Vector2(1412,1200),Vector2(1653,1052),Vector2(1727,748),Vector2(1707,601)],
	"rescue_cast_pour:rescue_cast_pit":[Vector2(473,842),Vector2(466,1050),Vector2(552,1142),Vector2(738,1189)],
	"spillway_turn:inspection_walk":[Vector2(168,466),Vector2(310,455),Vector2(417,394)],
	"spillway_turn:buried_river":[Vector2(119,544),Vector2(272,599)],
	"inspection_walk:drumhouse":[Vector2(644,353),Vector2(822,396)]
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
	return offset.length() + 1.35 * absf(offset.cross(direction))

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

static func paths(rooms: Array[Dictionary]) -> Array[Dictionary]:
	var known := {}
	var links: Array[Dictionary] = []
	for room in rooms: known[room.id] = station(room)
	var seen := {}
	for room in rooms:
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
			var gate := locked(edge)
			var kind := String(edge.get("kind","main"))
			var parallel := key in ["broken_bridge_well:rescue_echo_hall","crown_steps:rescue_crown_hall"]
			var pair := key + (":shortcut" if parallel and kind == "shortcut" else "")
			if seen.has(pair):
				var other: Dictionary = seen[pair]
				other.locked = other.locked and gate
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
					bend = delta.normalized().orthogonal() * (43 if kind=="shortcut" else -43)
				line.append(known[a] + delta*0.31 + bend)
				line.append(known[a] + delta*0.71 + bend*0.7)
			line.append(known[b])
			var link := {"a":a,"b":b,"line":line,"locked":gate,"cave":edge.has("passage_peer"),"kind":kind,"kinds":{kind:true}}
			links.append(link)
			seen[pair] = link
	return links

# Follow actual directed exits. Drawing both directions of a pass only once must
# not make a one-way drop or a closed latch available to the route finder.
static func route(rooms: Array[Dictionary], start: String, goal: String) -> Array[String]:
	var index := {}
	for room in rooms: index[room.id] = room
	if not index.has(start) or not index.has(goal): return []
	var parent := {}
	parent[start] = ""
	var queue := [start]
	while not queue.is_empty():
		var id: String = queue.pop_front()
		if id == goal: break
		for exit in index[id].exits:
			var to: String = exit.target_room
			if not index.has(to) or parent.has(to) or exit.has("destination_scene") or locked(exit): continue
			parent[to] = id
			queue.append(to)
	var result: Array[String] = []
	if not parent.has(goal): return result
	while goal != "":
		result.push_front(goal)
		goal = parent[goal]
	return result

static func stroke(c: Control, links: Array[Dictionary], view: Transform2D, route_ids: Array[String], compact: bool) -> void:
	var width := 2.6 if compact else 7.4
	var ordered := []
	var trunk := []
	var highlights := []
	for link in links:
		var line := INK.PROFILE.curved(view * link.line, 7.0 if compact else 26.0)
		var i := route_ids.find(link.a)
		if not compact and not link.locked and i >= 0 and route_ids.has(link.b) and absi(route_ids.find(link.b)-i) == 1:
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
		INK.PROFILE.stroke(c, line, INK.PROFILE.SHADE, width + (3.5 if compact else 6.0))
		INK.PROFILE.stroke(c, line, INK.PROFILE.SNOW, width)
		if not compact:
			INK.PROFILE.stroke(c, line, INK.PROFILE.ROCK, width - 2.6)
			if i >= unlit:
				INK.PROFILE.stroke(c, line, GOLD, 2.7)
			elif i >= plain:
				INK.PROFILE.stroke(c, line, INK.PROFILE.SNOW, 2.2)

static func relief(c: Control, _room: Dictionary, pos: Vector2, selected: bool, match_filter: bool, width: float, preview := false, scale := 1.0) -> void:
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
	if selected:
		for side: float in [-1.0,1.0]:
			var tip := pos+Vector2.UP*side*(radius+4)
			c.draw_line(tip,tip+Vector2.UP*side*4*scale,ring,1.65,true)
