extends Node2D

const Kit := preload("res://scripts/systems/TrailHardware.gd")
const FLAGS := [Kit.SUN_BEARING, Kit.MOON_BEARING]
const VIEWS := preload("res://assets/generated/backgrounds/traverse_faces.webp")
const ARCH := preload(Kit.SURVEY_IMAGE)
const SOCKET := Vector2(0,-125.5)
const RADIUS := 14.0

var north := false
var lock := ""
var record: Area2D
var _pass := ShaderMaterial.new()
var _pieces := Vector2.ZERO
var _opened := 0.0
var _movement: Tween

func _ready() -> void:
	var arch := Sprite2D.new()
	arch.name = "TwinPeaks"
	arch.texture = ARCH
	arch.region_enabled = true
	arch.region_rect = Rect2(0,0,986,978)
	arch.offset.y = -489
	arch.position.y = 6
	arch.scale = Vector2.ONE*0.202
	arch.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	arch.show_behind_parent = true
	_pass.shader = preload("res://scripts/effects/SurveyPass.gdshader")
	_pass.set_shader_parameter("mountain",VIEWS)
	_pass.set_shader_parameter("shutter",preload("res://scripts/systems/AlpineStructures.gd").GATES)
	_pass.set_shader_parameter("summit",Vector2(0.69,0.114) if north else Vector2(0.177,0.572))
	arch.material = _pass
	add_child(arch)
	_sync()
	GameManager.story_flag_changed.connect(_changed)

func paired() -> bool:
	return GameManager.has_story_flag(FLAGS[0]) and GameManager.has_story_flag(FLAGS[1])

func passable() -> bool:
	return paired() and GameManager.has_story_flag(lock) and _opened >= 1.0

func _sync() -> void:
	for side in 2:
		_pieces[side] = 1.0 if GameManager.has_story_flag(FLAGS[side]) else 0.0
	_pass.set_shader_parameter("lamps", _pieces)
	_open(1.0 if paired() and GameManager.has_story_flag(lock) else 0.0)
	queue_redraw()

func _changed(key: String, active: bool) -> void:
	if key != lock and key not in FLAGS: return
	if _movement and _movement.is_valid(): _movement.kill()
	if not active or key == lock or key != FLAGS[int(north)]:
		_sync()
		return
	_movement = create_tween()
	_movement.tween_method(_inlay.bind(int(north)),0.0,1.0,0.58).set_trans(Tween.TRANS_SINE)
	if paired() and GameManager.has_story_flag(lock):
		_movement.tween_method(_open,0.0,1.0,0.52).set_trans(Tween.TRANS_CUBIC)

func _open(t: float) -> void:
	_opened = t
	_pass.set_shader_parameter("open",t)

func _inlay(t: float, side: int) -> void:
	_pieces[side] = t
	_pass.set_shader_parameter("lamps",_pieces)
	queue_redraw()

func _draw() -> void:
	for side in 2:
		var t := _pieces[side]
		if t <= 0: continue
		var region: Rect2 = Kit.REGIONS[Kit.Part.SUN_PLATE+side]
		var at := SOCKET + Vector2.RIGHT*(side-0.5)*RADIUS
		if t < 1.0:
			var start := to_local(record.global_position)+Vector2.UP*5
			at = start.lerp(at,t)+Vector2.UP*sin(PI*t)*54
		var radius := lerpf(28.0,RADIUS,t)
		draw_set_transform(at,(t-1.0)*0.6)
		draw_texture_rect_region(ARCH,Rect2(-radius*0.5,-radius,radius,2.0*radius),region)
	draw_set_transform(Vector2.ZERO)
