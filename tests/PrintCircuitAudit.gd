extends "res://tests/AfterlightAudit.gd"

# Start outside the recess with that chapter's movement skills. Use the
# same skier and physical input for the entrance, both jobs and the return.
const ENTRIES := [
	["timber_cut", "pine_cellar", 1],
	["flood_lamp", "lamp_well", -1],
	["slack_hall", "fold_closet", -1],
	["drawbar", "hammer_crypt", -1],
	["drift_quiet", "moon_eye", -1],
	["sap_kiln", "pine_cellar", -1],
	["blue_transom", "fold_closet", 1],
	["shadow_box", "moon_eye", -1],
]
const Mirror := preload("res://scripts/enemies/MirrorSkater.gd")
const Tracks := preload("res://scripts/patrol/PrintTracks.gd")
var dancer: Mirror
var warning_tick := -1
var source := ""
var original := 0
var next_mark := 0
var brakes := 0
var approach_shift := 0


func _run() -> void:
	if not _print_isolated():
		get_tree().quit(2)
		return
	TrailOptions.values.titles = false
	var args := OS.get_cmdline_user_args()
	use_pad = args.has("controller")
	if args.has("before-mark"):
		approach_shift = -10
	elif args.has("after-mark"):
		approach_shift = 10
	var blank := SaveSystem.capture_progress().duplicate(true)
	get_tree().current_scene = null
	var finished := 0
	for line in ENTRIES:
		_hold([])
		SaveSystem.apply_progress(blank.duplicate(true), true)
		if not await _round_trip(line[0], line[1], line[2]):
			break
		finished += 1
		print("PRINT_CIRCUIT ", label, " marks=", next_mark, " hp=", GameManager.player_hp)
	_hold([])
	_expect(finished == 8 and print_contacts == 35 and brakes == 2 and used == 16, "missing steps")
	for problem in failures:
		push_error(problem)
	if failures.is_empty():
		print("PRINT_CIRCUIT_AUDIT_OK routes=", finished, " contacts=", print_contacts,
				" brakes=", brakes, " actions=", used, " controller=", use_pad, " shift=", approach_shift)
	get_tree().quit(int(not failures.is_empty()))


func _round_trip(outside: String, id: String, descent: int) -> bool:
	source = outside
	label = source + ">" + id
	var chapter := Findings.KEYS.find(id) + 1
	if chapter >= 2:
		SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	if chapter >= 3:
		SkillManager.unlock(SkillManager.Skill.BACK_FLIP)
	if chapter >= 4:
		SkillManager.unlock(SkillManager.Skill.CARVING)
	if source == "drift_quiet":
		GameManager.set_story_flag("earthshine")
	var course: Array = PRINT_COURSES[id]
	var area: String = course[0]
	var book: Book = load("res://scripts/patrol/%sBook.gd" % Journey.BOOKS[area]).new()
	var room: Dictionary = book.routes[id]
	var steps: Array = course[1].duplicate(true)
	if id == "hammer_crypt":
		# Start nearer the lip on the ore chutes with chapter equipment.
		steps[2][0] = 10328
		steps[3][0] = 9560
	# Vary only the approach targets. Check the same marked edges and
	# brake on the same shelves, including the one-way joints near props.
	if approach_shift != 0:
		for step in steps:
			if step is Array:
				step[0] += approach_shift * step[1]
	next_mark = 0
	var hp := GameManager.player_hp
	if not await _ride_print(area, room, steps, 580 if chapter == 1 else 700):
		return false
	var tracks: Tracks = rider.get_parent().active.get_node("PrintTracks")
	if next_mark != tracks.marks.size():
		return _miss("unridden turn")
	_hold([KEY_A if descent < 0 else KEY_D])
	for tick in 1100:
		await _frames(1)
		if rider._is_dead or GameManager.current_room_id != id:
			return _miss("lost during descent")
		if _print_on(room.ground):
			_hold([KEY_S])
			await _frames(65)
			break
	if not _print_on(room.ground):
		return _miss("no valley floor")
	if source == "shadow_box":
		for actor in rider.get_parent().active.actors.values():
			if actor is Mirror:
				dancer = actor
				break
		if not is_instance_valid(dancer):
			return _miss("missing skater")
	if not await _ski_to(source):
		return false
	if source == "shadow_box" and warning_tick < 0:
		return _miss("no mirror attack")
	dancer = null
	if not await _cross(source):
		return false
	if rider.get_instance_id() != original or GameManager.player_hp != hp:
		return _miss("replaced skier or damage")
	var key: String = Findings.FLAGS[chapter - 1]
	var disk: Dictionary = SaveSystem.read_slot(SaveSystem.active_slot)
	if not disk.get("story_flags", {}).get(key, false) or not GameManager.has_story_flag(key) \
			or StoryLogManager.is_read(room.exposure.plate):
		return _miss("item lost or plate awarded on exit")
	return true


