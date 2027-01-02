extends Node2D

const Sheet := preload("res://assets/generated/foregrounds/cavern_resonators.png")
const Light := preload("res://scripts/effects/ReflectedLight.gd")
const BRASS := Color("#ffbb54")
const ICE := Color("#78ebff")
const RAISED_RADIUS := 38.0
const CUT := Rect2(861,11,454,462)
var plate: Sprite2D
var _pipe: Sprite2D
var _note := 0.0
var _pitch := 0.0
var _rim := 0.0
var _live := true
var _flash := 0.0
var _leg := Vector2.ZERO
var _pin := Vector2.ZERO


func _part(rect: Rect2, root: Vector2, size: float) -> Sprite2D:
	var pic := Sprite2D.new()
	pic.texture = Sheet
	pic.centered = false
	pic.region_enabled = true
	pic.region_filter_clip_enabled = true
	pic.region_rect = rect
	pic.offset = rect.position - root
	pic.scale = Vector2.ONE * size / rect.size.y
	pic.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(pic)
	return pic


static func disc(host: Node2D, size: float) -> Sprite2D:
	var gong := Sprite2D.new()
	gong.texture = Sheet
	gong.region_enabled = true
	gong.region_filter_clip_enabled = true
	gong.region_rect = CUT
	gong.scale = Vector2.ONE * size / CUT.size.y
	gong.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	host.add_child(gong)
	return gong


func mount(at: Vector2, raised: bool, side: int) -> void:
	_leg = at
	if raised:
		_pipe = _part(Rect2(997,486,168,526), Vector2(1080,994), 192)
	else:
		_pipe = _part(Rect2(178,3,554,1010), Vector2(385,980), 157)
	_pipe.position = at
	_pipe.scale.x *= -side
	plate = disc(self, RAISED_RADIUS * 2 if raised else 63)
	# Follow the high side of a hollow. On a descent the incoming ski
	# runs higher than the snow under the centre of the plate.
	_pin = Vector2(0, -149 + clampf(at.y, -6.0, 0.0) if raised else -43)
	plate.position = _pin


func strike(live: bool) -> void:
	_note = 1.0
	_live = live


func answer(dt: float, clock: float, aim: float, solved: bool, burst: float) -> void:
	_note = maxf(0, _note - dt * 1.4)
	_pitch = clock
	_flash = burst
	_rim = move_toward(_rim, aim, dt * 4.0)
	plate.scale.x = plate.scale.y * (1.0 - 0.17 * sin(48.0 * _note) * _note)
	plate.position.y = _pin.y + 3.5 * sin(35 * _note) * _note
	var burn := clampf(_rim * 0.45 + _note + _flash, 0.0, 1.0)
	plate.modulate = Color.WHITE.lerp(Color(1.52,1.29,1.04) if _live else Color(0.6,1.5,1.8), burn)
	_pipe.modulate = Color.WHITE if solved else Color("#bdd3e0")
	queue_redraw()


func _draw() -> void:
	var anchor := _leg + Vector2.UP * (166 if _pin.y < -80 else 45)
	draw_line(anchor, _pin, Color("#432a32"), 8.0, true)
	draw_line(anchor - Vector2.DOWN, _pin - Vector2.DOWN, Color("#e5b567"), 3.0, true)
	var tint := BRASS if _live else ICE
	var glow := 0.21 + _rim * (0.38 + 0.15 * sin(_pitch * 8)) + 0.4 * _note + _flash
	Light.glow(self, _pin, Vector2(86,82), Color(tint, minf(1,glow)))
	if _note > 0:
		draw_arc(_pin, 35 + 82 * (1.0-_note), 0, TAU, 44, Color(tint,_note), 2, true)
	if _flash > 0:
		for i in 13:
			var a := TAU * float(i) / 13 + _pitch * 0.4
			var ray := Vector2.RIGHT.rotated(a)
			var pos := _pin + ray * (48 + (1-_flash)*(104 + 9 * (i % 4)))
			draw_line(pos, pos + ray * (4 + i % 3 * 4), Color(ICE if i%2 else BRASS, _flash), 2.0, true)
