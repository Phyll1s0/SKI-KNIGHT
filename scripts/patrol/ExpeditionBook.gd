extends "res://scripts/patrol/PassBook.gd"

# An excursion has its own colour, hand-off points, and a way out. Joining
# them after all the old runs keeps the physical coordinates of older saves.
const Objects := preload("res://scripts/patrol/SideGoods.gd")
const Letters := preload("res://scripts/patrol/PatrolLetters.gd")
const Lines := preload("res://scripts/patrol/HighLines.gd")
# Both shoulders belong to the jump: the approach becomes the runout
# when the rider returns from the far end of the loop.
const HIGH_SPANS := {"thin_span": 1, "boot_point": 3, "hollow_aqueduct": 4, "long_gaze": 1,
	"bore_round": 1, "lee_quarry": 2, "blue_rise": 1}
const RHYTHMS := {
	"lantern_room": 3, "skiff_hold": 3, "lamp_well": 3,
	"blue_transom": 4, "weather_cock": 3,
	"blue_log": 4, "stop_box": 4, "shadow_box": 4, "return_glow": 4
}
enum Passage { CHUTE, MAIL_CAR, SKYLIGHT }
var _plate: String
var _archive: int

# These are fixed encounters, not a roll on every entry. Their flags belong
# to the room, so changing the species doesn't resurrect a cleared patrol.
func patrol(room: Dictionary, section: int, along: float, actor: String) -> void:
	assert(room.category == SIDE)
	stop(room, section, "patrol", "watch_" + room.id, "", {"actor": actor, "at": along})


func shelter(room: Dictionary, section: int, along: float) -> void:
	assert(room.category == SIDE)
	stop(room, section, "shelter", "rest_" + room.id, "", {"at": along})


func sentinel(room: Dictionary, section: int, along: float, actor: String, flag: String) -> void:
	assert(room.category == SIDE)
	stop(room, section, "guard", flag, "", {"actor": actor, "at": along, "optional": true})


# Fill the long unstaffed approaches only after fitting the doors, supplies
# and hand-authored encounters. Use room-local marks, never a runtime roll.
func staff_paths(roster: Array[String]) -> void:
	for room in routes.values():
		if room.category == DESCENT or room.width <= 7500:
			continue
		var main: bool = room.category == MAIN
		if main:
			Lines.lay(room, chapter, tile)
		if chapter >= 2 and main:
			Lines.fit_bells(room)
		var occupied: Array[float] = []
		var types: Array[String] = []
		var guards: Array[float] = []
		var sentries: Array[float] = []
		for item in room.stops:
			# Count the coffer duel, but keep it out of the saved patrol slot numbers.
			if item.has("watching"):
				sentries.append(item.place.x)
				types.append(item.actor)
				continue
			if item.kind in ["patrol", "guard", "shelter"]:
				occupied.append(item.place.x)
				types.append(item.get("actor", ""))
			if item.kind == "guard":
				guards.append(item.place.x)
		var count := 1 if room.category == HIDDEN else clampi(roundi(room.width / 7900.0), 1, 3)
		if main:
			count = 2 if chapter < 3 or not guards.is_empty() else 3
		elif not guards.is_empty():
			count = 3
		else:
			# Keep one independent encounter. Do not pad a detour with a
			# second copy of an enemy that already guards it.
			count = maxi(1, mini(count, roster.size()) - sentries.size())
		var sites := _clearings(room, main)
		while occupied.size() < count:
			var best := 0.0
			var seat := Vector3.ZERO
			for site: Vector4 in sites:
				if guards.any(func(x): return absf(x - site.x) < 4000):
					continue
				if not occupied.is_empty() and sentries.any(func(x): return absf(x - site.x) < 3000):
					continue
				var distance := minf(site.x, room.width - site.x)
				for watch in sentries:
					distance = minf(distance, absf(watch - site.x))
				for prior in occupied:
					distance = minf(distance, absf(site.x - prior))
				if distance < 1300 or occupied.any(func(x): return absf(x - site.x) < 3700):
					continue
				var score := minf(distance, 7000) + site.w
				if score > best:
					best = score
					seat = Vector3(site.x, site.y, site.z)
			if best <= 0:
				break
			var slot := occupied.size()
			var first := posmod(String(room.id).hash() + slot, roster.size())
			var actor := roster[first]
			for shift in roster.size():
				var option := roster[(first + shift) % roster.size()]
				if option not in types:
					actor = option
					break
			occupied.append(seat.x)
			types.append(actor)
			stop(room, int(seat.y), "patrol", "trail_%s_%d" % [room.id, slot], "", {"at": seat.z, "actor": actor})


