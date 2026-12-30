extends Sprite2D

const Contact := preload("res://scripts/systems/SnowContact.gd")

enum Part { BRAZIER, FLAME, VANE, WINCH, BLUE_LAMP, POST, CACHE, EMPTY_CACHE, SPIKES, LIFT, COIN, PENDANT, MAIL, SKIS, CRYSTAL, PACK, CAIRN, GATE,
	POSTMARK, GAUGE, SHUTTLE, FORKS, ASTROLABE, GUIDE_DIAL, HOME_DIAL, CRADLE, SUN_PLATE, MOON_PLATE }
const HARDWARE := "res://assets/generated/foregrounds/trail_hardware.webp"
const KEEPSAKES := "res://assets/generated/foregrounds/pass_keepsakes.png"
const SURVEY_IMAGE := "res://assets/generated/foregrounds/survey_saddle.webp"
const SUN_BEARING := "pack_arch_bearing"
const MOON_BEARING := "north_divide_bearing"
const REGIONS := [
	Rect2(32,113,320,202), Rect2(414,7,315,318), Rect2(780,6,319,331), Rect2(1149,32,380,294),
	Rect2(78,6,492,596), Rect2(441,345,249,330), Rect2(795,409,320,248), Rect2(1190,357,306,311),
	Rect2(6,797,371,122), Rect2(393,823,367,67), Rect2(837,726,246,253), Rect2(1289,694,113,301),
	Rect2(42,101,445,357), Rect2(615,16,312,462), Rect2(1087,14,392,465),
	Rect2(60,529,405,450), Rect2(535,580,480,384), Rect2(1092,529,406,457),
	Rect2(65,12,401,483), Rect2(579,5,373,486), Rect2(1048,80,464,407),
	Rect2(34,532,447,469), Rect2(518,519,493,488),
	Rect2(32,16,631,640), Rect2(817,15,626,664), Rect2(1506,379,632,282),
	Rect2(953,241,283,563), Rect2(1236,241,276,563)
]
const SIZES := [
	Vector2(86,54), Vector2(58,62), Vector2(115,116), Vector2(107,84),
	Vector2(72,87), Vector2(64,86), Vector2(66,51), Vector2(66,67),
	Vector2(120,33), Vector2(202,23), Vector2(25,25), Vector2(24,60),
	Vector2(67,54), Vector2(67,99), Vector2(68,80),
	Vector2(57,64), Vector2(80,64), Vector2(82,92),
	Vector2(42,51), Vector2(50,65), Vector2(65,57), Vector2(55,58), Vector2(61,60),
	Vector2(65,66), Vector2(63,67), Vector2(85,38), Vector2(28,56), Vector2(28,56)
]

@export var part: Part
@export var grounded := false
var _pull: Tween

func _ready() -> void:
	# GoldPickup is preloaded by an autoload before first-run texture import.

	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	region_enabled = true
	region_filter_clip_enabled = true
	display(part)
	set_physics_process(grounded)

func display(piece: Part) -> void:
	part = piece
	region_rect = REGIONS[part]
	if part in [Part.SUN_PLATE, Part.MOON_PLATE]:
		texture = load(SURVEY_IMAGE)
	elif part >= Part.GUIDE_DIAL:
		texture = load("res://assets/generated/foregrounds/wayfinder_compasses.webp")
		var cutout := ShaderMaterial.new()
		cutout.shader = preload("res://scripts/effects/Underpass.gdshader")
		material = cutout
	elif part >= Part.POSTMARK:
		texture = load("res://assets/generated/foregrounds/mountain_relics.webp")
	elif part >= Part.MAIL:
		texture = load(KEEPSAKES)
	elif part == Part.BLUE_LAMP:
		texture = load("res://assets/generated/foregrounds/mine_beacons.webp")
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	elif part != Part.LIFT:
		texture = load(HARDWARE)
	else:
		texture = load("res://assets/generated/foregrounds/freight_gear.webp")
		region_rect = Rect2(736,477,791,109)
	scale = SIZES[part] / region_rect.size
	offset = Vector2(0, -region_rect.size.y * 0.5) if part != Part.COIN else Vector2.ZERO
	match part:
		Part.BLUE_LAMP: offset.x = -18.0
		Part.GATE: offset.x = 0.28 * region_rect.size.x
		Part.GUIDE_DIAL: offset.x = -70
		Part.HOME_DIAL: offset.x = 39

func set_winch(released: bool, animate := false, rider: CharacterBody2D = null) -> void:
	if not material:
		var crank := ShaderMaterial.new()
		crank.shader = preload("res://scripts/effects/WinchHandle.gdshader")
		material = crank
	if _pull:
		_pull.kill()
	var handle := material as ShaderMaterial
	handle.set_shader_parameter("pull", 1.0 if released and not animate else 0.0)
	if released and animate:
		_pull = create_tween().set_trans(Tween.TRANS_SINE)
		_pull.tween_interval(0.13)
		_pull.tween_property(handle, "shader_parameter/pull", 1.0, 0.31)
		if is_instance_valid(rider) and rider.has_method("work_grip"):
			var cord := Node2D.new()
			add_child(cord)
			cord.draw.connect(_draw_cord.bind(cord, rider, handle))
			var release := cord.create_tween()
			release.tween_method(func(_t: float): cord.queue_redraw(), 0.0, 1.0, 0.59)
			release.tween_callback(cord.queue_free)


func _draw_cord(cord: Node2D, rider: CharacterBody2D, handle: ShaderMaterial) -> void:
	if not is_instance_valid(rider): return
	var grip: Vector2 = rider.work_grip("haul")
	if not grip.is_finite(): return
	var angle := -1.09 * float(handle.get_shader_parameter("pull"))
	var pin := Vector2(132,-121) + Vector2(30,-73).rotated(angle)
	if flip_h: pin.x = -pin.x
	var end := to_local(grip)
	var points := PackedVector2Array()
	var sag := minf(28.0, pin.distance_to(end)*0.09)
	for i in 11:
		var t := i / 10.0
		points.append(pin.lerp(end,t) + Vector2.DOWN * (4.0*t*(1.0-t)*sag))
	cord.draw_polyline(points, Color("#42212a"), 10.0, true)
	cord.draw_polyline(points, Color("#e49261"), 4.0, true)


# Anchor the flame to the coal line in the bowl's source image.
func mount_flame(bowl: Node2D) -> void:
	name = "Flame"
	part = Part.FLAME
	bowl.add_child(self)
	position = Vector2(0, -150)
	scale /= bowl.scale
	var size := scale
	var flicker := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	flicker.tween_property(self, "scale", size * Vector2(0.91, 1.12), 0.31)
	flicker.tween_property(self, "scale", size, 0.47)


func set_lit(lit: bool) -> void:
	glass(self, lit)


static func glass(art: Sprite2D, lit: bool) -> void:
	if lit:
		art.material = null
	else:
		var cold := ShaderMaterial.new()
		cold.shader = preload("res://scripts/effects/ColdGlass.gdshader")
		art.material = cold


func _physics_process(_delta: float) -> void:
	# Only paint moves. The map owns all collision shapes and interaction radii.
	Contact.seat(self, SIZES[part].x,
		part >= Part.POSTMARK or part in [Part.WINCH, Part.CACHE, Part.EMPTY_CACHE, Part.MAIL, Part.PACK],
		14.0 if part == Part.BLUE_LAMP else 3.0)
	set_physics_process(false)
