extends RefCounted

const SHEET := preload("res://assets/generated/foregrounds/alpine_structures.webp")
const ARCH := Rect2(1, 5, 510, 468)
const CAIRN := Rect2(556, 71, 435, 391)
const SERAC := Rect2(1056, 6, 444, 473)
const TRESTLE := Rect2(79, 519, 350, 484)
const PLANK := Rect2(481, 728, 575, 83)
const PENNANT := Rect2(1128, 515, 378, 487)
const STREAMER := Rect2(1290, 572, 215, 112)

const PIERS := preload("res://assets/generated/foregrounds/viaduct.webp")
const STONE_PIER := Rect2(104,10,368,1003)
const TIMBER_PIER := Rect2(610,10,322,1004)
const CRAG := Rect2(1063,10,432,1005)

const GATES := preload("res://assets/generated/foregrounds/pass_gates.webp")
const LOCK_ARCH := Rect2(55,0,548,605)
const TOWER := Rect2(713,0,457,605)
const GRILLE := Rect2(66,651,509,575)
const STAR := Rect2(709,614,546,626)

const WORKS := preload("res://assets/generated/foregrounds/high_pass_works.webp")
const WEIGH := Rect2(10,6,496,462)
const TENT := Rect2(515,16,508,442)
const BALLOON := Rect2(1124,1,323,476)
const HUT := Rect2(47,478,423,526)
const PRESS := Rect2(504,486,511,511)
const WINCH := Rect2(1033,528,494,463)

static func stamp(canvas: Node2D, piece: Rect2, foot: Vector2, size: Vector2, tint := Color.WHITE) -> void:
	var rect := Rect2(foot - Vector2(size.x*0.5,size.y),size)
	canvas.draw_texture_rect_region(WORKS,rect,piece,tint)

static func place(parent: Node, id: String, piece: Rect2, foot: Vector2, size: Vector2,
		tint := Color.WHITE, layer := 0) -> Sprite2D:
	var art := Sprite2D.new()
	art.name = id
	art.texture = SHEET
	if piece in [LOCK_ARCH,TOWER,GRILLE,STAR]: art.texture = GATES
	if piece in [STONE_PIER,TIMBER_PIER,CRAG]: art.texture = PIERS
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.region_enabled = true
	art.region_filter_clip_enabled = true
	art.region_rect = piece
	art.scale = size / piece.size
	art.offset = Vector2(0, -piece.size.y * 0.5)
	art.position = foot
	art.self_modulate = tint
	art.z_index = layer
	parent.add_child(art)
	return art
