extends "res://tests/SpineWeaveAudit.gd"

# SpineWeave rides the approaches and completes the actual services. Here
# keep chart ink, physical contacts and job flags independent, as on a reload.
const Chart := preload("res://scripts/ui/PrintChart.gd")
const Ink := Chart.Parcel
const Pit := preload("res://scripts/patrol/PitLamp.gd")
const Pennant := preload("res://scripts/systems/CoursePennant.gd")
const FRAME := Rect2(-800, -300, 1600, 600)
var ledges := 0
var bends := 0
var stations := 0
var knots := 0
var marks := 0


func _run() -> void:
	if DisplayServer.get_name() != "headless" or GameManager.developer_mode_enabled or SaveSystem.has_save() \
			or not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	TrailOptions.values.titles = false
	var clean := SaveSystem.capture_progress().duplicate(true)
	get_tree().current_scene = null
	for id: String in SPURS:
		label = id
		var area: String = SPURS[id][0]
		var book: Book = load("res://scripts/patrol/%sBook.gd" % Journey.BOOKS[area]).new()
		var room: Dictionary = book.routes[id]
		if not await _camp(area, room, SPURS[id][1]):
			break
		await _frames(6)
		var map = rider.get_parent()
		var mini = map.get_node("HUD/Minimap")
		mini.set_process(false)
		var chart: Chart = mini._prints
		var scene: String = map.scene_file_path
		_knots(map, room)
		# Test the actual landing plan, including the two reversals below
		# the drum and the split middle crossing on the last ridge.
		for step: Array in SPURS[id][2]:
			var rail: PackedVector2Array = room.parcel.runs[step[0]]
			_ink(chart, scene, room, rail)
			var leg: Array = room.parcel.post.legs[step[0]]
			_runout(chart, scene, room, rail, leg)
			ledges += 1
		for side in book.routes.values():
			if not side.has("switchback"):
				continue
			# Count physical decks. The first room has two names for one rail.
			for deck in side.decks:
				if not deck.get("switchback", false):
					continue
				var rail: PackedVector2Array = deck.surface
				_ink(chart, scene, side, rail)
				bends += 1
		await _visits(map, room, chart)
	# Check the first two westbound turns with a shorter key press too.
	standing_hold = 18
	for id in ["lamp_oil", "cloud_spokes"]:
		_hold([])
		SaveSystem.apply_progress(clean.duplicate(true))
		var area: String = SPURS[id][0]
		var book: Book = load("res://scripts/patrol/%sBook.gd" % Journey.BOOKS[area]).new()
		var room: Dictionary = book.routes[id]
		label = id + " short hold"
		if await _approach_parcel(area, room, SPURS[id], Post.PARCELS[id]):
			await _check_bank(book, room)
	standing_hold = 30
	# Starting slightly before or past the mark once caused a false
	# landing on the middle shelf, well before the second real drop.
	var sent := 0
	for delta_x in [-30, 10]:
		_hold([])
		SaveSystem.apply_progress(clean.duplicate(true))
		var run: Array = SPURS.heel_brake.duplicate(true)
		run[1] += delta_x
		var book: Book = load("res://scripts/patrol/%sBook.gd" % Journey.BOOKS[run[0]]).new()
		label = "drum run " + str(delta_x)
		if await _approach_parcel(run[0], book.routes.heel_brake, run, Post.PARCELS.heel_brake):
			sent += 1
	_expect(sent == 2, "skipped a rolling drop")
	_hold([])
	SaveSystem.apply_progress(clean.duplicate(true))
	await _race()
	_hold([])
	SaveSystem.apply_progress(clean.duplicate(true))
	await _shaft()
	_hold([])
	_expect(ledges == 19 and knots == 19 and bends == 29 and stations == 5 and marks == 7, "incomplete parcel map coverage")
	for problem in failures:
		push_error(problem)
	if failures.is_empty():
		print("PARCEL_MAP_AUDIT_OK ledges=", ledges, " switchbacks=", bends, " racks=", stations, " jobs=", marks, " knots=", knots, " drum_runs=", sent)
	get_tree().quit(0 if failures.is_empty() else 1)


