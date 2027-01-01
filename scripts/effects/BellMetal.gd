extends Node2D

const SHEET := preload("res://assets/generated/foregrounds/split_chimes.png")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const BELLS := [Rect2(71, 2, 375, 505), Rect2(621, 2, 292, 505)]
const SPRING := Rect2(1024, 170, 507, 268)
const SUN := Rect2(15, 513, 486, 490)
const SPOUT := Rect2(548, 513, 438, 482)
const PUMP := Rect2(1029, 513, 487, 490)
const TINT := [Color("#ffbe5a"), Color("#81dcff")]


func cast(cut: Rect2, height: float, at: Vector2, pivot := Vector2(0.5, 0.5), layer := 0) -> Sprite2D:
	var piece := Sprite2D.new()
	piece.texture = SHEET
	piece.region_enabled = true
	piece.region_filter_clip_enabled = true
	piece.region_rect = cut
	piece.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	piece.position = at
	piece.offset = (Vector2(0.5, 0.5) - pivot) * cut.size
	piece.scale = Vector2.ONE * height / cut.size.y
	piece.z_index = layer
	add_child(piece)
	return piece


func fountain(at: Vector2, size: Vector2, split := 0.18) -> ColorRect:
	var mist := ColorRect.new()
	mist.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mist.position = at + Vector2(size.x * 0.5, 0.0)
	mist.size = size
	mist.rotation = PI
	var jet := ShaderMaterial.new()
	jet.shader = preload("res://scripts/effects/RiverMist.gdshader")
	jet.set_shader_parameter("gap", split)
	jet.set_shader_parameter("sun", 0.54)
	mist.material = jet
	add_child(mist)
	return mist


func pour(mist: ColorRect, phase: float, force: float) -> void:
	mist.visible = force > 0.02
	if mist.visible:
		mist.scale.y = force
		mist.self_modulate.a = smoothstep(0.03, 0.29, force)
		mist.material.set_shader_parameter("head", force)
		mist.material.set_shader_parameter("phase", phase)
