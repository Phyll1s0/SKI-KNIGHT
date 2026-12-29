extends "res://scripts/systems/HomewardMentor.gd"

const WALK := preload("res://assets/generated/animation/mentor_hearth.webp")
const FEET := [240, 700, 1131, 1570, 256, 687, 1113, 1548]
const FIRE := 832.0
const DOOR := 1018.0
const HOOK := Vector2(1051, 637)
const REACH := 76.0
const SUPPER := [
	"",
	"手伸过来，还有两根指头是凉的。\n汤里搁了姜。你小时候总把它挑给我。",
	"听，窗户响了五下。\n你去关窗吧，我想再听一遍。",
	"小禾说，今晚的雪地也能洗相片。\n先说好，我可不给你当景。"
]

var host := preload("res://scenes/systems/EndingNpc.tscn").instantiate()
var _step := -1

func _ready() -> void:
	super._ready()
	pose = Pose.SMILE
	facing = -1
	position = Vector2(FIRE, 790)
	z_index = 2
	var tier := Scarf.Fate.ending()
	red_scarf = not GameManager.has_story_flag(Scarf.Fate.PRINT)
	host.name = "Mentor"
	host.display_name = "师父"
	host.dialogue_text = SUPPER[tier]
	host.response_flag = Scarf.Fate.PRINT
	host.response_dialogue = "谁说我没入镜？\n看那扇窗。端着两只碗的影子，就是我。"
	host.interaction_radius = REACH
	add_child(host)
	host.get_node("Portrait").hide()

func _draw() -> void:
	if _step < 0:
		super._draw()
		return
	var row := 0 if _step < 4 else 444
	var left: int = [0,443,885,1330][_step % 4]
	var cell := Rect2(left, row, 442, 442)
	var foot := Vector2(FEET[_step], 433 if row == 0 else 877)
	if red_scarf:
		draw_set_transform(Vector2(1,-68), 0, Vector2.ONE*0.37)
		Scarf.paint_hem(self,Vector2.ZERO,_tick*10,-facing*0.83,0.42)
	draw_set_transform(Vector2.ZERO, 0, Vector2(facing,1)*0.206)
	draw_texture_rect_region(WALK, Rect2(cell.position - foot, cell.size), cell)

func _walk(t: float, back: bool) -> void:
	facing = -1.0 if back else 1.0
	position.x = lerpf(DOOR,FIRE,t) if back else lerpf(FIRE,DOOR,t)
	_step = mini(11, int(t*12.0)) % 6

func busy() -> bool:
	return host.interaction_radius <= 0

func step_out(sequence: Tween, scarf: Sprite2D) -> void:
	# Only the shutter is busy. Let the player walk out during the exposure.
	host.interaction_radius = 0.0
	var camera: Camera2D = $"../../Player/Camera2D"
	var home := camera.position
	var pan := clampf(712.0 - camera.global_position.x, 0.0, 184.0)
	sequence.tween_method(_walk.bind(false),0.0,1.0,0.89)
	sequence.parallel().tween_property(camera,"position:x",home.x + pan,0.81).set_trans(Tween.TRANS_SINE)
	sequence.tween_property(self,"_step",6,0.0)
	sequence.tween_interval(0.13)
	if red_scarf:
		sequence.tween_property(self,"_step",7,0.0)
		sequence.tween_callback(_hang.bind(scarf))
	sequence.tween_interval(0.36)
	sequence.tween_callback(_back_inside.bind(camera,home))

func _hang(scarf: Sprite2D) -> void:
	red_scarf = false
	if GameManager.has_story_flag(Scarf.Fate.SCARF):
		return
	scarf.visible = true
	var size := scarf.scale.y
	scarf.position = Vector2(1044,699)
	scarf.rotation = -0.45
	var settle := create_tween().set_trans(Tween.TRANS_SINE)
	settle.tween_property(scarf,"position",HOOK,0.27)
	settle.parallel().tween_property(scarf,"scale",Vector2.ONE * size,0.27).from(Vector2.ONE * size * 0.45)
	settle.parallel().tween_property(scarf,"rotation",0.15,0.30)
	settle.tween_property(scarf,"rotation",-0.07,0.23)
	settle.tween_property(scarf,"rotation",0.0,0.30)

func _back_inside(camera: Camera2D, home: Vector2) -> void:
	var back := create_tween()
	back.tween_property(self,"_step",6,0.0)
	back.tween_interval(0.42)
	back.tween_method(_walk.bind(true),0.0,1.0,0.99)
	back.parallel().tween_property(camera,"position",home,0.93).set_trans(Tween.TRANS_SINE)
	back.tween_property(self,"_step",-1,0.0)
	back.tween_property(host,"interaction_radius",REACH,0.0)
