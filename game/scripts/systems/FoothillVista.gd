extends Node2D

const HOMES := preload("res://assets/generated/backgrounds/foothill_homes.webp")
const NIGHT := preload("res://assets/generated/backgrounds/foothill_reunion.webp")
const DRIFTS := preload("res://assets/generated/foregrounds/street_drifts.webp")
const BANK := Rect2(12, 119, 1512, 203)
const GRASS := Rect2(12, 510, 1512, 146)
const TRACKS := Rect2(12, 835, 1512, 90)
const FIRN := preload("res://scripts/systems/Firn.gd")
const STREET := 676.0
const DAY := Color("#e5e3ed")
const DUSK := Color("#b7c3e5")
const NIGHTFALL := Color("#849bd4")
var reunion := false
var homeward := false

func snow_color() -> Color:
	return NIGHTFALL if reunion else (DUSK if homeward else DAY)

static func aurora_visible() -> bool:
	return GameManager.has_story_flag("descent_homecoming_complete") and preload("res://scripts/systems/GlassPlate.gd").can_develop()

func _ready() -> void:
	# Keep lit snow in front of the footings. The distant houses do not
	# receive the local lights from the wire or the cabin.
	var street := Node2D.new()
	street.name = "SnowStreet"
	street.z_as_relative = false
	street.z_index = -2
	street.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	street.draw.connect(_draw_street.bind(street))
	add_child(street)

func _draw() -> void:
	var twilight := Color("#cbd3fa") if homeward and not reunion else Color.WHITE
	draw_texture_rect(NIGHT if reunion else HOMES, Rect2(-350, -22, 1980, 828), false, twilight)

func _draw_street(street: Node2D) -> void:
	# Let the swept road cover the bottoms of the drifts. Leave the door,
	# the two sets of steps and the bell wire clear.
	var snow := snow_color()
	street.draw_texture_rect_region(DRIFTS, Rect2(-271, STREET - 47, 386, 53), BANK, snow)
	street.draw_texture_rect_region(DRIFTS, Rect2(140, STREET - 24, 345, 30), GRASS, snow)
	street.draw_texture_rect_region(DRIFTS, Rect2(481, STREET - 16, 315, 22), GRASS, snow)
	street.draw_texture_rect_region(DRIFTS, Rect2(785, STREET - 38, 312, 43), BANK, snow)
	street.draw_texture_rect_region(DRIFTS, Rect2(1070, STREET - 20, 298, 25), GRASS, snow)
	var top := PackedVector2Array([Vector2(-350,STREET),Vector2(1340,STREET)])
	var rock := PackedVector2Array([top[0],top[1],Vector2(1340,928),Vector2(-350,928)])
	var face := Color("#64789f") if reunion else (Color("#8394b7") if homeward else Color("#aebdce"))
	street.draw_colored_polygon(rock, face,
		PackedVector2Array([Vector2(0,0.18),Vector2(1,0.18),Vector2(1,1),Vector2(0,1)]), FIRN.SECTION)
	FIRN.crest(street, top, 68, snow)
	var print_tint := Color(snow, 0.64)
	street.draw_texture_rect_region(DRIFTS, Rect2(36, STREET - 2, 435, 16), TRACKS, print_tint)
	if homeward:
		street.draw_texture_rect_region(DRIFTS, Rect2(534, STREET - 1, 642, 18), TRACKS, print_tint)
