extends RefCounted

# Both the postal towers and the foundry have stacked, one-way bridges.
# Remember the actual last footing, including the full boarding plank.
const Snow := preload("res://scripts/systems/UpperSnowfields.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Car := preload("res://scripts/systems/CableCar.gd")
const Lesson := preload("res://scripts/ui/SlopeLesson.gd")
const FREE := -1
var rails: Array[PackedVector2Array] = []
var cars: Array[Car] = []
var _shoe: float


func survey(hall: Node2D, decks: Array, lesson: Lesson) -> void:
	var sole: CollisionShape2D = hall.rider.get_node("CollisionShape2D")
	_shoe = sole.shape.get_rect().size.x * 0.5 + 1.0
	for deck: String in decks:
		rails.append(Snow.rail_edge(hall.get_node(deck)))
	for child in hall.get_children():
		if child is Car:
			child.wait_for_exit = true
			child.arrival_lesson = lesson
			cars.append(child)


# Avoid landing directly inside the boarding area of either stop.
# A lift can be coming back to a vacant berth while the skis are in the air.
func clear_landing(bank: int, inward: float, inset: float) -> Vector2:
	var rail := rails[bank]
	var edge := rail[0] if inward > 0 else rail[-1]
	var reach := minf(inset, (rail[-1].x - rail[0].x) * 0.5)
	var aim := Land.foot(rail, edge.x + inward * reach)
	for car in cars:
		var half: Vector2 = car.get_node("Col").shape.size * car.scale.abs() * 0.5
		for stop in _stops(car):
			var surface := stop - Vector2.DOWN * half.y
			if absf(aim.x - surface.x) > half.x + 46 or absf(aim.y - surface.y) > 44:
				continue
			var clear := surface.x + inward * (half.x + 72)
			var margin := minf(reach, 130)
			aim = Land.foot(rail, clampf(clear, rail[0].x + margin, rail[-1].x - margin))
	return aim


func _stops(car: Car) -> PackedVector2Array:
	return car.get_parent().global_transform.affine_inverse() * car.survey_track()


func at_foot(foot: Vector2, last := Vector2.INF) -> int:
	# The solver can report the last grounded step at the far end of
	# the motion. A fast board's centre can already be past the edge.
	var previous := last.x if last.is_finite() else foot.x
	var left := minf(foot.x, previous) - _shoe
	var right := maxf(foot.x, previous) + _shoe
	for i in rails.size():
		var rail := rails[i]
		if right >= rail[0].x and left <= rail[-1].x \
				and absf(foot.y - Land.foot(rail, foot.x).y) < 9:
			return i
	# A docked bucket is an extension of the bridge. The last grounded
	# step can be the far toe of its plank, well outside the stonework.
	for car in cars:
		var half: Vector2 = car.get_node("Col").shape.size * car.scale.abs() * 0.5
		var deck := car.position - Vector2.DOWN * half.y
		if right < deck.x - half.x or left > deck.x + half.x or absf(foot.y - deck.y) > 12:
			continue
		var bank := _berth(deck, half.x, foot)
		if bank != FREE or not car.is_active():
			return bank
		# Only a passenger already off the lower sill can catch the
		# line to the headframe. An idle car cannot lift the gate early.
		var ends := _stops(car)
		var high := ends[0] if ends[0].y < ends[1].y else ends[1]
		if deck.y + 32 < maxf(ends[0].y, ends[1].y) - half.y:
			return _berth(high - Vector2.DOWN * half.y, half.x, foot)
	return FREE


func _berth(deck: Vector2, width: float, foot: Vector2) -> int:
	var closest := INF
	var berth := FREE
	for i in rails.size():
		var rail := rails[i]
		var shore := Land.foot(rail, clampf(deck.x, rail[0].x, rail[-1].x))
		if absf(shore.y - deck.y) > 32 or absf(shore.x - deck.x) > width + 12:
			continue
		var reach := shore.distance_squared_to(foot)
		if reach < closest:
			berth = i
			closest = reach
	return berth