# The upper handle and the old yard operate the very same drive. Keep the
# original handle for a save made above the shaft before the new cut existed.
func twin_drive(lane: Dictionary, section: int, old: Dictionary,
		hub: Dictionary, dock: int, verb: String) -> void:
	var copy := old.duplicate(true)
	copy.place = position(lane, section)
	copy.section = section
	lane.stops.append(copy)
	lane.drive_bay = copy.place.x
	var landing := section - 1
	var base_x: float = lane.sections[landing].lower.x
	# Follow the power west from the handle to the optional return.
	lane.answer = {"key": old.flag, "sills": [
		copy.place.x - (145 if chapter == 4 else 216), lerpf(copy.place.x, base_x, 0.47), base_x + 184]}
	if lane.sections[landing].act == WINCH:
		power(lane, landing, old.flag)
	else:
		channel(lane, landing, old.flag)
	relief(lane, position(lane, landing), hub, position(hub, dock), old.flag, verb)
	# A lower-station save may never have crossed the new inbound door.
	# Unbar it from inside only after the skier actually takes the lift.
	for gate in lane.ports:
		if gate.returning and not gate.lock.is_empty() and not gate.has("vent"):
			hub.ports[-1].unlatch = gate.lock
			break


# A bench needs room to stop on either side even after releasing the
# brake. Keep its surveyed height and the approach outside the landing.
# The two chimes of a letter box also need their own standing space.
func _level_workshops(room: Dictionary) -> void:
	for item in room.stops:
		if item.kind in ["guard", "patrol", "shelter", "scale"]:
			continue
		var at := stop_seat(room, item).origin
		var surface := support(room, item.place)
		var reach := 271.0 if not item.get("tune", "").is_empty() else 98.0
		if not _runs_away(surface, at.x, reach):
			continue
		var width := reach + 232
		var start := maxf(surface[0].x, at.x - width)
		var end := minf(surface[-1].x, at.x + width)
		if surface == room.ground:
			# A platform or wind shaft retains its original takeoff.
			for way in room.lifts + room.drafts:
				var x: float = way[0].x
				if x > at.x + reach + 55:
					end = minf(end, x - 44)
				elif x < at.x - reach - 55:
					start = maxf(start, x + 44)
			if not room.has("old_sills"):
				room.old_sills = []
			room.old_sills.append({"x": at.x, "width": width, "surface": surface})
			room.ground = _footing(surface, at, reach, start, end)
			continue
		for deck in room.decks:
			if surface != deck.surface:
				continue
			if not deck.has("former_surface"):
				deck.former_surface = surface.duplicate()
			var bed := _footing(surface, at, reach, start, end)
			surface.clear()
			surface.append_array(bed)
			break


