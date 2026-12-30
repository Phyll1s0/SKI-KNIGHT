extends "res://tests/SpineWeaveAudit.gd"

# Real keyboard travel between the two fixtures, independent of story state.
# An empty QA slot spawns on ORIGINAL ground at exposure.entry only.
# Each move is [brake at x, steer, landing, optional slide instead of jump].
# -1 means the existing pine bridge. Strings stand for real stopping points.
# An integration test can override _at_print() to press F and check the props.
const PRINT_COURSES := {
	"pine_cellar":["ForestPost", [
		[8500,-1,-1], [6470,1,0], "anchor", [7690,-1,1], [6890,1,2], "seat"]],
	"lamp_well":["RimeWorks", [
		[7560,1,0], "anchor", [9660,-1,1], [8420,1,2], [9110,1,3], "seat"]],
	"fold_closet":["WindAbbey", [
		[7560,-1,0], [6990,-1,1], "anchor", [5330,1,2], [6490,-1,3], "seat"]],
	"hammer_crypt":["ChimeFault", [
		[8270,1,0], "anchor", [10300,1,1,true], [9630,-1,2,true], "seat"]],
	"moon_eye":["MoonTraverse", [
		[14540,1,0], [17420,-1,1], [15330,1,2], "anchor",
		[16500,1,1,true], [17140,1,3], [17230,-1,4], "seat"]],
}
var print_contacts := 0
var print_stops := 0


func _print_isolated() -> bool:
	var profile := OS.get_user_data_dir().get_file()
	if not profile.begins_with("Skiknight-Campaign-QA-") or profile == "Skiknight-Campaign-QA-" \
			or DisplayServer.get_name() != "headless" or GameManager.developer_mode_enabled \
			or Engine.physics_ticks_per_second != 60:
		return false
	for index in range(1, SaveSystem.SLOT_COUNT + 1):
		if FileAccess.file_exists(SaveSystem.slot_path(index)): return false
	return get_tree().current_scene == self and not SaveSystem.has_save()


func _run() -> void:
	if not _print_isolated():
		print("PRINT_REFUSED need an empty disposable QA profile")
		get_tree().quit(2)
		return
	TrailOptions.values.titles = false
	var blank := SaveSystem.capture_progress().duplicate(true)
	get_tree().current_scene = null
	var completed := 0
	for id in PRINT_COURSES:
		var area: String = PRINT_COURSES[id][0]
		var book: Book = load("res://scripts/patrol/%sBook.gd" % Journey.BOOKS[area]).new()
		var room: Dictionary = book.routes[id]
		if not room.has("exposure"):
			failures.append("No exposure in " + id)
			continue
		for kit in ["stock", "board"]:
			_hold([])
			SaveSystem.apply_progress(blank.duplicate(true))
			if kit == "board":
				_fast_board()
			label = id + "/" + kit
			if await _ride_print(area, room, PRINT_COURSES[id][1], 580 if kit == "stock" else 850):
				completed += 1
				print("PRINT_ROUTE ", label)
	_hold([])
	SaveSystem.apply_progress(blank.duplicate(true))
	_fast_board()
	await _ride_joins()
	_hold([])
	var ok := completed == 10 and print_contacts == 42 and print_stops == 20 and failures.is_empty()
	print("PRINT_END ", JSON.stringify({"routes":completed,"landings":print_contacts,
			"stops":print_stops,"errors":failures}))
	if ok:
		print("PRINT_SLOPE_AUDIT_OK")
		print("MAP_CHECK_OK PRINT_SLOPE")
	get_tree().quit(0 if ok else 1)


func _printed_foot() -> Vector2:
	return rider.get_parent().active.to_local(rider.global_position + BOOTS)


func _print_on(rail: PackedVector2Array) -> bool:
	var point := _printed_foot()
	return rider.is_on_floor() and point.x >= rail[0].x and point.x <= rail[-1].x \
			and absf(point.y - Book.Land.foot(rail, point.x).y) < 9.0