# The last ridge needs a return through the first flag. The other two
# posts must accept a fast downhill run, including the colour of the
# cloth before contact. The parcel goes with the remaining work.
func _race() -> void:
	label = "fire_slope fast return"
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	EquipmentManager.equip(EquipmentManager.Slot.SNOWBOARD, 1)
	SkillManager.unlock(SkillManager.Skill.CARVING)
	GameManager.set_story_flag("sled_flag")
	var room: Dictionary = preload("res://scripts/patrol/LuneBook.gd").new().routes.fire_slope
	var start: float = room.sections[2].start + 20
	if not await _camp("MoonTraverse", room, start):
		return
	var hill = rider.get_parent().active
	var gates: Array = hill.activities.filter(func(a): return a.get("signal_id", "") == "cross_slope")
	var open := {}
	_hold([KEY_D])
	for tick in 630:
		await _frames(1)
		for gate in gates:
			var ahead: float = gate.pos.x - rider.position.x
			if ahead > 100 and ahead < 260 and rider.velocity.x > 830 and gate.obj.trim == Pennant.Trim.OPEN:
				open[gate.stamp] = true
		if GameManager.has_story_flag("cross_slope_2"):
			break
	_expect(open.has("cross_slope_1") and open.has("cross_slope_2"), "good speed showed a red flag")
	_expect(gates.size() == 3 and gates[1].down and gates[2].down and not gates[0].down
			and hill.marks.sled_flag.sack.visible, "wrong pending return flag")
	# Come back through the same lower ridge after restoring a partial
	# delivery. The first flag is uphill from the original approach.
	_hold([])
	var saved := SaveSystem.read_slot(SaveSystem.active_slot)
	SaveSystem.apply_progress(saved, true)
	if not await _camp("MoonTraverse", room, room.sections[2].start + room.sections[2].length - 80):
		return
	hill = rider.get_parent().active
	var sack: Sprite2D = hill.marks.sled_flag.sack
	var first: Vector2 = hill.book.flag_positions(room, 2)[0]
	_expect(sack.visible and absf(first.x - sack.position.x - 127) < 1.0
			and not GameManager.has_story_flag("cross_slope_0")
			and GameManager.has_story_flag("cross_slope_1") and GameManager.has_story_flag("cross_slope_2"),
			"wrong flag after restoring downhill pass")
	var guide := Guide.new()
	guide.attach(self, false)
	await guide.coast(start)
	var flags: Dictionary = SaveSystem.read_slot(SaveSystem.active_slot).get("story_flags", {})
	_expect(not guide.failed and flags.get("cross_slope", false)
			and not hill.marks.sled_flag.sack.visible, "return pass did not send the flag")


# The cart returns through the unlit shaft. Meet the second hammer with
# the ordinary board and no goggles, reacting to the start of the return.
func _shaft() -> void:
	label = "cart return"
	var room: Dictionary = preload("res://scripts/patrol/FaultBook.gd").new().routes.spare_axle
	if not await _camp("ChimeFault", room, 15055):
		return
	var map = rider.get_parent()
	var veil: Pit = map.get_children().filter(func(node): return node is Pit)[0]
	var swings: Array = map.active.activities.filter(func(a): return a.kind == "hammer")
	var rig = swings.back().obj
	var hp := GameManager.player_hp
	var delay := -1
	_hold([KEY_D])
	for tick in 250:
		await _frames(1)
		if not rig.swinging() or GameManager.player_hp < hp:
			break
		if delay < 0:
			if not rig._warned or absf(rig.global_position.x - rider.global_position.x) > 180:
				continue
			veil._process(0.0)
			var light: Vector4 = veil.shade.get_shader_parameter("chime")
			var face: Vector2 = map.get_canvas_transform() * rig.head()
			_expect(light.w > 0.8 and Vector2(light.x, light.y).distance_to(face) < 1.0,
					"the lamp missed the moving iron")
			delay = 0
		delay += 1
		if delay == 10:
			_hold([KEY_D, KEY_J])
		if delay == 12:
			_hold([KEY_D])
	_hold([KEY_S])
	veil._process(0.0)
	var quiet: Vector4 = veil.shade.get_shader_parameter("chime")
	_expect(delay >= 10 and not rig.swinging() and GameManager.player_hp == hp and quiet.w == 0,
			"late warning, missed counter or light left on in the shaft")


