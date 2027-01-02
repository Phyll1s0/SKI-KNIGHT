extends "res://scripts/systems/SurveyWing.gd"

const Book := preload("res://scripts/patrol/PassBook.gd")
const Timber := preload("res://scripts/patrol/Timber.gd")
const Works := preload("res://scripts/patrol/MountainWorks.gd")
const Gate := preload("res://scripts/patrol/RidgeDoor.gd")
const Relic := preload("res://scripts/systems/TrailRelics.gd")
const Art := preload("res://scripts/systems/AlpineStructures.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Lantern := preload("res://scripts/systems/PassLantern.gd")
const Slate := preload("res://scripts/systems/WindwardSlate.gd")
const Prints := preload("res://scripts/patrol/SnowPrints.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const District := preload("res://scripts/patrol/SnowDistricts.gd")
const Wake := preload("res://scripts/patrol/TrailWake.gd")
const Depth := preload("res://scripts/patrol/PassDepth.gd")
const Brass := preload("res://scripts/systems/ChoirBrass.gd")
const Duet := preload("res://scripts/patrol/GongEcho.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")

var route: Dictionary
var book: Book
var marks := {}
var gates := {}
var actors := {}
var activities: Array[Dictionary] = []
var arch_mills: Array[Wake] = []
var carriages: Dictionary = {}
var lamps: Array[Node2D] = []
var dispatch: Sprite2D
var dispatch_flag: Sprite2D
const Harness := preload("res://scripts/patrol/MailHarness.gd")
var harness: Harness
var loading_bay := 0.0


static func snowline(outline: PackedVector2Array) -> StaticBody2D:
	var floor_body := StaticBody2D.new()
	floor_body.name = "Snowline"
	var surface := CollisionPolygon2D.new()
	# A chain of independent line contacts can snag the forward ski at an
	# exact shared vertex. Keep the bed solid beneath the continuous profile.
	surface.polygon = outline
	floor_body.add_child(surface)
	return floor_body


func build(parent: Node2D, travel: Book, record: Dictionary) -> void:
	world = parent
	book = travel
	route = record
	view = route.rect
	ground = route.ground
	name = route.id
	position = view.position
	rider = world.get_node("Player")
	world.add_child(self)
	# Drop the old room. PlatePass registers each fixed deck as it
	# installs its collider, once, including the original high road.
	rider.snow_contact.set_shelves([], global_transform)
	sky = Sprite2D.new()
	if route.category == Book.DESCENT:
		sky.texture = Prints.return_view(book.chapter)
	elif route.has("print"):
		sky.texture = Prints.develop(route.print)
	else:
		sky.texture = Prints.panorama(route)
		sky.flip_h = route.get("look_back", false)
	sky.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sky.z_index = -12
	sky.modulate = Color("#c1d2df")
	if _under_cover():
		# A close interior needs less overscan than a distant skyline.
		sky_margin = Vector2(250, 110)
		sky.modulate = Color("#abbccf")
	elif route.sky == "outbound_pairs.webp":
		sky_margin = Vector2(305, 105)
	elif book.chapter == 4:
		# Keep the vault of the cavern in view even on the valley floor.
		sky_margin = Vector2(395, 55)
		sky.modulate = Color("#94c0da")
	if Prints.VISTAS.has(route.id):
		# Leave the crowns of the pendulum, kites and sighting rings visible.
		sky_margin = Vector2(300, 34)
		if route.id in ["two_meridians", "sky_stair", "ebb_chime", "spout_run"]:
			# Push the distant rings and sails behind their working counterparts.
			sky.modulate = Color("#91a6c9")
	if route.id == "fir_line":
		# Keep the painted mail cable clear of the foreground letter box.
		sky_focus = Vector2(0.0, 0.38)
	if route.id == "white_mail":
		sky_margin = Vector2(420, 94)
		sky_focus = Vector2(-0.13, -0.28)
		sky.modulate = Color("#c9d2da")
	elif route.id == "loop_pool":
		sky_margin = Vector2(320, 119)
		sky_focus = Vector2(0.18, -0.035)
		sky.modulate = Color("#b7d7ec")
	if route.id == "lantern_tarn":
		# Keep the lantern's feet and lake edge above the near bank.
		sky_margin = Vector2(360, 176)
		sky_focus = Vector2(-0.072, 0.386)
	elif route.id == "night_green":
		sky_margin = Vector2(596, 153)
		sky_focus = Vector2(-0.53, 0.03)
		sky.modulate = Color("#9ab3cb")
	if route.id == "morning_glass":
		# Give the golden stars a patch of dawn above the snow. The
		# previous peak sat squarely behind the point of focus.
		sky_margin = Vector2(300, 325)
		sky_focus = Vector2(-0.24, -0.315)
	elif route.id == "evening_glass":
		sky_margin = Vector2(300, 123)
		sky_focus = Vector2(-0.19, -0.17)
	if route.id == "weather_tower":
		sky_margin = Vector2(480, 135)
		sky.modulate = Color("#bed0e3")
	if route.id == "blue_rise":
		# Keep the distant blue streamer clear of the takeoff pennant.
		sky_focus = Vector2(0.404, 0.19)
	elif route.id == "old_mark":
		sky_focus = Vector2(-0.372, 0)
	elif route.id == "crossing_ears":
		sky_focus = Vector2(-0.26, -0.12)
	if route.id == "ring_seat":
		sky_margin = Vector2(420, 142)
	if route.id == "return_glow":
		sky_margin = Vector2(240, 36)
		sky.modulate = Color("#d6dcf3")
	if route.id == "wane_dock":
		# Keep the crescent above the hinge, clear of the upper crop.
		sky_focus = Vector2(0, -0.094)
	if route.id == "blue_log":
		# Keep the ore buckets on their own cable, clear of the stamp
		# at arm's length. Crop inside the texture at every view size.
		sky_margin = Vector2(325, 246)
		sky_focus = Vector2(0.265, 0.59)
	if route.id == "sun_tapper":
		# Keep the foreground mallet out of the silhouette of the great
		# bell, including when viewed from the water below the stand.
		sky_margin = Vector2(844, 143)
		sky_focus = Vector2(-0.54, -0.21)
	elif route.id == "melt_nave":
		sky_margin = Vector2(530, 135)
		sky_focus = Vector2(0.27, 0.0)
	elif route.id == "eclipse_room":
		sky_margin = Vector2(275, 104)
		sky_focus = Vector2(0.12, 0.12)
	if book.chapter == 1 and route.id in ["sled_shop", "post_incline"]:
		sky.modulate = Color("#94acc4")
	add_child(sky)
	preload("res://scripts/effects/PassingCrags.gd").dress(self)
	_rock = Land.bedrock(ground)
	var floor_body := snowline(_rock)
	var fold: Dictionary = route.get("switchback", {})
	for x: float in [0.0, route.width]:
		var face := CollisionShape2D.new()
		var wall := RectangleShape2D.new()
		# Keep both ski tips inside the view even with a held jump. The
		# rock face borders this shaft only, not the open end of the pass.
		var shadow: bool = not fold.is_empty() and not fold.down and not fold.mail \
				and (x > 0) == (fold.side > 0)
		wall.size = Vector2(214 if shadow else 42, Land.HEIGHT * 2)
		face.position = Vector2(x, Land.HEIGHT * 0.5)
		face.shape = wall
		floor_body.add_child(face)
		if shadow:
			var crop := Slate.NEEDLE if book.chapter == 5 else Slate.ICE
			Slate.bed(self, fold.near, x, crop, 302, x == 0)
		if book.chapter == 5:
			Slate.bed(self, ground, x, Slate.NEEDLE, 241, x == 0)
		elif book.chapter == 4:
			Slate.bed(self, ground, x, Slate.ICE, 314, x == 0)
		else:
			_ridge_end(Land.foot(ground, x), x > 0, 1)
	add_child(floor_body)
	_lowlands.append(ground)
	for deck in route.decks:
		if deck.has("balance"):
			continue # The hanging step gains a collider when its chain settles.
		if deck.has("ferry"):
			preload("res://scripts/patrol/FrozenFerry.gd").install(self, rider, deck, route.name)
		elif deck.has("fracture"):
			_patch_ice(deck.surface)
		else:
			_build_sill(deck)
	if route.id == "fir_line":
		Timber.pine_cut(self, route)
	var bank := Snow.past_frame(_rock, route.width) if book.chapter in [1, 4, 5] else _rock
	var cutaway := Snow.side_route(book.parent_map, bank, shelves, -3)
	if book.chapter == 5:
		var tint := Color("#c1c8ed")
		if route.sky == "crown_daybreak.webp":
			tint = Color("#ffe2d1")
		elif route.get("sunward", false):
			tint = Color("#edd4e0")
		elif route.sky == "alpenglow.webp":
			tint = Color("#d7ccee")
		cutaway.material.set_shader_parameter("rock_tint", tint)
	add_child(cutaway)
	for pair in route.lifts:
		var crossing := not is_equal_approx(pair[0].x, pair[1].x)
		var shore := not crossing and book.chapter == 2 and route.has("loft")
		var post: bool = fold.get("mail", false) and pair[0] == fold.heel
		var car := _lift("Counterweight" if crossing else "Funicular", pair[0], pair[1],
				pair[2] if pair.size() > 2 else "", post, shore)
		# Two different cables in the same room can share the power switch.
		carriages[pair[0]] = car
		if post or (not fold.is_empty() and pair.size() > 2 and pair[2] == fold.flag):
			car.wait_for_release = not post
			car.wait_for_exit = true
			if post:
				preload("res://scripts/patrol/PostBuffer.gd").new().mount(
						self, rider, ground, fold.heel.x, fold.side, "", false, car)
			car.speed = 315.0
		if shore and route.has("weir"):
			car.wait_for_release = true
		if crossing:
			car.speed = 626.0
			car.upper_station_offset = 112.0
			car.wait_for_exit = route.id == "lantern_crane"
		elif not shore:
			# Both legs need snow. The first ray hit at 132 px can leave
			# the near foot hanging over the 98 px shaft.
			for dx in [168.0, -168.0]:
				if _support(pair[1] + Vector2.RIGHT * dx) != ground:
					car.upper_station_offset = dx
					break
	for pair in route.drafts:
		var rise: float = pair[0].y - pair[1].y
		# Allow the skier to keep leaning into the wall until the turn.
		var bend: bool = not fold.is_empty() and pair[0] == fold.heel
		var draft := _draft("Thermal", pair[0], rise, 525 if rise < 410 else 582, 350.0 if bend else 156.0)
		if route.has("snow_fan") and pair[0] == route.snow_fan.inlet:
			draft.spill = route.snow_fan.lip.y - pair[1].y
		if bend:
			var snow := draft.get_node("ColumnVisual") as ColorRect
			snow.material = snow.material.duplicate()
			snow.material.set_shader_parameter("strength", 1.86)
		if pair.size() > 2:
			var sync := _steer_air.bind(draft, pair[2])
			GameManager.story_flag_changed.connect(sync)
			_steer_air(pair[2], GameManager.has_story_flag(pair[2]), draft, pair[2])
	# This hidden room can also be reached from the white corridor.
	# Offer that known way back until the other recess is discovered.
	var via_corridor: bool = (route.id == "moon_eye"
		and GameManager.has_story_flag("home_reflection")
		and GameManager.is_room_discovered(world.scene_file_path, "drift_quiet")
		and not GameManager.is_room_discovered(world.scene_file_path, "shadow_box"))
	for port in route.ports:
		if not port.has("coach") and not port.has("tram") and not port.has("vent") and not port.has("instrument"):
			_buttress(port)
		var gate := Door.instantiate()
		gate.set_script(Gate)
		var entrance: String = port.get("lamp", port.target)
		gate.name = "Door_" + entrance
		gate.position = port.place
		gate.rider = rider
		gate.connection = port
		if via_corridor and port.target in ["shadow_box", "drift_quiet"]:
			gate.connection = port.duplicate()
			gate.connection.homeward = port.target == "drift_quiet"
		gate.circuit = world
		add_child(gate)
		gates[entrance] = gate
		preload("res://scripts/patrol/SpineWeave.gd").standard(self, gate)
		if (book.chapter in [1, 2] and route.category == Book.MAIN) or (book.chapter == 3 and not port.has("instrument")):
			preload("res://scripts/patrol/PostBuffer.gd").at_door(self, gate)
		elif book.chapter <= 3:
			preload("res://scripts/patrol/PostBuffer.gd").at_edge(self, gate)
	if route.has("switchback"):
		preload("res://scripts/patrol/FoldedPass.gd").fit(self)
		Land.outcrop(self)
	preload("res://scripts/patrol/Outcrops.gd").dress(self)
	for feature in route.stops:
		_place(feature)
		if feature.flag == "post_sled_runner":
			Timber.yard(self, _support(feature.place), feature.place.x + 22, Timber.BENCH, 157)
		if feature.kind == "sled":
			Timber.yard(self, ground, feature.place.x - 176, Timber.COUNTER, 201)
			loading_bay = book.right(route) - 239.0
			if GameManager.has_story_flag(feature.flag):
				_restore_sled(feature.place)
			elif GameManager.has_story_flag(feature.needs):
				_tie_standard(marks[feature.flag].main)
	preload("res://scripts/patrol/ReturnLantern.gd").mount(self)
	for index in route.sections.size():
		_paint_bend(index)
	if route.has("run"):
		_fast_line(route.run)
	elif route.category in [Book.SIDE, Book.HIDDEN] and route.width > 7500:
		_dress_upper_span()
	if route.has("pouch") or route.has("outgoing"):
		var relay := preload("res://scripts/patrol/MailRelay.gd").new()
		relay.name = "MailRelay"
		add_child(relay)
		if route.id == "white_mail":
			preload("res://scripts/patrol/FirstDelivery.gd").install(self, relay)
	if route.has("weir") and not GameManager.has_story_flag(route.weir.flag):
		preload("res://scripts/patrol/PostBuffer.gd").new().fit(
				self, route.weir.seat, route.weir.get("side", 1.0), route.weir.flag)
	if route.has("answer"):
		_wire_answer(route.answer)
	if route.has("rim"):
		var rim := preload("res://scripts/patrol/MoonRim.gd").new()
		rim.name = "MoonRim"
		add_child(rim)
	if route.has("assignment"):
		for line in book.routes.values():
			if line.get("assignment","") != route.assignment: continue
			for task in line.stops:
				if task.has("dispatch") and GameManager.has_story_flag(task.flag) and not GameManager.has_story_flag(task.dispatch):
					attach_load(task)
	Depth.dress(self, rider, route, book.chapter, activities, _under_cover())
	District.dress(self, cutaway.material)
	preload("res://scripts/patrol/SluiceReturn.gd").fit(self)
	preload("res://scripts/patrol/SideContours.gd").dress(self)
	preload("res://scripts/patrol/IceRead.gd").dress(self)
	if route.id == "blue_log":
		preload("res://scripts/patrol/OreStair.gd").mount(self)
	preload("res://scripts/patrol/Cornice.gd").build(self)
	preload("res://scripts/patrol/ReturnTrain.gd").dress(self)
	Goods.mount_replies(self)
	# A drift on the receiving beam slows the first drop from the stamp.
	# Keep the launch from the long wooden floor below it clear.
	if route.id == "pine_cellar":
		Patch.place(self, rider, route.exposure.runs[1], 7800, 234, Patch.POWDER, true)
		preload("res://scripts/patrol/DoubleExposure.gd").new().mount(self)
	preload("res://scripts/patrol/Afterlight.gd").install(self)
	_process(0.0)


# Keep background mills, cables and hanging cloth clear of the working bar.
const LOOM_VIEWS := {
	"fray_cliff": Vector2(-0.30, -0.174), "red_card": Vector2(0.14, 0.14),
	"wind_mill": Vector2(0.10, -0.14), "dyer_hall": Vector2(-0.28, -0.14),
}


# Move distant ladles and bells out of the working line on approach.
# Keep the wider shaft visible on either side.
const MECHANISM_VIEWS := {
	"weather_tower": [16575, Vector2(-0.44, -0.28)],
	"canvas_gully": [15275, Vector2(0.46, -0.18)],
	"singing_roof": [8975, Vector2(-0.53, 0.19)],
	"wake_arch": [6875, Vector2(0.52, -0.18)],
	"cup_ring": [17050, Vector2(-0.45, -0.18)],
	"gear_fall": [11120, Vector2(0.43, 0.04)],
	"ladle_yard": [11250, Vector2(-0.45, -0.18)],
	"last_cart": [10300, Vector2(-0.44, -0.14)],
	"stop_box": [15780, Vector2(-0.39, -0.14)],
	"empty_cage": [14050, Vector2(0.36, 0.04)],
}


func _focus_at(x: float) -> Vector2:
	if MECHANISM_VIEWS.has(route.id):
		var focus: Array = MECHANISM_VIEWS[route.id]
		return sky_focus + focus[1] * (1.0 - smoothstep(810.0, 5360.0, absf(x - focus[0])))
	if LOOM_VIEWS.has(route.id):
		var hub: float = preload("res://scripts/patrol/SilkSwing.gd").RIGS[route.id]
		var bay := 1.0 - smoothstep(720.0, 4150.0, absf(x - hub))
		return sky_focus + LOOM_VIEWS[route.id] * bay
	if route.id == "fir_line":
		# Keep the distant telegraph wire low under the red hanging strap.
		var underpass := smoothstep(9570, 11010, x) * (1.0 - smoothstep(11880, 13620, x))
		return sky_focus + Vector2(-0.09, -0.21) * underpass
	if route.id == "ring_seat":
		# Keep the locomotive clear of the telescope while on the trestle.
		var crossing := smoothstep(6730, 11400, x) * (1.0 - smoothstep(14925, 20460, x))
		return sky_focus + Vector2(-0.45, -0.12) * crossing
	if route.id == "sun_tapper":
		return sky_focus + Vector2.RIGHT * 0.61 * smoothstep(14070.0, 16250.0, x)
	return sky_focus


# The lower drift is already fitted. Give the existing high spans a payoff
# without adding a stop, changing the race timing or recording a moon song.
func _dress_upper_span() -> void:
	if not route.has("high_span"):
		return
	var span: PackedVector2Array = route.high_span
	match route.id:
		"bore_round", "lee_quarry":
			_takeoff(ground, span[0].x - 116, 1.0)
			if route.id == "bore_round":
				var length := span[-1].x - span[0].x
				Patch.place(self, rider, span, span[0].x + length * 0.5, length - 95, Patch.TRACK, true)
		"thin_span":
			for side in [-1, 1]:
				var lip := span[2 if side < 0 else 3]
				var bell := _trail_bell(_foot(span, lip.x + side * 255.0))
				bell.carry = -side
				bell.obj.scale.x = -side
		"boot_point":
			var width := span[-1].x - span[0].x
			Patch.place(self, rider, span, span[0].x + width * 0.5, width - 40.0, Patch.ICE, true)
		"hollow_aqueduct":
			for side in [-1, 1]:
				var lip := span[2 if side < 0 else 3]
				var edge := span[0 if side < 0 else -1]
				Patch.place(self, rider, span, (lip.x + edge.x) * 0.5, absf(lip.x - edge.x) - 28.0, Patch.ICE, true)
				var jet := Wake.fit(self, rider, span, lip.x + side * 58.0, Wake.VENT, -side)
				jet.lip_only = true
				activities.append({"kind": "vent", "pos": jet.position, "obj": jet})
		"long_gaze":
			var center := (span[0].x + span[-1].x) * 0.5
			for side in [-1, 1]:
				# Both notes fit in one flight, with level snow left for landing.
				var at := _foot(span, center + side * 120.0)
				var star := Goods.at(self, Goods.PENNANT, at + Vector2.DOWN * 5, 90, -1)
				star.flip_h = side > 0
				activities.append({"kind": "star", "pos": at, "obj": star, "down": false,
						"tone": 3 if side < 0 else 4})


func _build_sill(deck: Dictionary) -> void:
	if deck.has("shade"):
		var rim := _shelf("Lampshade", Array(deck.surface), deck.min_margin)
		shelves[-1] = Snow.cornice(rim, 44, 15)
		return
	if deck.get("silk", false) or deck.has("bough"):
		# Both materials have thin snow, but the tips of a bough narrow
		# to a twig. Keep the full top profile for headroom and the map.
		var bough := deck.has("bough")
		var line := _shelf("Bough" if bough else "Selvedge", Array(deck.surface), deck.min_margin)
		var hem := line.duplicate()
		for i in range(line.size() - 1, -1, -1):
			var depth := 4 if bough and i in [0, line.size() - 1] else 18
			hem.append(line[i] + Vector2.DOWN * depth)
		shelves[-1] = hem
		return
	var split := preload("res://scripts/patrol/SilkSwing.gd").bay_width(route.id, deck.surface, BAY_WIDTH)
	var rail := _rail("Sill", Array(deck.surface), deck.tile, split, deck.get("min_margin", 1.0))
	if route.id == "fir_line" or deck.has("fast") or deck.has("fold"):
		shelves[-1] = Snow.cornice(rail, 245.0, 72.0)
	Snow.trim_overhang(shelves[-1], rail, ground)
	for other: Dictionary in route.decks:
		var bed: PackedVector2Array = other.surface
		if bed[-1].x > rail[0].x and bed[0].x < rail[-1].x and bed != rail:
			Snow.trim_crossing(shelves[-1], rail, bed)


func _patch_ice(surface: PackedVector2Array) -> void:
	var bank := preload("res://scripts/systems/BreakableIcePlatform.gd")
	bank.bridge(self, surface[0], surface[-1])


func _fast_line(run: Dictionary) -> void:
	var first: PackedVector2Array = run.banks.front()
	var launch := first[0].x
	var span: float = run.span
	# Rails hold a line under power, ice carries a coast. The abbey's broken
	# arches take their lift from the wind, not another copy of the ice sheet.
	var rail: bool = route.chapter == 1 and route.id != "fir_line"
	if route.chapter == 4:
		# The haulage loop keeps its powered rails even under a different roof.
		rail = route.id in ["empty_cage", "tooth_cut", "clockwell", "upstroke"]
	var surface := Patch.TRACK if rail else Patch.ICE
	if route.chapter == 3:
		_takeoff(ground, launch - 40, 1.0)
		if run.banks.size() > 1:
			# Feed both lips of the arch, never a skier in the shelter below.
			const STEP := preload("res://scripts/patrol/HighLines.gd").MILL_OFFSET
			arch_mills.append(Wake.fit(self, rider, first, first[-1].x - STEP, Wake.MILL, 1.0))
			var last: PackedVector2Array = run.banks.back()
			arch_mills.append(Wake.fit(self, rider, last, last[0].x + STEP, Wake.MILL, -1.0))
	else:
		# The high road can start in the very first bend. Keep a snow
		# apron at its entrance, including the downhill return to the door.
		var start := launch - span * 0.46
		var finish := launch + span * 0.02
		for gate in route.ports:
			var at: Vector2 = gate.place
			if at.x < finish and absf(_foot(ground, at.x).y - at.y) < 105:
				start = maxf(start, at.x + 385.0)
		if finish - start > 100:
			Patch.place(self, rider, ground, (start + finish) * 0.5, finish - start, surface)
		Wake.fit(self, rider, ground, launch - 40, Wake.SPRING, 1.0, false)
	# Leave the last stretch before the hammer free for a counterstroke.
	var drift := Vector2(0.34, 0.26) if route.id == "upstroke" else Vector2(0.38, 0.32)
	# Deep drifts catch a descent. The wind scours the uphill lip, where
	# the rider already loses speed to gravity.
	var heel := launch + span * drift.x
	var drop := Land.foot(ground, heel).y - Land.foot(ground, launch).y
	var width := span * drift.y * lerpf(0.30, 1.0, smoothstep(-35.0, 115.0, drop))
	Patch.place(self, rider, ground, heel, width, Patch.POWDER)
	if route.chapter == 3:
		return
	for bank: PackedVector2Array in run.banks:
		var length := bank[-1].x - bank[0].x
		Patch.place(self, rider, bank, bank[0].x + length * 0.5, length - 30.0, surface, true)


# The shaft sits left of the centre of the painted lamp. Sink both edges
# of the foot under the snow, keeping the post upright even on steep grades.
func _lantern(x: float, height: float, reverse := false) -> Sprite2D:
	height = minf(height, _headroom(_foot(ground, x), 30.0))
	if book.chapter in [4, 5]:
		var mine := book.chapter == 4
		var cut := Lantern.PIT if mine else Lantern.BRASS
		var lamp := Sprite2D.new()
		var toe := Vector2(175, 540) if mine else Vector2(106, 579)
		if reverse: toe.x = cut.size.x - toe.x
		Lantern.fit(lamp, cut, height * (0.73 if mine else 0.80), toe)
		lamp.flip_h = reverse
		lamp.z_index = -4
		var radius := (102.0 if mine else 68.0) * lamp.scale.x
		lamp.position = Vector2(x, maxf(_foot(ground,x-radius).y, _foot(ground,x+radius).y) + 2.0)
		add_child(lamp)
		# The facing row is a signal circuit, not a permanent pool of light.
		if not reverse:
			Lantern.spill(lamp, Lantern.glass(lamp), Vector2(216, 225),
				Lantern.BLUE if mine else Lantern.AMBER, 0.38)
		return lamp
	return Timber.lantern(self, ground, x, height, reverse)


# The first lamp answers in view of the switch. The final one marks the
# foot of the lift or current, not the upper road.
func _wire_answer(line: Dictionary) -> void:
	var signal_lights: Array[Sprite2D] = []
	for x in line.sills:
		var post := _lantern(x, 108, true)
		post.modulate = Color(1.42, 1.18, 0.78) if GameManager.has_story_flag(line.key) else Color("#647287")
		signal_lights.append(post)
	var bell: Node2D
	if line.has("bell"):
		var bells := activities.filter(func(a): return a.kind == "bell")
		bell = bells[line.bell].obj
	GameManager.story_flag_changed.connect(_answer.bind(line.key, signal_lights, bell))


func _answer(flag: String, live: bool, circuit: String, posts: Array[Sprite2D], bell: Node2D) -> void:
	if flag != circuit:
		return
	if not live:
		for post in posts:
			post.modulate = Color("#647287")
		return
	var wave := create_tween()
	if bell:
		wave.tween_interval(0.33)
		wave.tween_callback(bell.strike.bind(-0.67))
		wave.tween_callback(SoundManager.play_home_bell.bind(true))
	for post in posts:
		wave.tween_property(post, "modulate", Color(1.86, 1.47, 1.08), 0.21)
		wave.tween_property(post, "modulate", Color(1.42, 1.18, 0.78), 0.34)


func attach_load(task: Dictionary) -> void:
	var tow := preload("res://scripts/patrol/TowLine.gd").new()
	tow.name = "Tow"+task.flag
	tow.prepare(rider,task.dispatch,task.object)
	add_child(tow)


func _turn_stream(key: String, powered: bool, circuit: String, side: float,
		stream: Dictionary, pennants: Array[Node2D]) -> void:
	if key != circuit:
		return
	stream.heading = side if powered else -side
	for pennant in pennants:
		if signf(pennant.transform.x.x) != stream.heading:
			pennant.scale.x *= -1.0


func _steer_air(key: String, opened: bool, flow: Area2D, required: String) -> void:
	if key != required or not is_instance_valid(flow):
		return
	flow.set_physics_process(opened)
	flow.get_node("ColumnVisual").visible = opened
	var sock := flow.get_node("WindSilk")
	sock.modulate = Color.WHITE if opened else Color("#61788e")
	sock.rotation = 0.0 if opened else 0.47


func _under_cover() -> bool:
	if route.has("print") or route.id == "two_meridians":
		return false
	if route.id in ["lamp_well", "blue_transom", "horsehead", "lee_breach", "window_return",
			"wind_vane_room", "clockwell", "ring_seat", "hollow_aqueduct", "pendulum",
			"blue_pump", "shrine_drum", "bass_court", "spun_walk", "drift_quiet"]:
		return true
	if book.chapter == 1:
		return route.id in ["pine_cellar", "kerf", "lantern_room", "mail_pit", "sap_kiln",
			"red_intake", "bore_round", "steam_house", "red_platform", "turn_apron", "bell_cap", "racer_gate"]
	return route.has("assignment") and route.sky in ["back_mountain_galleries.webp", "summit_workshops.png",
			"earthshine_cloister.png", "spillway_sails.webp", "mountain_wells.webp", "first_vault.webp", "homeward_pairs.webp"]


func _buttress(port: Dictionary) -> void:
	const ROCKS := preload("res://assets/generated/foregrounds/sill_mountains.webp")
	var x: float = port.place.x
	if _under_cover():
		return
	# The upper gallery already has its own piers. Leave the lower lane open.
	if book.chapter >= 4 and _foot(ground, x).y - port.place.y > 82.0:
		return
	if port.has("landmark") and book.chapter >= 4:
		var crop := Slate.STRATA if book.chapter == 5 else Slate.ICE
		var at := x + (-101 if port.returning else 101)
		Slate.bed(self, ground, at, crop, 358 if book.chapter == 5 else 228,
				not port.returning if book.chapter == 5 else port.returning)
		return
	if book.chapter >= 4:
		# A shaft has shoulders of its own. Keep secret turns and unopened
		# chutes out of the skyline, with a flank only behind built gates.
		if not port.deep and (port.spine or port.has("trailhead") or port.has("return_line")):
			var peak := book.chapter == 5
			var flank := Slate.NEEDLE if peak else Slate.ICE
			Slate.bed(self, ground, x + (-86 if port.returning else 86), flank,
					263 if peak else 238, not port.returning if peak else port.returning)
		return
	var face := Sprite2D.new()
	face.texture = ROCKS
	var slot: int = book.chapter - 1
	if port.deep and book.chapter == 1:
		slot = 3
	face.region_enabled = true
	face.region_rect = Rect2((slot % 2) * 627 + 1, floori(slot / 2.0) * 627, 624, 618)
	face.region_filter_clip_enabled = true
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var bottom := _foot(ground, x).y
	for shift: float in [-294, -170, 170, 294]:
		bottom = maxf(bottom, _foot(ground, x + shift).y)
	var rise: float = bottom - port.place.y
	var height := maxf(484, rise + 386)
	face.offset.y = -309
	face.scale = Vector2(height * 1.24, height) / face.region_rect.size
	face.position = Vector2(x + (-22 if port.returning else 24), bottom + 58)
	face.flip_h = port.returning
	face.modulate = Color("#9eb1c8")
	face.z_index = -8
	add_child(face)


func _support(at: Vector2) -> PackedVector2Array:
	return Book.support(route, at)


func seat_arch(arch: Sprite2D, sill: Vector2) -> void:
	var deck := _support(sill)
	var left := _foot(deck, sill.x - 86)
	var right := _foot(deck, sill.x + 86)
	arch.rotation = clampf((right - left).angle(), -0.12, 0.12)
	var slope := tan(arch.rotation)
	arch.position.y = 9.0 + maxf(0.0, maxf(left.y + 86 * slope, right.y - 86 * slope) - sill.y)
	if book.chapter == 4:
		lamps.append(arch)


# A low cornice would hide a flying sentry's wind-up. Perch it over the
# bridge instead; the same physical deck then shelters the lower route.
func _flight_perch(at: Vector2) -> Vector2:
	var perch := at
	for deck in route.decks:
		var rim: PackedVector2Array = deck.surface
		if deck.has("fracture") or at.x < rim[0].x or at.x > rim[-1].x:
			continue
		var top := Land.foot(rim, at.x)
		if top.y < perch.y and at.y - top.y < 240.0:
			perch = top
	return perch + Vector2.UP * 156


func _place(item: Dictionary) -> void:
	var thing: Node2D
	var pose := Book.stop_seat(route, item)
	var foot := pose.origin
	var tilt := pose.get_rotation()
	match item.kind:
		"cache" when item.has("gold"):
			var box := preload("res://scripts/patrol/TrailCoffer.gd").new()
			box.name = item.flag
			box.data = item
			box.position = foot
			box.rider = rider
			add_child(box)
			thing = box
		"shelter":
			var camp := preload("res://scenes/systems/SavePoint.tscn").instantiate()
			camp.name = item.flag
			camp.position = foot
			camp.pacing_id = item.flag
			add_child(camp)
			thing = camp
		"relic":
			thing = Relic.lay(self, item.flag, item.flag, foot)
			if item.get("camp", false):
				var landing := to_global(item.place + Vector2.UP * 30)
				thing.connect("collected", func(): world.make_camp(landing), CONNECT_ONE_SHOT)
			var icon := thing.get_node("VisualRoot") as Sprite2D
			icon.set_physics_process(false)
			icon.position = Vector2.DOWN * 26
			if item.flag == "post_sled_runner":
				icon.offset = Vector2.ZERO
				icon.scale = Vector2.ONE * 94.0 / icon.region_rect.size.y
				icon.position = Vector2(-15, -31)
				icon.rotation = 0.64
				icon.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			elif item.flag in Relic.GAUGES:
				preload("res://scripts/effects/TuningBench.gd").cradle(thing, icon, item.flag == "chime_tongue")
			elif item.flag == "rime_gauge":
				preload("res://scripts/patrol/RimeValve.gd").cradle(thing, icon)
		"plate":
			thing = _negative(item.flag, foot, item.label, item.story, route.name)
		"scale":
			var beam := preload("res://scripts/patrol/Weighbeam.gd").new()
			beam.name=item.flag
			beam.data=item
			beam.rider=rider
			beam.position=foot
			beam.rotation=_pitch(foot.x,185)
			add_child(beam)
			thing=beam
		"guard", "patrol":
			if GameManager.has_story_flag(item.flag):
				return
			var actor = load("res://scenes/enemies/%s.tscn" % item.actor).instantiate()
			actor.name = item.flag
			actor.position = _flight_perch(foot) if actor.is_in_group("air_patrol") else foot + Vector2.UP * 54
			if item.kind == "guard":
				actor.victory_flag = item.flag
				actor.side_duel = item.get("optional", false)
			else:
				actor.add_to_group("trail_patrol")
				if item.has("watching"):
					actor.add_to_group("purse_watch")
				actor.defeated.connect(_patrol_cleared.bind(item, actor), CONNECT_ONE_SHOT)
			# Chapter growth comes from the original encounters, not the number
			# of crossings. No repeated rewards for re-entering the same ravine.
			actor.exp_reward = 0
			actor.gold_min = 0
			actor.gold_max = 6 if item.get("optional", false) else 0
			add_child(actor)
			actors[item.flag] = actor
			return
		_:
			var bench := Works.new()
			bench.data = item
			bench.name = item.flag
			bench.rider = rider
			bench.position = foot
			bench.place = route.name
			bench.rotation = tilt
			add_child(bench)
			thing = bench
	marks[item.flag] = thing

func _patrol_cleared(item: Dictionary, actor: Node2D) -> void:
	if GameManager.has_story_flag(item.flag):
		return
	GameManager.set_story_flag(item.flag)
	# Prepay once so a skier leaving the room can't outrun the coins.
	GameManager.award_keeper_gold(randi_range(2, 5), self, actor.global_position)
	if item.has("watching") and marks.has(item.watching):
		marks[item.watching].release_lock()
		# The sentry payout and the broken seal precede the separate chest reward.
		SaveSystem.save()


# After the runner is found, move the mill flag onto the rear upright.
# Carry that same flag through the short drop off the repair stands.
func _tie_standard(cart: Sprite2D) -> void:
	dispatch_flag.reparent(cart, false)
	dispatch_flag.material.set_shader_parameter("cool_ribbon", false)
	dispatch_flag.scale = Vector2(0.66, 1.0) * (125.0 / dispatch_flag.texture.get_height()) / cart.scale
	dispatch_flag.position = Vector2(-176, cart.get_rect().position.y + 214)
	dispatch_flag.show_behind_parent = true
	dispatch_flag.z_index = 0


func release_sled(at: Vector2) -> void:
	dispatch = Timber.mail_sled(self, at + Vector2.DOWN * 3, false)
	dispatch.rotation = _pitch(at.x, 52)
	# The same box drops off the trestles onto the new runner.
	dispatch.offset.y -= Timber.ON_BLOCKS.size.y - Timber.RUNNING.size.y
	_tie_standard(dispatch)
	var settle := dispatch.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	settle.tween_property(dispatch, "offset:y", -Timber.RUNNING.size.y * 0.5, 0.17)
	settle.parallel().tween_property(dispatch_flag, "position:y", 214.0 - Timber.RUNNING.size.y, 0.17)
	_hook_sled()
	SoundManager.play_home_bell(false)


func _hook_sled() -> void:
	harness = Harness.new()
	harness.attach(self, dispatch)


func _restore_sled(bench: Vector2) -> void:
	if GameManager.has_story_flag("post_sled_on_pass"):
		# The skier left through the mail gate. The flag and the sleigh
		# are on the other side until the handover, even on a return.
		dispatch_flag.hide()
		return
	# A crossing and the next camp share the same save. In older slots the
	# two next stops can already be known, even without the handover flag.
	if GameManager.has_story_flag("post_sled_delivered") or GameManager.has_story_flag("forest_post_passed") \
			or GameManager.is_room_discovered(world.scene_file_path, "post_incline") \
			or GameManager.is_room_discovered(world.scene_file_path, "white_mail"):
		_park_sled()
		return
	var boot := to_local(rider.global_position)
	var x := clampf(bench.x, boot.x - Harness.REACH, boot.x + Harness.REACH)
	_seat_sled(x)
	_hook_sled()


func _seat_sled(x: float) -> void:
	x = clampf(x, 138.0, loading_bay)
	if not is_instance_valid(dispatch):
		dispatch = Timber.mail_sled(self, Vector2.ZERO, false)
		_tie_standard(dispatch)
	dispatch.position = _foot(ground, x) + Vector2.DOWN * 3
	dispatch.rotation = _pitch(x, 52)


func _park_sled() -> void:
	if is_instance_valid(harness):
		harness.hide()
		harness.queue_free()
		harness = null
	_seat_sled(loading_bay)


func _roll_sled(dt: float) -> void:
	var here := to_local(rider.global_position)
	var distance := harness.follow(dispatch, here, dt)
	_seat_sled(dispatch.position.x + distance)
	harness.trace_snow(dispatch, dt, distance)
	harness.update_rope(dispatch, here)


func _trail_bell(at: Vector2) -> Dictionary:
	var post := preload("res://scenes/systems/RescueBell.tscn").instantiate()
	post.position = at
	post.z_index = -1
	add_child(post)
	var bell := {"kind": "bell", "pos": at, "obj": post, "down": false}
	activities.append(bell)
	return bell


func _paint_bend(i: int) -> void:
	var seg: Dictionary = route.sections[i]
	var mid := book.base(route, i)
	var side := -1.0 if seg.west else 1.0
	var action: int = seg.act
	if route.has("score") and not seg.has("signal") and seg.start <= route.score.y \
			and seg.start + seg.length >= route.score.x:
		_decorate(i)
		return
	if seg.has("high_run"):
		for x: float in [18070, 18830, 19500]:
			var foot := _foot(seg.high_run, x)
			var pennant := Flag.new()
			pennant.position = foot
			pennant.z_index = -1
			add_child(pennant)
			activities.append({"kind": "flag", "pos": foot, "obj": pennant, "speed": 235.0, "last": INF})
	if seg.has("rise"):
		var hook: float = seg.start + seg.rise.x
		var bell := preload("res://scripts/patrol/ClimbBell.gd").hang(
				self, rider, ground, hook, book.chapter, seg.rise.y - seg.rise.x)
		activities.append({"kind": "rise", "pos": _foot(ground, hook), "obj": bell})
	match action:
		Book.CORNICE_DRIFT:
			Patch.place(self, rider, ground, seg.strip, District.LENGTH[Patch.POWDER], Patch.POWDER)
		Book.FIELD_CLIMB, Book.FIELD_BENCH, Book.FIELD_HOLLOW:
			var kind := District.terrain(route.id)
			if kind == District.WIND:
				_takeoff(ground, seg.strip, side)
			else:
				Patch.place(self, rider, ground, seg.strip, District.LENGTH[kind], kind)
		Book.CARVE, Book.POSTS, Book.RUSH, Book.GLIDE:
			var posts := book.flag_positions(route, i)
			for j in posts.size():
				var at := posts[j]
				if seg.has("rise") and absf(at.x - seg.start - seg.rise.x) < 218.0:
					continue
				var post := Flag.new()
				post.position = at
				post.scale.x = side
				_fit_pennant(post, at)
				post.z_index = -1
				add_child(post)
				var limit := 275.0 if action == Book.CARVE else (370.0 if action == Book.RUSH else 195.0)
				activities.append({"kind": "flag", "pos": at, "obj": post, "speed": limit, "last": INF})
				if seg.has("signal"):
					activities[-1].speed = seg.pace
					_hook_signal(activities[-1],seg.signal,j,posts.size())
		Book.FIR, Book.DIVE, Book.CREST:
			for u: float in [0.22, 0.74] if action == Book.DIVE else [0.46]:
				var at := _foot(ground, seg.jump_mark) if seg.has("jump_mark") else _timber_foot(i, u)
				if not at.is_finite():
					continue
				if book.chapter > 1:
					var second := action == Book.DIVE and u > 0.5
					if route.id == "upstroke" and second:
						# Swing through the opening between the two ice banks.
						at = _foot(ground, route.run.center)
					_region_feature(at, second, side)
					continue
				var height := minf(56.0, _headroom(at))
				var obstacle := Timber.plant(self, Timber.LOG, at + Vector2.DOWN * (height * 0.31), height, -4)
				obstacle.rotation = _pitch(at.x, 46)
				activities.append({"kind": "log", "pos": at, "obj": obstacle, "down": false})
		Book.SHEPHERD, Book.HANDOFF:
			if book.chapter > 1:
				_region_feature(book.course_mark(route, i, 0.5), true, side)
				_decorate(i)
				return
			var lever := preload("res://scripts/patrol/TowRelease.gd").new()
			lever.position = mid
			lever.rider = rider
			add_child(lever)
			activities.append({"kind": "chock", "pos": mid, "obj": lever})
		Book.TORCH:
			var posts := [book.course_mark(route, i, 0.29), book.course_mark(route, i, 0.76)]
			# The warm-rail lamps mark the takeoffs. Keep the second
			# lantern out of the camera's viewing window.
			if route.id == "moon_eye":
				posts = [_foot(ground, 5230), _foot(ground, 7730)]
			for at: Vector2 in posts:
				var lantern := _lantern(at.x, 141)
				lamps.append(lantern)
				activities.append({"kind": "light", "pos": at, "obj": lantern, "down": false})
			if book.chapter == 4:
				preload("res://scripts/patrol/LampRun.gd").mount(self, i, posts[0], posts[1])

		Book.HEADWIND:
			var stream := {"kind": "gust", "pos": mid, "heading": -side, "width": seg.length * 0.35}
			activities.append(stream)
			var pennants: Array[Node2D] = []
			var stations := [0.21, 0.61, 0.98] if seg.shape == Land.QUARRY else [0.24, 0.52, 0.8]
			for u: float in stations:
				var at := book.course_mark(route, i, u)
				var silk := Flag.new()
				silk.position = at
				silk.scale.x = -side
				_fit_pennant(silk, at)
				add_child(silk)
				pennants.append(silk)
			if seg.has("tailwind"):
				var align := _turn_stream.bind(seg.tailwind, side, stream, pennants)
				GameManager.story_flag_changed.connect(align)
				align.call(seg.tailwind, GameManager.has_story_flag(seg.tailwind))
		Book.DRUM when not seg.has("rise"):
			for u: float in seg.get("bell_stops", [0.33, 0.68]):
				var bell := _trail_bell(book.base(route, i, u))
				if seg.has("signal"):
					_hook_signal(bell, seg.signal, 0 if u < 0.5 else 1, 2)
				if seg.has("tone"):
					bell.tone = seg.tone + (0 if u < 0.5 else 1)
		Book.FLOAT:
			var at := book.base(route, i, 0.28 if side > 0 else 0.72)
			_draft("SlopeWind", at, 180, 365)
	if seg.has("bridge") and District.terrain(route.id) == District.WIND:
		var bridge: PackedVector2Array = seg.bridge
		if action == Book.TRAVERSE:
			# The arch is broken. Both lips face the gap, not the valley below.
			_takeoff(bridge.slice(0, 3), bridge[2].x - 69, 1.0)
			_takeoff(bridge.slice(3), bridge[3].x + 69, -1.0)
		elif seg.shape == Land.TROUGH and action in [Book.BRIDGE, Book.OVERLOOK]:
			# At a broad hollow the choice is on the approach instead. Jump
			# to ride the exposed arch or stay grounded in its wind shadow.
			_takeoff(ground, bridge[0].x - 148, 1.0)
			_takeoff(ground, bridge[-1].x + 148, -1.0)
	if seg.has("leap"):
		var pair := preload("res://scripts/patrol/CornicePair.gd").new()
		pair.path=seg.bridge
		pair.rider=rider
		pair.key=seg.leap
		add_child(pair)
	_decorate(i)


func _takeoff(profile: PackedVector2Array, x: float, direction: float) -> void:
	var lip := Wake.fit(self, rider, profile, x, Wake.SPRING, direction, false)
	lip.mark_takeoff()
	activities.append({"kind": "spring", "pos": lip.position, "obj": lip})


func _region_feature(at: Vector2, second: bool, side: float) -> void:
	match book.chapter:
		2:
			# Don't glaze the powder catch under a fast bridge with a
			# second run-up from the older regional course.
			if not second and route.has("run") and absf(at.x - route.run.center) < route.run.span * 0.62:
				return
			# A new upper run can cover an old fir jump. Leave its low
			# alternative dry rather than promising a takeoff under ice.
			if not second:
				for deck in route.decks:
					var roof: PackedVector2Array = deck.surface
					if at.x >= roof[0].x - 115 and at.x <= roof[-1].x + 115:
						return
			var type := Wake.VENT if second else Wake.SPRING
			var jet := Wake.fit(self, rider, ground, at.x, type, side)
			activities.append({"kind": "vent" if second else "spring", "pos": at, "obj": jet})
		3:
			var sail := Wake.fit(self, rider, ground, at.x, Wake.SAIL, side)
			_fit_pennant(sail, at, 1.7)
			activities.append({"kind": "sail", "pos": at, "obj": sail})
		4:
			if second and not (route.stops + route.ports).any(func(s): return absf(s.place.x - at.x) < 1060):
				var beam := preload("res://scripts/systems/ClapperRig.gd").new()
				beam.rider = rider
				beam.arc = 0.89
				beam.position = at + Vector2.UP * 258
				var rack := Polygon2D.new()
				rack.texture = PARTS
				rack.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				rack.modulate = Color("#87a4c7")
				rack.z_index = -6
				rack.position = at
				# The axle is a fifth of the way down the lintel. Bend only
				# the footings to the slope, never the wheel or its stroke.
				Land.fit_stonework(rack, at, ground, PIECES[FRAME], 332.0)
				add_child(rack)
				beam.z_index = -2
				add_child(beam)
				activities.append({"kind": "hammer", "pos": at, "obj": beam, "rack": rack})
			else:
				var crystal := Slate.bed(self, ground, at.x, Slate.CRYSTALS, 129)
				crystal.self_modulate = Color(1.18, 1.68, 1.92)
				crystal.z_index = -2
				Lantern.spill(crystal, Vector2.UP * 180, Vector2(172, 133), Lantern.BLUE, 0.46)
				activities.append({"kind": "crystal", "pos": at, "obj": crystal, "down": false})
		5:
			var fork := Goods.at(self, Goods.PENNANT, at + Vector2.DOWN * 5, minf(98.0, _headroom(at)), -1)
			activities.append({"kind": "star", "pos": at, "obj": fork, "down": false})


# Sample the painted underside once, while building the room. The collision
# line is higher, and raising it would put the upper route out of jump range.
func _headroom(at: Vector2, radius := 48.0) -> float:
	var clearance := INF
	for shelf in shelves:
		for point in shelf:
			if absf(point.x - at.x) <= radius and point.y < at.y:
				clearance = minf(clearance, at.y - point.y)
	return maxf(28.0, clearance - 10.0)


func _fit_pennant(marker: Node2D, at: Vector2, mast_scale := 1.0) -> void:
	var ratio := minf(1.0, _headroom(at) / (81.0 * mast_scale))
	# Keep a readable strip of cloth even on the shortest post.
	marker.scale *= Vector2(maxf(0.70 / mast_scale, ratio), ratio)


# A hop over a fallen spruce should not secretly become a 300 px fall.
# Score the approach AND the runout, since a line can be skied both ways.
func _timber_foot(i: int, requested: float) -> Vector2:
	var best := Vector2.INF
	var cost := INF
	for step in range(-9, 10):
		var u := requested + step * 0.035
		if u < 0.135 or u > 0.865:
			continue
		var at := book.base(route, i, u)
		if route.stops.any(func(item): return absf(item.place.x - at.x) < 320):
			continue
		if route.ports.any(func(port): return absf(port.place.x - at.x) < 320):
			continue
		if activities.any(func(item): return absf(item.pos.x - at.x) < 892):
			continue
		var fall := 0.0
		for d: float in [-1, 1]:
			var ramp := _foot(ground, at.x - 150 * d)
			for x: float in [260, 490, 695]:
				fall = maxf(fall, _foot(ground, at.x + d * x).y - ramp.y)
		var score := absf(float(step)) * 4 + maxf(0.0, fall - 78.0) + absf(_pitch(at.x, 60)) * 35
		if score < cost:
			cost = score
			best = at
	return best


func _pitch(x: float, radius := 24.0) -> float:
	return (_foot(ground, x + radius) - _foot(ground, x - radius)).angle()


func _near_light(x: float) -> bool:
	return book.chapter == 1 and preload("res://scripts/patrol/LanternFlight.gd").near_cord(route.id, x)


func _decorate(index: int) -> void:
	var section: Dictionary = route.sections[index]
	var x: float = section.start
	var shape: int = section.shape
	var location := _foot(ground, x)
	var height := 164 + shape % 6 * 41
	if _under_cover() and book.chapter != 4:
		if book.chapter == 1 and route.id in ["pine_cellar", "kerf", "sap_kiln"] and index == 0:
			Timber.yard(self, ground, x, Timber.LOGS, 96 if section.west else 78)
		return
	if book.chapter == 1 and route.id in ["post_incline", "lantern_crane"] and index in [1, 4]:
		var berth := x - 225 if section.has("rise") and section.rise.x < 360 else x
		Timber.yard(self, ground, berth, Timber.BASKET, 198)
	elif book.chapter == 1 and route.id in ["timber_cut", "saw_bridge", "sled_shop"] and index % 3 == 0:
		Timber.yard(self, ground, x, Timber.LOGS, 114)
	elif book.chapter == 1:
		if not _near_light(x):
			var pines := Timber.plant(
				self, Timber.COPSE if shape % 2 else Timber.PINE, location + Vector2.DOWN * 40, height, -7
			)
			pines.flip_h = section.west
			pines.modulate = Color("#a0b6cb")
	elif book.chapter == 3:
		# Leave sight lines to the sails. Only a stone shoulder marks a
		# change of height; the glacier's blue spires belong across the pass.
		if section.has("bridge") or section.has("rise") or section.has("steps"):
			Slate.bed(self, ground, x, Slate.RUIN, 238, section.west)
	elif book.chapter == 5:
		if route.has("whistle") and absf(route.whistle.x - x) < 360:
			return
		var cell: Rect2 = [Slate.NEEDLE, Slate.STRATA, Slate.RUIN, Slate.STRATA][(index + shape) % 4]
		Slate.bed(self, ground, x, cell, 148 + shape % 5 * 27, section.west)
	elif book.chapter == 4:
		# Keep the jagged ice walls for the ends of the gallery. Here
		# each district leaves its own low silhouette behind the snow.
		var cell := Slate.CASCADE
		if index % 3 != 1:
			match route.sky:
				"blue_bell_foundry.webp", "return_summit.webp":
					cell = Slate.FLYWHEEL if index % 3 == 0 else Slate.SIPHON
				"hollow_belfry.webp":
					cell = Slate.COLUMN
				"pump_hall.webp":
					cell = Slate.FLYWHEEL if Prints.wheel_house(route.id) else Slate.CASCADE
				_:
					cell = Slate.COLUMN if section.west else Slate.ICE
		var breadth := 160 + shape % 5 * 21 if cell == Slate.ICE else 222 + shape % 5 * 24
		# Leave the suspended car against the light. The dark ice tower on
		# this section used to sit exactly halfway across its rails.
		var crag_x := x - 1575 if route.id == "bent_pipe" and absf(x - 20475) < 20 else x
		Slate.bed(self, ground, crag_x, cell, breadth, section.west)
	elif section.has("rise") or section.has("bridge") or index == 0:
		var crag := Art.place(
			self,
			"Rime",
			Art.SERAC,
			location + Vector2.DOWN * 63,
			Vector2(height, height * 0.94),
			Color("#abc5de"),
			-6
		)
		crag.flip_h = shape % 2 == 0
	var shelf := x + 185
	if book.chapter not in [2, 3] and shape % 4 == 0 and not activities.any(func(a): return absf(a.pos.x - shelf) < 260) \
			and not (route.ports + route.stops).any(func(s): return absf(s.place.x - shelf) < 230):
		if not Duet.near_stand(route.id, shelf) and not _near_light(shelf):
			_lantern(shelf, 124)
	if book.chapter in [2, 3] or section.has("steps") or section.has("bridge") or section.has("lower"):
		return
	for u: float in [0.19, 0.68] if shape % 2 == 0 else [0.34, 0.81]:
		var at := book.base(route, index, u)
		if _headroom(at, 84.0) < 160.0 or _near_light(at.x):
			continue
		if activities.any(func(item): return absf(item.pos.x - at.x) < 196):
			continue
		if route.ports.any(func(item): return absf(item.place.x - at.x) < 205):
			continue
		if route.stops.any(func(item): return absf(item.place.x - at.x) < 198):
			continue
		var half := 34 + shape % 3 * 6
		var low := maxf(_foot(ground, at.x - half).y, _foot(ground, at.x + half).y)
		at.y = low + 12
		var prop: Sprite2D
		if book.chapter in [4, 5]:
			var stone := Slate.STRATA if u < 0.5 else Slate.NEEDLE
			if book.chapter == 4:
				stone = Slate.CRYSTALS if u < 0.5 else Slate.CASCADE
			Slate.bed(self, ground, at.x, stone,
				82 + shape % 4 * 12, u > 0.5)
			continue
		if book.chapter == 1 and shape % 3:
			prop = Timber.plant(self, Timber.PINE if shape % 2 else Timber.COPSE, at, 128 + shape % 4 * 29, -6)
		else:
			var size := Vector2(118, 90) * (0.68 + shape % 5 * 0.18)
			prop = Art.place(self, "Stone", Art.CAIRN if shape % 3 == 0 else Art.SERAC, at, size, Color.WHITE, -4)
		prop.flip_h = u > 0.5
		prop.modulate = Color("#b7c9d6")


# Each flag or bell can be recovered separately, in either direction.
func _hook_signal(post: Dictionary,key: String,slot: int,count: int) -> void:
	const Goods := preload("res://scripts/patrol/SideGoods.gd")
	post.signal_id = key
	post.stamp = key+"_"+str(slot)
	post.total = count
	post.down = GameManager.has_story_flag(post.stamp)
	var lamp := Goods.at(self,Goods.LAMP,_foot(ground,post.pos.x-55)+Vector2.DOWN*3,48,-1)
	lamp.modulate = Color("#ffdfa6") if post.down else Color("#515765")
	post.lamp = lamp
	if post.kind=="flag" and post.down:
		post.obj.cross_gate(true)

func _stamp(post: Dictionary) -> void:
	if not post.has("stamp") or GameManager.has_story_flag(post.stamp): return
	GameManager.set_story_flag(post.stamp)
	post.down = true
	post.lamp.modulate = Color("#ffdfa6")
	var all := true
	for i in post.total:
		if not GameManager.has_story_flag(post.signal_id+"_"+str(i)):
			all = false
	if all:
		GameManager.set_story_flag(post.signal_id)
		if not post.has("tone"):
			SoundManager.play_narrative_chime()
	SaveSystem.save()

func _physics_process(dt: float) -> void:
	if not is_instance_valid(rider) or rider.is_traversing_depth() or rider._is_dead:
		return
	if is_instance_valid(harness) and is_instance_valid(dispatch):
		_roll_sled(dt)
	var here := to_local(rider.global_position)
	if route.has("switchback"):
		preload("res://scripts/patrol/FoldedPass.gd").trip(self, here)
	for check in activities:
		var delta: Vector2 = check.pos - here
		if check.kind == "gust":
			if absf(delta.x) < check.width and not rider.is_on_floor():
				rider.velocity.x += check.heading * 156.0 * dt
			continue
		if check.kind in ["rise", "spring", "vent", "sail", "hammer", "chock"] or absf(delta.x) > 410:
			continue
		var speed := absf(rider.velocity.x)
		if check.kind == "return":
			if check.obj.pass_under(delta) and book.chapter == 4:
				world.heat = 7.0
			continue
		if check.kind == "flag":
			if check.get("down",false): continue
			# These posts only require a minimum speed. Keep the cloth
			# responsive through the approach, even on the fastest board.
			if absf(delta.x) > 67 or delta.x * rider.velocity.x > 0:
				check.obj.guide(speed, check.speed, INF)
			if check.last != 0 and absf(check.last) < 45 and absf(delta.x) < 45 \
					and delta.x * check.last <= 0 and delta.y < 102 and delta.y > 0:
				var fast: bool = speed >= check.speed
				check.obj.cross_gate(fast)
				if fast:
					_stamp(check)
					if check.has("beacon"):
						check.beacon.call()
					_push(66)
			check.last = delta.x
			continue
		if check.down:
			continue
		if check.kind == "star":
			if absf(delta.x) < 92 and delta.y > 82 and delta.y < 252 and speed > 165:
				check.down = true
				check.obj.modulate = Color(1.45, 1.32, 1.16)
				SoundManager.play_pipe(check.get("tone", 3))
				_push(95)
			continue
		if absf(delta.y - 25.0) > 56.0:
			continue
		var swings: bool = (
			rider.attack_area.monitoring and rider._strike_facing * delta.x >= -4.0 and absf(delta.x) < 111
		)
		match check.kind:
			"crystal":
				if Brass.cut_reaches(rider, to_global(check.pos + Vector2.UP * 30), Vector2(32, 21)):
					check.down = true
					world.heat = 7.0
					SoundManager.play_pipe(1)
					_shatter(check.obj)
			"log":
				var cut: bool = swings and rider._hurt_control_timer <= 0.0
				if not cut and (absf(delta.x) > 42 or delta.y >= 55.0):
					continue
				check.down = true
				if not cut:
					rider.velocity.x *= 0.48
				Timber.split(check.obj, rider._strike_facing if cut else signf(rider.velocity.x), cut)
			"light":
				if absf(delta.x) < 85:
					check.down = true
					check.obj.modulate = Color(1.42, 1.34, 1.22)
					if book.chapter == 4:
						world.heat = 7.0
					else:
						rider.warm_runners()
			"bell":
				if swings:
					if check.has("carry"):
						if rider.velocity.x * check.carry < 145 or rider._brake_held or rider._hurt_control_timer > 0:
							continue
						rider.warm_runners()
					check.down = true
					check.obj.strike(0.6 * rider._strike_facing)
					_stamp(check)
					if check.has("tone"):
						SoundManager.play_pipe(check.tone)
					else:
						SoundManager.play_home_bell(false)
					_push(162)


func _push(extra: float) -> void:
	var speed := absf(rider.velocity.x)
	rider.velocity.x = minf(rider.trail_speed(), speed + extra) * signf(rider.velocity.x)


func _shatter(cluster: Sprite2D) -> void:
	var fade := cluster.create_tween()
	fade.tween_property(cluster, "modulate", Color(1.5, 1.7, 1.9), 0.07)
	fade.tween_property(cluster, "modulate:a", 0.0, 0.26)
	fade.parallel().tween_property(cluster, "scale:y", cluster.scale.y * 0.22, 0.29)
	fade.tween_callback(cluster.hide)
	for i in 5:
		var chip := Goods.at(self, Goods.PRISM, cluster.position - Vector2(0, 24), 9 + i % 3 * 4, 1)
		var flight := chip.create_tween()
		flight.tween_property(chip, "position", chip.position + Vector2(i - 2, -1) * 24, 0.18)
		flight.parallel().tween_property(chip, "rotation", i * 0.73, 0.18)
		flight.tween_property(chip, "position:y", cluster.position.y, 0.22)
		flight.parallel().tween_property(chip, "modulate:a", 0.0, 0.22)
		flight.tween_callback(chip.queue_free)
