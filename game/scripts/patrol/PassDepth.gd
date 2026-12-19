extends Node2D

const SHEET := preload("res://assets/generated/foregrounds/pass_depth.webp")
const Land := preload("res://scripts/patrol/Relief.gd")
const Timber := preload("res://scripts/patrol/Timber.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Cable := preload("res://scripts/patrol/PostCable.gd")
# The pine canopy overhangs the next column of the atlas.
const EDGES := [
	[Vector2(3,0),Vector2(337,0),Vector2(337,413),Vector2(239,817),Vector2(239,1023),Vector2(3,1023)],
	[Vector2(239,817),Vector2(337,413),Vector2(365,0),Vector2(503,0),Vector2(503,1023),Vector2(239,1023)],
	[Vector2(514,0),Vector2(810,0),Vector2(810,836),Vector2(767,1023),Vector2(514,1023)],
	[Vector2(818,0),Vector2(1041,0),Vector2(1041,1023),Vector2(768,1023),Vector2(818,836)],
	[Vector2(1043,0),Vector2(1276,0),Vector2(1276,1023),Vector2(1043,1023)]
]
const ROOT := [102,364,638,885,1164]
const HEIGHT := [695,538,632,711,584]
var _skier: CharacterBody2D
var _camera: Camera2D
var _anchors := PackedVector2Array()
var _silhouettes: Array[Polygon2D] = []


static func along(host: Node2D, player: CharacterBody2D, region: int,
		bed: PackedVector2Array, start: float, end: float, seed_id: int) -> Node2D:
	var layer := new()
	layer.name = "NearPass"
	layer.z_index = 5
	layer._skier = player
	layer._camera = player.get_node("Camera2D")
	host.add_child(layer)
	var x := start + 565 + seed_id % 310
	var i := 0
	while x < end - 260:
		var roll := posmod(seed_id + i * 97, 251)
		layer._silhouette(region - 1, Land.foot(bed, x), roll)
		x += 960 + roll * 1.6
		i += 1
	return layer


static func dress(host: Node2D, player: CharacterBody2D, room: Dictionary, region: int,
		actions: Array, indoors: bool) -> void:
	var width: float = room.width
	var salt := String(room.id).hash()
	var bed: PackedVector2Array = room.ground
	if width > 3300:
		along(host, player, 4 if indoors else region, bed, 0.0, width, salt)
	if width < 7500:
		return
	# Rank open snow, including the dynamically placed encounters. Stay out
	# of portals and keep the crest of each playable crossing clean.
	var at := _clearing(room, actions)
	if width >= 20000:
		_tableau(host, region, at, bed, salt)
	if region != 4 and not indoors:
		var perch := at if width < 20000 else _clearing(room, actions, at.x)
		Cable.span(host, player, perch + Vector2.UP * 195, 1240.0, salt % 3 == 0, salt)


static func _clearing(room: Dictionary, actions: Array, occupied := -INF) -> Vector2:
	var best := -INF
	var where := Vector2.ZERO
	var locations := PackedFloat32Array()
	for item in room.ports + room.stops:
		locations.append(item.place.x)
	for action in actions:
		locations.append(action.pos.x)
	for section in room.sections:
		locations.append(section.start)
	for i in range(740, int(room.width) - 740, 297):
		if absf(i - occupied) < 2500:
			continue
		var free := 1850.0
		for x in locations:
			free = minf(free, absf(x - i))
		for deck in room.decks:
			if deck.surface[0].x < i + 185 and deck.surface[-1].x > i - 185:
				# A level patch beneath a bridge is a last resort, not a
				# clearing for a water gate, wind wheel or overhead cable.
				free -= room.width
				break
		var tilt := absf(Land.foot(room.ground, i + 92).y - Land.foot(room.ground, i - 92).y)
		free -= 10.0 * tilt
		if free > best:
			best = free
			where = Land.foot(room.ground, i)
	return where


static func _tableau(host: Node2D, region: int, at: Vector2, bed: PackedVector2Array, salt: int) -> void:
	var prop: Sprite2D
	at.y = maxf(at.y, maxf(Land.foot(bed, at.x - 79).y, Land.foot(bed, at.x + 79).y))
	if region == 1:
		prop = Timber.mail_sled(host, at + Vector2.DOWN * 26, true)
		prop.z_index = -6
	else:
		var kind: int = [0, 0, Goods.SLUICE, Goods.SAIL, Goods.CART, Goods.SCOPE][region]
		var tall: float = [0, 0, 149, 180, 103, 137][region]
		prop = Goods.at(host, kind, at + Vector2.DOWN * (Goods.bury(kind) + 7), tall, -6)
		if region == 3:
			Goods.turn(prop, salt % 2 == 0)
	prop.name = "RoadsideLife"
	prop.modulate = Color("#8da3bc")
	prop.flip_h = region != 3 and salt % 2 == 0


static func still(host: Node2D, kind: int, foot: Vector2, size: float, reverse := false) -> Polygon2D:
	var edge := Polygon2D.new()
	var cut := PackedVector2Array(EDGES[kind])
	edge.polygon = cut
	edge.uv = cut
	edge.offset = Vector2(-ROOT[kind], -1010)
	edge.texture = SHEET
	edge.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	edge.scale = Vector2(-size if reverse else size, size) / 1010.0
	edge.position = foot
	host.add_child(edge)
	return edge


func _silhouette(kind: int, foot: Vector2, roll: int) -> void:
	var height := float(HEIGHT[kind]) * (0.81 + roll / 630.0)
	var edge := still(self, kind, foot, height, roll % 2 == 1)
	edge.visible = false
	_anchors.append(foot + Vector2.DOWN * (218 + roll * 0.45))
	_silhouettes.append(edge)


func _process(_delta: float) -> void:
	if not is_instance_valid(_skier) or not is_instance_valid(_camera):
		return
	var focus := to_local(_skier.global_position)
	var center := to_local(_camera.get_screen_center_position())
	var half := get_viewport_rect().size * 0.5 / _camera.zoom
	for i in _anchors.size():
		var stem := _silhouettes[i]
		var point := _anchors[i]
		point.x += (point.x - center.x) * 0.15
		var dx := absf(point.x - focus.x)
		stem.visible = dx > 225 and absf(point.x - center.x) < half.x + 218
		if stem.visible:
			stem.position = Vector2(point.x, maxf(point.y, center.y + half.y + 32))
			stem.modulate = Color(0.15, 0.23, 0.34, 0.49 * smoothstep(225, 473, dx))
