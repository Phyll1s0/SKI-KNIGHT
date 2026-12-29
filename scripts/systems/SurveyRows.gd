extends RefCounted


# In each signed y row, store disjoint inclusive pairs [x0, x1, x2, x3...].
# A missing column remains a real gap (a jump, flight, or the other end of
# a tunnel); it is never inferred from the room's bounding rectangle.
static func add(cells: Dictionary, row: int, low: int, high: int) -> void:
	var key := str(row)
	var runs: Array = cells.get(key, [])
	var i := 0
	while i < runs.size() and runs[i + 1] < low - 1:
		i += 2
	if i == runs.size():
		runs.append(low)
		runs.append(high)
		cells[key] = runs
	elif high < runs[i] - 1:
		runs.insert(i, high)
		runs.insert(i, low)
	else:
		runs[i] = mini(runs[i], low)
		runs[i + 1] = maxi(runs[i + 1], high)
		while i + 2 < runs.size() and runs[i + 2] <= runs[i + 1] + 1:
			runs[i + 1] = maxi(runs[i + 1], runs[i + 3])
			runs.remove_at(i + 3)
			runs.remove_at(i + 2)


static func has(cells: Dictionary, cell: Vector2i) -> bool:
	if cells.has("*"):
		return true
	var runs: Array = cells.get(str(cell.y), [])
	for i in range(0, runs.size(), 2):
		if cell.x < runs[i]:
			return false
		if cell.x <= runs[i + 1]:
			return true
	return false


# Each end of a run must be a Vector2i cell. JSON represents even whole
# coordinates as floats, but rounding a fractional end would add snow.
static func _coordinate(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and value >= -2147483648 and value <= 2147483647 \
			and value == int(value)


static func _cell_key(value: String) -> bool:
	# is_valid_int checks syntax only. Reject excess digits before int()
	# can overflow, while accepting signed or zero-padded legacy cells.
	return value.is_valid_int() and value.lstrip("+-0").length() <= 10 and _coordinate(int(value))


static func from_save(cells: Dictionary) -> Dictionary:
	if cells.get("*") is bool and cells["*"]:
		return {"*": true}
	var rows := {}
	for key in cells:
		if not key is String:
			continue
		if _cell_key(key):
			var spans: Variant = cells[key]
			if not spans is Array or spans.size() % 2 != 0:
				continue
			for i in range(0, spans.size(), 2):
				var left: Variant = spans[i]
				var right: Variant = spans[i + 1]
				if _coordinate(left) and _coordinate(right) and left <= right:
					add(rows, int(key), int(left), int(right))
		elif key.contains(":") and cells[key] is bool and cells[key]:
			# Migrate old "x:y":true saves; ignore retired jump guides.
			var parts: PackedStringArray = key.split(":", true, 1)
			if _cell_key(parts[0]) and _cell_key(parts[1]):
				add(rows, int(parts[1]), int(parts[0]), int(parts[0]))
	return rows