# Blend into the old profile without shaving off a far lip. Use the
# same surface array for the bridge, its collision and the map.
static func _footing(path: PackedVector2Array, at: Vector2, reach: float, start: float, end: float) -> PackedVector2Array:
	var bed := PackedVector2Array()
	for point in path:
		if point.x < start:
			bed.append(point)
	var west := Land.foot(path, start)
	var east := Land.foot(path, end)
	var left := at + Vector2.LEFT * reach
	var right := at + Vector2.RIGHT * reach
	if left.x - start < 34:
		bed.append(Vector2(start, at.y))
	else:
		for t: float in [0, 0.25, 0.50, 0.75, 1.0]:
			var point := west.lerp(left, t)
			point.y = lerpf(west.y, at.y, lerpf(t, smoothstep(0.0, 1.0, t), 0.24))
			bed.append(point)
	if end - right.x < 34:
		bed.append(Vector2(end, at.y))
	else:
		for t: float in [1.0, 0.75, 0.50, 0.25, 0]:
			var point := east.lerp(right, t)
			point.y = lerpf(east.y, at.y, lerpf(t, smoothstep(0.0, 1.0, t), 0.24))
			bed.append(point)
	for point in path:
		if point.x > end:
			bed.append(point)
	return bed


static func _runs_away(surface: PackedVector2Array, x: float, reach: float) -> bool:
	for j in range(1, surface.size()):
		if surface[j - 1].x >= x + reach:
			break
		if surface[j].x <= x - reach:
			continue
		if absf((surface[j] - surface[j - 1]).normalized().y) > 0.078:
			return true
	return false


func fit_side_bells() -> void:
	const Prints := preload("res://scripts/patrol/SnowPrints.gd")
	for room in routes.values():
		_level_workshops(room)
		# A skylight sits on the blend out of the workbench. Its old
		# height can be just below the new deck. Seat both the physical
		# door and its surveyed point on the finished landing.
		for gate in room.ports:
			if not gate.get("skylight", false):
				continue
			var rim := support(room, gate.place)
			gate.place = Land.foot(rim, gate.place.x)
			for exit in room.exits:
				if exit.get("earned_descent", false) and exit.target_room == gate.target:
					exit.position = room.origin + gate.place
		# Keep the district's facade choices, but record the actual panorama
		# once all the arches have been paired.
		if Prints.VISTAS.has(room.id):
			room.sky = "%s_hollows.webp" % Prints.VISTAS[room.id][0]
		if Lines.SPURS.has(room.id) or (chapter > 1 and room.category == SIDE):
			Lines.fit_bells(room)
		preload("res://scripts/patrol/SideContours.gd").lay(room)
		preload("res://scripts/patrol/PrintSlopes.gd").lay(room)
	preload("res://scripts/patrol/SideContours.gd").weave(self)
	preload("res://scripts/patrol/SpineWeave.gd").weave(self)
	preload("res://scripts/patrol/ReturnTrain.gd").plan(self)
	preload("res://scripts/patrol/LampRoad.gd").install(self)


# A visitor on the far side cannot release the return catch.
func instrument_pass(a: Dictionary, here: Vector2, b: Dictionary, there: Vector2, key: String, art: int) -> void:
	connect_landings(a, here, b, there, key, key + "_return")
	for room in [a, b]:
		room.ports[-1].instrument = art
		room.exits[-1].kind = "shortcut"
		room.exits[-1].concealed_valve = true