func _check_bank(book: Book, room: Dictionary) -> void:
	# Old checkpoints and dropped gear must still land on the two shelves,
	# with the skis above the one-way surface instead of beneath it.
	var former := [Vector2(2720, 667), Vector2(2620, 532)] if room.id == "lamp_oil" else [
			Vector2(20630, 792), Vector2(20540, 652)]
	for i in former.size():
		var saved: Vector2 = room.origin + former[i] - BOOTS
		var gap: float = room.origin.y + Book.Land.foot(room.parcel.runs[i], former[i].x).y - saved.y
		_expect(book.settle_position(saved) == saved and gap >= 20 and gap < 80,
				label + " old berth slipped through shelf " + str(i))
	# Entering at this offset puts the skis on a shallow joint at full
	# speed. Never accept a lower floor as a successful traverse.
	var rail: PackedVector2Array = room.parcel.runs[1]
	var right := rail[-1].x - 56.5
	_hold([KEY_S])
	await _visit(rider.get_parent(), room, Book.Land.foot(rail, right))
	await _frames(8)
	var health := GameManager.player_hp
	# Allow a second to start, then an average of 300 px/s uphill.
	var limit := ceili((1.0 + (right - rail[0].x) / 300.0) * Engine.physics_ticks_per_second)
	_hold([KEY_A])
	for tick in limit:
		await _frames(1)
		var foot: Vector2 = rider.global_position + BOOTS - room.origin
		if foot.y > Book.Land.foot(rail, foot.x).y + 8:
			_hold([KEY_S])
			_fail(label + " fell through the return at " + str(foot))
			return
		if foot.x <= rail[0].x + 38:
			_hold([KEY_S])
			_expect(GameManager.player_hp == health, label + " lost health on the return")
			return
	_hold([KEY_S])
	_fail(label + " failed to cross the return bank")


# Use the independent riding script for the bearing and takeoff.
# A drum drop leaves the old bank before turning back on the new one.
func _knots(map, room: Dictionary) -> void:
	var ink = map.active.get_node_or_null("ParcelTracks")
	var run: Array = SPURS[room.id]
	var steps: Array = run[2]
	if not ink or ink.marks.size() != steps.size():
		_fail(room.id + " missing knots")
		return
	var source: PackedVector2Array = room.ground
	for i in steps.size():
		var step: Array = steps[i]
		var mark: Dictionary = ink.marks[i]
		var way: int = step[1]
		var drop: bool = step.size() >= 4 and step[3] == 0
		var x: float = run[1]
		if drop:
			x = source[-1 if way > 0 else 0].x - way * 62
		elif step.size() >= 4:
			x = step[3]
		elif step.size() == 3:
			x = step[2]
		_expect(mark.target == step[0] and mark.way == way and mark.edge == source \
				and mark.point == Book.Land.foot(source, x) and mark.drop == drop \
				and mark.get("short", false) == (step.size() > 4), label + " wrong departure " + str(i))
		_expect(not ink.highlighted(mark), label + " already highlighted " + str(i))
		source = room.parcel.runs[step[0]]
		knots += 1
	var service: String = room.parcel.post.service
	GameManager.set_story_flag(service)
	for mark in ink.marks:
		_expect(ink.highlighted(mark) != mark.drop, label + " premature or missing glow")
	if room.id == "heel_brake":
		GameManager.set_story_flag("sled_drum_free")
		_expect(ink.marks.all(func(m): return ink.highlighted(m)), label + " dark open drum")
		GameManager.set_story_flag("sled_drum_free", false)
	GameManager.set_story_flag(service, false)


