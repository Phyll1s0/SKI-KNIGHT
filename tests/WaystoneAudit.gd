extends Node2D

# Load one real hillside at a time. This inspects scenery and footprints;
# GrandTour covers progression and reaches the same platforms on skis.
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Timber := preload("res://scripts/patrol/Timber.gd")
const Drive := preload("res://scripts/patrol/RidgeDrive.gd")
const Pennant := preload("res://scripts/systems/CoursePennant.gd")
const Wayside := preload("res://scripts/patrol/WaysideMouth.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Prints := preload("res://scripts/patrol/SnowPrints.gd")
const Slate := preload("res://scripts/systems/WindwardSlate.gd")
const Chart := preload("res://scripts/ui/MountainChart.gd")
const Combat := preload("res://scripts/systems/EnemyCombatRules.gd")
var sheltered_flights := 0
var errors := 0
var ports := 0
var plates := {}
var landmarks := {}
var fitted := 0
var recoveries := 0
var instruments := 0
var drives := {}
var parked := false
var piers := 0
var bays := 0
var lamps := 0
var hammers := 0
var banks := [0, 0]
var works := {}
var hollows := {}
var dawns := {}
var side_views := {}
var facades := 0
var strip_count := 0
var lift_towers := 0
var high_turns := 0


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		print("BAD_THRESHOLD ", what)
		errors += 1


func _outside(hill, at: Vector2, clearance: Vector2, label: String) -> void:
	for item in hill.activities:
		if item.kind == "gust":
			continue
		var gap: Vector2 = (at - item.pos).abs()
		_check(gap.x >= clearance.x or gap.y >= clearance.y, label + " covered by " + item.kind)


func _threshold(map, lane: Dictionary, gate: Dictionary) -> void:
	var hill = map.active
	var door = hill.gates[gate.get("lamp", gate.target)]
	var label: String = lane.id + " to " + gate.target
	ports += 1
	var standard: Sprite2D = door.get_node_or_null("RidgeStandard")
	var travelling_flag: bool = lane.id == "post_yard" and gate.target == "post_incline"
	var onward: bool = gate.get("spine", false) and not gate.returning and not travelling_flag
	var returning: bool = gate.get("homeward", false) and not gate.deep
	_check(is_instance_valid(standard) == (onward or returning), label + " visible route only")
	if standard:
		var root: Vector2 = gate.place + standard.position
		var bank := Land.foot(hill._support(gate.place), root.x)
		_check(absf(root.y - bank.y - 5) < 1, label + " flag off its own shelf")
		_check(standard.material.get_shader_parameter("homeward") == returning, label + " wrong return colour")
		var direction := signf(standard.transform.x.x)
		_check((gate.place.x - root.x) * direction > 148, label + " cloth must point to its own entrance")
	_outside(hill, gate.place, Vector2(178, 134), label)
	if Prints.VISTAS.has(gate.target) and gate.has("facade"):
		var view := Prints.panorama(map.book.routes[gate.target]) as AtlasTexture
		var light: ShaderMaterial = door.mouth.light
		var focus: Vector2 = light.get_shader_parameter("sight")
		var span: Vector2 = light.get_shader_parameter("view_span")
		var pane := Rect2(focus - span * Vector2(0.16, 0.32), span * Vector2(0.32, 0.64))
		var band := Rect2(view.region.position / view.atlas.get_size(), view.region.size / view.atlas.get_size())
		_check(view.atlas == light.get_shader_parameter("destination") and band.encloses(pane),
				label + " keeps its glimpse inside the far valley")
	if gate.has("facade"):
		facades += 1
		var far: Dictionary = map.book.routes[gate.target]
		_check(not lane.hidden and not far.hidden, label + " secret threshold marked")
		_check(far.ports.any(func(p): return p.target == lane.id and p.get("facade") == gate.facade),
				label + " mismatched door frames")
		_check(lane.ports.filter(func(p): return p.get("facade") == gate.facade).size() == 1,
				label + " twin doors at a fork")
		_check(door.mouth is Wayside and door.mouth.light.get_shader_parameter("destination") != null,
				label + " no glimpse of the far side")
	if gate.has("trailhead"):
		plates[gate.trailhead] = 1 + plates.get(gate.trailhead, 0)
		if gate.deep and not GameManager.chart_has_room(map.scene_file_path, gate.target):
			if map.book.chapter >= 4:
				_check(door.mouth is Wayside and door.mouth.unmarked and door.mouth.plate.is_empty(),
						label + " no emblem before discovery")
			else:
				_check(not door.mouth is Wayside, label + " undiscovered")
		else:
			_check(door.mouth is Wayside and door.mouth.plate == gate.trailhead, label + " portrait")
	if gate.get("spine", false):
		_check(door.mouth is Wayside and door.mouth.plate.is_empty(), label + " main")
		if map.book.chapter in [1, 3, 4, 5] and map.book.routes.has(gate.target):
			_check(gate.has("landmark") or gate.has("lamp"), label + " internal pass needs a landmark")
	if gate.has("lamp") or gate.has("lantern"):
		_check(door.mouth is Wayside and door.mouth.arch.texture == Wayside.WAY_LAMPS,
				label + " marked with the actual ribbon arch")
		if gate.has("lamp"):
			var peers: Array = map.book.routes[gate.target].ports
			_check(peers.any(func(p):
				return p.target == lane.id and p.has("lamp") and p.lock == gate.lock and p.returning != gate.returning
			), label + " paired ribbon")
		elif gate.has("landmark"):
			landmarks[map.book.chapter] = 1 + landmarks.get(map.book.chapter, 0)
	elif gate.has("landmark"):
		var mine: bool = map.book.chapter == 4
		var art: Texture2D = Wayside.FOUNDRY if mine else Wayside.LUNAR
		var cuts := Wayside.MINE_MOUTHS if mine else Wayside.PEAK_MOUTHS
		if map.book.chapter == 1:
			art = Wayside.POST_ATLAS[gate.landmark]
			cuts = Wayside.POST_MOUTHS
			_check(door.mouth.light.get_shader_parameter("destination") != null, label + " next valley")
		elif map.book.chapter == 3:
			art = Wayside.ABBEY
			cuts = Wayside.ABBEY_MOUTHS
			_check(door.mouth.light.get_shader_parameter("destination") != null, label + " next cloister")
		var crop: Rect2 = cuts[gate.landmark]
		_check(door.mouth is Wayside and door.mouth.arch.texture == art
				and door.mouth.light.get_shader_parameter("base_uv").is_equal_approx(crop.position / art.get_size()),
				label + " painted stonework")
		var others: Array = map.book.routes[gate.target].ports
		_check(others.any(func(p): return p.target == lane.id and p.get("landmark") == gate.landmark),
				label + " same landmark on the way back")
		_check(lane.ports.filter(func(p): return p.get("landmark") == gate.landmark).size() == 1,
				label + " distinct at forks")
		landmarks[map.book.chapter] = 1 + landmarks.get(map.book.chapter, 0)
	if gate.has("tram"):
		_check(door.locked() and is_instance_valid(door.carriage), "mail car waits for the bag")
		var car = door.carriage
		var start: Vector2 = car.global_position
		car.board(map.get_node("Player"), start, gate.peer)
		car.advance(true, 0.92, map.get_node("Player/Sprite2D"))
		car.release(false)
		map.get_node("Player")._finish_depth_passage()
		_check(not car.is_queued_for_deletion() and car.get_parent() == door, "interrupted ride")
		_check(car.global_position.is_equal_approx(start), "return car to platform")
	if gate.has("vent"):
		_check(not door.visible and not door.can_focus(), label + " closed valve")
		_relief_valve(map, lane, gate)
	if gate.has("skylight"):
		var collectible: String = "abbey_prism" if lane.id == "blue_transom" else "plate_lune"
		var latch := collectible if collectible == "abbey_prism" else StoryLogManager.get_read_flag(collectible)
		var prize: Vector2 = hill.marks[collectible].position
		var span: float = gate.place.x - prize.x
		_check(span >= 220 and span <= 300, label + " visible from the landing")
		_check(not door.can_focus() and gate.lock == latch and door.locked(), label + " waits for the keepsake")
		_check(door.mouth is Wayside and door.mouth.arch.texture == Wayside.SKYLIGHTS, label + " painted gable")
		GameManager.set_story_flag(latch)
		_check(not door.locked() and door.mouth._shutter != null, label + " the pickup moves the shutter")
		GameManager.set_story_flag(latch, false)
	if not door.mouth is Wayside:
		return
	if door.mouth.unmarked:
		var mine: bool = map.book.chapter == 4
		var slot: int = (0 if mine else 2) + int(gate.deep)
		hollows[slot] = 1 + hollows.get(slot, 0)
		var art = door.mouth.arch
		_check(art.texture == Wayside.HOLLOWS and art.uv[0] == Wayside.RECESSES[slot].position,
				label + " wrong district or hidden portrait")
		_check(hill.lamps.has(door.mouth) == (mine and not gate.deep), label + " physical wick only")
		if gate.deep:
			_check(not door.mouth.light.get_shader_parameter("lit"), label + " hidden recess shines")
	fitted += 1
	_check(door.mouth.barrier.visible == door.locked(), label + " barrier")
	if map.book.chapter >= 4 and not gate.has("skylight"):
		var rail: Transform2D = door.mouth.barrier.transform
		_check(absf(rail.y.x) < 0.001, label + " posts are plumb")
		for x: float in [-107, 107]:
			var toe: Vector2 = gate.place + rail * Vector2(x, 0)
			var deck: PackedVector2Array = hill._support(gate.place)
			_check(absf(toe.y - Land.foot(deck, toe.x).y - 3.0) < 0.1, label + " rail off ledge")
	_foundation(hill, gate.place, door.mouth.arch.polygon, label)


func _foundation(hill, at: Vector2, mesh: PackedVector2Array, label: String) -> void:
	var roll: PackedVector2Array = hill._support(at)
	_check(mesh.size() >= 6 and mesh.size() % 3 == 0, label + " no footing")
	for j in range(2, mesh.size(), 3):
		var foot: Vector2 = mesh[j] + at
		var sink := foot.y - Land.foot(roll, foot.x).y
		_check(absf(sink - Land.SINK) < 0.1, label + " foundation")
		_check(mesh[j].y - mesh[j-1].y > 12, label + " folded masonry")


func _check_headroom(hill, marker: Node2D, height: float) -> void:
	var foot: Vector2 = hill.to_local(marker.global_position)
	for shelf: PackedVector2Array in hill.shelves:
		# The return edge runs right to left, below the one-way contact.
		for i in range(1, shelf.size()):
			var a := shelf[i - 1]
			var b := shelf[i]
			if a.x <= b.x or foot.x < b.x or foot.x > a.x:
				continue
			var gap := foot.y - remap(foot.x, a.x, b.x, a.y, b.y)
			var top := height * marker.global_transform.y.length()
			_check(gap <= 0 or gap >= top + 4.0, "%s at %.0f: %.1f px marker in %.1f px gap" % [
					hill.route.id, foot.x, top, gap])


func _supports(hill) -> void:
	var id: String = hill.route.id
	var markers := PackedVector2Array()
	var low_post := false
	for item in hill.activities:
		if item.kind == "hammer":
			hammers += 1
			var rack := item.get("rack") as Polygon2D
			_check(rack != null and rack.texture == hill.PARTS, id + " hammer without a frame")
			if rack:
				_foundation(hill, rack.position, rack.polygon, id + " hammer frame")
				var pin: Vector2 = rack.to_local(item.obj.global_position)
				var middle := rack.polygon.size() / 2 - 1
				_check(absf(pin.x) < 1 and absf(pin.y - rack.polygon[middle].y - 67.0) < 3.0,
						id + " free-floating axle")
		if item.kind == "light":
			markers.append(item.pos)
		if item.kind == "sail":
			_check_headroom(hill, item.obj._flag, 81.0)
		if item.kind in ["light", "star", "log"]:
			_check_headroom(hill, item.obj, -item.obj.get_rect().position.y)
	for part in hill.get_children():
		if part.has_node("LiftTrack") and part.travel_offset.x == 0 and not part.shore_winch:
			var upper: Node = part.get_node("LiftTrack").get_child(1)
			var frame := upper.get_node_or_null("Headframe") as Sprite2D
			_check(frame != null, id + " missing upper tower")
			if frame:
				lift_towers += 1
				for foot in [-0.4, 0.4]:
					var at: Vector2 = hill.to_local(frame.to_global(Vector2(frame.region_rect.size.x * foot, 0)))
					_check(hill._support(at) != hill.ground, id + " upper winch overhang")
		elif part is Pennant:
			markers.append(part.position)
			_check_headroom(hill, part, 81.0)
		elif part.name == "RoadsideLife":
			_check(false, id + " idle props look like interactable relays")
		elif part is MeshInstance2D and part.texture in Span.SOURCES:
			bays += 1
			var vertices := part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector2Array
			for i in range(0, vertices.size(), 4):
				var foot: Vector2 = hill._strut(vertices[i])
				_check(vertices[i + 3].y >= foot.y - 0.5, id + " arch over air")
		elif part is Polygon2D and part.texture == Span.PIERS:
			piers += 1
			var mesh: PackedVector2Array = part.polygon
			if id == "turn_basin" and mesh[0].x < 7691 and mesh[-1].x > 7691:
				low_post = true
				var uv: PackedVector2Array = part.uv
				_check(uv[-1].y - uv[0].y < Span.COLUMNS[Span.POST].size.y * 0.5,
						"short mail bridge uses the stone base, not a flattened tower")
			for i in range(0, mesh.size(), 4):
				for j in 3:
					_check(mesh[i + j + 1].y > mesh[i + j].y, id + " folded pier")
				var top := mesh[i] - Vector2.DOWN * 10.0
				var low: Vector2 = hill._strut(top)
				_check(absf(low.y + 15.0 - mesh[i + 3].y) < 1, id + " pier off bank")
		elif part is Sprite2D and part.texture == Slate.WORKS:
			works[part.region_rect] = true
			var size: Vector2 = part.region_rect.size * part.scale
			var base: float = part.position.y + size.y * 0.08 - part.scale.y * 9.0
			for u: float in [-0.46, -0.25, 0, 0.25, 0.46]:
				var at := Land.foot(hill.ground, part.position.x + size.x * u)
				_check(base >= at.y and part.z_index < -3, id + " ruin hanging over the snow")
		elif part is Sprite2D and part.texture == Timber.SHEET and part.region_rect == Timber.CUTS[Timber.LANTERN]:
			# Sample the opaque foot in the atlas, not the bottom of its transparent rectangle.
			lamps += 1
			var x: float = part.position.x + (41.0 if part.flip_h else -41.0) * part.scale.x
			for dx in [-68, 0, 68]:
				var edge := Land.foot(hill.ground, x + dx * part.scale.x)
				_check(part.position.y - 16 * part.scale.y >= edge.y and part.z_index < -3, id + " hanging lamp")
	if id == "turn_basin":
		_check(low_post, "the arches meet on one pier beyond the red pennant")
	for item in hill.activities:
		if item.kind == "rise":
			for at in markers:
				var gap: Vector2 = (at - item.pos).abs()
				_check(gap.x >= 179 or gap.y >= 104, id + " climb bell covered by lamp or pennant")


func _relief_valve(map, lane: Dictionary, gate: Dictionary) -> void:
	var edge: Dictionary = lane.exits.filter(func(e): return e.target_room == gate.target).front()
	var pair: Array[Dictionary] = [lane, map.book.routes[gate.target]]
	var door = map.active.gates[gate.get("lamp", gate.target)]
	var key: String = gate.lock
	var file: String = map.scene_file_path
	var owners: Array = lane.stops.filter(func(s): return s.get("opens", "") == key)
	_check(edge.has("concealed_valve") and Chart.unseen_secret(file, edge), "a closed return has no ink")
	_check(Chart.route(pair, lane.id, gate.target).is_empty(), "no inverted route")
	if owners.is_empty():
		GameManager.set_story_flag(key)
	else:
		recoveries += 1
		var task: Dictionary = owners.front()
		var station = map.active.marks[task.flag]
		var part: String = task.get("recall", {}).get("missing", "reed_stopper")
		if task.has("recall"):
			_check(gate.place.distance_to(task.place) < 325.0, key + " in sight from the bench")
			var ground: Dictionary = GameManager.charted_tracks.get(file, {})
			var saved: Dictionary = ground.get(gate.target, {})
			ground.erase(gate.target)
			_check(not station._open_relief(false) and not door.visible, "no hint of unvisited " + gate.target)
			if not saved.is_empty():
				ground[gate.target] = saved
			GameManager.discover_room(file, gate.target)
			GameManager.chart_ground(file, gate.target, gate.peer)
			GameManager.set_story_flag(part)
			_check(not station._open_relief(station._fits()), "no extra gate after picking up " + part)
			GameManager.set_story_flag(part, false)
		_check(station._open_relief(station._fits()), "first attempt opens " + key)
		_check(not station._open_relief(false), "cannot repeat " + key)
		var state: Dictionary = SaveSystem._read_slot().get("story_flags", {})
		_check(state.get(key, false) and not state.get(part, false), "saved return is not a free " + part)
		_check(not station._fits() and not GameManager.has_story_flag(task.flag), "no free completion")
	_check(door.visible and not door.locked(), "open return " + key)
	_check(Chart.route(pair, lane.id, gate.target).size() == 2, "two-way recovery " + key)
	# Dispatching the ore cage and riding it are different latches.
	var reverse: Dictionary = pair[1].ports.filter(func(port): return port.target == lane.id).front()
	if reverse.lock != key:
		_check(Chart.route(pair, gate.target, lane.id).is_empty(), "the far latch stays shut: " + key)
		GameManager.set_story_flag(reverse.lock)
	_check(Chart.route(pair, gate.target, lane.id).size() == 2, "recovery lead-in " + key)
	if reverse.lock != key:
		GameManager.set_story_flag(reverse.lock, false)
	GameManager.set_story_flag(key, false)
	_check(not door.visible, "reset " + key)


func _drive(id: String, bench) -> void:
	var meter := bench.main as Drive
	_check(meter != null, id + " main drive")
	if not meter:
		return
	drives[id] = true
	_foundation(bench.get_parent(), bench.position, meter.plinth.polygon, id)
	_check(meter.assembly == Drive.STATIONS.find(id), id + " drive type")
	var water := meter.assembly == Drive.WATER
	_check((meter.socket == null) == water, id + " only the upstream column takes the gauge")
	var rest := meter.gear.rotation
	meter.touch()
	meter._process(0.12)
	_check((water or meter.socket.visible != meter.carries_tool()) and not meter.running and not is_equal_approx(rest, meter.gear.rotation), id + " stuck")
	meter._process(0.8)
	_check(is_equal_approx(rest, meter.gear.rotation), id + " returns to rest")
	if water:
		_check(not meter.flow.get_shader_parameter("primed"), "dry before water reaches the wheel")
		meter.refresh(true, false)
		_check(meter.flow.get_shader_parameter("primed") and not meter.running, "water before rotation")
	meter.refresh(true, true)
	meter._process(0.38)
	var fitting := meter.gear.rotation
	_check((water or meter.socket.visible) and not is_equal_approx(fitting, rest), id + " insertion")
	meter._process(0.27)
	_check((water or meter.socket.visible == meter.carries_tool()) and not is_equal_approx(meter.gear.rotation, fitting), id + " active")
	meter.refresh(false, false)
	_check((water or meter.socket.visible != meter.carries_tool()) and is_equal_approx(meter.gear.rotation, rest), id + " reset")


func _sled(bench) -> void:
	var hill = bench.get_parent()
	_check(bench.main.region_rect == Timber.ON_BLOCKS, "the unfinished sled rests on its stands")
	var silk: Sprite2D = hill.dispatch_flag
	_check(silk != null and silk.get_parent() == hill.gates.timber_cut, "one way to the runner")
	hill.release_sled(bench.position)
	_check(silk != null and silk.get_parent() == hill.dispatch and silk.transform.x.x > 0, "delivery carries the same flag")
	_check(hill.dispatch.region_rect == Timber.RUNNING, "the mail departs on the new runner")
	var before: Vector2 = hill.rider.global_position
	for i in 120:
		hill._roll_sled(1.0 / 60)
	_check(is_equal_approx(hill.dispatch.position.x, bench.position.x), "no movement without the rider")
	for i in 1800:
		hill.rider.position.x = hill.position.x + bench.position.x + 6.0 * i
		hill._roll_sled(1.0 / 60)
		if is_equal_approx(hill.dispatch.position.x, hill.loading_bay): break
	var at: Vector2 = hill.dispatch.position
	hill.rider.global_position = before
	_check(is_equal_approx(at.x, hill.loading_bay), "stops by the pass")
	_check(is_equal_approx(at.y, Land.foot(hill.ground, at.x).y + 3.0), "runners on the snow")
	_outside(hill, at, Vector2(106, 80), "bay")
	hill._park_sled()
	_check(hill.dispatch.position.is_equal_approx(at) and hill.dispatch.region_rect == Timber.RUNNING,
			"the repaired sled remains at the same bay")
	parked = true


func _summit_pier(id: String, bench) -> void:
	var hill = bench.get_parent()
	var meter = bench.main
	var pier := meter.get_node_or_null("Pier") as Polygon2D
	_check(pier != null and pier.texture == Span.PIERS, id + " missing pier")
	if pier == null:
		return
	var wind := id == "summit_post_wind"
	var at := Vector2(5675, 821.174) if wind else Vector2(6528, 945.363)
	_check(bench.position.distance_to(at) < 0.1 and absf(meter.global_rotation) < 0.001,
		id + " level the instrument without moving its prompt")
	var rim := PackedVector2Array()
	for i in range(1, pier.polygon.size() - 1):
		rim.append(hill.to_local(pier.to_global(pier.polygon[i])))
	var bed: PackedVector2Array = hill._support(bench.position)
	var half: float = meter.region_rect.size.x * meter.scale.x / 2.0
	_check(rim[0].x <= at.x - half and rim[-1].x >= at.x + half, id + " full base")
	for x in range(ceili(rim[0].x), floori(rim[-1].x) + 1):
		var depth := Land.foot(rim, x).y - Land.foot(bed, x).y
		_check(absf(depth - Land.SINK) < 0.1, id + " drifted off the snow at " + str(x))


func _summit_cues(id: String, bench, inputs: Array) -> void:
	var hill = bench.get_parent()
	var rider := bench.rider as CharacterBody2D
	var start := rider.global_position
	var speed := rider.velocity
	var ground := Land.foot(hill._support(bench.position), bench.position.x)
	rider.global_position = hill.to_global(ground + Vector2.UP * 25)
	rider.velocity = Vector2.DOWN * 480
	rider.move_and_slide()
	_check(bench.can_focus() and InteractionFocus._inspection != bench, id + " silent on approach")
	var rooms := GameManager.discovered_rooms
	var chart := GameManager.charted_tracks
	GameManager.discovered_rooms = {}
	GameManager.charted_tracks = {}
	var wind := id == "summit_post_wind"
	var origins := [
		["ForestPost", "fir_line", "racer_gate", "邮铃", "邮路", "听铃屋"],
		["WindAbbey", "nunatak", "wind_mill", "两股风", "修院", "风门阶"]
	] if wind else [
		["RimeWorks", "rime_tail", "hour_house", "潮钟", "冰川", "落砂站"],
		["ChimeFault", "chime_shore", "last_cart", "矿车", "井下", "末班车台"]
	]
	for stage in 3:
		if stage:
			for source in origins:
				var scene := "res://scenes/maps/%s.tscn" % source[0]
				GameManager.discover_room(scene, source[stage])
				GameManager.chart_ground(scene, source[stage], Vector2.ZERO)
		var known := GameManager.discovered_rooms.duplicate(true)
		var marks := GameManager.charted_tracks.duplicate(true)
		for mask in [0, 2, 1]:
			for i in 2:
				GameManager.set_story_flag(inputs[i], bool(mask & (1 << i)))
			var saved := GameManager.story_flags.duplicate(true)
			bench.use_focused()
			var line := InteractionFocus._observation
			_check(InteractionFocus._inspection == bench and line.length() <= 20, id + " no short inspection")
			for i in 2:
				_check((origins[i][3 + stage] in line) == not bool(mask & (1 << i)),
					id + " wrong missing source " + line)
				_check(stage == 2 or origins[i][5] not in line, id + " named an uncharted room")
			_check(GameManager.story_flags == saved and GameManager.discovered_rooms == known
				and GameManager.charted_tracks == marks, id + " inspection wrote progress")
	for flag in inputs:
		GameManager.set_story_flag(flag, false)
	GameManager.discovered_rooms = rooms
	GameManager.charted_tracks = chart
	rider.global_position = start
	rider.velocity = speed


func _instrument(id: String, bench) -> void:
	if id in ["sky_east", "sky_west"]:
		# The boxed spyglass carries the sun disc. A violet prism on
		# the other tray must never appear before its own case is found.
		var east := id == "sky_east"
		var key := "moon_dust" if east else "polar_film"
		var before := GameManager.has_story_flag(key)
		_check(bench.data.needs == key, id + " bound to wrong case")
		GameManager.set_story_flag(key, false)
		_check(not bench.glass.visible, id + " glass without case")
		GameManager.set_story_flag(key)
		_check(bench.glass.visible and bench.glass.texture == Goods.WIND
			and bench.glass.region_rect == Goods.DETAIL[Goods.SUN if east else Goods.PRISM],
			id + " tray does not match the lens")
		GameManager.set_story_flag(key, before)
		return
	if id in Drive.STATIONS:
		_drive(id, bench)
		return
	if id == "post_sled_away":
		_sled(bench)
		return
	var inputs: Array = {
		"clock_hour": ["fast_catch", "slow_catch"], "twin_vanes": ["west_wheel", "east_wheel"],
		"summit_post_wind": ["night_baton", "twin_vanes"], "summit_ore_clock": ["tidal_clock", "ore_shift"],
		"waxing_dial": ["dawn_light", "dusk_light"], "earthshine": ["sky_east", "sky_west"],
	}.get(id, [])
	if inputs.is_empty():
		return
	var meter = bench.main
	instruments += 1
	_check(meter.drive == Vector2.ZERO, id + " at rest")
	if id in ["summit_post_wind", "summit_ore_clock"]:
		_summit_pier(id, bench)
		_summit_cues(id, bench, inputs)
	GameManager.set_story_flag(inputs[1])
	meter._process(1.0)
	_check(meter.drive == Vector2.DOWN, id + " right before left")
	if id in ["summit_post_wind", "summit_ore_clock"]:
		_check(not bench._fits(), id + " needs both earlier journeys")
	GameManager.set_story_flag(inputs[0])
	meter._process(1.0)
	_check(meter.drive == Vector2.ONE and meter.focus == 0.0, id + " waiting for the rider")
	if id in ["summit_post_wind", "summit_ore_clock"]:
		_check(meter.waiting_for().is_empty() and bench.prompt_label.text == bench.data.verb,
			id + " clear return note before fitting")
	if meter.optical:
		_check(not bench._fits(), "other half of the optics is still needed")
		for flag in bench.data.requires:
			GameManager.set_story_flag(flag)
		_check(meter.optical.get_shader_parameter("alignment") == 1.0, id + " aligned")
	_check(bench._fits(), id + " ready")
	GameManager.set_story_flag(id)
	meter._process(0.25)
	_check(meter.focus > 0 and meter.focus < 1, id + " eased fitting")
	meter.refresh(true)
	_check(meter.focus == 1 and meter.drive == Vector2.ONE, id + " re-entry")
	if id == "earthshine":
		_check(meter.optical.get_shader_parameter("lamplight") == Vector3.ZERO, "plain village")
		_check_valley(meter)
	GameManager.set_story_flag(id, false)
	for flag in bench.data.requires:
		GameManager.set_story_flag(flag, false)
	meter.refresh(true)
	_check(meter.drive == Vector2.ZERO and meter.focus == 0.0, id + " cleared")


func _check_valley(meter) -> void:
	var glass: ShaderMaterial = meter.optical
	const Relay := preload("res://scripts/patrol/LastLantern.gd")
	var stations := [Relay.MILE, Relay.LAKE, Relay.HOME]
	for mask in 8:
		GameManager.set_story_flag("earthshine", false)
		var received := Vector3.ZERO
		for i in stations.size():
			received[i] = float((mask & (1 << i)) != 0)
			GameManager.set_story_flag(stations[i], received[i] > 0)
		meter.refresh(true)
		_check(glass.get_shader_parameter("lamplight") == Vector3.ZERO, "no lanterns on an unfocused lens")
		GameManager.set_story_flag("earthshine")
		meter._process(0.8)
		_check(glass.get_shader_parameter("lamplight") == Vector3.ZERO, "village before the relay")
		meter._process(0.3)
		_check(glass.get_shader_parameter("lamplight").y == 0.0, "second window waits")
		meter._process(0.25)
		var halfway: Vector3 = glass.get_shader_parameter("lamplight")
		_check(halfway.x == received.x and halfway.z == 0.0, "left house answers before the right")
		_check(mask == 0 or meter.is_processing(), "the last window must outlast focusing")
		meter._process(0.65)
		_check(glass.get_shader_parameter("lamplight") == received and not meter.is_processing(),
				"only delivered lights remain on: %d" % mask)
		meter.refresh(true)
		_check(glass.get_shader_parameter("lamplight") == received and not meter.is_processing(),
				"on return the lights are already on: %d" % mask)
	for flag in stations:
		GameManager.set_story_flag(flag, false)


func _check_panorama(hill, seen: Dictionary) -> void:
	var sky := hill.sky as Sprite2D
	var scene := sky.texture as AtlasTexture
	var id: String = hill.route.id
	_check(scene != null and scene.filter_clip, id + " crops its own room")
	if not scene: return
	var key := scene.atlas.resource_path + str(scene.region)
	_check(not seen.has(key), id + " does not reuse a neighbouring room")
	seen[key] = true
	var split := scene.atlas.get_height() * 0.5
	_check(scene.region.end.y < split or scene.region.position.y > split, id + " keeps the skyline out")
	var camera := hill.rider.get_node("Camera2D") as Camera2D
	camera.reset_smoothing()
	camera.force_update_scroll()
	hill._process(0.0)
	var view := camera.get_viewport_rect().size / camera.zoom
	var drift := (camera.get_screen_center_position() - sky.global_position).abs()
	var margin := (scene.get_size() * sky.scale - view) / 2.0 - drift
	_check(margin.x >= 1.0 and margin.y >= 1.0, id + " fills the viewport at the entrance")


func _check_bridges(book, lane: Dictionary) -> void:
	# The profiles are piecewise linear: minimum clearance is at a vertex
	# of either surface. Don't count the hole between two jump lips.
	for bend in lane.sections:
		if not bend.has("bridge"):
			continue
		var rail: PackedVector2Array = bend.bridge
		var gap := INF
		for point in rail + lane.ground:
			if point.x < rail[0].x or point.x > rail[-1].x:
				continue
			if bend.act == book.TRAVERSE and point.x > rail[2].x and point.x < rail[3].x:
				continue
			gap = minf(gap, Land.foot(lane.ground, point.x).y - Land.foot(rail, point.x).y)
		_check(gap >= 48.0, lane.id + " pinched bridge shoulder: " + str(gap))


func _skyline(sky: Texture2D) -> String:
	if sky is AtlasTexture:
		return sky.atlas.resource_path + str(sky.region)
	return sky.resource_path


# The way back to the main road should not resemble the next side chamber.
# Compare the actual texture cuts, including separate bands of one atlas.
func _check_forks(book, skies: Dictionary) -> void:
	for lane in book.routes.values():
		var exits := {}
		for port in lane.ports:
			if not skies.has(port.target):
				continue
			var view: String = skies[port.target]
			_check(skies[lane.id] != view, lane.id + " repeats " + port.target)
			if port.deep or book.routes[port.target].hidden:
				continue
			# The two sides of the dawn telescope deliberately look in
			# opposite directions across one valley (checked below).
			if lane.id == "dawn_scope" and book.routes[port.target].get("look_back", false):
				view += ":reverse"
			_check(exits.get(view, port.target) == port.target, lane.id + " twin exits to "
					+ port.target + " and " + str(exits.get(view)))
			exits[view] = port.target


func _check_assignment(book, hill, source: String) -> void:
	var lane: Dictionary = hill.route
	var camera := hill.rider.get_node("Camera2D") as Camera2D
	var overlooks: PackedVector2Array = lane.get("overlooks", PackedVector2Array())
	for port in lane.ports:
		if port.deep or port.has("return_line") or port.has("chute") or port.has("skylight"):
			_check(not overlooks.has(port.place), lane.id + " camera points out a hidden turn")
			continue
		var floor_y := Land.foot(lane.ground, port.place.x).y
		if floor_y - port.place.y < 210.0:
			continue
		high_turns += 1
		_check(overlooks.has(port.place), lane.id + " unframed crossing")
	# Check both approaches, not just the snow directly below each door or relay.
	# 0.3 s of travel at 850 px/s plus one smoothing interval.
	for lip in overlooks:
		var windmill: bool = lane.stops.any(func(item): return item.place == lip and item.get("object", -1) == Goods.SAIL)
		var headroom := 180.0 if windmill else 72.0
		for dx: float in [-385.0, 0.0, 385.0]:
			var bank := Land.foot(lane.ground, lip.x + dx)
			var at := bank + Vector2.UP * 24
			# Approaches sample their local lens, not the arrival gate 20,000 pixels away.
			var zoom: float = hill.world._lens(lane, at.x) if lane.has("local_frames") else camera.zoom.y
			var half := camera.get_viewport_rect().size.y / (2.0 * zoom)
			var bias: Vector2 = hill.world._look_uphill(at, overlooks, half)
			var centre := at.y + camera.offset.y + bias.y
			_check(centre - half <= lip.y - headroom and centre + half >= bank.y + 84,
					lane.id + " cannot see crossing and skis from " + str(dx))
			var screen := camera.get_viewport_rect().size * 0.5 + (lip - at - camera.offset - bias) * zoom
			_check(screen.x > 320 or screen.y > 120, lane.id + " crossing behind the health bar")
	if not side_views.has(lane.assignment):
		side_views[lane.assignment] = {}
	var views: Dictionary = side_views[lane.assignment]
	_check(not views.has(source), lane.id + " repeats " + str(views.get(source)))
	views[source] = lane.id
	if lane.assignment == "rail_letter":
		_check(lane.sections.size() <= 3 and lane.width <= 13000, lane.id + " long empty approach")
	for bend in lane.sections:
		if not bend.has("strip"):
			continue
		strip_count += 1
		var at := Land.foot(lane.ground, bend.strip)
		for site in lane.ports + lane.stops:
			var delta: Vector2 = (at - site.place).abs()
			_check(delta.x > 610 or delta.y > 136, lane.id + " snow change at " + str(site.get("kind", "door")))
		_check(hill.rider.snow_patches.any(func(p): return p.position.is_equal_approx(at))
			or hill.activities.any(func(p): return p.kind == "spring" and p.pos.is_equal_approx(at)),
			lane.id + " surface missing at " + str(at))
	if not book.former_widths.has(lane.id):
		return
	var old_x: float = book.former_widths[lane.id] - 265
	var back: Vector2 = book.settle_position(lane.origin + Vector2(old_x, Land.LINE - 25))
	var point: Vector2 = back - lane.origin
	_check(lane.rect.has_point(back) and absf(point.y + 30 - Land.foot(lane.ground, point.x).y) < 1,
			lane.id + " former far berth is no longer supported")
	_check(back == book.settle_position(back), lane.id + " migrating the same drop twice")
	for gate in lane.ports:
		var foot: Vector2 = lane.origin + gate.place + Vector2.UP * 26
		_check(foot.is_equal_approx(book.settle_position(foot)), lane.id + " moved the new landing")


func _check_flights(hill) -> void:
	for actor in hill.actors.values():
		if not actor.is_in_group("air_patrol"):
			continue
		var x: float = actor.position.x
		var base := Land.foot(hill.ground, x)
		for deck in hill.route.decks:
			var rim: PackedVector2Array = deck.surface
			if deck.has("fracture") or x < rim[0].x or x > rim[-1].x:
				continue
			var top := Land.foot(rim, x)
			if base.y - top.y > 235:
				continue
			var to_ski: Vector2 = hill.global_position + Vector2.UP * 24 - hill.rider.global_position
			_check(top.y - actor.position.y > 130, actor.name + " wind-up hidden in bridge")
			_check(Combat.share_lane(actor, hill.rider, top + to_ski), actor.name + " cannot see top")
			_check(not Combat.share_lane(actor, hill.rider, base + to_ski), actor.name + " sees through snow")
			sheltered_flights += 1


func _run() -> void:
	var post_rooms := {}
	var vistas := {}
	var paired_views := 0
	var cables := 0
	TrailOptions.values.titles = false
	for chapter in ["ForestPost", "RimeWorks", "WindAbbey", "ChimeFault", "MoonTraverse"]:
		var map = load("res://scenes/maps/" + chapter + ".tscn").instantiate()
		get_tree().root.add_child(map)
		get_tree().current_scene = map
		var player := map.get_node("Player") as CharacterBody2D
		player.set_physics_process(false)
		await get_tree().physics_frame
		var skies := {}
		for lane in map.book.routes.values():
			player.global_position = lane.origin + Land.foot(lane.ground, 429) + Vector2.UP * 24
			map._refresh_room_membership()
			await get_tree().physics_frame
			_check(map.active.route.id == lane.id, lane.id)
			_check_flights(map.active)
			_check_bridges(map.book, lane)
			skies[lane.id] = _skyline(map.active.sky.texture)
			_check(not map.active.has_node("NearPass"), lane.id + " foreground blocks the upper path")
			if map.active.has_node("SnowLineCable"):
				var stop: bool = lane.id in [map.book.first, map.book.interchange, map.book.last]
				_check(not map.active._under_cover() and (lane.has("high_span") or stop), lane.id + " stray cargo wire")
				cables += 1
			if (lane.sky in ["outbound_pairs.webp", "homeward_pairs.webp"]
					and not lane.has("print") and lane.category != map.book.DESCENT):
				var photo := map.active.sky.texture as AtlasTexture
				_check(photo != null and photo.filter_clip, lane.id + " paired view")
				if photo:
					var centre := photo.atlas.get_width() * 0.5
					_check(photo.region.end.x < centre or photo.region.position.x > centre, lane.id + " split sky")
					paired_views += 1
			if lane.has("assignment"):
				_check_assignment(map.book, map.active, skies[lane.id])
			if lane.id in ["pine_cellar", "kerf", "lantern_room", "mail_pit", "sap_kiln"]:
				_check(map.active._under_cover(), lane.id + " cover")
				_check_panorama(map.active, post_rooms)
			if Prints.VISTAS.has(lane.id):
				_check_panorama(map.active, vistas)
			if lane.sky == "pump_hall.webp" and not lane.has("print") and lane.category != map.book.DESCENT:
				var strip := map.active.sky.texture as AtlasTexture
				_check(strip != null and strip.filter_clip, lane.id + " crops the lake panorama")
				if strip:
					var half := strip.atlas.get_height() * 0.5
					var bank := int(strip.region.position.y >= half)
					banks[bank] += 1
					_check(strip.region.position.y > bank * half and strip.region.end.y < (bank + 1) * half,
						lane.id + " no waterline across the sky")
			if lane.sky == "alpenglow.webp":
				var glow := map.active.sky.texture as AtlasTexture
				_check(glow != null and glow.filter_clip, lane.id + " one row of the horizon")
				if glow:
					var half := glow.atlas.get_height() * 0.5
					var sunlit := glow.region.position.y >= half
					_check(sunlit or glow.region.end.y < half, lane.id + " single horizon")
					dawns[lane.id] = [sunlit, map.active.sky.flip_h]
			if lane.id == "high_court":
				var console = map.active.marks.whistle_free.main
				GameManager.set_story_flag("bronze_four_0")
				_check(is_equal_approx(console.valves[3], 0.44), "one live fourth stroke")
				GameManager.set_story_flag("bronze_four")
				_check(console.valves[3] == 1.0, "fourth pipe in tune")
				GameManager.set_story_flag("bronze_four", false)
				GameManager.set_story_flag("bronze_four_0", false)
				_check(console.valves[3] == 0.0, "clearing fourth stroke")
			_supports(map.active)
			for port in lane.ports:
				_threshold(map, lane, port)
			for key in map.active.marks:
				_outside(map.active, map.active.marks[key].position, Vector2(130, 103), key)
				_instrument(key, map.active.marks[key])
		_check_forks(map.book, skies)
		get_tree().current_scene = null
		map.queue_free()
		for i in 3:
			await get_tree().physics_frame
	_check(post_rooms.size() == 5, "five distinct interiors on the cedar route")
	_check(vistas.size() == Prints.VISTAS.size() and vistas.size() >= 10, "distinct branch panoramas")
	_check(paired_views > 0 and cables > 0, "survey paired views and high cables")
	print("PAIRED_VIEWS ", paired_views, " CABLES ", cables)
	_check(sheltered_flights > 0, "no guarded crossings")
	print("SHELTERED_FLIGHTS ", sheltered_flights)
	_check(side_views.size() == Prints.PLATES.size() and side_views.rail_letter.size() == 9, "distinct expeditions")
	_check(high_turns > 0 and lift_towers > 0, "valley sightlines and lift towers")
	print("OVERLOOKS ", high_turns, " TOWERS ", lift_towers)
	_check(facades > 150 and strip_count >= 50, "side entrances and specialised surfaces")
	print("FACADES ", facades, " SPECIAL_SECTIONS ", strip_count)
	_check(hammers == 8, "missing foundry hammers")
	_check(drives.size() == Drive.STATIONS.size() and parked, "all four drives and the delivery")
	_check(recoveries == 5 and instruments == 6, "all relief passages and instruments")
	_check(plates.size() == Prints.PLATES.size(), "all assignments")
	_check(banks == [3, 3], "three ice shores and three wheel galleries: " + str(banks))
	_check(dawns.get("pale_caldera") == [false, false] and dawns.get("last_orbit") == [true, false]
			and dawns.get("shadow_cup") == [true, true] and dawns.get("brass_ridge") == [false, true],
			"the outbound climb and back slope share a dawn")
	_check(hollows.size() == 4, "lit and concealed entrances in both districts")
	print("HOLLOWS ", hollows, " TWILIGHT ", dawns.size())
	for ruin in [Slate.CASCADE, Slate.FLYWHEEL, Slate.COLUMN, Slate.SIPHON]:
		_check(works.has(ruin), "missing district landmark " + str(ruin))
	_check(landmarks.get(1, 0) >= 18, "nine paired post road crossings")
	_check(landmarks.get(3, 0) >= 22, "eleven paired abbey crossings")
	_check(landmarks.get(4, 0) >= 24 and landmarks.get(5, 0) >= 26, "foundry and lunar crossings")
	for key in Prints.PLATES:
		_check(plates.get(key, 0) == 2, key + " has a matched entrance and exit")
	_check(bays > 0 and piers > 0 and lamps > 0, "support survey")
	print("BAYS ", bays, " PIERS ", piers, " LAMPS ", lamps)
	print("PASSAGES ", ports, " FITTED ", fitted, " PAIRED ", plates.size())
	if errors == 0:
		print("WAYSTONE_AUDIT_OK")
	get_tree().quit(int(errors > 0))
