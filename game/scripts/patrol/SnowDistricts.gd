extends RefCounted

const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Wake := preload("res://scripts/patrol/TrailWake.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Quarry := preload("res://scripts/patrol/QuarryRig.gd")
const WIND := 5
const LENGTH := {
	Patch.POWDER: 690.0, Patch.ICE: 820.0, Patch.TRACK: 1010.0,
	Patch.SCREE: 398.0, Patch.SLUSH: 520.0,
}
# Thickness and irregularity of the firm snow above the regional bedrock.
# A white edge still means it is safe to stop, even over frozen ground.
const CRUST := {
	Patch.POWDER: Vector2(0.106, 0.038), Patch.ICE: Vector2(0.064, 0.004),
	Patch.TRACK: Vector2(0.061, 0.009), Patch.SCREE: Vector2(0.041, 0.021),
	Patch.SLUSH: Vector2(0.054, 0.016), WIND: Vector2(0.078, 0.018),
}

# One geology per catchment, not one random strip per bend. The same spine
# can be read backwards, including during the final descent.
static func terrain(id: String) -> int:
	match id:
		# Timber sidings, downhill mail and the resin yards
		"fir_line", "post_yard", "timber_cut", "turn_basin", "sled_shop", "post_incline", \
		"saw_cradle", "lantern_crane", "kerf", "saw_bridge", "resin_stacks", "lantern_room", \
		"saw_apron", "siding", "red_intake", "mail_pit", "bore_round", "lamp_oil", \
		"steam_house", "stamp_sort", "rope_floor", "red_platform", "lantern_pitch":
			return Patch.TRACK
		"forage", "wind_fir", "white_mail", "pine_cellar", "sap_kiln", "amber_west", \
		"blue_pith", "spout_run", "steamer", "pink_pitch", "sun_tree", "turn_apron", \
		"long_wick", "night_green", "lantern_mile", "thin_span", "reed_house", \
		"frost_hand", "bell_cap", "lantern_tarn", "short_rise", "racer_gate":
			return Patch.POWDER
		# Frozen spillway and the sheltered shipping harbour
		"rime_tail", "horsehead", "shingle", "flood_lamp", "standpipe", "head_gate", \
		"spill_ice", "rime_flume", "vent_gorge", "loop_pool", "silt_mouth", "lamp_well", \
		"narrows", "watch_jetty", "skiff_hold", "boot_point", "moor_line", "signal_hill", \
		"ice_pilot", "fog_hat", "life_station", "red_flume":
			return Patch.ICE
		"sluice_house", "head_pool", "reflected_dam", "tube_neck", "blue_pump", \
		"spring_sill", "red_pool", "hollow_aqueduct", "press_gate":
			return Patch.TRACK
		"hour_house", "low_tide", "pendulum", "amber_watch", "clock_cut", \
		"colour_pass", "ebb_chime", "slack_tide", "high_tide", "tide_face":
			return Patch.SLUSH
		# Exposed windward nave, stonecutters in the lee, wool on the eastern path
		"nunatak", "weather_tower", "lee_breach", "slack_hall", "wind_vane_room", \
		"canvas_gully", "window_return", "sail_spindle", "storm_walk", "singing_roof", \
		"wake_arch", "fold_closet", "blue_transom", "kite_yard", "lost_train", \
		"folded_wing", "reel_cave", "feather_gap", "shrine_drum", "sky_stair", \
		"tie_light", "search_party", "paper_wing", "kite_run":
			return WIND
		"wind_mill", "west_tooth", "spire_knot", "cloud_spokes", "lee_quarry", \
		"boreal_porch", "weather_cock", "sail_cloister", "east_cloth":
			return Patch.SCREE
		"dyer_hall", "red_card", "spun_walk", "shuttle_hull", "bright_loom", \
		"spare_bed", "fray_cliff", "knot_row", "camp_cloth":
			return Patch.POWDER
		# Ore tram, foundry tailwater and the cold organ loft
		"chime_shore", "empty_cage", "east_bearings", "sorting_gate", "spare_axle", \
		"heel_brake", "cup_ring", "heart_rail", "blue_log", "sling_room", "bone_scale", \
		"last_cart", "hollow_rail":
			return Patch.TRACK
		"hearth_bend", "tooth_cut", "ladle_yard", "gear_fall", "clockwell", "undertone", \
		"strike_walk", "upstroke", "drawbar", "casting_sun", "west_heat", "ore_petal", \
		"iris_slit", "vesper_dam", "bell_water", "flame_basin", "sun_tapper", \
		"eclipse_room", "melt_nave":
			return Patch.SLUSH
		"lost_headroom", "hammer_crypt", "organ_loft", "market_echo", "bass_court", \
		"stop_box", "prayer_reed", "bent_pipe", "air_strut", "high_court", "diapason":
			return Patch.ICE
		# Polished observatory, outer flag wall and the lee of the crown
		"eastern_halo", "ring_seat", "blue_ladder", "meridian", "pale_caldera", \
		"last_orbit", "dawn_scope", "shadow_cup", "brass_ridge", "east_eye", \
		"axle_ledge", "crossbeam", "wane_dock", "shadow_box", "moon_eye", \
		"star_lobby", "mercury_bowl", "broken_eye", "sidereal_stair", "morning_glass", \
		"two_meridians", "evening_glass", "tilt_yard", "pale_scale":
			return Patch.ICE
		"moss_gate", "flag_base", "red_angle", "fire_slope", "long_gaze", "blue_rise", \
		"split_bark", "last_banner", "old_mark", "return_glow", "flag_fall":
			return WIND
		"copper_arc", "silver_claw", "rim_light", "lens_cell", "white_bow", \
		"snow_glass", "crossing_ears", "earthrise", "drift_quiet":
			return Patch.POWDER
	return -1


# Reshape only the middle of a surveyed bend. Both shoulders join the
# original grade before lifts, landings and entrances are seated on it.
static func sculpt(path: PackedVector2Array, bend: Dictionary, kind: int) -> PackedVector2Array:
	var x: float = bend.strip
	var radius := minf(1050.0, minf(x - bend.start, bend.start + bend.length - x) - 40.0)
	var west := Land.foot(path, x - radius)
	var east := Land.foot(path, x + radius)
	var middle := (west + east) * 0.5
	var dy := (east.y - west.y) * 0.5
	var controls := PackedVector2Array([west])
	# The run-in is broad in the lee. Wind breaks over a much tighter
	# crest, whereas a melt channel cuts two shallow banks into the snow.
	match kind:
		Patch.POWDER, Patch.SLUSH:
			var wet := kind == Patch.SLUSH
			var span := 235.0 if wet else 302.0
			var sink := minf(44.0 if wet else 75.0, (radius - span) * 0.41 - absf(dy))
			var lip := middle + Vector2.DOWN * sink
			controls.append(lip + Vector2.LEFT * span)
			controls.append(lip + Vector2.DOWN * (6.0 if wet else 29.0))
			controls.append(lip + Vector2.RIGHT * span)
		Patch.ICE:
			var half := minf(405, radius * 0.56)
			var rise := signf(dy) * maxf(absf(dy) * 0.10, absf(dy) - (radius - half) * 0.46)
			controls.append(middle - Vector2(half, rise))
			controls.append(middle + Vector2(half, rise))
		Patch.TRACK:
			var way := -1.0 if bend.west else 1.0
			var push := minf(radius * 0.093, 84.0) * way
			controls.append(middle - Vector2(radius * 0.46, 0.46 * dy - push))
			controls.append(middle + Vector2(radius * 0.46, 0.46 * dy - push))
		Patch.SCREE, WIND:
			var shoulder := middle - Vector2.DOWN * minf(radius * 0.145, 116.0)
			if kind == WIND:
				var side := -1.0 if bend.west else 1.0
				controls.append(shoulder + Vector2(-132, 36 - side * 17))
				controls.append(shoulder)
				controls.append(shoulder + Vector2(132, 36 + side * 17))
			else:
				controls.append(shoulder + Vector2(-195, 8))
				controls.append(shoulder + Vector2(0, 29))
				controls.append(shoulder + Vector2(164, 0))
	controls.append(east)
	var result := PackedVector2Array()
	for p in path:
		if p.x < west.x - 1.0:
			result.append(p)
	# Smooth the two outer joins using the same curvature as the rest of the mountain.
	controls.insert(0, result[-1])
	var resume := result.size()
	while path[resume].x <= east.x + 1.0:
		resume += 1
	controls.append(path[resume])
	Land.append_grade(result, controls)
	result.append_array(path.slice(resume + 1))
	return result


static func dress(wing: Node2D, material: ShaderMaterial) -> void:
	var room: Dictionary = wing.route
	var kind := terrain(room.id)
	if kind < 0:
		return
	var rock := kind
	if kind == Patch.TRACK and room.chapter != 1:
		rock = Patch.ICE if room.chapter == 2 else Patch.SCREE
	material.set_shader_parameter("district", Vector2(rock % 2, floori(rock / 2.0)))
	material.set_shader_parameter("crust", CRUST[kind])
	material.set_shader_parameter("district_strata", preload("res://assets/generated/terrain/district_strata.webp"))
	var strips: Array[Vector2] = []
	for patch in wing.rider.snow_patches:
		if patch.get_parent() == wing and patch.bed == room.ground:
			strips.append(Vector2(patch.position.x - patch.half_width, patch.position.x + patch.half_width))
	var fields := survey(room, wing.activities, strips)
	for field in fields:
		var x: float = field.x
		if kind == WIND:
			var spring := Wake.fit(wing, wing.rider, room.ground, x, Wake.SPRING, field.z, false)
			spring.mark_takeoff()
		else:
			var strip := Patch.place(wing, wing.rider, room.ground, x, field.y, kind)
			strip.joint = kind == Patch.TRACK and field.z > 0.0
	if room.id == "bore_round":
		var span: PackedVector2Array = room.high_span
		Patch.place(wing, wing.rider, room.ground, lerpf(span[0].x, span[-1].x, 0.56), 525, Patch.POWDER)
	elif room.id == "boot_point":
		# A soft catch in either direction, with a firm lip for the return jump.
		for side in [-1, 1]:
			var shore: float = room.high_span[0 if side < 0 else -1].x + side * 264
			Patch.place(wing, wing.rider, room.ground, shore, 370 if side < 0 else 470, Patch.POWDER)
			Quarry.trail(wing, room.ground, shore + side * 68, side < 0)
	elif room.id == "lee_quarry":
		Quarry.place(wing)
		wing._takeoff(room.ground, 2145, 1.0)


# x is the contact centre, y is the playable length; z is the takeoff
# direction on wind ridges or the presence of a hard joint on sled tracks.
static func survey(room: Dictionary, actions: Array, strips: Array[Vector2]) -> Array[Vector3]:
	var kind := terrain(room.id)
	var bed: PackedVector2Array = room.ground
	var fields: Array[Vector3] = []
	var clear := 640.0 if kind in [Patch.ICE, Patch.TRACK] else 375.0
	var gaps: Array[Vector2] = [Vector2(675 + clear, room.width - 675 - clear)]
	for stop in room.stops + room.ports:
		if absf(Land.foot(bed, stop.place.x).y - stop.place.y) < 105:
			_protect(gaps, stop.place.x, clear)
	for pair in room.lifts + room.drafts:
		for end: Vector2 in [pair[0], pair[1]]:
			_protect(gaps, end.x, clear)
	for action in actions:
		if action.has("pos"):
			# Speed gates, unlike lever stands, don't require a stop. Follow
			# their whole curve in one pair of ruts or one sheet of ice.
			if action.kind == "flag" and kind in [Patch.TRACK, Patch.ICE]:
				continue
			var margin := clear if action.kind in ["chock", "bell", "post", "flag"] else 265.0
			_protect(gaps, action.pos.x, margin)
	for span in strips:
		_protect(gaps, (span.x + span.y) * 0.5, (span.y - span.x) * 0.5 + 190.0)
	if room.has("run"):
		_protect(gaps, room.run.center, room.run.span * 0.88 + 435)
	if room.has("score"):
		_protect(gaps, (room.score.x + room.score.y) * 0.5, (room.score.y - room.score.x) * 0.5 + clear)
	for deck in room.decks:
		var edge: PackedVector2Array = deck.surface
		# High-line takeoffs are hand placed. Scatter natural lips only on
		# open ground; never promise a boost into the underside of a deck.
		if kind == WIND or deck.has("ferry") or deck.has("fracture"):
			_protect(gaps, (edge[0].x + edge[-1].x) * 0.5, (edge[-1].x - edge[0].x) * 0.5 + clear)
	if room.has("cornice"):
		var shelf: PackedVector2Array = room.cornice.shoulder
		var lip := shelf[-1 if room.cornice.reach > 0 else 0]
		_protect(gaps, lip.x, 1160)
	for seg in room.sections:
		if kind == Patch.ICE and seg.has("bridge"):
			# A skier approaches a high gate from below either end of its
			# bridge. The gate's own clearance only protects the upper storey.
			for end: Vector2 in [seg.bridge[0], seg.bridge[-1]]:
				_protect(gaps, end.x, clear)
		if seg.has("signal") or seg.has("high_run") or seg.has("leap"):
			_protect(gaps, seg.mid, seg.length * 0.5 + 180)
		if seg.has("rise"):
			_protect(gaps, seg.start + (seg.rise.x + seg.rise.y) * 0.5, (seg.rise.y - seg.rise.x) * 0.5 + 320)
		if seg.has("steps"):
			_protect(gaps, seg.steps[0].x, 425)
	# Keep the ferry, quarry switch and return-water trench in their own clearings.
	if room.id == "lee_quarry":
		_protect(gaps, 2630, 1550)
		for fan in Quarry.FANS:
			fields.append(Vector3(fan.x, fan.y, 0))
	if room.id == "flame_basin":
		_protect(gaps, 5300, 1340)
		fields.append(Vector3(5200, 660, 0))
	if room.has("high_span"):
		# These two-storey crossings already have a designed low line
		# and takeoffs. Never repeat the deck's speed surface underneath.
		var span: PackedVector2Array = room.high_span
		_protect(gaps, (span[0].x + span[-1].x) * 0.5, (span[-1].x - span[0].x) * 0.5 + clear)
	for gap in gaps:
		_shape(fields, room, kind, gap, actions)
	return fields


static func _protect(gaps: Array[Vector2], x: float, radius: float) -> void:
	for i in range(gaps.size() - 1, -1, -1):
		var span := gaps[i]
		if span.x >= x + radius or span.y <= x - radius:
			continue
		gaps.remove_at(i)
		if span.y - x - radius > 325:
			gaps.insert(i, Vector2(x + radius, span.y))
		if x - radius - span.x > 325:
			gaps.insert(i, Vector2(span.x, x - radius))


static func _shape(fields: Array[Vector3], room: Dictionary, kind: int, gap: Vector2, actions: Array) -> void:
	var width := gap.y - gap.x
	var center := (gap.x + gap.y) * 0.5
	var bed: PackedVector2Array = room.ground
	if kind in [Patch.ICE, Patch.TRACK]:
		if width < 505:
			return
		# Let one long run cross the old bend seams. A hard joint belongs
		# before an uphill push, never in a braking area.
		var joint: bool = kind == Patch.TRACK and width > 1430 and room.id != "fir_line" \
				and absf(Land.foot(bed, center + 225).y - Land.foot(bed, center - 225).y) > 43
		if joint:
			for marker in actions:
				if marker.kind == "flag" and absf(marker.pos.x - center) < 560:
					joint = false
					break
		fields.append(Vector3(center, width, float(joint)))
		return
	# Place drifts in troughs and wind lips on crests. Read the finished
	# collision profile, not the template which preceded lifts and detours.
	# The shallow clefts between two foundry bells can hold a small pool,
	# without taking away the dry approach to either bell.
	if width < (360.0 if kind == Patch.SLUSH else 560.0):
		return
	var count := maxi(1, roundi(width / 2770.0))
	for i in count:
		var a := gap.x + width * i / count
		var b := gap.x + width * (i + 1) / count
		var length := minf(b - a - 130, 520.0)
		if kind == Patch.SCREE:
			# One connected fan, one impact. Keep a short-hop line over it.
			length = clampf(0.26 * (b - a), 262.0, 472.0)
		var best := -INF
		var chosen := Vector3.ZERO
		for step in 15:
			var x := lerpf(a + length * 0.5, b - length * 0.5, step / 14.0)
			var y := Land.foot(bed, x).y
			var west := Land.foot(bed, x - length * 0.5).y
			var east := Land.foot(bed, x + length * 0.5).y
			var slope := absf(east - west) / length
			var value := y - absf(east - west) * 0.49
			if kind == WIND:
				value = -y + maxf(west - y, east - y)
			elif kind == Patch.SLUSH:
				if slope > 0.145 or absf(2 * y - west - east) > 91:
					continue
				value -= slope * 265.0
			elif kind == Patch.SCREE:
				value = -y - slope * 125.0
			value -= absf(step - 7) * 3.0
			if value > best:
				best = value
				chosen = Vector3(x, length, 1 if west >= east else -1)
		if best == -INF:
			continue
		if kind == Patch.SLUSH or kind == Patch.POWDER:
			# Water gathers at the bottom, not halfway up a wall. Deep
			# drifts have softer and wider shoulders than meltwater.
			var floor_y := Land.foot(bed, chosen.x).y
			var water := kind == Patch.SLUSH
			var reach := 465.0 if water else 390.0
			var edge := Vector2(chosen.x, chosen.x)
			for side in [-1, 1]:
				var lip := chosen.x
				for j in 12:
					var step: float = lip + side * 39.0
					if step < a or step > b or absf(step - chosen.x) > reach:
						break
					if absf(floor_y - Land.foot(bed, step).y) > (36.0 if water else 65.0):
						break
					lip = step
				if side < 0:
					edge.x = lip
				else:
					edge.y = lip
			if edge.y - edge.x < 230:
				continue
			chosen.x = (edge.x + edge.y) * 0.5
			chosen.y = edge.y - edge.x
		fields.append(chosen)