func _ink(chart: Chart, scene: String, room: Dictionary, rail: PackedVector2Array) -> void:
	var foot: Vector2 = room.origin + Book.Land.foot(rail, (rail[0].x + rail[-1].x) * 0.5)
	var id: String = room.id
	GameManager.discover_room(scene, id)
	GameManager.restore_chart({})
	_expect(chart.layers(id, foot, -foot, 1, FRAME).is_empty(), id + " unsurveyed shelf")
	GameManager.chart_ground(scene, id, foot)
	for zoom in [0.0625, 0.28]:
		var lines := chart.layers(id, foot, -foot * zoom, zoom, FRAME)
		var lit := lines.filter(func(l): return l.active)
		_expect(lit.size() == 1 and lit[0].stroke[0].x < 0 and lit[0].stroke[-1].x > 0, id + " wrong shelf " + str(foot))
		var dark := chart.layers(id, Vector2.INF, -foot * zoom, zoom, FRAME)
		_expect(not dark.any(func(l): return l.active), id + " highlighted while away")
		for line in lines:
			for point: Vector2 in line.stroke:
				_expect(absf(point.x) <= GameManager.CHART_CELL.x * 3.01 * zoom, id + " ink crossed the fog")


# A shelf should stay continuous underfoot through a reversal, including
# both runouts when the rider is looking through a narrow window.
func _runout(chart: Chart, scene: String, room: Dictionary, rail: PackedVector2Array, leg: Array) -> void:
	var left := mini(leg[0], leg[1])
	var right := maxi(leg[0], leg[1])
	var mid := (left + right) * 0.5
	for x: float in [mid, rail[0].x + 72.0, rail[-1].x - 72.0]:
		var foot: Vector2 = room.origin + Book.Land.foot(rail, x)
		GameManager.chart_ground(scene, room.id, foot)
		var lines := chart.layers(room.id, foot, -foot, 1.0, Rect2(-67, -85, 134, 170))
		var lit := lines.filter(func(l): return l.active)
		if lit.size() != 1:
			_fail(room.id + " no active ink underfoot")
			continue
		var line: PackedVector2Array = lit[0].stroke
		_expect(line[0].x >= -67 and line[0].x < -50 and line[-1].x > 50 and line[-1].x <= 67,
				room.id + " broken or unclipped shelf at " + str(x))
		for point in line:
			var ground: Vector2 = room.origin + Book.Land.foot(rail, point.x + x)
			_expect(absf(point.y + foot.y - ground.y) < 1.0, room.id + " ink left the surface")


func _visit(map, room: Dictionary, point: Vector2) -> void:
	rider.travel_rescue_passage(room.origin + point + Vector2.UP * 26)
	map._refresh_room_membership()
	for tick in 20:
		await _frames(1)
		if tick >= 3 and rider.is_on_floor():
			break
	var gap: Vector2 = rider.global_position + BOOTS - room.origin - point
	_expect(gap.length() < 8 and rider.is_on_floor(), label + " missed test floor " + str(point) + " by " + str(gap))