func _clearings(room: Dictionary, main := false) -> Array[Vector4]:
	var sites: Array[Vector4] = []
	for i in room.sections.size():
		var bend_data: Dictionary = room.sections[i]
		if bend_data.has("signal") or bend_data.has("lower") or bend_data.has("steps") or bend_data.has("bridge"):
			continue
		# Keep the hammer's swing and its approach clear of automatic patrols.
		if not main and chapter == 4 and bend_data.act in [DIVE, SHEPHERD, HANDOFF]:
			continue
		var obstacles: Array = []
		match bend_data.act:
			POSTS: obstacles = [0.24, 0.5, 0.76]
			FIR, CREST: obstacles = [0.46]
			CARVE, RUSH, GLIDE, HEADWIND: obstacles = [0.24, 0.76]
			DIVE: obstacles = [0.22, 0.74]
			TORCH: obstacles = [0.29, 0.76]
			SHEPHERD, HANDOFF: obstacles = [0.5]
			DRUM: obstacles = [0.33, 0.68]
		var marks := [0.12, 0.18, 0.32, 0.4, 0.5, 0.6, 0.68, 0.82, 0.88]
		if main or room.has("assignment"):
			marks.append_array([0.05, 0.10, 0.36, 0.45, 0.55, 0.64, 0.90, 0.95])
		for t: float in marks:
			if bend_data.has("rise") and absf(bend_data.rise.x - t * bend_data.length) < 410:
				continue
			if obstacles.any(func(u): return absf(u - t) * bend_data.length < 305):
				continue
			var foot := base(room, i, t)
			if bend_data.has("strip") and absf(bend_data.strip - foot.x) < 640:
				continue
			if Lines.SPURS.has(room.id) and absf(foot.x - Lines.SPURS[room.id]) < 950:
				continue
			if room.has("high_span"):
				var crossing: PackedVector2Array = room.high_span
				if foot.x > crossing[0].x - 1650 and foot.x < crossing[-1].x + 1650:
					continue
			# The two abbey mills cast their lines toward each other. Leave
			# the turn and its approach clear of a gust from directly above.
			if main and chapter == 3 and room.run.banks.size() == 2 and absf(foot.x - room.run.center) < 1040:
				continue
			if main and room.run.banks.any(func(s): return absf(s[0].x - foot.x) < 430 or absf(s[-1].x - foot.x) < 420):
				continue
			var space := 3000.0
			for obj in room.ports + room.stops:
				space = minf(space, absf(foot.x - obj.place.x))
			# Leave a braking runout and a clear radius for the operating handle.
			if room.has("drive_bay") and absf(foot.x - room.drive_bay) < 2390:
				continue
			if space < 1200:
				continue
			var rise := 0.0
			for dx in [-170, -85, 85, 170]:
				rise = maxf(rise, absf(Land.foot(room.ground, foot.x + dx).y - foot.y))
			if rise < 26:
				sites.append(Vector4(foot.x, i, t, 0.4 * space - 80 * rise))
	return sites

func watched_purse(room: Dictionary, section: int, along: float, coins: int,
		actor: String, offset: float) -> void:
	var box := strongbox(room, section, along, coins)
	box.sentry = "sentry_" + room.id
	var x: float = box.place.x + STOP_SHIFT + offset
	stop(room, section, "patrol", box.sentry, "",
		{"actor": actor, "watching": box.flag, "place": Land.foot(room.ground, x)})


func strongbox(room: Dictionary, section: int, along: float, coins: int,
		tune := "", heading := "", message := "") -> Dictionary:
	var flag: String = ("twin_" if not tune.is_empty() else "purse_") + room.id
	var box := stop(room, section, "cache", flag, heading,
		{"at": along, "gold": coins, "tune": tune, "letter": message})
	if not tune.is_empty() and RHYTHMS.has(room.id):
		var notes := PackedFloat32Array()
		for back in range(RHYTHMS[room.id] - 1, -1, -1):
			notes.append(box.place.x + STOP_SHIFT - 545.0 - back * 620.0)
		box.notes = notes
		room.score = Vector2(notes[0] - 240, box.place.x + STOP_SHIFT + 375)
	return box


func season(plate: String, backdrop: int) -> void:
	_plate = plate
	_archive = backdrop

func reach(id: String, label: String, station: Vector2, sky: int, bends: Array, secret := false) -> Dictionary:
	var route := trail(id, label, station, _archive if sky < 0 else sky, bends, HIDDEN if secret else SIDE)
	if HIGH_SPANS.has(id):
		route.high_span = route.sections[HIGH_SPANS[id]].bridge
	if sky < 0:
		route["print"] = _plate
	route.assignment = _plate
	return route

