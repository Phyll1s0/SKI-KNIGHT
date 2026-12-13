extends "res://scripts/systems/InteractionTarget.gd"

enum Mark { VANE, ICE, MOON }
const ENTRIES := preload("res://assets/generated/terrain/well_mouths.webp")
const PLATES := preload("res://assets/generated/backgrounds/mountain_wells.webp")
# Each strip contains the inner landmark and the view back out to the trail.
const INWARD := [Vector2(0.806,0.324), Vector2(0.53,0.51), Vector2(0.216,0.34)]
const OUTWARD := [Vector2(0.206,0.37), Vector2(0.25,0.38), Vector2(0.83,0.47)]
const LIGHT := [Color("#ffc570"), Color("#67f5ef"), Color("#ffcd91")]

var mark: Mark
var rider: CharacterBody2D
var peer: Area2D
var looking_out := false
var _view := ShaderMaterial.new()
var _focus := 0.0
var _glance := 0.0
var sill := Vector2.ZERO

func width() -> float:
	return 173.0 if mark==Mark.ICE else 219.0

func _ready() -> void:
	z_index = -1
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	collision_layer = 0
	collision_mask = 0
	_view.shader = preload("res://scripts/effects/WellThreshold.gdshader")
	_view.set_shader_parameter("destination", PLATES)
	var center: Vector2 = OUTWARD[mark] if looking_out else INWARD[mark]
	_view.set_shader_parameter("sight", Vector2(center.x,(mark+center.y)/3.0))
	material = _view
	KeybindManager.prompt_changed.connect(_refresh_prompt)
	_refresh_prompt()

func _refresh_prompt() -> void:
	prompt_label.text = "[ %s ]" % KeybindManager.get_prompt_text("interact")

func can_focus() -> bool:
	if not is_instance_valid(rider) or rider.is_traversing_depth() or not rider.is_on_floor():
		return false
	var d := rider.global_position - global_position
	return absf(d.x) <= 72 and absf(d.y + 24) < 40

func use_focused() -> void:
	if can_focus() and is_instance_valid(peer):
		rider.enter_depth_passage(global_position, peer.global_position + Vector2.UP * 36)

func _process(delta: float) -> void:
	if not is_instance_valid(rider): return
	var d := rider.global_position - global_position
	if d.length_squared() > 1200000: return
	var target := 1.0 if InteractionFocus.focused == self else 0.0
	var look := clampf(d.x/140.0,-1.0,1.0)
	if _focus == target and is_equal_approx(look,_glance): return
	_focus = move_toward(_focus,target,delta*5.0)
	_glance = look
	_view.set_shader_parameter("focus",_focus)
	_view.set_shader_parameter("glance",_glance)

func _draw() -> void:
	var size := Vector2(width(),146 if mark==Mark.ICE else 184)
	var cell := ENTRIES.get_width()/3.0
	var source := Rect2(cell*mark+3,0,cell-6,ENTRIES.get_height()*0.946)
	var left := -size.x*0.5
	var uv := PackedVector2Array()
	var crag := PackedVector2Array()
	# Keep the lintel level; follow the snow independently at either foot.
	var heights := [0.0,0.0,sill.y,0.0,sill.x]
	for v in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2(0.5,1),Vector2.DOWN]:
		uv.append((source.position+source.size*v)/ENTRIES.get_size())
		crag.append(Vector2(left,5-size.y)+size*v+Vector2.DOWN*heights[crag.size()])
	draw_colored_polygon(crag,Color.WHITE,uv,ENTRIES)
