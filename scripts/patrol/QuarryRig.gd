extends Node2D

const SHEET := preload("res://assets/generated/foregrounds/quarry_rig.webp")
const TIMBER := Rect2(8, 147, 1522, 121)
const WINCH := Rect2(1, 418, 456, 499)
const ROCK := Rect2(459, 580, 500, 330)
const PRINTS := Rect2(968, 770, 566, 133)
const FANS := [Vector2(2450, 188), Vector2(3060, 180)]
const BRIDGE_FLAG := "lee_quarry_jetty_lowered"
const Land := preload("res://scripts/patrol/Relief.gd")
const Knot := preload("res://scripts/patrol/FrozenFerryKnot.gd")
const Crossing := preload("res://scripts/systems/SnowCrossing.gd")

var knot: Knot
var lowered := false
var _title: String
var _edge := PackedVector2Array()
var _arms: Array[Node2D] = []
var _ropes: Array[PackedVector2Array] = []
var _cuts := 0


static func place(wing: Node2D) -> Node2D:
	var rig := new()
	rig.name = "QuarryRig"
	rig._title = wing.route.name
	rig.z_index = -4
	wing.add_child(rig)
	rig._hang(wing.ground, wing.rider)
	return rig


static func trail(parent: Node2D, bed: PackedVector2Array, x: float, face_left := false) -> void:
	var press := _piece(parent, PRINTS, Land.foot(bed, x), 26)
	press.flip_h = face_left
	press.position.y += 16
	press.rotation = (Land.foot(bed, x + 40) - Land.foot(bed, x - 40)).angle()
	press.z_index = -1
	press.self_modulate.a = 0.85
	if not "route" in parent or parent.route.id != "boot_point":
		return
	# Expose only a steep, solid facet behind the drift. The snow and
	# prints stay in front; the first rideable ice is still on the bridge.
	var ice := Sprite2D.new()
	ice.name = "WestBlueBank" if face_left else "EastBlueBank"
	ice.texture = preload("res://assets/generated/terrain/snow_banks.webp")
	ice.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ice.region_enabled = true
	ice.region_filter_clip_enabled = true
	ice.region_rect = Rect2(538, 592, 206, 127) if face_left else Rect2(1302, 576, 210, 144)
	ice.flip_h = not face_left
	ice.scale = Vector2(118, 114) / ice.region_rect.size
	ice.offset = Vector2.UP * ice.region_rect.size.y * 0.5
	ice.position = Land.foot(bed, x + (15 if face_left else -15)) + Vector2.DOWN * 31
	ice.rotation = press.rotation + (-0.46 if face_left else 0.46)
	ice.z_index = -4
	parent.add_child(ice)


static func _piece(parent: Node2D, crop: Rect2, at: Vector2, height: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = SHEET
	sprite.region_enabled = true
	sprite.region_filter_clip_enabled = true
	sprite.region_rect = crop
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.position = at
	sprite.offset = Vector2.UP * crop.size.y * 0.5
	sprite.scale = Vector2.ONE * height / crop.size.y
	parent.add_child(sprite)
	return sprite


func _hang(bed: PackedVector2Array, skier: CharacterBody2D) -> void:
	_edge = PackedVector2Array([Land.foot(bed, 1960), Land.foot(bed, 3760)])
	var beam := _edge[1] - _edge[0]
	var open := GameManager.has_story_flag(BRIDGE_FLAG)
	for index in 2:
		var way := 1 if index == 0 else -1
		var foot := Land.foot(bed, _edge[index].x - way * 116)
		var tower := _piece(self, WINCH, foot + Vector2.DOWN * 11, 208)
		tower.flip_h = way < 0
		tower.modulate = Color("#c9d5e3")
		var eye := foot + Vector2(way * 3, -158)
		var arm := Node2D.new()
		arm.position = _edge[index]
		arm.rotation = beam.angle() if open else beam.angle() - way * 0.41
		arm.scale.x = way
		add_child(arm)
		var board := _piece(arm, TIMBER, Vector2.ZERO, 54)
		board.scale.x = (beam.length() * 0.5 + 2) / (TIMBER.size.x - 66)
		board.offset = Vector2(TIMBER.size.x * 0.5 - 58, TIMBER.size.y * 0.5 - 21)
		_arms.append(arm)
		if open:
			continue
		var end := arm.transform * Vector2(beam.length() * 0.42, 18)
		_ropes.append(PackedVector2Array([end, eye]))
		if index == 0:
			knot = Knot.tie(self, skier, foot + Vector2(-14, -44))
			_ropes.append(PackedVector2Array([eye, knot.position]))
			knot.struck.connect(_strike)
			knot.severed.connect(_release)
	for fan in FANS:
		var stone := _piece(self, ROCK, Land.foot(bed, fan.x) + Vector2.DOWN * 14, 63)
		stone.flip_h = fan.x > 2800
		stone.modulate = Color("#c4cddc")
	if open:
		_seat()


func _strike(_force: int) -> void:
	_cuts += 1


func _release() -> void:
	# Persist the cut even if the skier leaves during the fall. A multi-hit
	# opening is just as permanent, but earns no single-stroke annotation.
	GameManager.set_story_flag(BRIDGE_FLAG)
	if _cuts == 1:
		StoryLogManager.record_terrain("scree", _title, "single_cut")
	SaveSystem.save()
	_ropes.clear()
	queue_redraw()
	var drop := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	for arm in _arms:
		drop.parallel().tween_property(arm, "rotation", (_edge[1] - _edge[0]).angle(), 0.26).set_trans(
				Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.chain().tween_callback(_seat)


func _seat() -> void:
	# Until both halves meet, neither is solid. The passable underside
	# leaves a skier already in the trough free to jump or continue on foot.
	var deck := StaticBody2D.new()
	deck.name = "QuarryDeck"
	add_child(deck)
	Crossing.install_deck(deck, _edge)
	lowered = true


func _draw() -> void:
	for rope in _ropes:
		draw_polyline(rope, Color("#372928"), 4.0, true)
		draw_polyline(rope, Color("#b49971"), 1.6, true)
