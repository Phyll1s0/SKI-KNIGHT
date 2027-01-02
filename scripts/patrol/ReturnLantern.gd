extends "res://scripts/patrol/ClimbBell.gd"

# The five blind spurs climb back towards their one gate. The hook sits
# just to the right of each rise, away from pickup ranges and bell puzzles.
signal rung

const POSTS := {
	"lantern_room": ["coal_names", [13300, 6200]],
	"mail_pit": ["take_canvas", [7690, 5060, 3070]],
	"lamp_well": ["lamp_glove", [11450, 5350]],
	"skiff_hold": ["lost_buoy", [13800, 3600]],
	"hammer_crypt": ["forge_witness", [11450, 5800, 1800]],
}
const Lamp := preload("res://scripts/systems/PassLantern.gd")
var key: String
var lit := false
var passed := false
var _glass := ShaderMaterial.new()


static func mount(hill: Node2D) -> void:
	if not POSTS.has(hill.route.id):
		return
	var row: Array = POSTS[hill.route.id]
	for x: float in row[1]:
		var post := new()
		post.key = row[0]
		post._place(hill, hill.rider, hill.ground, x, hill.book.chapter, 1180.0)
		hill.activities.append({"kind": "return", "obj": post,
			"pos": Vector2(x, Contour.height_at(hill.ground, x))})


func _ready() -> void:
	super._ready()
	_glass.shader = preload("res://scripts/effects/LanternGlass.gdshader")
	_glass.set_shader_parameter("mine", region == 4)
	bronze.material = _glass
	bronze.modulate = Color.WHITE
	if not _reflection:
		_reflection = Lamp.spill(self, Vector2(0, 40), Vector2(234, 195), Lamp.AMBER, 0.0, -9, -1)
	GameManager.story_flag_changed.connect(_switch)
	_switch(key, GameManager.has_story_flag(key))


func _draw_bronze() -> void:
	bronze.draw_texture_rect_region(Lamp.PLATE, Rect2(-16, 0, 32, 60), Lamp.PENDANT)


func strike(impulse: float) -> void:
	super.strike(impulse)
	rung.emit()


func _switch(flag: String, active: bool) -> void:
	if flag != key:
		return
	lit = active
	passed = false
	_glass.set_shader_parameter("burning", active)
	_steady = 0.52 if lit else 0.0
	if _afterglow:
		_afterglow.kill()
	_reflection.energy = _steady


# A cut works on either trip. A lit lantern also answers a clean pass
# back down the line, without taking steering away or ringing twice.
func pass_under(gap: Vector2) -> bool:
	if not lit or passed or absf(gap.x) > 54 or absf(gap.y - 24) > 48:
		return false
	if rider.velocity.x > -155 or rider._brake_held or rider._hurt_control_timer > 0 \
			or rider._stagger_timer > 0 or Input.get_axis("move_left", "move_right") >= 0:
		return false
	passed = true
	rider.warm_runners()
	if not _ring or not _ring.is_running():
		strike(-0.31)
		SoundManager.play_pipe(1 if region == 4 else 0)
		_flash()
	return true