func _camp(area: String, room: Dictionary, x: float, _rail := PackedVector2Array()) -> bool:
	var book: Book = load("res://scripts/patrol/%sBook.gd" % Journey.BOOKS[area]).new()
	var outside: Dictionary = book.routes[source]
	var door: Dictionary = outside.ports.filter(func(port): return port.target == room.id).front()
	if not await super._camp(area, outside, door.place.x, _shelf(outside, room.id)):
		return false
	original = rider.get_instance_id()
	await _frames(18)
	if not await _cross(room.id):
		return false
	var guide := Guide.new()
	guide.attach(self, false)
	await guide.coast(x)
	await _frames(12)
	return not guide.failed and _print_on(room.ground)


func _check_turn(rail: PackedVector2Array, way: int, drop: bool) -> bool:
	var hill = rider.get_parent().active
	var tracks: Tracks = hill.get_node("PrintTracks")
	if next_mark >= tracks.marks.size():
		return _miss("missing takeoff")
	var mark: Dictionary = tracks.marks[next_mark]
	var site: Dictionary = hill.route.exposure
	var target: PackedVector2Array = site.banks[0] if mark.target < 0 else site.runs[mark.target]
	if not _print_on(mark.edge) or _printed_foot().distance_to(mark.point) > 25 \
			or rail != target or mark.drop != drop or mark.way != way \
			or tracks.highlighted(mark) != tracks.fixed:
		return _miss("wrong direction, surface, height or binding at turn " + str(next_mark))
	next_mark += 1
	return true


func _jump_onto(rail: PackedVector2Array, way: int) -> bool:
	if not _check_turn(rail, way, false) or not await super._jump_onto(rail, way):
		return false
	if GameManager.current_room_id == "fold_closet" and next_mark == 2:
		# Reach the joint under braking from both doors. A direct start
		# on the valley snow can give a different subpixel contact here.
		_hold([KEY_S])
		await _frames(22)
		var guide := Guide.new()
		guide.attach(self, false)
		await guide.coast(6510)
		if guide.failed or not _print_on(rail):
			return _miss("fell through the bowed gallery")
		brakes += 1
	return true


func _over_lip(bank: PackedVector2Array, way: int, takeoff: int, short_jump: int) -> bool:
	if not _check_turn(bank, way, true):
		return false
	return await super._over_lip(bank, way, takeoff, short_jump)


# React to the real attack wind-up and clear the second trace.
func _hold(next: Array) -> void:
	if is_instance_valid(dancer):
		if dancer.state == Mirror.Beat.FOLD and warning_tick < 0:
			warning_tick = Engine.get_physics_frames()
		if warning_tick >= 0:
			var elapsed := Engine.get_physics_frames() - warning_tick
			if elapsed >= 14 and elapsed < 120:
				next = [KEY_A]
				if elapsed < 42:
					next.append(KEY_SPACE)
	super._hold(next)