func _ride_print(area: String, room: Dictionary, steps: Array, speed: int) -> bool:
	var site: Dictionary = room.exposure
	if not await _camp(area, room, site.entry.x):
		return false
	var hp := GameManager.player_hp
	var guide := Guide.new()
	guide.attach(self, false)
	var floor_rail: PackedVector2Array = room.ground
	if rider.trail_speed() != speed or not _print_on(floor_rail):
		return _miss("not at the original valley entrance or wrong equipment")
	for step in steps:
		if step is String:
			var place: Vector2 = site[step]
			await guide.coast(place.x)
			await _frames(12)
			if guide.failed or not _print_on(floor_rail) or _printed_foot().distance_to(place) > 25 \
					or absf(rider.velocity.x) > 1 or GameManager.player_hp != hp:
				return _miss("unable to park at " + step)
			print("PRINT_STOP ", label, " ", step, " ", _printed_foot(), " target=", place)
			if not await _at_print(room, step):
				return false
			print_stops += 1
			continue
		var index: int = step[2]
		var rail: PackedVector2Array = site.banks[0] if index < 0 else site.runs[index]
		await guide.coast(step[0])
		if guide.failed or not _print_on(floor_rail):
			return _miss("left the starting tier before " + str(step))
		var from := _printed_foot()
		if step.size() > 3 and step[3]:
			if not await _over_lip(rail, step[1], 0, 0):
				return false
		elif not await _jump_onto(rail, step[1]):
			return false
		var landed_at := _printed_foot()
		_hold([KEY_S])
		await _frames(18)
		if not _print_on(rail) or rider._is_dead or GameManager.player_hp != hp \
				or GameManager.current_room_id != room.id:
			return _miss("unsafe landing on " + str(index))
		print("PRINT_CONTACT ", label, " ", index, " ", from, " -> ", landed_at)
		print_contacts += 1
		floor_rail = rail
	return _printed_foot().distance_to(site.seat) < 25 and GameManager.player_hp == hp


func _at_print(room: Dictionary, key: String) -> bool:
	if room.id == "moon_eye" and key == "anchor":
		# Turn back short of the drop and revisit the mirror on the same shelf.
		# A skier going straight to the fourth ledge never tests this return.
		var guide := Guide.new()
		guide.attach(self, false)
		var shelf: PackedVector2Array = room.exposure.runs[2]
		for x in [16288.0, room.exposure.anchor.x]:
			await guide.coast(x)
			if guide.failed or not _print_on(shelf):
				return _miss("fell through the mirror shelf before %.0f" % x)
	await _frames(1)
	return true


func _fast_board() -> void:
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	EquipmentManager.equip(EquipmentManager.Slot.SNOWBOARD, 1)
	SkillManager.unlock(SkillManager.Skill.CARVING)


# With the fast board, these starts put a runner on the shallow face
# immediately after a bend. Check the entire run, not just the far lip.
func _ride_joins() -> void:
	for leg in [
		["RimeWorks", "signal_hill", "parcel", 2, 1, 168.0],
		["WindAbbey", "fold_closet", "exposure", 2, -1, 67.7],
		["WindAbbey", "cloud_spokes", "parcel", 0, 1, 98.2],
		["MoonTraverse", "return_glow", "fold", 2, 1, 67.8],
		# Even a two-tick loss of contact can hide a prompt or drop
		# the brake before the skis have reached the edge.
		["ForestPost", "night_green", "fold", 1, -1, 67.7],
		["RimeWorks", "narrows", "fold", 1, 1, 98.3],
		["RimeWorks", "lamp_well", "exposure", 2, 1, 98.3],
		["ChimeFault", "hammer_crypt", "exposure", 2, 1, 98.3],
	]:
		var area: String = leg[0]
		var book: Book = load("res://scripts/patrol/%sBook.gd" % Journey.BOOKS[area]).new()
		var room: Dictionary = book.routes[leg[1]]
		var rail: PackedVector2Array = room[leg[2]].runs[leg[3]]
		var way: int = leg[4]
		var start: float = rail[0 if way > 0 else -1].x + leg[5] * way
		var finish := rail[-1 if way > 0 else 0].x - 38.0 * way
		label = room.id + "/join"
		_hold([KEY_S])
		if not await _camp(area, room, start, rail):
			continue
		await _frames(10)
		_expect(rider.trail_speed() == 850 and _print_on(rail), label + " geared start")
		var hp := GameManager.player_hp
		_hold([KEY_D if way > 0 else KEY_A])
		var across := false
		# Allow a second to start, then 200 px/s on the climb.
		var limit := ceili((1.0 + absf(finish - start) / 200.0) * Engine.physics_ticks_per_second)
		for tick in limit:
			await _frames(1)
			var foot := _printed_foot()
			if rider._is_dead or not rider.is_on_floor() or foot.y > Book.Land.foot(rail, foot.x).y + 8:
				break
			if (foot.x - finish) * way >= 0:
				across = true
				break
		_hold([KEY_S])
		_expect(across and GameManager.player_hp == hp, label + " lost the snow near " + str(_printed_foot()))
