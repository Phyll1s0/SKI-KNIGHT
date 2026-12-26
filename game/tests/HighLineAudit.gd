extends "res://tests/SkiTraversalAudit.gd"

# Isolate the route from combat, but use the real rider, jump, one-way
# contacts, slope solver and speed changes. Both directions keep the
# chapter's world offset, including beds more than 100,000 pixels up.
const Circuit := preload("res://scripts/patrol/RidgeCircuit.gd")
const Hill := preload("res://scripts/patrol/RidgeSide.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Lantern := preload("res://scripts/patrol/ReturnLantern.gd")
const Lines := preload("res://scripts/patrol/HighLines.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Wake := preload("res://scripts/patrol/TrailWake.gd")
const Deck := preload("res://scripts/systems/SnowCrossing.gd")
const Player := preload("res://scenes/player/Player.tscn")
const Books := [
	preload("res://scripts/patrol/PineBook.gd"),
	preload("res://scripts/patrol/RimeBook.gd"),
	preload("res://scripts/patrol/AbbeyBook.gd"),
	preload("res://scripts/patrol/FaultBook.gd"),
	preload("res://scripts/patrol/LuneBook.gd")]
var lines := 0
var sounded := 0
var sealed := 0
var singers := 0
var bridges := 0
var replies := 0
var spurs := 0


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_check_lines.call_deferred()


func _check_lines() -> void:
	TrailOptions.values.titles = false
	await _missed_mail_hatch()
	for direction in [1, -1]:
		for approach in ["slide", "wait", "cut", "jump"]:
			await _swing_bridge(direction, approach)
	for source in Books:
		var book = source.new()
		for room in book.routes.values():
			_survey(room)
			await _low_joints(room)
			# The mail hoist adds a second way out, not a replacement
			# for the three lamps on the original return climb.
			if room.category == book.HIDDEN and (room.ports.size() == 1 or Lantern.POSTS.has(room.id)):
				await _return_trip(book, room)
			if room.category != book.MAIN:
				continue
			_expect(room.has("run"), room.id + " missing upper line")
			if not room.has("run"):
				continue
			_expect(room.run.span >= 1200 and room.run.span <= 2200, room.id + " upper and lower crossover")
			lines += 1
			if room.has("practice_phrase"): singers += 1
			for bank in room.run.banks:
				for at in bank:
					_expect(Land.foot(room.ground,at.x).y - at.y >= 40, room.id + " room below the lip")
			for deck in room.decks:
				if deck.has("fracture"): bridges += 1
			for way in [1, -1]:
				await _ride(room, way)
				if room.has("practice_phrase"):
					await _ride(room, way, 32)
				if book.chapter == 2:
					await _ride(room, way, 18, true)
	_expect(lines == 59 and bridges == 13 and singers == 3, "main lines, ice spans and optional songs")
	_expect(replies == 12, "missing return lamps: %s" % replies)
	_expect(spurs == Lines.SPURS.size(), "not all side rises have a hook")
	_expect(sounded >= 7 and sealed == 40, "rhythm approaches and defended purses")
	await _side_spans()
	print("HIGH_LINES ", lines, " ICE ", bridges, " MOON ", singers, " SENTRIES ", sealed, " RHYTHM ", sounded)
	await _frames(120)
	for message in failures: push_error(message)
	if failures.is_empty(): print("HIGH_LINE_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


# The low line can time the swing or catch it on the blade. The high
# crossing must remain usable regardless of the pendulum's phase.
func _swing_bridge(way: int, approach: String) -> void:
	var map = preload("res://scenes/maps/ChimeFault.tscn").instantiate()
	map.area_title = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	await _frames(6)
	var player := map.get_node("Player") as CharacterBody2D
	var room: Dictionary = map.book.routes.upstroke
	var banks: Array = room.run.banks.duplicate()
	if way < 0:
		banks.reverse()
	var start: float = room.run.center - way * 590.0
	var deck: PackedVector2Array = banks[0] if approach == "jump" else room.ground
	player.travel_rescue_passage(room.origin + Land.foot(deck, start) + Vector2.UP * 29)
	await _frames(29 if approach == "wait" else 12)
	var rigs: Array = map.active.activities.filter(func(item): return item.kind == "hammer")
	var label := "upstroke %d %s" % [way, approach]
	_expect(rigs.size() == 1, label + " missing pendulum")
	if rigs.size() == 1:
		var rig = rigs[0].obj
		var axis: float = (room.run.banks[0][-1].x + room.run.banks[1][0].x) * 0.5
		_expect(absf(rig.position.x - axis) < 1, label + " wheel not over the gap")
		var action := "move_right" if way > 0 else "move_left"
		var hp: int = player.hp
		var press := -1
		var landed := false
		var distance := 0.0
		Input.action_press(action)
		for tick in 420:
			var foot: Vector2 = map.active.to_local(player.global_position)
			distance = (foot.x - axis) * way
			if distance > 440:
				break
			if press == -1:
				var reach: float = (rig.head().x - player.global_position.x) * way
				if approach == "cut" and reach < (148 if way > 0 else 116):
					Input.action_press("attack")
					press = tick
				elif approach == "jump" and distance > -190:
					Input.action_press("jump")
					press = tick
			elif tick == press + 20:
				Input.action_release("attack")
				Input.action_release("jump")
			if distance > 140 and player.is_on_floor() and absf(foot.y + 24 - Land.foot(banks[1], foot.x).y) < 15:
				landed = true
			await get_tree().physics_frame
		Input.action_release(action)
		Input.action_release("jump")
		Input.action_release("attack")
		_expect(distance > 420, label + " trapped")
		_expect(player.hp < hp if approach == "slide" else player.hp == hp, label + " unexpected contact")
		_expect(approach != "jump" or landed, label + " missed far lip")
		_expect(approach != "cut" or rig._hoisted > 0, label + " missed returning hammer")
	get_tree().current_scene = self
	map.queue_free()
	await _frames(4)


func _survey(room: Dictionary) -> void:
	if not room.decks.is_empty():
		_check_soffits(room)
	if Lines.SPURS.has(room.id):
		var hook: float = Lines.SPURS[room.id]
		for bend in room.sections:
			if bend.has("rise") and is_equal_approx(bend.start + bend.rise.x, hook):
				spurs += 1
		var rise := 0.0
		for step in range(400, 1201, 100):
			rise = maxf(rise, Land.foot(room.ground, hook).y - Land.foot(room.ground, hook + step).y)
		_expect(rise > 100 and not (room.stops + room.ports).any(func(s): return absf(s.place.x - hook) < 760),
				"clear approach to a real climb: " + room.id)
		if room.has("score"):
			_expect(hook < room.score.x - 300 or hook > room.score.y + 300, "bell in a puzzle: " + room.id)
	var here := 0
	for item in room.stops:
		if item.has("notes"):
			sounded += 1
			_expect(item.notes.size() in [3,4], room.id + " moving phrase")
		if item.has("sentry"):
			sealed += 1
		if item.kind == "patrol":
			here += 1
			for guard in room.stops:
				if guard.kind == "guard":
					_expect(absf(guard.place.x-item.place.x) >= 4000, room.id + " breathing space at keeper")
	if room.category == Hill.Book.MAIN:
		_expect(here > 0, room.id + " unstaffed")


# A capsule climbing into a thin one-way platform can bounce in place
# indefinitely. Include flush joints and both sides of the glacial winch.
func _low_joints(room: Dictionary) -> void:
	for deck in room.decks:
		if deck.has("balance") or deck.has("fracture"): continue
		for end: Vector2 in [deck.surface[0], deck.surface[-1]]:
			var gap := Land.foot(room.ground, end.x).y - end.y
			var winch := false
			for lift in room.lifts:
				if absf(lift[1].x - end.x) < 970:
					winch = true
					break
			if gap > (66.0 if winch else 42.0) or end.x < 500 or end.x > room.width - 500:
				continue
			for way in [1, -1]:
				for run in [110, 440]:
					await _lip(room, end.x, way, run)


func _lip(room: Dictionary, x: float, way: int, run: float) -> void:
	var hill := Hill.new()
	hill.position = room.origin
	hill.route = room
	hill.ground = room.ground
	hill.set_physics_process(false)
	hill.set_process(false)
	add_child(hill)
	hill.add_child(Hill.snowline(Land.bedrock(room.ground)))
	for deck in room.decks:
		if deck.has("balance") or deck.has("fracture"): continue
		var ledge := StaticBody2D.new()
		Deck.install_deck(ledge, deck.surface)
		hill.add_child(ledge)
	var rider := Player.instantiate() as CharacterBody2D
	Circuit.prepare_runner(rider)
	rider.position = Land.foot(room.ground, x - way * run) + Vector2.UP * 25
	hill.add_child(rider)
	hill.rider = rider
	await _frames(4)
	var action := "move_right" if way > 0 else "move_left"
	Input.action_press(action)
	var bounces := 0
	var grounded := true
	for tick in 340:
		if (rider.position.x - x) * way > 212: break
		if grounded and not rider.is_on_floor(): bounces += 1
		grounded = rider.is_on_floor()
		await get_tree().physics_frame
	Input.action_release(action)
	_expect((rider.position.x - x) * way > 200 and bounces < 6,
			"%s:%d trapped from %d px (dir=%d): at %s, bounced %d times" % [room.id, x, run, way, rider.position, bounces])
	hill.queue_free()
	await _frames(3)


func _check_soffits(room: Dictionary) -> void:
	var hill := Hill.new()
	hill.route = room
	hill.ground = room.ground
	hill._lowlands.append(room.ground)
	var trays := 0
	for deck in room.decks:
		if deck.has("fracture"):
			continue
		if deck.has("balance"):
			# OreStair installs one-way contacts only after the chain settles.
			# They have no stone soffit. Match the chart to the actual trays.
			const Stair := preload("res://scripts/patrol/OreStair.gd")
			var edge: PackedVector2Array = deck.surface
			var half := Vector2.RIGHT * Stair.HALF
			_expect(room.id == "blue_log" and trays < Stair.STEPS.size() and edge.size() == 2
					and edge[0] == Stair.STEPS[trays] - half and edge[1] == Stair.STEPS[trays] + half,
					room.id + " suspended step does not match the settled platform")
			trays += 1
			continue
		hill._build_sill(deck)
		var shell := hill.shelves[-1]
		var top: PackedVector2Array = deck.surface
		_expect(shell.slice(0, top.size()) == top, room.id + " snow must follow the ski line")
		for i in range(top.size(), shell.size()):
			var foot := shell[i]
			var roof := Land.foot(top, foot.x).y
			var floor_y := Land.foot(room.ground, foot.x).y
			var gap := floor_y - roof
			var inset := minf(foot.x - top[0].x, top[-1].x - foot.x)
			if gap >= 44.0 and gap <= 104.0 and inset >= 60.0 and foot.y - roof < 16.0:
				_expect(false, "%s unsupported snow tip at x=%.1f" % [room.id, foot.x])
				break
			if foot.y < roof - 0.01 or foot.y > lerpf(roof, floor_y, 0.5) + 0.01:
				_expect(false, "%s snow hides the low line at x=%.1f" % [room.id, foot.x])
				break
	if room.id == "blue_log":
		_expect(trays == 3, "all three suspended steps")
	hill.free()


func _return_trip(book, room: Dictionary) -> void:
	_expect(Lantern.POSTS.has(room.id), "blind branch without a way back: " + room.id)
	if not Lantern.POSTS.has(room.id):
		return
	var key: String = Lantern.POSTS[room.id][0]
	_expect(room.stops.any(func(stop): return stop.flag == key), "missing local cargo: " + key)
	var hill := Hill.new()
	hill.world = Circuit.new()
	hill.position = room.origin
	hill.route = room
	hill.book = book
	hill.ground = room.ground
	hill.set_process(false)
	add_child(hill)
	hill.add_child(Hill.snowline(Land.bedrock(room.ground)))
	var rider := Player.instantiate() as CharacterBody2D
	Circuit.prepare_runner(rider)
	hill.add_child(rider)
	hill.rider = rider
	Lantern.mount(hill)
	for post in hill.activities:
		var lamp := post.obj as Lantern
		if room.has("score"):
			_expect(post.pos.x < room.score.x - 300 or post.pos.x > room.score.y + 300,
					"lantern in a bell phrase: " + key)
		_expect(not lamp.lit and is_zero_approx(lamp._reflection.energy), "too early: " + key)
		_expect(absf(lamp.position.y + 73 - Land.foot(room.ground, post.pos.x - 54).y) < 1,
				"detached lantern: " + key)
	GameManager.set_story_flag(key)
	for post in hill.activities:
		var lamp := post.obj as Lantern
		var x: float = post.pos.x
		var label := "%s at %d" % [room.id, x]
		_expect(lamp.lit and not lamp.passed, "unlit on return: " + label)
		rider.travel_rescue_passage(hill.to_global(Land.foot(room.ground, x + 362)) + Vector2.UP * 26)
		var hp: int = rider.hp
		await _frames(6)
		Input.action_press("move_left")
		rider.velocity.x = 200
		_expect(not lamp.pass_under(Vector2.DOWN * 24), "not on the way in: " + label)
		rider.velocity.x = -200
		rider._brake_held = true
		_expect(not lamp.pass_under(Vector2.DOWN * 24), "respect brakes: " + label)
		rider._brake_held = false
		rider._hurt_control_timer = 0.05
		_expect(not lamp.pass_under(Vector2.DOWN * 24), "respect recoil: " + label)
		rider.velocity = Vector2.ZERO
		for frame in 127:
			if rider.position.x < x - 70: break
			await get_tree().physics_frame
		_expect(lamp.passed and rider.wax_remaining > 1.8 and rider.velocity.x < -155 and rider.hp == hp,
				"clean inbound pass: " + label)
		_expect(not lamp.pass_under(Vector2.DOWN * 24), "no repeat: " + label)
		Input.action_release("move_left")
		if book.chapter == 4:
			_expect(hill.world.heat > 0, "lost the light: " + label)
		replies += 1
	GameManager.set_story_flag(key, false)
	hill.world.free()
	hill.queue_free()
	await _frames(2)


func _check_crossing(hill: Hill, room: Dictionary, rider: CharacterBody2D) -> void:
	var patches: Array = rider.snow_patches
	var drifts := patches.filter(func(p): return p.kind == Patch.POWDER)
	_expect(drifts.size() == 1, room.id + " needs one soft landing")
	for drift in drifts:
		var launch: Vector2 = Land.foot(hill.ground, room.run.banks[0][0].x)
		var drop: float = drift.position.y - launch.y
		var fraction: float = drift.half_width * 2.0 / room.run.span
		_expect(fraction > 0.07 and fraction < 0.33, room.id + " drift within landing")
		if drop < 0.0:
			_expect(fraction < 0.14, room.id + " deep snow on the uphill lip")
		elif drop >= 95.0:
			_expect(fraction > 0.24, room.id + " not enough snow to catch a descent")
	_expect(not hill.activities.any(func(a): return a.kind == "flag"), room.id + " stray race gate")
	if room.chapter == 1 and room.id != "fir_line" or room.id in ["empty_cage", "clockwell", "tooth_cut", "upstroke"]:
		_expect(patches.any(func(p): return p.runout and p.kind == Patch.TRACK), room.id + " rail")
	if room.chapter == 2:
		_expect(patches.any(func(p): return p.runout and p.kind == Patch.ICE), room.id + " glide")
	if room.chapter != 3:
		return
	_expect(not patches.any(func(p): return p.kind == Patch.ICE), room.id + " ice on the windward arch")
	var start := rider.position
	var wheels := 0
	for fan in hill.get_children():
		if not fan is Wake or fan.kind != Wake.MILL:
			continue
		wheels += 1
		var key := "move_right" if fan.way > 0 else "move_left"
		var speed: float = 160.0 * fan.way
		rider.velocity.x = speed
		Input.action_press(key)
		rider.position = Land.foot(hill.ground, fan.position.x) + Vector2.UP * 24
		fan._physics_process(1.0 / 60)
		_expect(rider.velocity.x == speed, room.id + " wind through masonry")
		rider.position = fan.position + Vector2.UP * 24
		Input.action_press("brake")
		fan._physics_process(1.0 / 60)
		_expect(rider.velocity.x == speed, room.id + " wind while braking")
		Input.action_release("brake")
		fan._physics_process(1.0 / 60)
		_expect(absf(rider.velocity.x) > absf(speed), room.id + " no lift at lip")
		Input.action_release(key)
	rider.velocity = Vector2.ZERO
	rider.position = start
	_expect(wheels == (2 if room.run.banks.size() > 1 else 0), room.id + " wind without a gap")


func _ride(room: Dictionary, way: int, hold := 18, glide_ice := false) -> void:
	var hill := Hill.new()
	hill.position = room.origin
	hill.route = room
	hill.ground = room.ground
	hill.set_physics_process(false)
	hill.set_process(false)
	add_child(hill)
	hill.add_child(Hill.snowline(Land.bedrock(room.ground)))
	for bank in room.run.banks:
		var ledge := StaticBody2D.new()
		Deck.install_deck(ledge, bank)
		hill.add_child(ledge)
	for deck in room.decks:
		if deck.has("fracture"):
			hill._patch_ice(deck.surface)
	var rider := Player.instantiate() as CharacterBody2D
	Circuit.prepare_runner(rider)
	var banks: Array = room.run.banks.duplicate()
	if way < 0: banks.reverse()
	var left := 0 if way > 0 else -1
	var right := -1 if way > 0 else 0
	var launch: float = banks[0][left].x
	var finish: float = banks[-1][right].x
	rider.position = Land.foot(room.ground, launch - way * 835.0) + Vector2.UP * 25
	hill.add_child(rider)
	hill.rider = rider
	hill._fast_line(room.run)
	if way > 0 and hold == 18 and not glide_ice:
		_check_crossing(hill, room, rider)
	var pressed := "move_right" if way > 0 else "move_left"
	await _frames(4)
	Input.action_press(pressed)
	var stage := 0
	var leap := -100
	var distance := 0.0
	var before := 0.0
	var closest := INF
	var start_hp: int = rider.hp
	for frame in 1260:
		var x := rider.position.x
		if (x - finish) * way > 200:
			break
		if stage < banks.size():
			var bank: PackedVector2Array = banks[stage]
			var gap := (bank[left].x - x) * way
			var high := rider.position.y + 24.0 - Land.foot(bank,x).y
			if gap < 0 and x >= bank[0].x and x <= bank[-1].x:
				closest = minf(closest, high)
				if absf(high) < 15 and rider.is_on_floor():
					stage += 1
					closest = INF
			var approach: float = gap if stage == 0 else (banks[stage-1][right].x - x) * way
			var can_jump := stage < banks.size() and (not glide_ice or stage == 0)
			if can_jump and approach < 72 and approach > -28 and rider.is_on_floor() and frame - leap > 35:
				leap = frame
				Input.action_press("jump")
				before = absf(rider.velocity.x)
		if frame - leap == hold: Input.action_release("jump")
		await get_tree().physics_frame
	distance = (rider.position.x - finish) * way
	Input.action_release("jump")
	Input.action_release(pressed)
	var report := "%s %d: %d/%d at %.1fpx/s (hold %d, glide %s)" % [
		room.id, way, stage, banks.size(), before, hold, glide_ice]
	if stage < banks.size(): report += " clearance %.1f left %.1f" % [-closest, -distance]
	_expect(stage == banks.size() and distance > 180, report)
	_expect(rider.hp == start_hp, "unprotected fall on " + report)
	hill.queue_free()
	await _frames(2)


func _missed_mail_hatch() -> void:
	var map = preload("res://scenes/maps/ForestPost.tscn").instantiate()
	map.area_title = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	await _frames(6)
	var rider := map.get_node("Player") as CharacterBody2D
	var room: Dictionary = map.book.routes.red_intake
	rider.travel_rescue_passage(room.origin + Land.foot(room.ground, 4450) + Vector2.UP * 25)
	await _frames(6)
	var exit = map.active.gates.bore_round
	var hatch = map.active.gates.mail_pit
	await _ski(rider, exit.global_position.x)
	_expect(exit.locked() and exit.can_focus(), "lower approach reaches the empty rack")
	await _ski(rider, hatch.global_position.x)
	_expect(hatch.can_focus() and not GameManager.has_story_flag("take_canvas"),
			"turning back should reach the mail hatch without jumping")
	get_tree().current_scene = self
	map.queue_free()
	await _frames(4)


# Start on the approach, not on the deck. The valley must still work with
# no jump at all, including when a sword passes directly below the bells.
func _side_spans() -> void:
	for pair in [["ForestPost", "thin_span", 1], ["RimeWorks", "boot_point", 3],
			["RimeWorks", "hollow_aqueduct", 4], ["MoonTraverse", "long_gaze", 1],
			["ForestPost", "bore_round", 1], ["WindAbbey", "lee_quarry", 2], ["MoonTraverse", "blue_rise", 1]]:
		for way in [1, -1]:
			for high in [false, true]:
				if pair[1] == "blue_rise":
					GameManager.set_story_flag("rise_two", false)
				var map = load("res://scenes/maps/" + pair[0] + ".tscn").instantiate()
				map.area_title = ""
				get_tree().root.add_child(map)
				get_tree().current_scene = map
				await _frames(6)
				await _cross_span(map, map.book.routes[pair[1]], pair[2], way, high)
				get_tree().current_scene = self
				map.queue_free()
				await _frames(4)


func _cross_span(map, room: Dictionary, section: int, way: int, high: bool) -> void:
	var player := map.get_node("Player") as CharacterBody2D
	var bank: PackedVector2Array = room.sections[section].bridge
	var start := bank[0 if way > 0 else -1].x
	var finish := bank[-1 if way > 0 else 0].x
	var center := (start + finish) * 0.5
	var entry := Land.foot(room.ground, start - way * 804)
	var tune: Array = StoryLogManager.moon_song.intervals.duplicate()
	var stamp := GameManager.has_story_flag("race_wide")
	player.travel_rescue_passage(room.origin + entry + Vector2.UP * 25)
	await _frames(6)
	var action := "move_right" if way > 0 else "move_left"
	var hp: int = player.hp
	var jump := -100
	var cut := -100
	var touched := false
	var response := false
	var assisted := false
	var slope_jump: bool = room.id in ["bore_round", "lee_quarry"]
	var aim := 119 if (slope_jump and way > 0) else 64
	Input.action_press(action)
	for tick in 800:
		if not is_instance_valid(player) or player._is_dead:
			Input.action_release(action)
			Input.action_release("jump")
			Input.action_release("attack")
			_expect(false, "death on " + room.id + " approach")
			return
		var point: Vector2 = player.global_position - room.origin
		var offset := (point.x - center) * way
		if (point.x - finish) * way > 230:
			break
		if high and player.is_on_floor() and tick - jump > 30:
			var takeoff := (start - point.x) * way
			if (takeoff < aim and takeoff > 0) or (not slope_jump and room.id != "boot_point" and absf(offset + 249) < 7):
				jump = tick
				Input.action_press("jump")
		elif not high and room.id == "hollow_aqueduct" and jump < 0 and absf(offset + 365) < 10:
			# Even a hop on the valley floor must not catch the high plume.
			jump = tick
			Input.action_press("jump")
		if tick - jump == 19:
			Input.action_release("jump")
		if room.id == "thin_span" and cut < 0 and offset > -555:
			cut = tick
			Input.action_press("attack")
		if tick - cut == 3:
			Input.action_release("attack")
		if slope_jump or room.id == "blue_rise":
			assisted = assisted or map.active.activities.any(func(a): return a.kind == "spring" and a.obj._caught)
		if absf(offset) < 810:
			if offset > 210 and player.is_on_floor() and absf(point.y + 24 - Land.foot(bank, point.x).y) < 16:
				touched = true
			match room.id:
				"thin_span": response = response or player.wax_remaining > 0
				"boot_point": response = response or player._is_on_ice_surface()
				"hollow_aqueduct": response = response or player.velocity.y < player.jump_force - 20
				"bore_round":
					var patch = player._underfoot()
					response = response or (patch != null and patch.kind == Patch.TRACK)
				"lee_quarry": response = response or map.active.gates.boreal_porch.can_focus()
		await get_tree().physics_frame
	if room.id == "long_gaze":
		var notes: Array = map.active.activities.filter(func(a): return a.kind == "star" and a.has("tone") and a.down)
		response = notes.size() == 2
	Input.action_release(action)
	Input.action_release("jump")
	Input.action_release("attack")
	var label := "%s direction %d high %s" % [room.id, way, high]
	if slope_jump or room.id == "blue_rise":
		_expect(assisted == (high and (way == 1 or not slope_jump)), "wind catch " + label)
	if room.id == "blue_rise":
		response = GameManager.has_story_flag("rise_two")
	_expect((player.global_position.x - room.origin.x - finish) * way > 218 and player.hp == hp,
			"unsafe crossing " + label)
	_expect(touched == high and response == high, "wrong lane or missing response " + label)
	_expect(StoryLogManager.moon_song.intervals == tune and GameManager.has_story_flag("race_wide") == stamp,
			"shortcut changed the night relay or moon song " + label)
