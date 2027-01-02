extends "res://tests/SkiTraversalAudit.gd"

const Circuit := preload("res://scripts/patrol/RidgeCircuit.gd")
const Hill := preload("res://scripts/patrol/RidgeSide.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Cuts := preload("res://scripts/patrol/SideContours.gd")
const Player := preload("res://scenes/player/Player.tscn")
const Books := [
	preload("res://scripts/patrol/PineBook.gd"),
	preload("res://scripts/patrol/RimeBook.gd"),
	preload("res://scripts/patrol/AbbeyBook.gd"),
	preload("res://scripts/patrol/FaultBook.gd"),
	preload("res://scripts/patrol/LuneBook.gd")]
# Under-bridge crossings share one lesson line with the surrounding
# slope, even in this isolated run without the rest of the chapter.
class Course extends Hill:
	var lesson := preload("res://scripts/ui/SlopeLesson.gd").new()


var runs := 0
# Entry offset, gap offset, jump held (physics ticks); the zero case stays below.
const APPROACHES := [Vector3i.ZERO, Vector3i(76, 38, 23), Vector3i(48, 10, 18),
	Vector3i(105, 73, 18), Vector3i(75, 42, 35), Vector3i(75, 42, 15)]


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	_survey.call_deferred()


func _survey() -> void:
	TrailOptions.values.titles = false
	for source in Books:
		var book = source.new()
		for room: Dictionary in book.routes.values():
			if not room.has("fold"):
				continue
			for way in [1, -1]:
				for approach in APPROACHES:
					await _ride(room, way, approach)
		print("CONTOURS ", book.chapter, " rides=", runs)
	_expect(runs == 16 * 2 * APPROACHES.size(), "missing upper/lower pairs")
	await _frames(36)
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("SIDE_CONTOUR_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


# Separate the terrain from the encounters. From the snow on either side,
# ski the whole span using only horizontal input and a normal held jump.
func _ride(room: Dictionary, way: int, approach: Vector3i) -> void:
	runs += 1
	var high := approach != Vector3i.ZERO
	var hill := Course.new()
	hill.world = hill
	hill.position = room.origin
	hill.route = room
	hill.ground = room.ground
	hill.set_physics_process(false)
	hill.set_process(false)
	add_child(hill)
	hill.add_child(Hill.snowline(Land.bedrock(room.ground)))
	hill._lowlands.append(room.ground)
	var shelves: Array = room.fold.runs.duplicate()
	for deck in room.decks:
		if deck.has("fold"):
			hill._build_sill(deck)
	if way < 0:
		shelves.reverse()
	var near := 0 if way > 0 else -1
	var far := -1 if way > 0 else 0
	var entry: float = shelves.front()[near].x
	var exit: float = shelves.back()[far].x
	var rider := Player.instantiate() as CharacterBody2D
	Circuit.prepare_runner(rider)
	rider.position = Land.foot(room.ground, entry - way * 590.0) + Vector2.UP * 25
	hill.add_child(rider)
	hill.rider = rider
	hill.add_child(hill.lesson)
	Cuts.dress(hill)
	_expect(hill.has_node("TrailYard"), room.id + " missing landmark")
	await _frames(5)
	var start_hp: int = rider.hp
	var pressed := "move_right" if way > 0 else "move_left"
	Input.action_press(pressed)
	var step := 0
	var leap := -100
	var speeds := PackedInt32Array()
	var trace := ""
	var low := true
	for tick in 1640:
		var foot := rider.position + Vector2.DOWN * 24
		if (foot.x - exit) * way > 320.0:
			break
		if not high and rider.is_on_floor() and foot.y < Land.foot(room.ground, foot.x).y - 24:
			low = false
		if high and step < shelves.size():
			var bank: PackedVector2Array = shelves[step]
			if rider.is_on_floor() and foot.x >= bank[0].x and foot.x <= bank[-1].x and absf(foot.y - Land.foot(bank, foot.x).y) < 13:
				trace += " on %d" % foot.x
				step += 1
			if step < shelves.size() and rider.is_on_floor() and tick - leap > 35:
				var lip: float = entry if step == 0 else shelves[step - 1][far].x
				var gap := (lip - foot.x) * way
				if gap <= (approach.x if step == 0 else approach.y) and gap > -18:
					leap = tick
					trace += " hop %d" % foot.x
					speeds.append(roundi(absf(rider.velocity.x)))
					Input.action_press("jump")
		if tick - leap == approach.z:
			Input.action_release("jump")
		await get_tree().physics_frame
	Input.action_release("jump")
	Input.action_release(pressed)
	var case := "%s %s %d: %d/%d at %s%s end %d" % [room.id, approach, way,
			step, shelves.size(), speeds, trace, rider.position.x]
	_expect((rider.position.x - exit) * way > 300 and rider.hp == start_hp, "no clean rejoin " + case)
	_expect(step == shelves.size() if high else low, "wrong level " + case)
	hill.queue_free()
	await _frames(2)
