extends Node2D

# Each length of the summit flag ends in a lantern. The last enamel
# number is the same one hanging over the cabin at the foot of the hill.
const SHEET := preload("res://assets/generated/foregrounds/ridge_pennants.png")
const FACE := preload("res://assets/fonts/SkiKnight-Menu.otf")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const NUMBERS := ["07", "14", "21"]
const JOBS := ["rise_one", "rise_two", "rise_three"]
enum { MAST, HOUSE, RED, BLUE, PLATE, SPOOL }
const CUTS := [Rect2(188, 5, 258, 769), Rect2(649, 12, 528, 766),
		Rect2(27, 781, 310, 428), Rect2(337, 781, 312, 428),
		Rect2(690, 813, 532, 204), Rect2(659, 1051, 573, 158)]
const SEATS := [Vector2(316, 751), Vector2(915, 68), Vector2(95, 1196),
		Vector2(398, 1196), Vector2(957, 917), Vector2(945, 1130)]
const FIRE := Color("#ffb93f")
const INK := Color("#251a27")
const GILT := Color("#ffe2a3")

var _lettering := ""
var _hut: Sprite2D
var _height := 0.0
var _warm := 0.0
var _number: Vector2


static func piece(on: Node2D, id: int, foot: Vector2, height: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = SHEET
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.region_enabled = true
	sprite.region_rect = CUTS[id]
	sprite.region_filter_clip_enabled = true
	sprite.centered = false
	sprite.offset = sprite.region_rect.position - SEATS[id]
	sprite.position = foot
	sprite.scale = Vector2.ONE * height / sprite.region_rect.size.y
	on.add_child(sprite)
	return sprite


static func signboard(on: Node2D, at: Vector2, index: int, height := 27.0) -> Node2D:
	var board := new()
	board.position = at
	board._lettering = NUMBERS[index]
	board.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	board._height = height
	on.add_child(board)
	return board


func hang(on: Node2D, index: int, height: float) -> void:
	on.add_child(self)
	_height = height
	_hut = piece(self, HOUSE, Vector2.ZERO, height)
	_number = Vector2(0, height * 0.699)
	if index >= 0:
		var board := signboard(self, _number, index, height * 0.294)
		board.z_index = 1
	light(0.0)


func light(amount: float) -> void:
	_warm = amount
	_hut.self_modulate = Color("#566382").lerp(Color.WHITE, minf(amount, 1.0))
	queue_redraw()


func _draw() -> void:
	if not _lettering.is_empty():
		var box := Vector2(_height * CUTS[PLATE].size.aspect(), _height)
		draw_texture_rect_region(SHEET, Rect2(-box * 0.5, box), CUTS[PLATE])
		var font_size := roundi(_height * 0.65)
		var base := Vector2(-box.x * 0.5, _height * 0.23)
		draw_string(FACE, base, _lettering, HORIZONTAL_ALIGNMENT_CENTER, box.x, font_size, GILT)
	elif _warm > 0.0:
		var window := Vector2(-0.03, 0.45) * _height
		Glow.glow(self, window, Vector2(1.1, 0.95) * _height, Color(FIRE, _warm * 0.48))
