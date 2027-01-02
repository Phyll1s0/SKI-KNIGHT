extends Node2D

const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const RESIN := preload("res://assets/generated/foregrounds/drop_of_resin.png")


func _init() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	Wash.glow(self, Vector2.ZERO, Vector2(77, 88), Color(1, 0.51, 0.13, 0.47))
	draw_texture_rect(RESIN, Rect2(-34, -33, 68, 66), false)
	Wash.glow(self, Vector2(-1, 27), Vector2.ONE * 21, Color("#ffbb516c"))