func link(a: Dictionary, b: Dictionary, from := RIGHT, to := LEFT, flag := "", hint := "", back := "") -> void:
	if a.category == MAIN and not b.hidden and from >= 0 and not a.sections[from].has("landing"):
		preload("res://scripts/patrol/SpineWeave.gd").raise_mouth(a, from, tile)
	var detail := {} if hint.is_empty() else {"hint":hint}
	connect_route(a,from,b,to,flag,back,detail)
	# Mark both ends of the first crossing, never an exit unlocked from inside.
	if not a.has("assignment") and b.has("assignment"):
		a.ports[-1].trailhead = b.assignment
		b.ports[-1].trailhead = b.assignment
	elif a.has("assignment") and not b.has("assignment"):
		a.ports[-1].return_line = a.assignment
		b.ports[-1].return_line = a.assignment
	elif a.has("assignment") and b.has("assignment") and not (a.hidden or b.hidden):
		# One facade for both mouths. Two ways out of the same room must
		# never look identical. Unmarked rock still hides the secret passages.
		var designs := 10 if chapter == 1 else 4
		var first_design := artwork.find(b.sky)
		for offset in designs:
			var slot := (first_design + offset) % designs
			if (a.ports + b.ports).any(func(p): return p.get("facade", -1) == slot):
				continue
			a.ports[-1].facade = slot
			b.ports[-1].facade = slot
			break

func relay(r: Dictionary, i: int, key: String, art: int, verb: String, options := {}) -> Dictionary:
	var detail := {"object":art,"verb":verb}
	detail.merge(options,true)
	var item := stop(r,i,"relay",key,"",detail)
	if item.has("story"):
		collectables[key] = r.id
	return item

func reward(r: Dictionary, i: int, art: int, verb: String, title: String, words: String, needs: Array, hint: String) -> void:
	var item := relay(r,i,_plate,art,verb,
		{"story":words, "paper":"山景", "requires":needs, "hint":hint, "finish":true})
	item.label = title

func dispatch(r: Dictionary, i: int, flag: String, goal: String, cargo: int, verb: String) -> void:
	relay(r,i,flag,cargo,verb,{"dispatch":goal})

# A failed fitting can reveal a two-way service passage. The far sill is
# below the workbench, so the original climb and the part are still required.
func relief(here: Dictionary, lip: Vector2, there: Dictionary, foot: Vector2, latch: String,
		verb: String, return_latch := "") -> void:
	connect_landings(here, lip, there, foot, latch, latch if return_latch.is_empty() else return_latch)
	for room in [here, there]:
		room.ports[-1].vent = verb
		room.ports[-1].return_line = here.get("assignment", "")
		room.exits[-1].kind = "shortcut"
		room.exits[-1].concealed_valve = true


func recall(here: Dictionary, bench: Dictionary, there: Dictionary, part: Dictionary, verb: String) -> void:
	assert(here.stops.has(bench) and there.stops.has(part))
	assert(here.get("assignment", "") == there.get("assignment", ""))
	# Tuck the return into the previous step, in view of the hands at the bench.
	# Land.span crowns a deck above its centre anchor, like the top step.
	var lip: Vector2 = here.sections[bench.section].steps[-2] + Vector2.UP * 6.0
	bench.opens = part.flag + "_relief"
	bench.recall = {"room": there.id, "missing": part.flag}
	relief(here, lip, there, base(there, part.section, 0.108), bench.opens, verb)


func signal_run(r: Dictionary, i: int, flag: String, pace: float) -> void:
	var section: Dictionary = r.sections[i]
	assert(section.act in [POSTS,CARVE,GLIDE,RUSH,DRUM])
	section.signal = flag
	section.pace = pace

func join(r: Dictionary, i: int, target: Dictionary, unlock: String, needs: Array, hint: String, art: int) -> void:
	relay(r,i,unlock,art,"启程",{"requires":needs,"hint":hint})
	link(r,target,RIGHT,LEFT,unlock,hint)

func carillon(r: Dictionary, i: int, flag: String, tone: int) -> void:
	assert(r.sections[i].act == DRUM)
	signal_run(r,i,flag,0)
	r.sections[i].tone = tone

func scale_stop(r: Dictionary, i: int, flag: String, cargo: String) -> void:
	stop(r,i,"scale",flag,"",{"needs":cargo})

