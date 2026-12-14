extends RefCounted

const IMAGE := preload("res://assets/generated/foregrounds/expedition_goods.webp")
const WIND := preload("res://assets/generated/foregrounds/windworks.webp")
enum {BOX, BAG, SAP, BANNER, BUOY, SLUICE, HOUR, LAMP, SAIL, LOOM, KITE, ORGAN, CART, GONG, SCOPE, MOON, FAN, MAST, SPOOL, SHUTTLE, FLIER, FIRE, PRISM, REEL, GEAR, SUN, PIPE, LENS, LETTERS, QUILT, PENNANT, SPYGLASS}
const DETAIL := [
 Rect2(70,3,177,304),Rect2(321,56,289,242),Rect2(666,23,238,276),Rect2(946,3,298,307),
 Rect2(18,329,280,287),Rect2(317,318,301,303),Rect2(645,319,281,295),Rect2(1004,317,194,301),
 Rect2(23,625,276,310),Rect2(318,636,302,294),Rect2(627,676,313,242),Rect2(967,635,262,299),
 Rect2(17,958,291,283),Rect2(319,949,299,293),Rect2(638,944,288,305),Rect2(970,942,245,306),
 Rect2(7,0,304,302),Rect2(335,0,269,303),Rect2(686,15,197,289),Rect2(945,108,306,106),
 Rect2(30,311,269,317),Rect2(338,309,265,308),Rect2(638,338,290,257),Rect2(943,330,311,267),
 Rect2(5,634,304,301),Rect2(318,629,300,305),Rect2(628,698,309,156),Rect2(947,630,299,304),
 Rect2(8,969,304,259),Rect2(316,976,310,255),Rect2(636,943,299,303),Rect2(944,977,300,244)]
const SIZES := [109,57,70,126,79,92,98,80,132,124,68,128,81,126,116,108,142,106,52,27,110,77,53,69,65,64,35,62,40,55,99,48]

static func at(parent: Node2D, type: int, foot: Vector2, height := 0.0, layer := 0) -> Sprite2D:
	var sprite := Sprite2D.new()
	var cut := MAST if type == SAIL else type
	sprite.texture = WIND if cut >= FAN else IMAGE
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.region_enabled = true
	sprite.region_filter_clip_enabled = true
	var area: Rect2 = DETAIL[cut]
	sprite.region_rect = area
	sprite.offset = Vector2.UP * area.size.y * 0.5
	sprite.z_index = layer
	sprite.position = foot
	sprite.scale = Vector2.ONE * (height if height>0 else SIZES[type])/area.size.y
	parent.add_child(sprite)
	if type == SAIL:
		var sail := at(sprite,FAN,Vector2(0,-274),324,0)
		sail.name = "Rotor"
		sail.offset = Vector2(-1,-9)
		sail.rotation = -0.17
	return sprite

# Some pieces are painted in three-quarter view. Plant their rear
# feet in the snow rather than balancing them on the closest pixel.
static func bury(type: int) -> float:
	match type:
		SLUICE: return 20.0
		SCOPE: return 11.0
		LOOM, SAIL, CART, REEL, QUILT, BANNER, PENNANT: return 7.0
		_: return 3.0

static func turn(tower: Sprite2D, east := false) -> void:
	var vane := tower.get_node("Rotor") as Sprite2D
	if vane.has_meta("turning"): return
	vane.set_meta("turning",true)
	var arc := -TAU if east else TAU
	var start := vane.create_tween()
	start.tween_property(vane, "rotation", arc * 0.1, 0.82).as_relative().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	start.finished.connect(func():
		vane.create_tween().set_loops().tween_property(vane, "rotation", arc, 4.1).as_relative()
	)