func _visits(map, room: Dictionary, chart: Chart) -> void:
	var id: String = room.id
	var post: Dictionary = Post.PARCELS[id]
	var scene: String = map.scene_file_path
	var at: Vector2 = room.origin + room.parcel.seat
	GameManager.restore_chart(null)
	_expect(not chart.encounter(map, id) and chart.known(id).is_empty(), id + " legacy map invented visit")
	# Visit the remote service first, without doing the job. Only the rack
	# can give it meaning, and the flags must each have their own toe.
	var targets: Array[Vector2] = []
	if map.active.marks.has(post.service):
		targets.append(map.active.marks[post.service].position)
	else:
		for gate in map.active.activities:
			if gate.get("signal_id", "") == post.service:
				targets.append(gate.pos)
	for local in targets:
		await _visit(map, room, local)
		_expect(chart.encounter(map, id) and not chart.encounter(map, id), id + " work stamped incorrectly")
		_expect(chart.known(id).is_empty(), id + " revealed parcel at service")
		marks += 1
	await _visit(map, room, Book.Land.foot(room.ground, room.parcel.seat.x))
	_expect(not chart.encounter(map, id) and chart.known(id).is_empty(), id + " lower road claimed rack")
	await _visit(map, room, room.parcel.seat)
	_expect(chart.encounter(map, id) and not chart.encounter(map, id), id + " rack not stamped once")
	var stamps := chart.known(id)
	if stamps.size() != 1:
		_fail(id + " missing parcel")
		return
	var first: Dictionary = stamps[0]
	_expect(not first.done and not first.waiting and not first.has("icon"), id + " visit replaced the parcel")
	if id == "heel_brake":
		_expect("松闸" in Ink.caption(first) and first.targets.is_empty()
				and not chart.center(id).is_finite(), "unseen handbrake got a pin on the lower rack")
		await _unwind(map, room, chart)
	_expect(chart.center(id) == at, id + " a usable rack should be marked")
	GameManager.set_story_flag(post.part)
	var ink = map.active.get_node_or_null("ParcelTracks")
	_expect(ink and ink.found and not ink.marks.any(func(m): return ink.highlighted(m)), label + " kept empty route")
	var seen: Dictionary = GameManager.sighted_places[scene].duplicate()
	# Old or damaged stamps on the same sheet cannot send a skier to a
	# bogus coordinate. This also applies to a legacy fully visible room.
	GameManager.sighted_places[scene] = {first.stamp:true, "work/%s:12:17" % post.service:true,
			"work/%s_0:12:17" % post.service:true, "work/%s:999999999999999999999999:5" % post.service:true}
	_expect(chart.known(id)[0].waiting and not chart.known(id)[0].has("icon") and not chart.center(id).is_finite(),
			id + " sent the skier to an empty rack before visiting the work site")
	if id != "heel_brake":
		_expect("寄件架" in Ink.caption(chart.known(id)[0]), id + " lost bearing before finding the work")
	GameManager.sighted_places[scene] = seen
	if id == "heel_brake":
		var slip := chart.known(id)[0]
		_expect(slip.targets.is_empty() and not chart.center(id).is_finite() and "接矿车" in Ink.caption(slip),
				"scale without cart")
		await _cart_trip(map, room, chart, targets[0])
	var snapshot := SaveSystem.capture_progress().duplicate(true)
	GameManager.restore_chart({})
	_expect(chart.known(id).is_empty(), id + " leaked onto blank page")
	SaveSystem.apply_progress(snapshot)
	# Applying a slot clears the live room. A normal reload mounts the
	# hillside again, while this test keeps its existing nodes.
	MapRoom.at_point(get_tree().get_nodes_in_group("map_room"), rider.global_position).activate_for_player(rider)
	_expect(GameManager.current_room_id == id, id + " wrong room on return")
	var pending := chart.known(id)[0]
	_expect(not pending.done and pending.waiting and pending.targets.size() == targets.size(), id + " lost receipt")
	_expect("寄件架" not in Ink.caption(pending) and Ink.caption(pending).length() <= 10,
			id + " repeated the directions at a marked work site")
	match id:
		"lamp_oil", "signal_hill":
			var fixture: Sprite2D = map.active.marks[post.service].main
			_expect(pending.icon.region == fixture.region_rect and pending.icon.atlas == fixture.texture,
					id + " map mismatches the work site")
			_hearth(map, post, false)
		"cloud_spokes":
			_expect(pending.icon.region == Ink.Goods.DETAIL[Ink.Goods.FAN]
					and pending.icon.atlas == Ink.Goods.WIND, "missing fan")
		"heel_brake":
			_expect(pending.icon.region == Ink.Yard.region(Ink.Yard.SCALE)
					and pending.icon.atlas == map.active.marks.weight_in.beam.texture, "missing weighbeam")
		"fire_slope":
			_expect(not pending.has("icon") and post.art == Ink.Goods.PENNANT, "lost pennant")
	_expect(chart.center(id) in pending.targets and chart.center(id) != at, id + " missed the visited work site")
	for local in targets:
		var foot: Vector2 = (room.origin + local).floor()
		_expect(foot in pending.targets, id + " wrong service floor " + str(foot))
		var icons: Array[Dictionary] = []
		chart.add_markers(icons, id, -foot, 1, Rect2(-24, -48, 48, 96), true)
		_expect(icons.size() == 1 and icons[0].toe == Vector2.ZERO, id + " misplaced pin")
	var runs := chart.layers(id, at, -at, 1, FRAME)
	_expect(runs.filter(func(r): return r.active).size() == 1, id + " lost the rack floor after collection")
	await _frame_return(map, room, pending.targets[0])
	if id == "fire_slope":
		var full: FullMap = map.get_node("HUD/Minimap/FullMap")
		full.open_map()
		await _frames(4)
		var before := GameManager.story_flags.duplicate()
		for i in 4:
			await _follow(i % 2 == 1)
			_expect(full.is_open() and full._arrival == pending.targets[i % 3], "keyboard and pad follow the same flags")
			_flag_frame(full, pending.targets)
			var flags: Array[Dictionary] = []
			chart.add_markers(flags, id, -full._arrival * 0.1, 0.1, FRAME, false, full._arrival)
			var selected := flags.filter(func(m): return m.selected)
			_expect(flags.size() == 3 and selected.size() == 1 and selected[0].toe == Vector2.ZERO,
					"distinguish the selected flag from the other two")
		_expect(before == GameManager.story_flags, "inspecting a flag cannot cross it")
		full.close_map()
		# A rider can enter the same marked run from either end without
		# selecting a particular flag. Keep the whole run in that first view.
		for side in [-1, 0, 1]:
			var edge := targets[side + 1]
			await _visit(map, room, Book.Land.foot(room.ground, edge.x + 266 * side))
			full.open_map()
			await _frames(3)
			_flag_frame(full, pending.targets)
			_zoom_run(full, pending.targets[1])
			await _point_at_flag(full, pending.targets, 1 - side)
			full.close_map()
		for n in [2, 0]:
			GameManager.set_story_flag("cross_slope_" + str(n))
		var remaining := chart.known(id)[0]
		var parcel: Sprite2D = map.active.marks[post.part].sack
		_expect(parcel.visible and absf(parcel.position.x + 127.0 - targets[1].x) < 1.0,
				"the tag still hangs at a completed flag")
		_expect(remaining.targets.size() == 1 and "1面旗" in Ink.caption(remaining)
				and chart.center(id) == remaining.targets[0] and "从左侧" in Ink.caption(remaining),
				"missed the eastbound downhill post")
		GameManager.set_story_flag("cross_slope_0", false)
		_expect("2面旗" in Ink.caption(chart.known(id)[0]), "wrong partial flag count")
		GameManager.set_story_flag("cross_slope_1")
		remaining = chart.known(id)[0]
		_expect(remaining.targets.size() == 1 and "从右侧" in Ink.caption(remaining)
				and remaining.targets[0] == (room.origin + targets[0]).floor(), "missed the westbound return")
	# A service can also be completed before the parcel. Neither state
	# should mark the work sent until both flags are present.
	GameManager.set_story_flag(post.part, false)
	GameManager.set_story_flag(post.service)
	if id in ["lamp_oil", "signal_hill"]:
		_hearth(map, post, true)
	var early := chart.known(id)[0]
	_expect(not early.done and not early.waiting and chart.center(id) == at, id + " sent without item")
	GameManager.set_story_flag(post.part)
	var sent := chart.known(id)[0]
	_expect(sent.done and not sent.waiting and not sent.has("icon") and "村口" in Ink.caption(sent),
			id + " no confirmation")
	var empty: Array[Dictionary] = []
	chart.add_markers(empty, id, -at, 1, FRAME, true)
	_expect(sent.targets.is_empty() and empty.is_empty() and not chart.center(id).is_finite(),
			id + " an empty shelf stayed marked after delivery")
	stations += 1


