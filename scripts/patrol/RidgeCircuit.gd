extends "res://scripts/systems/BaseMap.gd"

# All rooms exist in the journal. Only the occupied hillside owns physics
# bodies. A depth passage swaps them while the view is fully covered.
const Guide := preload("res://scripts/systems/AscentGuide.gd")
const Book := preload("res://scripts/patrol/PassBook.gd")
const Hill := preload("res://scripts/patrol/RidgeSide.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Spawn := preload("res://scripts/systems/SpawnPoint.gd")
const Door := preload("res://scripts/systems/RescueDoor.gd")

@export var itinerary: Script
@onready var lesson := preload("res://scripts/ui/SlopeLesson.gd").new()
var book: Book
var active: Hill
var arrived_from := ""
var examined := {}
var _lamps := {}
var _last_bearing := Vector2.INF
var _bearing := {}
var _landing := Vector2.INF
var heat := 0.0
enum Berth { NONE, RESUME, CROSSING }
var _pending_berth := Berth.NONE


static func prepare_runner(body: CharacterBody2D) -> void:
	# In the lower chart rows coordinates exceed 100,000 px. A slightly
	# wider recovery margin stops a shared vertex reading as a 45-degree wall.
	body.safe_margin = 0.64
	# Round only the terrain contact. The rectangular RiderContact used for
	# damage is intentionally separate and retains its exact dimensions.
	var sole := CapsuleShape2D.new()
	sole.radius = 14.0
	sole.height = 48.0
	body.get_node("CollisionShape2D").shape = sole


func _ready() -> void:
	prepare_runner($Player)
	book = itinerary.new()
	encounter_chapter = book.chapter
	pit_death_y = 2140
	cold_zone = false
	var sheets: Array[Dictionary] = []
	var mouth: Dictionary = book.routes[book.first]
	var exit: Dictionary = book.routes[book.last]
	mouth.ports.append(
		{
			"place": book.base(mouth, Book.LEFT),
			"name": "回山路",
			"target": "west",
			"lock": "",
			"returning": true,
			"deep": false,
			"spine": true
		}
	)
	exit.ports.append(
		{
			"place": book.base(exit, Book.RIGHT),
			"name": "出山",
			"target": "east",
			"lock": book.summit_flag,
			"hint": exit.get("hint", "风还没停。"),
			"returning": false,
			"deep": false,
			"spine": true
		}
	)
	if book.chapter <= 3:
		exit.ports[-1].lantern = true
		GameManager.story_flag_changed.connect(_new_bearing)
	for stop in book.coach_stops(scene_file_path):
		if stop.spawn == "DefaultSpawn":
			continue
		var lane: Dictionary = book.routes[stop.id]
		var landing := Spawn.new()
		landing.name = stop.spawn
		landing.point_name = stop.spawn
		landing.position = lane.origin + stop.foot + Vector2.UP * 26
		add_child(landing)
		if stop.id == book.interchange:
			lane.ports.append({
				"place":stop.foot, "name":"回山路", "target":"west", "lock":"",
				"returning":true, "deep":false, "coach":true
			})
	for path in book.routes.values():
		if (path.has("assignment") or path.has("fold") or path.has("vistas")
				or path.has("has_turnout") or path.has("switchback")
				or (path.chapter >= 4 and not path.stops.is_empty())):
			_frame_crossings(path)
		sheets.append(path)
		for connection in path.ports:
			if book.routes.has(connection.target):
				var far: Dictionary = book.routes[connection.target]
				connection.spine = path.category == Book.MAIN and far.category == Book.MAIN and not connection.has("vent")
			else:
				var forward: bool = connection.target == "east"
				var back := make_room_exit(
					path.id + "_rim",
					path.origin + connection.place,
					"right" if forward else "left",
					"melt_camp" if book.chapter == 1 and forward else book.home_link,
					"portal",
					"",
					connection.lock
				)
				back.destination_scene = _leaving(forward)
				back.destination_name = GameManager.AREA_NAMES[back.destination_scene.get_file().get_basename()]
				path.exits.append(back)
	setup_map_rooms(sheets)
	if GameManager.respawn_scene == scene_file_path:
		_relocate_camp(book.settle_position(GameManager.respawn_position))
	super._ready()
	add_child(lesson)
	_refresh_room_membership()
	if not is_instance_valid(active):
		_player.travel_rescue_passage($DefaultSpawn.position)
		_refresh_room_membership()
	if SceneManager.get_spawn_point_name() == SceneManager.SAVE_RESPAWN_POINT \
			and is_instance_valid(active) and _should_park_saved_rider():
		_player.hold_at_station()
	_adjust_view()
	if encounter_chapter == 4:
		add_child(preload("res://scripts/patrol/PitLamp.gd").new())
	if SceneManager.get_spawn_point_name() == SceneManager.SAVE_RESPAWN_POINT and SaveSystem.has_save():
		_pending_berth = Berth.RESUME


# A sloping camp can drift while the curtain is still up. Keep the skis
# planted until the first input, except at closed or one-way crossings.
func _should_park_saved_rider() -> bool:
	for gate in active.gates.values():
		var gap: Vector2 = _player.global_position - gate.global_position
		if active.route.id == "moon_eye" and gate.connection.target == "drift_quiet" \
				and GameManager.has_story_flag("home_reflection") and gap.length() <= 90.0:
			return true
		if absf(gap.x) <= 2.0 and absf(gap.y + 24.0) <= 8.0:
			return gate.visible and not gate.locked() and _paired_door(gate.connection, false)
	return true


func _camp_shelter(at: Vector2) -> Vector2:
	# A removed high shelf must not send the rider to another mountain.
	if not is_instance_valid(active) or not active.view.has_point(at):
		return Vector2.ZERO
	var foot := Land.foot(active.route.ground, active.to_local(at).x)
	var stop := active.to_global(foot + Vector2.UP * 30)
	return stop if _camp_supported(stop) else Vector2.ZERO


func _recover_camp(stop := Vector2.ZERO) -> void:
	super._recover_camp(stop)
	if is_instance_valid(active) and _should_park_saved_rider():
		_player.hold_at_station()


func _spawn_pending_equipment_drops() -> void:
	# BaseMap has just read the drop ledger from the slot.
	for drop in GameManager.get_pending_equipment_drops(scene_file_path):
		var safe := book.settle_position(Vector2(drop.get("x", 0), drop.get("y", 0)))
		drop.x = safe.x
		drop.y = safe.y
	super._spawn_pending_equipment_drops()


func _adjust_view() -> void:
	var camera := _player.get_node("Camera2D") as Camera2D
	camera.reset_smoothing()
	camera.force_update_scroll()


# Read the roof of a workshop from the valley on either side. Use the
# shifted seat on its own shelf. Looking only at the middle of an upward
# slope can hide the entire piece just before the turn.
func _workshop_span(path: Dictionary, site: Dictionary, overlooks: PackedVector2Array) -> float:
	var foot := Book.stop_seat(path, site).origin
	var height := Hill.Works.framing_height(site)
	if Land.foot(path.ground, foot.x).y - foot.y < 96.0 and height < 160.0:
		return 0.0
	overlooks.append(foot + Vector2.UP * clampf(height - 16.0, 33.0, 156.0))
	var span := 0.0
	for dx: float in [-420.0, -210.0, 0.0, 210.0, 420.0]:
		var rise := Land.foot(path.ground, foot.x + dx).y - foot.y
		# Reserve the space under the skis and above the highest pixel.
		# On the return the upper left also holds the health bar.
		span = maxf(span, rise + height + (187.0 if dx > 0 else 147.0))
	return span


# Establish the widest framing for each slope. A pump, winch or open pass
# above the valley should be readable before the skier goes underneath it.
func _frame_crossings(path: Dictionary) -> void:
	var overlooks := PackedVector2Array()
	var span := 0.0
	var workshop := 0.0
	for point: Vector2 in path.get("vistas", []):
		overlooks.append(point)
		span = maxf(span, Land.foot(path.ground, point.x).y - point.y + 284.0)
		if path.has("skiff") or path.has("sun_line"):
			# A sail can crest the next bank before the skis. Allow for
			# the footing below, and the HUD in the top sixth of the view.
			for dx in [-425.0, 425.0]:
				var rise := Land.foot(path.ground, point.x + dx).y - point.y
				span = maxf(span, (rise + 102) * 1.20)
		if path.has("parcel") or path.has("exposure"):
			# Keep a constant lens from door to door. A short shelf may
			# be seen first from a much deeper part of the bowl.
			span = maxf(span, 663.0)
			for dx: float in [-410.0, 410.0]:
				span = maxf(span, Land.foot(path.ground, point.x + dx).y - point.y + 220)
	if path.has("fold"):
		for rail: PackedVector2Array in path.fold.runs:
			var count := ceili((rail[-1].x - rail[0].x) / 460.0)
			for i in count:
				var x := lerpf(rail[0].x, rail[-1].x, (i + 0.5) / count)
				var perch := Land.foot(rail, x)
				var above := Land.foot(path.ground, x).y - perch.y
				if above > 135.0:
					overlooks.append(perch)
					span = maxf(span, above + 305.0)
	for site in path.ports + path.stops:
		if site.has("target"):
			if site.deep or site.has("turn") or site.has("return_line") or site.has("chute") or site.has("skylight"):
				continue
		elif path.chapter >= 4:
			if site.kind not in ["guard", "patrol", "scale", "shelter"]:
				workshop = maxf(workshop, _workshop_span(path, site, overlooks))
			continue
		elif site.kind != "relay":
			continue
		var foot: Vector2 = site.place
		var rise := Land.foot(path.ground, foot.x).y - foot.y
		if rise > 145.0:
			overlooks.append(foot)
			span = maxf(span, rise + 232.0)
			# At full speed the camera trails the skis by about 130 px.
			# Frame both banks a further third of a second before the turn.
			var margin := 214.0 if site.has("target") else 188.0
			if site.get("object", -1) == Goods.SAIL:
				margin = 324.0 # The rotor turns above the mast.
			for offset: float in [-410.0, 410.0]:
				var bank := Land.foot(path.ground, foot.x + offset)
				span = maxf(span, bank.y - foot.y + margin)
	if path.has("switchback"):
		var trace: Dictionary = path.switchback
		overlooks.append(Land.foot(trace.near, trace.heel.x))
		span = maxf(span, 576)
	if not overlooks.is_empty():
		path.overlooks = overlooks
		# The high medicine rack sits above two turns. Leave enough
		# room for its top even under the lowest part of the crossing.
		var widest := 0.81 if path.has("dispensary") else 0.87
		if path.has("sun_line") or path.has("whale_ice") or path.has("sluice") or workshop > 827.0:
			widest = 0.80
		path.zoom = clampf(720.0 / maxf(span, workshop), widest, 1.5)
		_local_frames(path)


# Only pull back for a high landmark that is actually in view. A high
# dispensary 15,000 pixels away used to halve the rider at the entrance.
# The lens depends only on the ground track, never on a jump or the stick.
func _local_frames(path: Dictionary) -> void:
	if book.chapter > 3 or path.zoom >= 1.5:
		return
	var cues := PackedVector2Array()
	for at: Vector2 in path.overlooks:
		var height := 0.0
		for dx: float in [-414, 0, 414]:
			height = maxf(height, Land.foot(path.ground, at.x + dx).y - at.y)
		var span := height + (290.0 if path.has("dispensary") else 254.0)
		# The top of a wheel is 108 pixels higher than a door. Include
		# the entire sail as soon as its landing comes into view.
		if path.stops.any(func(item): return item.place == at and item.get("object", -1) == Goods.SAIL):
			span = maxf(span, height + 342.0)
		if path.has("fold") or path.has("parcel") or path.has("exposure"):
			span = maxf(span, 612.0)
		var wide := clampf(720.0 / maxf(1, span), path.zoom, 1.5)
		if wide < 1.45:
			cues.append(Vector2(at.x, wide))
	path.local_frames = cues


func _lens(path: Dictionary, x: float) -> float:
	var zoom := 1.5
	for cue: Vector2 in path.local_frames:
		var distance := absf(x - cue.x)
		zoom = minf(zoom, lerpf(cue.y, 1.5, smoothstep(495, 2210, distance)))
	return zoom


func _frame_hill() -> void:
	if not is_instance_valid(active) or not active.route.has("local_frames"):
		return
	var camera := $Player/Camera2D as Camera2D
	var aim := _lens(active.route, active.to_local(_player.global_position).x)
	if absf(camera.zoom.x - aim) > 0.0001:
		camera.zoom = Vector2.ONE * aim


func _look_uphill(at: Vector2, overlooks: PackedVector2Array, half: float) -> Vector2:
	var focus := Vector2.ZERO
	for foot in overlooks:
		var dx := foot.x - at.x
		var approach := 1.0 - smoothstep(510, 1390, absf(dx))
		var rise := clampf((at.y - foot.y - 78.0) * 0.66, 0.0, half - 135.0)
		focus.y = minf(focus.y, -rise * approach)
		# Bring the high crossing clear of the corner HUD, fading to zero
		# as the skis reach the upper path.
		focus.x += clampf(dx / 3.0, -132, 132) * smoothstep(62, 150, rise) * approach
	focus.x = clampf(focus.x, -132, 132)
	return focus


# Show the next shelf from the current one, not all three floors from
# the valley. Weight both edges of the window to avoid a camera step
# during takeoff or when dropping through the gap between two roofs.
func _upper_snow(at: Vector2, rims: PackedVector2Array, half: float) -> float:
	var lift := 0.0
	for rim in rims:
		var rise := at.y - rim.y
		var near := 1.0 - smoothstep(320, 740, absf(rim.x - at.x))
		var stage := smoothstep(20, 164, rise) * (1.0 - smoothstep(270, 418, rise))
		lift = maxf(lift, near * stage * minf(half - 146.0, 121.0))
	return lift


func _new_bearing(flag: String, raised: bool) -> void:
	_last_bearing = Vector2.INF
	# The seed and this perch are on the same map. Fit the inactive
	# workshop before the survey or a first crossing can read its decks.
	const Seeds := preload("res://scripts/patrol/SaplingPass.gd")
	if book.chapter == 1 and raised and flag == Seeds.Grove.harvest("timber_cut"):
		Seeds.lay(book.routes.sled_shop)
		_frame_crossings(book.routes.sled_shop)


# The overview and the physical lamps read the same unlocked route. A
# branch can have two doors to the same valley, so light the exact sill.
func guide_lamps() -> void:
	if _lamps.is_empty():
		_bearing = {}
		return
	_last_bearing = _player.global_position
	_bearing = Guide.ridge(self, _last_bearing)
	for key: String in _lamps:
		_lamps[key].guide_rider(_bearing.get("key", "") == key)


# When a short passage folds the route, face the objective under cover.
# Never steer the skis. Only call out the bend if the player actually
# carries the old heading past the return door.
func _face_next() -> void:
	_landing = Vector2.INF
	if _bearing.is_empty():
		return
	for gate: Node2D in _lamps.values():
		if gate.global_position.distance_to(_player.global_position) > 77 or gate.locked():
			continue
		var toward: Vector2 = _bearing.get("approach", _bearing.at)
		if absf(toward.x - gate.global_position.x) > 358:
			_player.face_passage_exit(toward.x < gate.global_position.x)
			_landing = gate.global_position
		break


func _check_bend() -> void:
	if not _landing.is_finite() or _bearing.is_empty():
		return
	var next: Vector2 = _bearing.get("approach", _bearing.at)
	var side := signf(next.x - _landing.x)
	var travel: float = side * (_player.global_position.x - _landing.x)
	if travel > 317 or travel < -1200 or absf(next.x - _landing.x) < 212:
		_landing = Vector2.INF
	elif travel < -158 and _player.is_on_floor() and _player.can_take_trail_action():
		var way := "向左找" if side < 0 else "向右找"
		lesson.fork(active, "move_left" if side < 0 else "move_right", way + _bearing.title)


func _physics_process(delta: float) -> void:
	heat = maxf(0.0, heat - delta)
	super._physics_process(delta)
	_frame_hill()
	if not _lamps.is_empty():
		var gap := _last_bearing - _player.global_position
		if absf(gap.x) > 120.0 or (_bearing.has("symbol") and _bearing.symbol == "work" and _player.is_on_floor() and absf(gap.y) > 33):
			guide_lamps()
		_check_bend()
		Guide.at_foot(self, _player, _bearing)
	if is_instance_valid(active) and active.route.has("loft"):
		var offset: Vector2 = active.to_local(_player.global_position) - active.route.loft
		var approach := 1.0 - smoothstep(420, 1140, absf(offset.x))
		var focus := Vector2(0, -clampf(offset.y * 0.59, 0, 142))
		if active.route.has("pouch"):
			# Bias towards the rack before the takeoff, from either direction.
			var dx: float = active.route.pouch.x - active.route.loft.x - offset.x
			focus.x = clampf(dx * 0.3, -124, 124)
			focus.y = -clampf(offset.y * 0.68, 0, 152)
		$Player/Camera2D.position = approach * focus
	elif is_instance_valid(active) and active.route.has("overlooks"):
		var camera := $Player/Camera2D as Camera2D
		var at := active.to_local(_player.global_position)
		camera.position = _look_uphill(at, active.route.overlooks,
				camera.get_viewport_rect().size.y / (2.0 * camera.zoom.y))
		if active.route.has("parcel") or active.route.has("exposure"):
			var terraces: Dictionary = active.route.get("exposure", active.route.get("parcel", {}))
			var half := camera.get_viewport_rect().size.y / (2.0 * camera.zoom.y)
			camera.position.y = minf(camera.position.y, -_upper_snow(at, terraces.rims, half))
		if active.route.has("sluice"):
			var half := camera.get_viewport_rect().size.y / (2.0 * camera.zoom.y)
			camera.position = preload("res://scripts/patrol/SpillChain.gd").frame(at, camera.position, half)
		if active.route.has("sleigh"):
			var half := camera.get_viewport_rect().size.y / (2.0 * camera.zoom.y)
			camera.position = preload("res://scripts/patrol/MoonSleigh.gd").frame(at, camera.position, half)
		if active.route.has("chimes"):
			var half := camera.get_viewport_rect().size.y / (2.0 * camera.zoom.y)
			camera.position = active.get_node("SplitChimes").frame(at, camera.position, half)
		if active.route.has("water_clock"):
			var half := camera.get_viewport_rect().size.y / (2.0 * camera.zoom.y)
			camera.position = active.get_node("VesperLift").frame(at, camera.position, half)
		if active.route.has("switchback"):
			camera.position += preload("res://scripts/patrol/FoldedPass.gd").overlook(active.route.switchback, at)
	if (
		_pending_berth != Berth.NONE
		and not SceneManager.is_world_input_blocked()
		and not _player.is_traversing_depth()
		and _player.is_on_floor()
	):
		# Continuing a journey may correct its landing. A full save here
		# would also bank the heal and overwrite unrelated checkpoint data.
		if _pending_berth == Berth.RESUME:
			_relocate_camp(_player.global_position)
		else:
			make_camp(_player.global_position)
			SaveSystem.save()
		_pending_berth = Berth.NONE


func _refresh_room_membership() -> void:
	if not is_instance_valid(_player):
		return
	# A jump can carry the rider above the room's surveyed rectangle.
	# Stay in that room until the skis actually reach another stratum.
	if is_instance_valid(active) and active.view.grow_side(SIDE_TOP, 440).has_point(_player.global_position):
		return
	super._refresh_room_membership()
	if not book.routes.has(_active_map_room_id):
		return
	if is_instance_valid(active):
		if active.route.has("loft") or active.route.has("overlooks"):
			$Player/Camera2D.position = Vector2.ZERO
		remove_child(active)
		active.queue_free()
	active = Hill.new()
	active.build(self, book, book.routes[_active_map_room_id])
	_lamps.clear()
	for key: String in active.gates:
		var door = active.gates[key]
		if door.connection.has("lamp") or door.connection.has("lantern"):
			_lamps[key] = door
	guide_lamps()
	_frame_hill()
	# An edge or folded turn takes precedence over an intermediate lamp.
	_face_next()
	var x := active.to_local(_player.global_position).x
	var from_right := x > active.view.size.x - Land.PAD
	if from_right or x < Land.PAD:
		_player.face_passage_exit(from_right)
	elif active.route.has("switchback"):
		var trace: Dictionary = active.route.switchback
		if absf(x - trace.door.x) < 180:
			_player.face_passage_exit(trace.side < 0)
	get_node("HUD/Minimap").refresh()
	_pending_berth = Berth.CROSSING


func make_camp(sill: Vector2) -> void:
	GameManager.respawn_scene = scene_file_path
	GameManager.respawn_position = sill


func _leaving(forward: bool) -> String:
	var next := "GlacierMaze" if book.chapter == 1 and forward else book.parent_map
	return "res://scenes/maps/%s.tscn" % next


# A downhill shortcut or a coach can end without a door on the other side.
# Count an arrival latch only on a real crossing, before its flag is written.
func _paired_door(step: Dictionary, crossing: bool) -> bool:
	if not book.routes.has(step.target) or step.has("tram") or step.has("coach"):
		return false
	var far: Dictionary = book.routes[step.target]
	for back in far.ports:
		if back.target == active.route.id and step.peer.distance_to(far.origin + back.place) < 2.0:
			return back.lock.is_empty() or GameManager.has_story_flag(back.lock) \
					or (crossing and step.get("unlatch", "") == back.lock)
	return false


func depart(gate: Door) -> void:
	var step: Dictionary = gate.connection
	var to: String = step.target
	if not book.routes.has(to):
		var upward := to == "east"
		if upward and not GameManager.has_story_flag(book.completed):
			GameManager.set_story_flag(book.completed)
			const FIRST_CROSSING_XP := {1:145, 2:165, 3:110, 4:130, 5:150}
			GameManager.gain_exp(FIRST_CROSSING_XP[book.chapter])
			if book.chapter in [1, 2]:
				GameManager.add_gold(45 if book.chapter == 1 else 12)
		make_camp(_player.global_position)
		SaveSystem.save()
		var glacier := book.chapter == 1 and upward
		const Links := preload("res://scripts/patrol/PatrolLinks.gd")
		var spawn := Links.FROM_POST if glacier else Links.RETURN
		SceneManager.go_to(_leaving(upward), spawn, glacier)
		return
	if not _player.enter_depth_passage(gate.global_position, step.peer + Vector2.UP * 26.5,
			gate.carriage, _paired_door(step, true)):
		return
	arrived_from = active.route.id
	if arrived_from == "post_yard" and to == "white_mail" and step.has("lamp") \
			and not GameManager.has_story_flag("forest_post_passed"):
		GameManager.set_story_flag("post_sled_on_pass")
	elif arrived_from == "post_yard" and to == "post_incline" and not GameManager.has_story_flag("post_sled_on_pass"):
		GameManager.set_story_flag("post_sled_delivered")
	if step.has("unlatch"):
		GameManager.set_story_flag(step.unlatch)
	if gate.carriage == null:
		SoundManager.play_portal()


# Inactive slopes have no bodies to scan. Keep exactly the same polylines in
# the atlas; the ordinary cell mask still decides which pieces can be drawn.
func survey_routes(paper) -> void:
	for path in book.routes.values():
		var rows := []
		_append_surface(rows, path.ground, path.origin)
		var here: bool = is_instance_valid(active) and active.route.id == path.id
		for deck in path.decks:
			if here and deck.has("fracture"):
				continue # Use each live panel below, not the unbroken span.
			if here and deck.has("ferry"):
				for bank in [deck.ferry.west, deck.ferry.island, deck.ferry.east]:
					_append_surface(rows, bank, path.origin)
				continue
			if deck.has("balance") and not path.get("stair_ready", false):
				continue
			_append_surface(rows, deck.surface, path.origin)
		if not here:
			const Timber := preload("res://scripts/patrol/TimberLatch.gd")
			var arms: Array = Timber.EDGES.get(path.id, [])
			for i in arms.size():
				if GameManager.has_story_flag(Timber.mark(path.id, i)):
					_append_surface(rows, PackedVector2Array(arms[i]), path.origin)
			for cloth in path.get("ribbons", []):
				if preload("res://scripts/patrol/SilkFloor.gd").taut(cloth):
					_append_surface(rows, cloth.surface, path.origin)
		# A dropped drawbridge stays inked after leaving the room. On
		# approach its two live collision shapes settle independently.
		if not here and path.has("quay") and GameManager.has_story_flag(path.quay.job):
			for side in path.quay.runs:
				_append_surface(rows, side, path.origin)
		for pair in path.lifts:
			var low: Vector2 = path.origin + pair[0]
			var high: Vector2 = path.origin + pair[1]
			rows.append([low, high, true])
			# The loom temporarily adds its own moving rails to this list.
			# Only mounted cable cars have a permanent pair of stations.
			if not here or active.carriages.has(pair[0]):
				paper.add_winch(path.id, low, high, pair[2] if pair.size() > 2 else "",
						active.carriages[pair[0]] if here else null)
		for pair in path.drafts:
			paper.add_draft(PackedVector2Array([path.origin + pair[0], path.origin + pair[1]]),
				pair[2] if pair.size() > 2 else "")
		paper.runs[path.id] = rows
	if is_instance_valid(active):
		for child in active.get_children():
			if child.has_method("survey_track"):
				paper.cabins.append(child)
			elif child.is_in_group("fracture_ice"):
				paper.add_ice(active.route.id, child.collision)
			elif child.has_method("survey_crossing"):
				child.survey_crossing(paper, active.route.id)


func _append_surface(rows: Array, points: PackedVector2Array, origin: Vector2) -> void:
	for i in range(1, points.size()):
		rows.append([origin + points[i - 1], origin + points[i], false])
