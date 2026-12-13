extends RefCounted

const PROFILE := preload("res://scripts/ui/ProfileInk.gd")
const SYMBOLS := preload("res://assets/sprites/ui/trail_chart_symbols.svg")
const CELLS := {"savepoint":0,"portal":1,"supply":2,"shop":3,"repair":4,"cache":5,"shortcut":6,"equipment":7,"skill":8,"story":9,"lock":10}
const INK := Color("#b9e9df")
const FADED := Color("#adc8cf")
const PAPER := Color("#222930")
const CABLE := Color("#f0bf75")
const HERO := preload("res://assets/generated/foregrounds/atlas_ski_knight.webp")
const SITES := preload("res://assets/generated/foregrounds/atlas_encounters.webp")
const EMBLEMS := {
	"shop":Rect2(11,3,127,141), "savepoint":Rect2(165,6,96,138),
	"cave":Rect2(2,148,142,133), "boss":Rect2(148,146,134,140),
}

static func terrain(canvas: Control, survey, offset: Vector2, scale: float, clip: Rect2, scene: String) -> Array[PackedVector2Array]:
	var trails := PROFILE.collect(survey,offset,scale,clip,scene)
	PROFILE.snowline(canvas,trails,clip.size.x<500.0)
	return trails

static func glyph(canvas: Control, kind: String, p: Vector2) -> void:
	var cell: int = CELLS[kind]
	var pigment := INK
	if kind in ["savepoint","supply"]:
		pigment = Color("#91e4c2")
	elif kind in ["shop","cache","repair","shortcut","lock"]:
		pigment = Color("#f0bf75")
	canvas.draw_circle(p,8.8,PAPER,true,-1,true)
	canvas.draw_texture_rect_region(SYMBOLS,Rect2(p-Vector2(9,9),Vector2(18,18)),
		Rect2((cell%5)*24,floori(cell/5.0)*24,24,24),pigment)

static func rider(canvas: Control, p: Vector2, facing: float, magnification := 1.0) -> void:
	var gold := GameManager.has_story_flag("heroine_blonde_skin_unlocked") and GameManager.has_story_flag("heroine_blonde_skin_equipped")
	var body := magnification>1.35
	var clip := Rect2(152 if gold else 15,13,122,122) if body else Rect2(148 if gold else 10,159,129,115)
	var size := Vector2(50,50) if body else Vector2(32,28.5)*magnification
	canvas.draw_set_transform(p,0,Vector2(-1 if facing<0 else 1,1))
	canvas.draw_texture_rect_region(HERO,Rect2(-size*0.5,size),clip)
	canvas.draw_set_transform(Vector2.ZERO)

static func place(canvas: Control, kind: String, at: Vector2, height: float) -> void:
	var crop: Rect2 = EMBLEMS[kind]
	var size := crop.size * (height / maxf(crop.size.x,crop.size.y))
	canvas.draw_texture_rect_region(SITES,Rect2(at-size*0.5,size),crop)
