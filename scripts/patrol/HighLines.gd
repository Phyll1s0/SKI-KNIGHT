extends RefCounted

const Land := preload("res://scripts/patrol/Relief.gd")
const Book := preload("res://scripts/patrol/PassBook.gd")

# Section numbers refer to surveyed bends, never room creation order. The first
# post road already has a timber viaduct and its own medicine landing.
const BENDS := {
	"post_yard": 5, "timber_cut": 3, "turn_basin": 2, "sled_shop": 1,
	"post_incline": 0, "forage": 4, "wind_fir": 6, "white_mail": 5,
	"rime_tail": 4, "horsehead": 2, "shingle": 3, "flood_lamp": 3, "standpipe": 1,
	"head_gate": 1, "wheel_loft": 3, "spill_ice": 4, "rime_flume": 5, "vent_gorge": 3, "loop_pool": 5, "silt_mouth": 2,
	"nunatak": 3, "weather_tower": 4, "lee_breach": 3, "slack_hall": 3, "wind_vane_room": 1,
	"canvas_gully": 4, "window_return": 1, "sail_spindle": 3, "wind_clutch": 3, "storm_walk": 6,
	"singing_roof": 2, "wake_arch": 1,
	"chime_shore": 2, "empty_cage": 0, "east_bearings": 3, "hearth_bend": 4, "tooth_cut": 2,
	"ladle_yard": 1, "gear_fall": 1, "clockwell": 2, "chain_drum": 3, "undertone": 2, "strike_walk": 2,
	"upstroke": 5, "drawbar": 3,
	"eastern_halo": 0, "ring_seat": 5, "blue_ladder": 6, "meridian": 5, "pale_caldera": 5,
	"last_orbit": 1, "dawn_scope": 2, "shadow_cup": 3, "brass_ridge": 0, "east_eye": 1,
	"axle_ledge": 1, "crossbeam": 2, "wane_dock": 3
}
const VAULTS := {
	"turn_basin": 195, "forage": 180, "white_mail": 218, "weather_tower": 230,
	"canvas_gully": 248, "singing_roof": 242, "wake_arch": 266, "empty_cage": 225,
	"clockwell": 248, "upstroke": 257, "blue_ladder": 257, "pale_caldera": 252,
	"dawn_scope": 225, "wane_dock": 268
}
const MILL_OFFSET := 325.0
const SCORES := {"eastern_halo": 170.0, "shadow_cup": 195.0, "axle_ledge": 215.0}
# Lower snow line approaches. Do not put another rung of the puzzle in
# front of a coffer, or pull a skier through a landing or a pickup.
const SPURS := {
	"lantern_crane": 4450, "rope_floor": 5750, "blue_pith": 1850, "bell_cap": 7350,
	"red_pool": 12000, "amber_watch": 14100,
	"fold_closet": 3000, "folded_wing": 9850, "iris_slit": 10650,
	"long_gaze": 19000, "lens_cell": 15650,
}


static func lay(room: Dictionary, chapter: int, tile: int) -> void:
	if room.id == "fir_line":
		room.run = {"center": 18450.0, "span": 1940.0, "banks": [room.sections[5].high_run]}
		return
	var seg: Dictionary = room.sections[BENDS[room.id]]
	var length: float = minf(seg.length - 660.0, 3240.0)
	if room.id in ["ring_seat", "shadow_cup"]:
		# Touch the level shoulders outside the twin ridges on this bend.
		length = seg.length - 320.0
	var left: float = seg.mid - length * 0.5
	if room.id == "ring_seat":
		# Leave the descending flue steps intact. The last one reaches
		# beyond this bend: put the wind lip in the open snow past it.
		left += 210
		length -= 210
	var banks: Array[PackedVector2Array] = []
	var laps := 3 if SCORES.has(room.id) else (2 if chapter == 2 or VAULTS.has(room.id) else 1)
	var gap: float = SCORES.get(room.id, VAULTS.get(room.id, 304.0))
	var width := (length - gap * (laps - 1)) / laps
	var arc := _crest(room.ground, left, length, seg.shape, laps)
	for i in laps:
		var start := left + i * (width + gap)
		var end := start + width
		var piece := PackedVector2Array([Land.foot(arc, start)])
		for p in arc:
			if p.x > start + 8 and p.x < end - 8:
				piece.append(p)
		piece.append(Land.foot(arc, end))
		if chapter == 3 and laps == 2:
			# Leave a short level seat below each spindle. The approach
			# on either side is still a slope, but a skier waiting for the
			# cloth to open can reverse here without a carving lesson.
			var seat := Land.foot(piece, end - MILL_OFFSET if i == 0 else start + MILL_OFFSET)
			for p in piece.size():
				var grade := smoothstep(86.0, 310.0, absf(piece[p].x - seat.x))
				piece[p].y = lerpf(seat.y, piece[p].y, grade)
		var deck := {"surface": piece, "tile": tile, "fast": true}
		if room.id == "weather_tower":
			# Keep the red silk and both mill seats at their original height.
			# Open the low shoulders so a passing helmet clears the stonework.
			deck.former_surface = piece.duplicate()
			var wheel := end - MILL_OFFSET if i == 0 else start + MILL_OFFSET
			for p in piece.size():
				piece[p].y -= 74.0 * smoothstep(234, 677, absf(piece[p].x - wheel))
		banks.append(piece)
		room.decks.append(deck)
	var span := clampf(length * 0.76, 1400.0, 2180.0)
	room.run = {"span": span, "center": left + length * 0.5, "banks": banks}
	if chapter == 2:
		var crack := PackedVector2Array([banks[0][-1], banks[1][0]])
		room.decks.append({"surface": crack, "tile": tile, "fracture": true})
	elif SCORES.has(room.id):
		room.rim = banks
		room.practice_phrase = true


