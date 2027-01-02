extends "res://tests/FirstAscentAudit.gd"

const Land := preload("res://scripts/patrol/Relief.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Profile := preload("res://scripts/ui/ProfileInk.gd")
const Circuit := preload("res://scripts/patrol/RidgeCircuit.gd")
const DAM := "spring_sill"
const VAULT := "hollow_aqueduct"
var map: Circuit


func _run() -> void:
	if DisplayServer.get_name() != "headless" or not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	TrailOptions.values.titles = false
	map = preload("res://scenes/maps/RimeWorks.tscn").instantiate()
	map.area_title = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	rider = map.get_node("Player")
	await _frames(8)
	var flags := GameManager.story_flags.duplicate()
	var purse := Vector2i(GameManager.gold, GameManager.player_exp)
	_survey()
	if failures.is_empty():
		# Clear the original scout, without landing on the ice overhead.
		await _ride(DAM, 8010, 13700, [10170], [])
		await _ride(DAM, 13700, 8010, [10500], [])
		await _ride(DAM, 13700, 8010, [13440], [1, 0])
		await _ride(DAM, 8010, 13700, [8490, 12490], [0, 1])
		await _ride(DAM, 8010, 13700, [8490], [0])
		await _ride(DAM, 8010, 16450, [8490, 12490, 13220], [0, 1, 2])
		await _ride(DAM, 16450, 8010, [16385, 13760, 12820], [2, 1, 0])
		await _edge(true)
		await _edge(false)
		await _ride(VAULT, 11340, 13800, [], [])
		await _ride(VAULT, 13800, 11340, [], [])
		await _ride(VAULT, 11340, 13800, [11470], [0], true)
		await _ride(VAULT, 13800, 11340, [13650], [0], true)
		await _ride(VAULT, 11340, 13800, [11470, 12010], [0], true, 3)
		await _ride(VAULT, 11340, 13800, [11470, 12400], [0, 1], true)
		await _ride(VAULT, 11340, 13800, [11470, 12010], [0, 1])
		await _ride(VAULT, 13800, 11340, [13650, 13220], [0, 1])
		await _ride(DAM, 13700, 8010, [13440, 12820], [1, 0])
	_expect(flags == GameManager.story_flags and purse == Vector2i(GameManager.gold, GameManager.player_exp),
			"ice changed progress or rewards")
	if failures.is_empty():
		SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
		EquipmentManager.equip(EquipmentManager.Slot.SNOWBOARD, 1)
		SkillManager.unlock(SkillManager.Skill.CARVING)
		await _full_speed(0, 1, 42.1)
		await _full_speed(2, -1, 98.3)
	get_tree().current_scene = self
	map.queue_free()
	await _frames(5)
	for message in failures:
		push_error(message)
	if failures.is_empty():
		print("GLASS_RUN_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _survey() -> void:
	var widths := {DAM: 20350, VAULT: 24750}
	var sheet := preload("res://scripts/ui/TerrainSurvey.gd").new()
	map.survey_routes(sheet)
	for room in map.book.routes.values():
		_expect(room.has("glass_run") == widths.has(room.id), "scope " + room.id)
		if not room.has("glass_run"):
			continue
		_expect(room.width == widths[room.id], "length " + room.id)
		for bed: PackedVector2Array in room.glass_run:
			for i in range(1, bed.size()):
				_expect(sheet.runs[room.id].has([room.origin + bed[i - 1], room.origin + bed[i], false]),
						"unmapped ice " + room.id)
			for surface in [room.ground, bed]:
				var here: Vector2 = room.origin + Land.foot(surface, bed[bed.size() / 2].x) + Vector2.UP * 25
				_expect(map.book.settle_position(here) == here, "shifted berth " + room.id)


# Only stage the approach. From there the campaign's keyboard driver skis
# the live wing, including the old encounters.
func _approach(id: String, start: int) -> void:
	var room: Dictionary = map.book.routes[id]
	rider.travel_rescue_passage(room.origin + Land.foot(room.ground, start) + Vector2.UP * 25)
	await _frames(7)
	_expect(map.active.route.id == id and rider.is_on_floor(), "approach " + id)


# Both snow and ice are visible through this window. The skin must
# stop at the notch, even if the trail underneath fills the entire plot.
func _ink(skin: Patch) -> void:
	var mini := map.get_node("HUD/Minimap")
	var scale := 0.375
	var offset := Vector2(260, 110) - skin.global_position * scale
	for width in [540, 208]:
		var clip := Rect2(0, 0, width, 280)
		var trails := Profile.collect(mini._survey, offset, scale, clip, map.scene_file_path, DAM)
		var lines := Profile.exposed(skin, trails, offset, scale)
		_expect(trails.size() >= 2 and lines.size() == 1, "one exposed layer at the dam")
		if lines.size() == 1:
			var line := lines[0]
			_expect(absf(line[0].x - (260 - skin.half_width * scale)) < 0.1, "skin crosses the notch")
			_expect(line[-1].x <= width and line[-1].x >= minf(width - 2, 260 + skin.half_width * scale - 0.1),
					"incorrect clipping on the ice tongue")
			for at in line:
				var foot := map.active.to_local((at - offset) / scale)
				_expect(absf(Land.foot(skin.bed, foot.x).y - foot.y) < 0.2, "blue ice on the low road")


# Start at the same old save berths on each side. A fast run in either
# direction must stay on its ledge until the actual take-off lip.
func _full_speed(index: int, side: int, inset: float) -> void:
	var room: Dictionary = map.book.routes[DAM]
	var bed: PackedVector2Array = room.glass_run[index]
	var start := (bed[0].x if side > 0 else bed[-1].x) + side * inset
	var finish := (bed[-1].x if side > 0 else bed[0].x) - side * 38.0
	var at: Vector2 = room.origin + Land.foot(bed, start) + Vector2.UP * 26
	_expect(map.book.settle_position(at) == at, "shifted ice approach")
	_hold([KEY_S])
	rider.travel_rescue_passage(at)
	await _frames(12)
	_hold([KEY_D if side > 0 else KEY_A])
	var speed := 0.0
	for n in 500:
		await _frames(1)
		var foot := map.active.to_local(rider.global_position) + Vector2.DOWN * 24
		if not rider.is_on_floor() or absf(foot.y - Land.foot(bed, foot.x).y) > 8.0:
			_expect(false, "lost the ice at " + str(foot))
			_hold([])
			return
		speed = maxf(speed, absf(rider.velocity.x))
		if (foot.x - finish) * side >= 0:
			_expect(speed >= 820.0, "slow run on the dam")
			_hold([])
			return
	_hold([])
	_expect(false, "short run on the dam at " + str(start))


func _edge(fast: bool) -> void:
	# A long run-up once worked as a slow approach only because the
	# underside of the one-way lip erased three quarters of the speed.
	await _approach(DAM, 13510 if fast else 13440)
	# The tongue is shorter than the run-in. The edge seen from the low
	# road must still leave the whole jump across the notch.
	var ledge: PackedVector2Array = map.active.route.glass_run[1]
	var strip: Array = rider.snow_patches.filter(func(p): return p.bed == ledge)
	_expect(strip.size() == 1, "one ice strip on the tongue")
	if strip.size() == 1:
		var skin: Patch = strip[0]
		_ink(skin)
		var left := skin.position.x - skin.half_width
		var right := skin.position.x + skin.half_width
		_expect(left >= ledge[0].x and left < ledge[0].x + 24 and right <= ledge[-1].x
				and right > ledge[-1].x - 24, "painted ice outside the tongue")
		_expect(not skin.touches(map.active.to_global(ledge[0] + Vector2.LEFT * 52)),
				"false ice in the gap")
	var hp: int = rider.hp
	await _carry(KEY_A, 13410)
	await _hop(KEY_A, 38)
	if fast:
		_expect(rider.velocity.x < -430 and not rider.is_on_floor(), "no side impact on the ice lip")
	_hold([KEY_A])
	for tick in 65:
		if rider.is_on_floor():
			break
		await get_tree().physics_frame
	var start := rider.position.x
	_expect(start > 12740 and rider._underfoot() != null and rider._underfoot().kind == Patch.ICE, "missed blue ice")
	_hold([KEY_S])
	await _frames(3)
	_expect(not rider._brake_held and rider._on_ice_surface, "untrained brakes bit on ice")
	await _frames(185)
	var foot := map.active.to_local(rider.global_position) + Vector2.DOWN * 24
	print("GLASS BRAKE ", start, " -> ", foot, " speed ", rider.velocity.x)
	if fast:
		var beyond: PackedVector2Array = map.active.route.glass_run[0]
		_expect(foot.x < beyond[-1].x and absf(foot.y - Land.foot(beyond, foot.x).y) < 4
				and rider._on_ice_surface and rider.velocity.x < -300 and rider.hp == hp,
				"momentum clears the notch onto the next ice shelf")
	else:
		_expect(foot.x < 12740 and absf(foot.y - Land.foot(map.active.ground, foot.x).y) < 4
				and not rider._on_ice_surface and absf(rider.velocity.x) < 2, "skid to dry road")
	_hold([KEY_A])
	await _frames(14)
	await _hop(KEY_A, 38)
	_hold([KEY_A])
	await _frames(34)
	_hold([])
	_expect(rider.is_on_floor() and rider._on_ice_surface and rider.hp == hp, "rejoin after a skid")


func _ride(id: String, start: int, finish: int, jumps: Array, expected: Array, wet := false, hold := 38) -> void:
	await _approach(id, start)
	var room: Dictionary = map.active.route
	var hp: int = rider.hp
	var way := signi(finish - start)
	var key := KEY_D if way > 0 else KEY_A
	var trace := "%s %d" % [id, start]
	var landed := []
	var soaked := false
	var wet_entry := 0.0
	var drag := 0.0
	var step := 0
	var release := -1
	var ground := false
	var icy := false
	_hold([key])
	for tick in 1120:
		var foot := map.active.to_local(rider.global_position) + Vector2.DOWN * 24
		if tick == release:
			_hold([key])
		if rider.is_on_floor():
			ground = absf(foot.y - Land.foot(room.ground, foot.x).y) < 4
			if (foot.x - finish) * way >= 0:
				break
			for i in room.glass_run.size():
				var bed: PackedVector2Array = room.glass_run[i]
				if foot.x >= bed[0].x and foot.x <= bed[-1].x and absf(foot.y - Land.foot(bed, foot.x).y) < 4:
					if i not in landed:
						landed.append(i)
						trace += " bank%d@%s" % [i, foot.round()]
					icy = icy or rider.snow_contact.surface == Patch.ICE
					if rider.snow_contact.surface == Patch.SLUSH:
						if not soaked:
							wet_entry = absf(rider.velocity.x)
						soaked = true
						drag = maxf(drag, wet_entry - absf(rider.velocity.x))
			if step < jumps.size() and (foot.x - jumps[step]) * way >= 0:
				trace += " jump%d@%d" % [foot.x, rider.velocity.x]
				_hold([key, KEY_SPACE])
				step += 1
				release = tick + (hold if step == 2 else 38)
		await get_tree().physics_frame
	_hold([])
	trace += " drag=%d end=%s hp=%d/%d" % [drag, map.active.to_local(rider.global_position).round(), rider.hp, hp]
	print("GLASS ", trace)
	_expect(step == jumps.size() and landed == expected and soaked == wet and icy != expected.is_empty(), "line " + trace)
	if wet and jumps.size() == 1:
		_expect(drag > 100, "no melt drag " + trace)
	_expect(ground and (rider.position.x - finish) * way >= 0 and rider.hp == hp, "runout " + trace)
