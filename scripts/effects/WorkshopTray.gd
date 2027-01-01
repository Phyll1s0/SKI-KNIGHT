extends Node2D

# A loose part has a resting place. Its absence, including after reload,
# is visible even before the rider gets close enough to use the stop.
const Transfer := preload("res://scripts/effects/InHand.gd")
const Stock := preload("res://scripts/systems/WorkshopStock.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const SHEET := "res://assets/generated/foregrounds/workshop_parts.png"
const ANVIL := Rect2(59, 116, 395, 329)
const BASE := Rect2(521, 124, 484, 290)
const CREVICE := Rect2(1039, 181, 481, 236)
const PUNCH := Stock.PUNCH
const CAST := Stock.CAST
const EDELWEISS := Rect2(1062, 534, 417, 439)
# Holder, height of the holder, height of the loose item.
const PIECES := {
	"north_resin": [CREVICE, 37, 43],
	"heart_oil": [CREVICE, 35, 59],
	"sun_tree_tap": [CREVICE, 36, 44],
	"red_pigment": [CREVICE, 35, 46],
	"brass_joint": [ANVIL, 43, 50],
	"red_bobbin": [CREVICE, 33, 48],
	"ash_shuttle": [CREVICE, 31, 25],
	"cotton_reel": [CREVICE, 34, 49],
	"reed_stopper": [CREVICE, 38, 42],
	"foundry_stamp": [ANVIL, 45, 51],
	"sun_brace": [ANVIL, 42, 53],
	"sun_seed": [CREVICE, 41, 57],
	"gather_brass": [CREVICE, 37, 49],
	"night_lens": [BASE, 44, 53],
	"moon_dust": [BASE, 41, 48],
	"polar_film": [BASE, 45, 54],
	"petal": [CREVICE, 42, 59],
}

var _tag: String
var _rider: CharacterBody2D
var _piece: Sprite2D
var _rest: Sprite2D
var _shade: Color
var _clock := 0.0
var _carry: Transfer


static func sprite(host: Node2D, part: Rect2, height: float, at: Vector2, source: Texture2D = null) -> Sprite2D:
	var art := Sprite2D.new()
	art.texture = source if source else load(SHEET)
	art.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.region_enabled = true
	art.region_filter_clip_enabled = true
	art.region_rect = part
	art.scale = Vector2.ONE * height / part.size.y
	art.offset.y = -part.size.y * 0.5
	art.position = at
	host.add_child(art)
	return art


static func part(host: Node2D, id: String, height: float, at: Vector2) -> Sprite2D:
	var icon := Stock.icon(id)
	return sprite(host, icon.region, height, at, icon.atlas)


func mount(stop) -> Sprite2D:
	name = "WorkshopTray"
	_tag = stop.data.flag
	_rider = stop.rider
	stop.add_child(self)
	var row: Array = PIECES[_tag]
	var bed: Rect2 = row[0]
	var height: float = row[1]
	var rail: PackedVector2Array = stop.get_parent()._support(stop.position)
	var x: float = stop.position.x
	var half := height * bed.size.x / bed.size.y * 0.41
	var left := Land.foot(rail, x - half)
	var right := Land.foot(rail, x + half)
	rotation = (right - left).angle() - stop.rotation
	position = stop.to_local(stop.get_parent().to_global(Vector2(x, (right.y + left.y) * 0.5 + 4)))
	_rest = sprite(self, bed, height, Vector2.ZERO)
	_rest.name = "Holder"
	var depth := 0.19 if bed == CREVICE else 0.10
	var at := Vector2(-3 if bed == ANVIL else 0, -height * (1.0 - depth))
	if _tag == "petal":
		_piece = sprite(self, EDELWEISS, row[2], at)
	else:
		_piece = part(self, _tag, row[2], at)
	_piece.name = "LoosePart"
	_shade = Color("#ffd796")
	match _tag:
		"night_lens", "heart_oil":
			_shade = Color("#94d5ff")
		"polar_film", "moon_dust":
			_shade = Color("#cbaeec")
		"petal", "sun_tree_tap":
			_shade = Color("#fff4bc")
	return _piece


func refresh(taken: bool) -> void:
	_piece.visible = not taken
	_rest.self_modulate = Color("#9badbf") if taken else Color.WHITE
	set_physics_process(not taken)
	queue_redraw()


func lift() -> void:
	if not _piece.visible or is_instance_valid(_carry):
		return
	_carry = Transfer.new()
	add_child(_carry)
	_carry.collect(_rider, _piece, _shade)


func _physics_process(dt: float) -> void:
	if is_instance_valid(_rider) and global_position.distance_squared_to(_rider.global_position) < 650.0 * 650.0:
		_clock += dt
		queue_redraw()


func _draw() -> void:
	if not _piece or not is_instance_valid(_rider):
		return
	var light := _piece.position + _piece.offset * _piece.scale
	if _piece.visible:
		var near := 1.0 - smoothstep(76, 412, global_position.distance_to(_rider.global_position))
		var pulse := 0.16 + 0.05 * sin(_clock * 3.2)
		Glow.glow(self, light, Vector2(67, 62), Color(_shade, pulse + 0.34 * near))