# Take a smooth lap over the snow rather than rendering a second copy of
# its contour. Limit both approaches so either end can be skied in reverse.
static func _crest(bed: PackedVector2Array, left: float, length: float, shape: int, laps: int) -> PackedVector2Array:
	var spine := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		var pt := Land.foot(bed, left + length * t)
		var lift := (60.0 if laps == 3 else 147.0) + 21.0 * cos(t * TAU + shape)
		pt.y -= 55.0 + lift * smoothstep(0.115, 0.41, minf(t, 1 - t))
		spine.append(pt)
	for direction in [1, -1]:
		for k in range(1, spine.size()):
			var i: int = k if direction == 1 else spine.size() - k - 1
			# A fast skier travels over 700 px in a single jump. Soften the
			# shoulders beyond each gap, not the game's fall-damage rule.
			var edge: int = mini(i, i - direction)
			var slope := 0.34
			if laps == 2 and edge >= 3 and edge <= 8:
				slope = 0.174
			elif laps == 3 and edge >= 1 and edge <= 10:
				slope = 0.155
			var step := length / 12.0 * slope
			spine[i].y = minf(spine[i].y, spine[i - direction].y + step)
	var smooth := PackedVector2Array([spine[0]])
	Land.append_grade(smooth, spine)
	return smooth


# Ring on the approach, not at the summit. Avoid timed signals, landing
# sockets and banks that already offer another way up.
static func fit_bells(room: Dictionary) -> void:
	if SPURS.has(room.id):
		var x: float = SPURS[room.id]
		for seg in room.sections:
			var offset: float = x - seg.start
			if offset >= 0 and offset < seg.length:
				seg.rise = Vector2(offset, offset + 1160)
				return
	var bells := 0
	var last := -INF
	for seg in room.sections:
		if seg.has("signal") or seg.has("steps") or seg.has("lower") or seg.has("bridge") or seg.act == Book.DRUM:
			continue
		if room.has("run") and is_equal_approx(seg.mid, room.run.center):
			continue
		var best := 98.0
		var rise := Vector2.ZERO
		for offset in range(180, int(seg.length) - 620, 160):
			var x: float = seg.start + offset
			# Keep the first storm bell on the actual slope, clear of the
			# return car. Other rooms keep their original hook candidates.
			if room.id == "storm_walk" and absf(x - room.switchback.low.x) < 170:
				continue
			if x - last < 5200 or (room.stops + room.ports).any(func(p): return absf(p.place.x - x) < 420):
				continue
			var end: float = minf(seg.length - 80, offset + 1120)
			var height := Land.foot(room.ground, x).y - Land.foot(room.ground, seg.start + end).y
			if height > best:
				best = height
				rise = Vector2(offset, end)
		if best > 98.0:
			seg.rise = rise
			last = seg.start + rise.x
			bells += 1
			if bells == 2:
				break


# The two flues have an inner step for short turns. A fast board sails
# above it, so catch it one level higher, beyond the shaft. Coordinates
# are direction, then (distance out, drop) from the real launch edge.
const SNOW_FANS := {
	"return_glow": [-1, 378, 155, 460, 150, 614, 142, 744, 149],
	"crossbeam": [1, 380, 155, 460, 150, 565, 131, 706, 153],
}


static func fit_snow_fan(room: Dictionary) -> void:
	if not SNOW_FANS.has(room.id):
		return
	var plan: Array = SNOW_FANS[room.id]
	var way: int = plan[0]
	for bend in room.sections:
		if bend.act != Book.FLUE or not bend.has("return_step"):
			continue
		for index in room.decks.size():
			var deck: Dictionary = room.decks[index]
			var shelf: PackedVector2Array = deck.surface
			var site: Vector2 = bend.landing
			if site.x < shelf[0].x or site.x > shelf[-1].x or Land.foot(shelf, site.x).distance_to(site) > 2:
				continue
			var lip := shelf[-1 if way > 0 else 0]
			var knots := PackedVector2Array()
			for k in range(1, plan.size(), 2):
				knots.append(lip + Vector2(way * plan[k], plan[k + 1]))
			if way < 0:
				knots.reverse()
			# Set the outer arch on the valley before the short step is
			# painted in front. Their small overlap cannot carry a whole pier.
			var bank := PackedVector2Array([knots[0]])
			Land.append_grade(bank, knots)
			# Lengthen the inner shoulder for a rider restarting at the lip.
			# Keep its outer end fixed and the toe 2 px clear of
			# the 78 px half-width of the wind column.
			var step: PackedVector2Array = bend.return_step.surface
			var inner := 0 if way > 0 else -1
			step[inner] = Vector2(bend.upper.x + way * 80.0, step[inner].y)
			# Flatten the one-pixel drift across the crown. The near-flat
			# diagonal could break floor contact for two ticks under braking.
			step[1].y = step[2].y
			bend.return_step.surface = step
			room.decks.insert(index + 1, {"surface":bank, "tile":deck.tile, "fold":true})
			# Carry a turn just beyond the one-way rim, even if the skier
			# releases jump there. Keep the rim, ramp and braking marks fixed.
			for column in room.drafts:
				if column[0] == bend.lower:
					column[1] += Vector2.UP * 96.0
			room.snow_fan = {"outer":bank, "shelf":shelf, "lip":lip, "way":way, "inlet":bend.lower}
			return