func _hearth(map, post: Dictionary, lit: bool) -> void:
	var station = map.active.marks[post.service]
	var fixture: Sprite2D = station.main
	var reflection := station.get_node_or_null("ReflectedLight") as PointLight2D
	_expect(reflection and reflection.enabled == lit and (fixture.material == null) == lit,
			label + " light does not follow service")
	if post.service == "coals_glow":
		var flame := fixture.get_node_or_null("Flame") as Sprite2D
		_expect(flame and flame.visible == lit, label + " wrong fire in bowl")
	else:
		var rack = map.active.marks[post.part]
		_expect(fixture.region_rect == Ink.Goods.DETAIL[Ink.Goods.LAMP]
				and rack.main.material != null, label + " empty lamp already burning")


func _flag_frame(full: FullMap, targets: PackedVector2Array) -> void:
	var center := full._arrival if full._arrival.is_finite() else rider.global_position
	var view := full._survey_view(center, FullMap.SURVEY_ZOOM)
	var safe := Rect2(Vector2.ZERO, full._map_canvas.size).grow(-52)
	_expect(safe.has_point(view * (rider.global_position + BOOTS) + Vector2.UP * 26),
			"lost the rider while surveying the race")
	for target in targets:
		_expect(safe.has_point(view * target + Vector2.UP * 24),
				"known flag off the page at " + str(target))


