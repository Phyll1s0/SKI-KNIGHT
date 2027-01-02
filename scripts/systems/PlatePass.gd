extends Node2D

# The same profile supplies the skis, snow mesh, supports and survey map.
const ORIGIN := Vector2(48,-17800)
const Snow := preload("res://scripts/systems/AlpineExposure.gd")
const Contour := preload("res://scripts/systems/RidgeContour.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Plate := preload("res://scripts/systems/GlassPlate.gd")
const Door := preload("res://scenes/systems/RescueDoor.tscn")
const Draft := preload("res://scenes/systems/WindColumn.tscn")
const Flag := preload("res://scripts/systems/CoursePennant.gd")
const Hardware := preload("res://scripts/systems/TrailHardware.gd")

var world: Node2D
# Geometry may be ready before a skier joins the mountain. Keep the
# original top edges, not the expanded outlines used to draw the snow.
var _unclaimed: Array[PackedVector2Array] = []
var rider: CharacterBody2D:
	set(value):
		rider = value
		if rider and not _unclaimed.is_empty():
			for edge in _unclaimed:
				rider.snow_contact.add_shelf(edge, global_transform)
			_unclaimed.clear()
var rooms: Array[Dictionary]
var view: Rect2
var camera_zoom := 0.0
var ground: PackedVector2Array
var shelves: Array[PackedVector2Array] = []
var _rock: PackedVector2Array
var _gated: Dictionary = {}

func _open(map: Node2D, definitions: Array[Dictionary], entry: String, bed: Array, height: int, origin := ORIGIN) -> void:
	world = map
	rider = map.get_node("Player")
	rooms = definitions
	ground = PackedVector2Array(bed)
	var width := ground[-1].x
	position = origin
	view = Rect2(position,Vector2(width,height))
	map.add_child(self)
	var field := Sprite2D.new()
	field.name = "Panorama"
	field.texture = Plate.view_for(entry)
	field.z_index = -10
	field.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	field.position = view.size * 0.5
	var scale_factor := (view.size + Vector2(8,8)) / field.texture.get_size()
	field.scale = Vector2.ONE * maxf(scale_factor.x,scale_factor.y)
	add_child(field)
	_rock = ground.duplicate()
	_rock.append_array(PackedVector2Array([Vector2(width,height+96),Vector2(0,height+96)]))
	var bedrock := StaticBody2D.new()
	bedrock.name = "Bedrock"
	var face := CollisionPolygon2D.new()
	face.polygon = _rock
	bedrock.add_child(face)
	for x in [0.0,width]:
		var edge := CollisionShape2D.new()
		var wall := RectangleShape2D.new()
		wall.size = Vector2(28,height+640)
		edge.position = Vector2(x,height/2.0)
		edge.shape = wall
		bedrock.add_child(edge)
	add_child(bedrock)
	GameManager.story_flag_changed.connect(_release)

func _shelf(id: String, points: Array, min_margin := 1.0) -> PackedVector2Array:
	var profile := PackedVector2Array(points)
	var ledge := StaticBody2D.new()
	ledge.name = id
	Contour.install_deck(ledge, profile, 14.0, min_margin)
	add_child(ledge)
	if is_instance_valid(rider):
		rider.snow_contact.add_shelf(profile, ledge.global_transform)
	else:
		_unclaimed.append(profile)
	shelves.append(Snow.cornice(profile))
	return profile

func _paint(kind := -1) -> void:
	var region := world.scene_file_path.get_file().get_basename()
	var face := Snow.side_route(region, _rock, shelves, -3)
	if kind >= 0:
		preload("res://scripts/systems/SnowStrata.gd").district(face.material, kind)
	add_child(face)

func _foot(edge: PackedVector2Array, x: float) -> Vector2:
	return Vector2(x,Contour.height_at(edge,x))

func _register(id: String, title: String, local: Rect2, landmark: String, goal: String) -> void:
	rooms.append({"id":id,"name":title,"rect":Rect2(position+local.position,local.size),
		"side_trail":true,
		"camera":view,"zoom":camera_zoom,"show_title":false,"landmark":landmark,"challenge_flag":goal,"exits":[]})

func _link(id: String, here: Vector2, there: Vector2, a: String, b: String, direction: String,
		gate := "", paired := false) -> void:
	var back: String = {"up":"down","down":"up","left":"right","right":"left"}[direction]
	var kind := "shortcut" if not gate.is_empty() else "branch"
	for room in rooms:
		if room.id != a and room.id != b: continue
		var outward: bool = room.id == a
		var link: Dictionary = world.make_room_exit(id+("_out" if outward else "_in"),
			here if outward else there,direction if outward else back,b if outward else a,kind,"",gate)
		if paired: link.passage_peer = there if outward else here
		room.exits.append(link)

func _door(parent: Node2D, id: String, at: Vector2, returning: bool, timber := true) -> Area2D:
	var door := Door.instantiate()
	door.name = id
	door.position = at
	door.rider = rider
	door.into_wall = true
	door.timber_hatch = timber
	door.return_mark = returning
	door.passage_verb = "穿过"
	parent.add_child(door)
	return door

func _passage(id: String, outside: Vector2, inside: Vector2, host: String, inner: String,
		direction: String, gate := "", stone := false) -> void:
	var mouth := _door(world,id,outside,false,not stone)
	var exit := _door(self,id+"Return",inside,true)
	mouth.other = exit
	exit.other = mouth
	if gate:
		if not _gated.has(gate): _gated[gate] = []
		_gated[gate].append_array([mouth,exit])
		_release(gate,GameManager.has_story_flag(gate))
	_link(id,outside,to_global(inside),host,inner,direction,gate,true)

func _release(key: String, active: bool) -> void:
	if not _gated.has(key): return
	for door in _gated[key]:
		door.visible = active
		door.rider = rider if active else null

func _negative(id: String, at: Vector2, title: String, caption: String, place: String) -> Plate:
	var negative := Plate.new()
	negative.name = "Camera"
	negative.rider = rider
	negative.position = at
	negative.entry = id
	negative.title = title
	negative.caption = caption
	negative.place = place
	add_child(negative)
	return negative

func _draft(id: String, foot: Vector2, rise: float, speed: float, width := 156.0) -> Area2D:
	var gust := Draft.instantiate()
	gust.name = id
	gust.column_size = Vector2(width, rise)
	gust.position = foot + Vector2.UP * rise * 0.5
	gust.lift_speed = -speed
	gust.jump_entry = true
	add_child(gust)
	gust.mark_launch(to_global(foot))
	return gust
