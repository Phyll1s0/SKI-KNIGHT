extends Node

const Journey := preload("res://scripts/systems/MountainJourney.gd")
const Book := preload("res://scripts/patrol/PassBook.gd")

var failures: Array[String] = []
var arms := 0
var spurs := 0
var returns := [0, 0, 0, 0]


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	for area in Journey.BOOKS:
		var book: Book = load("res://scripts/patrol/%sBook.gd" % Journey.BOOKS[area]).new()
		_check(book)
	_expect(arms >= 15 and spurs >= 32, "missing valley mouths")
	_expect(returns[0] >= 56 and returns[1] + returns[2] >= 145 and returns[3] <= 14, "too many long exits")
	print("SPINE_ACCESS assignments=", arms, " turnouts=", spurs, " free_returns=", returns)
	for problem in failures:
		push_error(problem)
	if failures.is_empty():
		print("SPINE_ACCESS_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)


func _check(book: Book) -> void:
	var hinges := {}
	var original := _requirements(book, false)
	var woven := _requirements(book, true)
	for room: Dictionary in book.routes.values():
		_follow_silk(book, room)
		_expect(woven.has(room.id), "missing trail: " + room.id)
		for route: Array in woven.get(room.id, []):
			_expect(_permitted(original.get(room.id, []), route),
					"%s bypasses a lock with %s" % [room.id, route])
		for port: Dictionary in room.ports:
			if room.category != Book.MAIN:
				continue
			var valley: Dictionary = book.routes[port.target]
			if valley.has("assignment") and not port.deep:
				if not hinges.has(valley.assignment):
					hinges[valley.assignment] = []
				hinges[valley.assignment].append(room.id)
			if port.has("spur"):
				spurs += 1
				_expect(not port.get("spine", false) and not port.returning, "misleading spur at " + room.id)
				_expect(port.lock.is_empty() or not port.get("hint", "").is_empty(), "silent catch at " + room.id)
	_expect(hinges.size() >= 3, "too few assignments: " + book.title)
	for name in hinges:
		var anchors: Array = hinges[name]
		_expect(anchors.size() >= 3 and anchors.any(func(id): return id != anchors[0]),
				"single stem: %s %s" % [name, anchors])
		arms += 1


func _follow_silk(book: Book, start: Dictionary) -> void:
	var here := start
	for distance in 4:
		var signs: Array = here.ports.filter(func(gate): return gate.get("homeward", false))
		if here.category == Book.MAIN:
			_expect(signs.is_empty(), "homeward marker on ridge at " + here.id)
			returns[distance] += 1
			return
		if signs.size() != 1:
			failures.append("missing or ambiguous return at " + here.id)
			return
		var gate: Dictionary = signs.front()
		var peer: Dictionary = book.routes[gate.target]
		_expect(gate.lock.is_empty() and (here.hidden or not peer.hidden), "non-public path from " + here.id)
		_expect(here.exits.any(func(e): return (e.target_room == peer.id and e.unlock_flag.is_empty()
				and e.position.is_equal_approx(here.origin + gate.place) and e.passage_peer.is_equal_approx(gate.peer))),
				"survey does not match return from " + here.id)
		here = peer
	failures.append("over three transitions from " + start.id)


# Keep just the minimal sets of flags needed to reach each room. Comparing
# with the old network catches detours that skip a gate several rooms away.
func _requirements(book: Book, with_spurs: bool) -> Dictionary:
	var known := {}
	var todo := [[book.first, []]]
	var next := 0
	while next < todo.size():
		var id: String = todo[next][0]
		var flags: Array = todo[next][1]
		next += 1
		var routes: Array = known.get(id, [])
		if _permitted(routes, flags):
			continue
		routes = routes.filter(func(previous): return not _includes(previous, flags))
		routes.append(flags)
		known[id] = routes
		for port in book.routes[id].ports:
			if not with_spurs and port.has("spur"):
				continue
			var required := flags.duplicate()
			if not port.lock.is_empty() and not required.has(port.lock):
				required.append(port.lock)
				if port.lock == "cancelled_mail":
					# The stamp sits behind the lit stove and consumes the bag check.
					for prerequisite in ["take_canvas", "lamp_fed"]:
						if not required.has(prerequisite):
							required.append(prerequisite)
			todo.append([port.target, required])
	return known


func _permitted(routes: Array, flags: Array) -> bool:
	return routes.any(func(previous): return _includes(flags, previous))


func _includes(flags: Array, needed: Array) -> bool:
	return needed.all(func(flag): return flags.has(flag))