func _point_at_flag(full: FullMap, targets: PackedVector2Array, index: int) -> void:
	var flags := GameManager.story_flags.duplicate()
	var pin := GameManager.atlas_room
	var point := full._survey_view(rider.global_position, full._zoom) * targets[index] + Vector2.UP * 24
	# Standing on the middle flag makes layout move it clear of the rider.
	if index == 1:
		var moved := full._site_markers.filter(func(mark): return mark.points[0] == targets[index])
		_expect(moved.size() == 1 and full._site_at(point).is_empty(), "the rider stole the middle flag")
		if moved.is_empty():
			return
		point = moved[0].rect.get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = down
		full._on_map_canvas_input(event)
	_expect(full._arrival == targets[index] and full._local_job(), "click missed the individual flag")
	await _frames(3)
	await _follow(index == 0)
	_expect(full._arrival == targets[(index + 1) % targets.size()], "resume the course after a mouse selection")
	_expect(flags == GameManager.story_flags and pin == GameManager.atlas_room, "looking at a flag changed progress")


func _zoom_run(full: FullMap, target: Vector2) -> void:
	var center := rider.global_position
	var pointer := full._survey_view(center, full._zoom) * target
	full._step_zoom(true, pointer)
	var after := full._survey_view(center, full._zoom) * target + full._pan
	_expect(after.distance_to(pointer) < 0.5, "zoom shifted a flag by %s before selection" % str(after - pointer))
	full._step_zoom(false, pointer)
	_expect(full._pan.length() < 0.5, "zooming back drifted off the run")


func _frame_return(map, room: Dictionary, target: Vector2) -> void:
	var full: FullMap = map.get_node("HUD/Minimap/FullMap")
	var tracks := GameManager.charted_tracks.duplicate(true)
	var pin := GameManager.atlas_room
	full.open_map()
	full.set_filter(FullMap.MapFilter.ALL)
	await _frames(4)
	await _follow(false)
	var area := Rect2(Vector2.ZERO, full._map_canvas.size)
	var boot: Vector2 = rider.global_position + BOOTS
	var view := full._survey_view(target, full._zoom)
	var window := area.grow(-60)
	_expect(full._local_job() and full._arrival == target and window.has_point(view * target)
			and window.has_point(view * boot - Vector2.DOWN * 26), room.id + " lost one end of the return")
	var pointer := view * target
	full._step_zoom(true, pointer)
	var closer := full._survey_view(target, full._zoom)
	_expect(closer.x.x > view.x.x and (closer * target + full._pan).distance_to(pointer) < 0.5,
			room.id + " moved the target under the mouse")
	full._step_zoom(false, pointer)
	_expect(full._pan.length() < 0.5, room.id + " pointer zoom drift")
	for i in 5:
		full._step_zoom(true)
	var focus := full._survey_view(target, full._zoom)
	_expect((focus * target + full._pan).distance_to(area.size * Vector2(0.5, 0.54)) < 1.0,
			room.id + " missed the work floor at close zoom")
	full._locate_rider()
	_expect(not full._local_job() and not full._arrival.is_finite() and GameManager.atlas_room == pin
			and GameManager.charted_tracks == tracks, room.id + " changed the survey or bookmark")
	full.close_map()


func _follow(pad: bool) -> void:
	for down in [true, false]:
		var event: InputEvent
		if pad:
			event = InputEventJoypadButton.new()
			event.button_index = JOY_BUTTON_X
		else:
			event = InputEventKey.new()
			event.keycode = KEY_F
			event.physical_keycode = KEY_F
		event.pressed = down
		get_viewport().push_input(event, true)
		await _frames(2)


