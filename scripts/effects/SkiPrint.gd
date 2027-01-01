extends Node2D

# The peg is the origin. The ski tips and the ice in a print share the
# rider's boot datum, so the same cel works on a mast and on the line.
const SET := preload("res://assets/generated/foregrounds/field_camera.png")
const BOX := Rect2(84, 0, 469, 612)
const PAPER := Rect2(634, 69, 575, 454)
const INSET := Rect2(-106, 42, 212, 131)
const Blade := preload("res://scripts/player/RiderVfx.gd")
const Skis := preload("res://scripts/player/TwinSkis.gd")
const Rider := preload("res://scripts/player/RiderVisuals.gd")
const Prints := preload("res://scripts/patrol/SnowPrints.gd")
const Fox := preload("res://scripts/effects/RedFox.gd")
const Whale := preload("res://scripts/effects/StarWhale.gd")
const Dog := preload("res://scripts/effects/RescueDog.gd")

var _photo: Dictionary
var _place: String
var _mountain: Texture2D
var _rider: Texture2D
var _bearing: float
var _back := false


func develop(room: Dictionary, picture: Dictionary, x: float) -> void:
	_photo = picture
	_place = room.id
	_mountain = Prints.develop(room.print) if room.has("print") else Prints.panorama(room)
	_back = room.get("look_back", false) and not room.has("print")
	_bearing = clampf(x / room.width, 0.0, 1.0)
	_rider = null if picture.is_empty() else load(Rider.DAWN if picture.dawn else Rider.FROST)
	texture_filter = TEXTURE_FILTER_LINEAR
	queue_redraw()


func exposed() -> bool:
	return not _photo.is_empty()


func _draw() -> void:
	if not _mountain:
		return
	var proof := not exposed()
	var paper := Color("#86b2dd") if proof else Color.WHITE
	draw_texture_rect_region(SET, Rect2(-125, -4, 250, 197), PAPER, paper)
	var size := _mountain.get_size()
	var width := size.y * INSET.size.aspect()
	var start := maxf(0, size.x - width) * (1.0 - _bearing if _back else _bearing)
	var area := Rect2(start, 0, minf(width, size.x), size.y)
	var mirror := -1.0 if _back else 1.0
	draw_set_transform(Vector2.ZERO, 0, Vector2(mirror, 1))
	draw_texture_rect_region(_mountain, INSET, area, Color("#8dc9ff") if proof else Color("#ede6ce"))
	draw_set_transform(Vector2.ZERO)
	if proof:
		_proof()
		return
	var way := -1.0 if _photo.left else 1.0
	var ice := PackedVector2Array([Vector2(-106,155 + way * 5), Vector2(-35,151), Vector2(31,147),
			Vector2(106,149 - way * 4), Vector2(106,173), Vector2(-106,173)])
	draw_polygon(ice, PackedColorArray([Color("#fff2d8"),Color.WHITE,Color.WHITE,
			Color("#dbeafe"),Color("#7fabc9"),Color("#527499")]))
	if _photo.friend:
		_friend(way)
	# On a cut, let the companion run behind the skier, clear of the blade.
	var lead := 28.0 if _photo.cut else -26.0
	var boot := Vector2(way * lead if _photo.friend else 0.0, 129 if _photo.air else 151)
	var scale_factor := 0.43 if _photo.air and _photo.cut else 0.52
	var cell := _rider.get_size() / Vector2(12, 7)
	var id: int = _photo.frame
	var crop := Rect2(Vector2(id % 12, floori(id / 12.0)) * cell, cell)
	draw_set_transform(boot, -way * 0.08, Vector2(way, 1) * scale_factor)
	draw_texture_rect_region(_rider, Rect2(Vector2(-cell.x * 0.5, -Skis.CONTACT_ROW), cell), crop)
	Skis.paint_ski(self, Vector2.ZERO, true, 0, false)
	if _photo.cut:
		glint(self, id, 0.97)
	draw_set_transform(Vector2.ZERO)
	draw_rect(INSET, Color("#ffc98a", 0.10))
	draw_rect(INSET, Color("#795b3b", 0.78), false, 1.4, true)


# An unexposed plate carries the view through the local camera.
# Keep it smaller and cooler than a real picture. No invented rider.
func _proof() -> void:
	draw_rect(INSET, Color("#092142", 0.40))
	var plate := Rect2(-37, 61, 74, 97)
	draw_texture_rect_region(SET, plate, BOX, Color("#e8f6ff"))
	draw_rect(INSET, Color("#beeeff", 0.70), false, 2.2, true)


# In the same boot coordinates as the exposed sprite. Leave the arc
# attached to the real sword tip even when the skier is mirrored.
static func glint(canvas: Node2D, frame: int, light: float) -> void:
	var spoke := Blade.blade_tip(frame)
	if spoke == Vector2.ZERO:
		return
	var hilt := Vector2(0, Blade.HUB.y - Skis.CONTACT_ROW)
	var edge := PackedVector2Array()
	var colors := PackedColorArray()
	for j in 17:
		var t := j / 16.0
		edge.append(hilt + spoke.rotated((t - 1.0) * 1.13))
		colors.append(Color("#d8fcff", light * smoothstep(0, 0.90, t)))
	canvas.draw_polyline_colors(edge, colors, 6.0, true)
	canvas.draw_circle(edge[-1], 6.2, Color("#ffe5a2", light), true, -1, true)
	canvas.draw_circle(edge[-1], 3.5, Color(Color.WHITE, light), true, -1, true)


func _friend(way: float) -> void:
	var offset := -105.0 if _photo.cut else 0.0
	draw_set_transform(Vector2(way * offset, 0), 0, Vector2(way, 1))
	match _place:
		"dawn_scope":
			draw_texture_rect_region(Fox.COAT, Rect2(20, 108, 77, 45), Fox.FRAMES[0])
		"shadow_cup":
			draw_texture_rect_region(Whale.SHEET, Rect2(3, 53, 95, 58), Whale.POSES[Whale.BREACH])
		"brass_ridge":
			draw_texture_rect_region(Dog.SHEET, Rect2(18, 101, 77, 50), Dog.CUTS[3])
	draw_set_transform(Vector2.ZERO)