# Keep the outer feet seated on the approach. Change the snow, wind launch,
# chart and scoring together by giving them the same two cut banks.
func leap(r: Dictionary, i: int, flag: String, gap: int, left: int, right_rise: int) -> void:
	var ridge: Dictionary = r.sections[i]
	assert(ridge.act == TRAVERSE)
	var old: PackedVector2Array = ridge.bridge
	var face := old.duplicate()
	var middle := (old[2].x + old[3].x) * 0.5
	face[2] = Vector2(middle - gap * 0.5, old[2].y - left)
	face[3] = Vector2(middle + gap * 0.5, old[3].y - right_rise)
	# Keep the last stride below the transition to uphill walking.
	# A high shoulder can otherwise bleed off a full run-up on return.
	face[1].y = face[2].y + minf(30, (face[2].x - face[1].x) * 0.057)
	face[4].y = face[3].y + minf(30, (face[4].x - face[3].x) * 0.057)
	for deck in r.decks:
		if deck.surface == old.slice(0, 3) or deck.surface == old.slice(3):
			deck.former_surface = deck.surface
			deck.surface = face.slice(0, 3) if deck.surface[0].x < middle else face.slice(3)
	ridge.bridge = face
	ridge.leap = flag
	var vistas: PackedVector2Array = r.get("vistas", PackedVector2Array())
	for side in [2, 3]:
		vistas.append(face[side] + Vector2.UP * 138)
	r.vistas = vistas


# Finish high, leave on skis, and come back to the trunk ahead of the next
# decision. A shortcut cannot open from below until it has been skied.
func run_home(
	id: String, title_text: String, station: Vector2, key: String,
	source: String, target: String, landing: int, bends: Array
) -> void:
	var high: Dictionary = routes[source]
	var low: Dictionary = routes[target]
	var run := trail(id, title_text, station, 0, bends, DESCENT)
	run.assignment = key
	var lip := _return_lip(high, key)
	connect_landings(high, lip, run, base(run, LEFT), key)
	connect_landings(run, base(run, RIGHT), low, base(low, landing, 0.62), "", key + "_cutback")
	for mouth in [high.ports[-1], low.ports[-1]]:
		mouth.chute = true
		mouth.deep = false
	high.ports[-1].downhill = true
	run.ports[-1].downhill = true


# Only the upper exit exists. The player can still take the old two-way
# tunnels, but finishing this mechanism also opens a clean line to the fork.
func run_to_fork(
	source: Dictionary, key: String, fork: Dictionary, drop: Vector2, way := Passage.CHUTE
) -> void:
	# Keep the opening shutter in view while the skier is still at the prize.
	var launch := _return_lip(source, key, 278.0 if way == Passage.SKYLIGHT else 368.0)
	# Plates already persist as journal entries, including on old saves.
	var latch := key
	for item in source.stops:
		if item.flag == key and item.kind == "plate":
			latch = StoryLogManager.get_read_flag(key)
	var gate := _connection(source, launch, fork, drop, latch)
	match way:
		Passage.MAIL_CAR:
			gate.tram = true
			gate.hint = "袋架空着。"
		Passage.SKYLIGHT:
			gate.skylight = true
			gate.returning = true
		Passage.CHUTE:
			gate.chute = true
			gate.downhill = true
	var exit: Dictionary = source.exits[-1]
	exit.kind = "shortcut"
	exit.earned_descent = true


func _return_lip(high: Dictionary, key: String, offset := 368.0) -> Vector2:
	for item in high.stops:
		if item.flag != key:
			continue
		var here: Vector2 = item.place
		for deck in high.decks:
			var snow: PackedVector2Array = deck.surface
			if here.x < snow[0].x or here.x > snow[-1].x:
				continue
			if absf(Land.foot(snow, here.x).y - here.y) > 18:
				continue
			if snow[-1].x < here.x + 480:
				var end := here + Vector2(565, 52)
				snow.append_array(Land.span(snow[-1], end).slice(1))
				deck.surface = snow
				_runout(high, end, 1)
			return Land.foot(snow, here.x + offset)
	assert(false, "No upper landing for " + key)
	return Vector2.INF