func _unwind(map, room: Dictionary, chart: Chart) -> void:
	var brake: Vector2 = map.active.marks.sled_drum_free.global_position
	await _visit(map, room, brake - room.origin)
	_expect(chart.encounter(map, room.id) and not chart.encounter(map, room.id), "brake visit")
	_expect(chart.center(room.id) == brake, "handbrake drawn on the wrong floor")
	var full: FullMap = map.get_node("HUD/Minimap/FullMap")
	full.open_map()
	await _frames(4)
	await _follow(false)
	_expect(full.is_open() and full._arrival == brake and not GameManager.has_story_flag("sled_drum_free"),
			"locating the brake should not release it")
	full.close_map()
	await _frames(5)
	await _tap(KEY_F)
	_hold([KEY_S])
	await _frames(92)
	_expect(GameManager.has_story_flag("sled_drum_free"), "could not release the drum on skis")
	await _visit(map, room, room.parcel.seat)


func _cart_trip(map, room: Dictionary, chart: Chart, scale: Vector2) -> void:
	var hall: Dictionary = map.book.routes.sorting_gate
	var stop: Dictionary = hall.stops.filter(func(t): return t.flag == "cart_chain")[0]
	var seat := Book.stop_seat(hall, stop).origin
	var floor_pos := Book.Land.foot(Book.support(hall, seat), seat.x)
	var scene: String = map.scene_file_path
	await _visit(map, hall, floor_pos)
	GameManager.chart_ground(scene, hall.id, hall.origin + seat)
	_expect(not chart.known(room.id)[0].has("destination"), "cart seen through the lens")
	_expect(chart.encounter(map, hall.id) and not chart.encounter(map, hall.id), "cart visit")
	var hitch: Vector2 = map.active.marks.cart_chain.global_position
	_expect(chart.center(hall.id) == hitch, "cart stamp does not match its hitch")
	var overview := {room.id:["bookmark"]}
	chart.add_stops(overview)
	_expect(overview[room.id] == ["bookmark"] and overview[hall.id].size() == 1
			and overview[hall.id][0].icon.region == Ink.Goods.DETAIL[Ink.Goods.CART]
			and chart.known(room.id)[0].icon == overview[hall.id][0].icon, "duplicate or missing cart")
	await _visit(map, room, room.parcel.seat)
	var full: FullMap = map.get_node("HUD/Minimap/FullMap")
	full.open_map()
	await _frames(4)
	var flags := GameManager.story_flags.duplicate()
	GameManager.mark_destination("ChimeFault", hall.id)
	await _follow(true)
	_expect(full.is_open() and full._selected_room_id == hall.id and full._arrival == hitch
			and GameManager.current_room_id == room.id, "map did not preview the hitch in the other room")
	await _tap(KEY_TAB)
	_expect(full._selected_room_id == room.id and GameManager.atlas_room == hall.id
			and flags == GameManager.story_flags, "preview changed the pin or the job")
	full.close_map()
	_hold([KEY_S])
	await _visit(map, hall, floor_pos)
	await _frames(8)
	await _tap(KEY_F)
	_hold([KEY_S])
	await _frames(10)
	_expect(GameManager.has_story_flag("cart_chain") and not chart.center(hall.id).is_finite(), "empty hitch")
	overview = {hall.id:["bookmark"]}
	chart.add_stops(overview)
	_expect(overview[hall.id] == ["bookmark"] and overview[room.id].size() == 1
			and chart.known(hall.id)[0].icon == overview[room.id][0].icon, "duplicate or missing scale")
	full.open_map()
	await _frames(4)
	await _follow(false)
	_expect(full._selected_room_id == room.id and full._arrival == room.origin + scale
			and GameManager.current_room_id == hall.id and not full._local_job(),
			"could not look back from the cart to the scale")
	_expect(full._prints.is_target(room.id, full._arrival),
			"missing highlight at the scale %s vs %s" % [full._arrival, chart.center(room.id)])
	full.close_map()
	await _visit(map, room, room.parcel.seat)
