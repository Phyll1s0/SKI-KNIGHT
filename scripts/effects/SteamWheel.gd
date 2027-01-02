extends Node2D

# The fixed crank at the freight station has a stone plinth. Put
# the foundry's working brass wheel on that same snowy foundation.
const Metal := preload("res://scripts/systems/ChoirBrass.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const SILL := Rect2(861, 666, 303, 129)
const COAL := Color("#ffa143")
var _gear: Sprite2D
var _steam := 0.0
var _heat := 0.0
var _way := 1


func fit(hall, pin: Vector2, direction: int) -> void:
	position = pin
	_way = direction
	var base: Sprite2D = hall._station(self, hall.WHEEL, Vector2.DOWN * 4, 134, 0)
	base.region_rect = SILL
	base.offset.y = -SILL.size.y * 0.5
	_gear = Metal.piece(self, Metal.WHEEL, Vector2.UP * 83, 112)
	turn(0, false, false)


func throw_steam() -> void:
	_steam = 1.0


func turn(dt: float, running: bool, engaged: bool) -> void:
	_steam = maxf(0.0, _steam - dt * 1.68)
	var heat := (1.0 if engaged else 0.56) if running else 0.0
	_heat = move_toward(_heat, heat, 4.8 * dt)
	var rotation_rate := _heat * _heat * 2.7 + 13.0 * _steam * _steam
	_gear.rotation = wrapf(_gear.rotation + dt * rotation_rate * _way, -PI, PI)
	_gear.modulate = Color("#577699").lerp(Color(1.34,1.21,1.17), _heat)
	queue_redraw()


func _draw() -> void:
	var center := _gear.position
	draw_circle(center, 51, Color("#412021"), true, -1.0, true)
	Glow.glow(self, center, Vector2(159,152), Color(COAL, _heat * 0.63))
	if _steam <= 0.0:
		return
	for i in 17:
		var flow := (1.0 - _steam) * (188 + 44 * sin(i*1.7))
		var spray := center + Vector2(_way * flow, -flow * (0.32 + 1.31 * sin(i) * sin(i)))
		Glow.glow(self, spray, Vector2(46,61), Color(0.7,0.85,1.0,0.20 * _steam))
		draw_line(spray, spray.lerp(center, 0.083), Color(COAL,_steam), 2.1,true)
