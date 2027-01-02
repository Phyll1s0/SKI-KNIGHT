extends RefCounted

# A taut length is both a one-way floor and a stroke on the map. Store
# only the two measured ends and the flag that leaves it open on return.


# The streamers can be released out of order. The first reachable
# ledge always starts at the bottom, even when it came from the far bank.
static func taut(row: Dictionary) -> bool:
	if row.has("tie") and not preload("res://scripts/patrol/AfterlightArt.gd").complete(row.tie):
		return false
	if row.has("group"):
		var count := 0
		for tag in row.group:
			count += int(GameManager.has_story_flag(tag))
		return count >= row.required
	return row.key == "" or GameManager.has_story_flag(row.key)


static func mount(host: Node2D, rows: Array) -> Array[CollisionShape2D]:
	var tops: Array[CollisionShape2D] = []
	for row in rows:
		var span: Vector2 = row.surface[1] - row.surface[0]
		var sheet := StaticBody2D.new()
		sheet.position = row.surface[0]
		sheet.rotation = span.angle()
		var top := CollisionShape2D.new()
		var rail := RectangleShape2D.new()
		rail.size = Vector2(span.length(), 14)
		top.position = rail.size * 0.5
		top.shape = rail
		top.one_way_collision = true
		top.one_way_collision_margin = 5
		top.disabled = not taut(row)
		sheet.add_child(top)
		host.add_child(sheet)
		tops.append(top)
	support(host.get_parent(), tops)
	return tops


static func support(wing, tops: Array[CollisionShape2D]) -> void:
	var rails: Array[PackedVector2Array] = []
	for i in tops.size():
		if not tops[i].disabled:
			rails.append(wing.route.ribbons[i].surface)
	wing.rider.snow_contact.set_spans(rails, wing.global_transform)


static func which(tops: Array[CollisionShape2D], foot: Vector2) -> int:
	for i in tops.size():
		var top := tops[i]
		if top.disabled:
			continue
		var contact := top.to_local(foot)
		if absf(contact.x) < top.shape.size.x * 0.5 + 11 and absf(contact.y + 7) < 12:
			return i
	return -1
