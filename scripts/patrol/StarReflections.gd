extends Node2D

const Dial := preload("res://scripts/patrol/IceDial.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Spans := preload("res://scripts/systems/TrailUnderpass.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Lamp := preload("res://scripts/systems/PassLantern.gd")
const Art := preload("res://scripts/patrol/SpurLandmark.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const MOTES := preload("res://assets/generated/effects/story_chime_motes_effect.png")

var rider: CharacterBody2D
var bed: PackedVector2Array
var glass: Polygon2D
var lens: Vector2
var faces := {}
var crossing := false
var partner: Node
var shining := false


static func lay(room: Dictionary) -> void:
	if room.chapter != 5:
		return
	match room.id:
		"sidereal_stair":
			# East to west on the first reflection, then back towards morning.
			_shelf(room, Spans.COMPASS, [17255,595, 17430,576, 17640,576, 17860,583,
					17965,581, 18100,614, 18175,631])
			_shelf(room, Spans.MOON, [17600,468, 17685,450, 17850,437, 18045,413,
					18190,461, 18375,557, 18530,625])
		"two_meridians":
			# The old arch runs straight through the open centre of the dial.
			_shelf(room, Spans.PRISM, [8110,662, 8360,578, 8480,557, 8600,596, 8710,614, 8780,627])
			_shelf(room, Spans.COMPASS, [8970,627, 9040,614, 9150,596, 9270,557, 9390,578, 9640,662])


static func _shelf(room: Dictionary, tile: int, coords: Array) -> void:
	var rail := Land.shelf_at(room, tile, coords)
	if not room.has("stars"):
		room.stars = []
	room.stars.append(rail)
	if not room.has("vistas"):
		room.vistas = PackedVector2Array()
	var summit := rail[0]
	for point in rail:
		if point.y < summit.y:
			summit = point
	room.vistas.append(summit)


static func weave(book) -> void:
	var bowl: Dictionary = book.routes.mercury_bowl
	var dawn: Dictionary = book.routes.morning_glass
	# Leave a dry approach between the second lens and the next ice strip.
	book.instrument_pass(bowl, Land.foot(bowl.ground, 10240),
			dawn, Land.foot(dawn.sections[1].bridge, 6020), Dial.OPEN, Art.MIRROR)
	var stair: Dictionary = book.routes.sidereal_stair
	var dial: Dictionary = book.routes.two_meridians
	book.instrument_pass(stair, Land.foot(stair.stars[1], 18045),
			dial, Land.foot(dial.stars[0], 8420), "reflected_starlight", Art.VOTIVE)


static func dress(wing) -> void:
	var room: Dictionary = wing.route
	if room.id == "mercury_bowl":
		Dial.mount(wing, 8280, true)
		Dial.mount(wing, 9620, false)
		return
	if room.chapter != 5 or room.id not in ["sidereal_stair", "two_meridians"]:
		return
	var runs: Array = room.stars
	if room.id == "sidereal_stair":
		var lower = _mirror(wing, room.sections[4].bridge, 18275)
		# Leave 230 px of dry snow to brake before the second mirror.
		lower._receive(runs[0], -1, 405, "night_lens", Lamp.BLUE)
		var upper = _mirror(wing, runs[0], 17500)
		upper.partner = lower
		lower.partner = upper
		upper._receive(runs[1], 1, 700, "night_lens", Lamp.BLUE)
	else:
		var dial = _mirror(wing, room.sections[2].bridge, 8875)
		dial._receive(runs[0], -1, 510, "dusk_light", Color("#ff9eab"))
		dial._receive(runs[1], 1, 510, "dawn_light", Lamp.AMBER)


static func _mirror(wing, path: PackedVector2Array, x: float):
	var mirror := new()
	mirror.rider = wing.rider
	mirror.bed = path
	wing.add_child(mirror)
	mirror.glass = Art.plant(mirror, path, x, Art.MIRROR)
	mirror.glass.modulate = Color.WHITE
	mirror.lens = mirror.glass.position + Vector2.UP * 74
	return mirror


func _receive(rail: PackedVector2Array, side: int, reach: float, key: String, tint: Color) -> void:
	var lip := rail[0 if side > 0 else -1]
	var at := Land.foot(rail, lip.x + side * 40)
	var prism := Goods.at(self, Goods.PRISM, at + Vector2.DOWN * 6, 47, -2)
	prism.modulate = Color("#8997b3")
	# An earlier sighting extends the glaze. Bare snow is always skiable.
	var width := reach if GameManager.has_story_flag(key) else reach * 0.62
	var ice := Patch.place(self, rider, rail, at.x + side * width * 0.5, width, Patch.ICE, true) as Patch
	ice.engaged = false
	ice.hide()
	faces[side] = {"ice": ice, "prism": prism, "tint": tint}


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(rider) or rider._is_dead or rider.is_traversing_depth():
		return
	var foot := to_local(rider.global_position) + Vector2.DOWN * 24
	if absf(foot.x - lens.x) > 60:
		crossing = false
		return
	if crossing or not rider.is_on_floor() or absf(foot.y - Land.foot(bed, foot.x).y) > 12:
		return
	# At the twin dial the light goes back over the shoulder we came from.
	var side: int = faces.keys()[0] if faces.size() == 1 else -int(signf(rider.velocity.x))
	if side == 0:
		return
	crossing = true
	if faces[side]:
		_reflect(side, faces[side])
		faces[side] = null
		if not faces.get(-side):
			set_physics_process(false)


func _reflect(side: int, face: Dictionary) -> void:
	var prism: Sprite2D = face.prism
	var ice: Patch = face.ice
	var star := Sprite2D.new()
	star.texture = MOTES
	star.region_enabled = true
	star.region_rect = Rect2(102, 78, 58, 58)
	star.position = lens + Vector2(-side * 62, -49)
	star.z_index = -1
	add_child(star)
	Lamp.spill(star, Vector2.ZERO, Vector2(178, 123), face.tint, 1.15, -5, -1)
	var beam := create_tween()
	beam.tween_property(star, "position", lens, 0.14)
	beam.parallel().tween_method(_set_light, 0.0, 1.0, 0.14)
	beam.tween_property(star, "position", prism.position + Vector2.UP * 24, 0.19)
	beam.parallel().tween_method(_set_light, 1.0, 0.0, 0.19)
	beam.tween_callback(func():
		prism.modulate = Color.WHITE
		ice.engaged = true
		ice.show()
		shining = true
		if partner and partner.shining and GameManager.has_story_flag("night_lens") \
				and not GameManager.has_story_flag("reflected_starlight"):
			GameManager.set_story_flag("reflected_starlight")
			SaveSystem.save()
		SoundManager.play_pipe(3 if side < 0 else 4))
	beam.tween_method(func(x: float): star.position = Land.foot(ice.bed, x) + Vector2.UP * 10,
			prism.position.x, ice.position.x + side * ice.half_width, 0.58)
	beam.parallel().tween_property(star, "modulate:a", 0.0, 0.24).set_delay(0.34)
	beam.tween_callback(star.queue_free)


func _set_light(value: float) -> void:
	glass.material.set_shader_parameter("charge", value)
