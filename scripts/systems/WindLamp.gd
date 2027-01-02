extends Node2D

# A short-lived return within the valley. These lamps never stand in for
# a camp and are deliberately absent from the save file and its counters.
const PLATE := preload("res://assets/generated/foregrounds/wind_shrines.png")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const FRAMES := [Rect2(119,73,302,934), Rect2(549,5,422,1002), Rect2(1080,13,323,994)]
const GLASS := [Vector2(281,400), Vector2(759,305), Vector2(1255,400)]
const LABELS := ["白燕灯", "日轮灯", "白鹤灯"]
var lit := false
var _fire := Vector2.ZERO
var _kind := 0
var _size := 0.0
var _age := 0.0


static func fit(ridge: Node2D, kind: int, foot: Vector2):
	var lamp := new()
	lamp.name = "WindLamp"
	lamp.z_index = -1
	lamp.position = foot + Vector2.DOWN * 6
	lamp._kind = kind
	lamp._size = 0.18 if kind == 1 else 0.17
	var cell: Rect2 = FRAMES[kind]
	lamp._fire = Vector2(0, GLASS[kind].y - cell.end.y) * lamp._size
	lamp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ridge.add_child(lamp)
	lamp.set_process(false)
	return lamp


func light(on: bool) -> void:
	if lit == on: return
	lit = on
	_age = 0
	set_process(on)
	if on: SoundManager.play_narrative_chime()
	queue_redraw()


func _process(delta: float) -> void:
	_age += delta
	if _age > 1.6: set_process(false)
	queue_redraw()


func _draw() -> void:
	var cell: Rect2 = FRAMES[_kind]
	var corner: Vector2 = (cell.position - Vector2(GLASS[_kind].x, cell.end.y)) * _size
	var flare := 1.0 - smoothstep(0.0, 1.4, _age)
	if lit:
		Wash.glow(self, _fire, Vector2(84, 128) * (1.0 + flare), Color(1,0.60,0.18,0.53))
	draw_texture_rect_region(PLATE, Rect2(corner, cell.size * _size), cell)
	if not lit: return
	var radius := 11.3 if _kind == 1 else 9.6
	Wash.glow(self, _fire, Vector2(52, 52), Color(1,0.55,0.13,0.85))
	for n in 4:
		var start := n * PI * 0.5 + 0.1
		var points := PackedVector2Array([_fire + Vector2(1,1).rotated(start - 0.1)])
		for i in 13:
			points.append(_fire + Vector2.RIGHT.rotated(start + i * 0.114) * radius)
		draw_colored_polygon(points, Color("#fff6ac"))
	Wash.glow(self, _fire, Vector2(35, 35), Color(1,0.96,0.78,flare * 0.76))
	if flare > 0:
		draw_arc(_fire, 14 + 49 * (1 - flare), 0, TAU, 62, Color(1,0.82,0.36,0.85 * flare), 1.6, true)
