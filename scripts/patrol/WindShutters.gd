extends RefCounted

# The two ropes belong to different storeys of the same shutter. Either
# may be released first. The return from the spindle blows the other way.
const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Wake := preload("res://scripts/patrol/TrailWake.gd")
const Knot := preload("res://scripts/patrol/FrozenFerryKnot.gd")
const LOWER := "shutter_under_arch"
const UPPER := "shutter_on_roof"
const PIVOT := "wind_pivot_free"
const PURSE := 12


static func lay(room: Dictionary) -> void:
	match room.id:
		"window_return":
			room.sections[0].tailwind = PIVOT
			# Ride the old arch west, turn east on the sill, then west across
			# the roof. Both eaves overhang real snow to catch a missed turn.
			_sill(room, [8610,790, 8880,767, 9180,689, 9490,639, 9770,615, 10110,610,
				10460,612, 10750,621, 11090,669, 11330,755, 11580,779])
			_sill(room, [9270,567, 9600,517, 9880,497, 10110,483, 10430,488, 10700,508, 10910,543])
		"sky_stair":
			# The pennant on the stair also feeds the two lips on the way to
			# the signal fire. The trough remains open even with the rope tied.
			room.sections[4].tailwind = "cut_frost"
			_sill(room, [13770,843, 14090,759, 14410,749, 14710,742])
			_sill(room, [15158,742, 15360,743, 15570,720, 15830,696, 16150,711])
			_sill(room, [14510,849, 14720,820, 14940,814, 15170,818, 15305,840])
		"lee_breach":
			room.sections[0].tailwind = "west_wheel"


static func _sill(room: Dictionary, coords: Array) -> void:
	if not room.has("vanes"):
		room.vanes = []
		room.vistas = room.get("vistas", PackedVector2Array())
	var rail := Land.shelf_at(room, Span.MASONRY, coords)
	room.vanes.append(rail)
	room.vistas.append(Land.foot(rail, (rail[0].x + rail[-1].x) * 0.5))


static func dress(wing) -> void:
	var room: Dictionary = wing.route
	match room.id:
		"window_return":
			# The bindings are fixed to the feet of the actual fans. A blade
			# swung on the arch between them cannot reach through either floor.
			var side := 1 if GameManager.has_story_flag(PIVOT) else -1
			_tie(wing, wing.ground, 10840, side, LOWER)
			_tie(wing, room.vanes[1], 9630, side, UPPER)
		"sky_stair":
			var lips: Array = room.vanes
			for i in 2:
				var side := 1 if i == 0 else -1
				var edge: Vector2 = lips[i][-1 if i == 0 else 0]
				wing._takeoff(lips[i], edge.x - side * 65.0, side)
			_drive(wing, lips[0], 14320, 1, "cut_frost")
		"lee_breach":
			_drive(wing, wing.ground, 2010, 1, "west_wheel")
			_drive(wing, wing.ground, 3300, 1, "west_wheel")


static func _drive(wing, bed: PackedVector2Array, x: float, side: int, key: String) -> Node2D:
	var wheel := Wake.fit(wing, wing.rider, bed, x, Wake.MILL, side)
	wheel.name = "Mill_" + key
	wheel.drive_from(key)
	return wheel


static func _tie(wing, bed: PackedVector2Array, x: float, side: int, key: String) -> void:
	var wheel := _drive(wing, bed, x, side, key)
	if not GameManager.has_story_flag(key):
		var cord := Knot.tie(wheel, wing.rider, Vector2(0, -31), Knot.LIGHT)
		cord.severed.connect(_free_sail.bind(key, wheel), CONNECT_ONE_SHOT)


static func _free_sail(key: String, wheel: Node2D) -> void:
	if GameManager.has_story_flag(key):
		return
	GameManager.set_story_flag(key)
	if GameManager.has_story_flag(LOWER) and GameManager.has_story_flag(UPPER):
		GameManager.award_keeper_gold(PURSE, wheel, wheel.global_position + Vector2.UP * 90)
		SoundManager.play_home_bell(true)
	else:
		SoundManager.play_pipe(2)
	SaveSystem.save()
