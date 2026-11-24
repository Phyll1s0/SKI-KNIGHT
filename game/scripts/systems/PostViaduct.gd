extends Node2D

# Decks are drawn and collided from the same survey, local to the west abutment.
const DECKS := [
	Rect2(478, 336, 706, 18), Rect2(1228, 336, 440, 18),
]
const STEEL := Color("#526979")
const IRON := Color("#304657")
const RUST := Color("#ac6249")
const FROST := Color("#f2f9fd")
const LIGHT := Color("#ffd48b")

func _ready() -> void:
	for deck: Rect2 in DECKS:
		var body := StaticBody2D.new()
		var col := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = deck.size
		col.shape = box
		col.one_way_collision = true
		col.position = deck.get_center()
		body.add_child(col)
		add_child(body)

func _draw() -> void:
	# Rust is reserved for the high mail line; the low road follows warm windows.
	var approach := $EastApproach
	for x in [520, 832, 1134, 1282, 1622, 1770, 1950, 2120, 2300]:
		var top := 354.0
		if x >= approach.position.x:
			top = approach.position.y + approach.surface_y(x - approach.position.x) + 12.0
		var foot := 930.0
		for sign_x in [-1, 1]:
			draw_line(Vector2(x + sign_x * 13, top), Vector2(x + sign_x * 30, foot), STEEL, 9, true)
		for i in range(int((foot - top - 28.0) / 100.0)):
			var y := top + 28 + i * 100
			draw_line(Vector2(x - 17 - i * 3, y), Vector2(x + 20 + i * 3, y + 86), STEEL, 4, true)
		draw_rect(Rect2(x - 24, top, 48, 11), RUST)
	for deck: Rect2 in DECKS:
		if deck.size.x > 300:
			var rail_y := deck.end.y + 28
			draw_line(Vector2(deck.position.x, rail_y), Vector2(deck.end.x, rail_y), STEEL, 5)
			for x in range(int(deck.position.x), int(deck.end.x - 52), 52):
				draw_polyline(PackedVector2Array([Vector2(x, deck.end.y), Vector2(x + 26, rail_y), Vector2(x + 52, deck.end.y)]), STEEL, 4, true)
		draw_rect(deck, IRON)
		draw_rect(Rect2(deck.position + Vector2(0, 9), Vector2(deck.size.x, 5)), RUST)
		draw_line(deck.position, Vector2(deck.end.x, deck.position.y), FROST, 6, true)
		for x in range(int(deck.position.x + 8), int(deck.end.x - 10), 34):
			draw_circle(Vector2(x, deck.position.y + 11), 2, LIGHT)
	# Fixed hoist, snow hood, spoked winding drum and the two guide ropes.
	for x in [334, 424]:
		draw_line(Vector2(x, 290), Vector2(x, 816), STEEL, 7, true)
		draw_line(Vector2(x + 8, 310), Vector2(x + 8, 774), IRON, 2, true)
	draw_rect(Rect2(309, 287, 144, 15), RUST)
	draw_line(Vector2(304, 284), Vector2(455, 284), FROST, 8, true)
	draw_circle(Vector2(380, 283), 39, IRON)
	draw_arc(Vector2(380, 283), 35, 0, TAU, 48, RUST, 5, true)
	for i in range(8):
		draw_line(Vector2(380, 283), Vector2(380, 283) + Vector2.RIGHT.rotated(i * TAU / 8.0) * 32, STEEL, 3, true)
	# Express-mail semaphore against the skyline.
	draw_line(Vector2(1412, 336), Vector2(1412, 228), IRON, 8)
	draw_line(Vector2(1412, 241), Vector2(1460, 217), RUST, 13, true)
	draw_line(Vector2(1443, 225), Vector2(1452, 221), FROST, 13, true)
	draw_circle(Vector2(1412, 241), 9, IRON)
	draw_circle(Vector2(1412, 241), 5, LIGHT)
