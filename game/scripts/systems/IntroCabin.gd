extends "res://scripts/systems/BaseMap.gd"

const Foothills := preload("res://scripts/systems/FoothillVista.gd")
const PANES := [Rect2(357, 170, 478, 427), Rect2(1699, 318, 102, 140)]
@onready var _flurries := Node2D.new()
@onready var _bell: Area2D = $PracticeBell
var _answer: Tween

func _ready() -> void:
	super._ready()
	var homecoming := GameManager.has_story_flag("descent_homecoming_complete")
	if homecoming:
		add_child(preload("res://scripts/systems/HomeTable.gd").new())
	if homecoming or GameManager.has_story_flag("village_departure") or SceneManager.get_spawn_point_name() == "FromVillage":
		$CabinControls.queue_free()
		$SavePointStart.quiet_arrival = false
	GameManager.enter_room(scene_file_path, "intro_cabin", "山脚小屋")
	# The tabletop is a jumpable prop, not a separate storey.
	$PaperNote.countertop = $Table
	$HUD/TrailGauge.hide()
	$HUD/SnowParticles.hide()
	if Foothills.aurora_visible():
		var aurora := Node2D.new()
		aurora.name = "Aurora"
		aurora.draw.connect(_draw_night.bind(aurora))
		$Background.add_child(aurora)
	$Background.add_child(_flurries)
	_flurries.draw.connect(_draw_glass)
	_bell.draw.connect(_draw_cord)
	$Player/AttackArea.area_entered.connect(_touch_bell)
	$Player/Camera2D.offset.y = 0
	$Player/Camera2D.limit_top = 294
	$DoorPortal.hide()
	$SavePointStart/TrailProp.hide()
	$MapLoft.z_index = -2
	$LoftStep.z_index = -2
	var scenery := Node2D.new()
	scenery.z_index = -4
	scenery.draw.connect(_draw_joinery.bind(scenery))
	add_child(scenery)

func _draw_cord() -> void:
	_bell.draw_line(Vector2.ZERO, Vector2(0, 134), Color("#231515"), 4, true)
	_bell.draw_line(Vector2(-0.6, 1), Vector2(-0.6, 134), Color("#a13d29"), 2, true)
	for turn in range(3, 134, 5):
		_bell.draw_line(Vector2(-1.4, turn), Vector2(0.6, turn + 1.5), Color("#e69558aa"), 1, true)
	_bell.draw_circle(Vector2.ZERO, 5, Color("#251810"), true, -1, true)
	_bell.draw_circle(Vector2(-1, -1), 2.6, Color("#b57439"), true, -1, true)


func _touch_bell(area: Area2D) -> void:
	if area != _bell or (_answer and _answer.is_running()):
		return
	# The second chime in the letter can be heard without opening it.
	var tilt := -0.09 if _player.global_position.x < _bell.global_position.x else 0.09
	SoundManager.play_home_bell(false)
	_answer = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_answer.tween_property(_bell, "rotation", tilt, 0.15)
	_answer.tween_property(_bell, "rotation", -tilt * 0.62, 0.32)
	_answer.tween_callback(SoundManager.play_home_bell.bind(true))
	_answer.tween_property(_bell, "rotation", tilt * 0.36, 0.30)
	_answer.tween_property(_bell, "rotation", -tilt * 0.15, 0.29)
	_answer.tween_property(_bell, "rotation", 0.0, 0.26)


func _process(delta: float) -> void:
	super._process(delta)
	_flurries.visible = TrailOptions.values.snow
	if _flurries.visible:
		_flurries.queue_redraw()


# One view per window. Crop at the sash, never paint over the timber.
func _draw_night(glass: Node2D) -> void:
	for frame: Rect2 in [Rect2(353, 166, 486, 438), Rect2(1694, 342, 112, 120)]:
		var large := frame.size.x > 200
		var sky := Vector2(219, 7) if large else Vector2(674, 81)
		var step := 1.36 if large else 1.95
		var sash := Rect2(572, 384, 20, 16) if large else Rect2(1741, 396, 10, 10)
		for x: Vector2 in [Vector2(frame.position.x, sash.position.x), Vector2(sash.end.x, frame.end.x)]:
			for y: Vector2 in [Vector2(frame.position.y, sash.position.y), Vector2(sash.end.y, frame.end.y)]:
				var pane := Rect2(x.x, y.x, x.y - x.x, y.y - y.x)
				var source := Rect2(sky + (pane.position - frame.position) * step, pane.size * step)
				glass.draw_texture_rect_region(Foothills.NIGHT, pane, source, Color(1, 1, 1, 0.94))


# Work in the painted backdrop's coordinates, behind both wooden mullions.
func _draw_glass() -> void:
	for pane: Rect2 in PANES:
		var large := pane.size.x > 200
		for i in (38 if large else 5):
			var x := fposmod(i * 141.7 + _map_elapsed * (5 + i % 7), pane.size.x)
			var y := fposmod(i * 63.1 + _map_elapsed * (29 + i % 19), pane.size.y)
			var point := pane.position + Vector2(x, y)
			if large and (absf(point.x - 584) < 14 or absf(point.y - 393) < 15):
				continue
			if not large and (absf(point.x - 1750) < 8 or absf(point.y - 403) < 8):
				continue
			_flurries.draw_circle(point, 1.0 + 0.38 * (i % 3), Color(0.94, 0.97, 1.0, 0.64), true, -1, true)


func _draw_joinery(c: Node2D) -> void:
	const TIMBER := Color("#442c26")
	const LIGHT := Color("#b8764b")
	c.draw_rect(Rect2(-16,818,1310,260),Color("#131822"))
	var timber: Texture2D = $Background.texture
	# Leave the action cue a clear strip of floor below the rider's skis.
	c.draw_texture_rect_region(timber, Rect2(0,818,1186,25), Rect2(0,796,1881,40))
	for x in [240, 400, 473, 551, 627, 946]:
		var y := 710 if x < 451 else (641 if x < 603 else 564)
		c.draw_texture_rect_region(timber, Rect2(x - 6, y, 12, 790 - y), Rect2(197,406,30,350))
		c.draw_line(Vector2(x - 5,y),Vector2(x - 5,789),LIGHT,1.5)
		var dx := 30 if x in [240,473,627] else -30
		c.draw_line(Vector2(x,y + 45),Vector2(x + dx,y + 8),TIMBER,7,true)
	for plank: Rect2 in [Rect2(219,710,202,14), Rect2(451,641,122,15), Rect2(603,564,370,17)]:
		c.draw_rect(Rect2(plank.position + Vector2.DOWN * 3, plank.size), Color("#100e1777"))
		c.draw_texture_rect_region(timber, plank, Rect2(293,615,594,36))
		for side in [plank.position.x + 9, plank.end.x - 9]:
			c.draw_circle(Vector2(side, plank.get_center().y), 1.5, TIMBER)
			c.draw_circle(Vector2(side, plank.get_center().y - 1), 1.0, LIGHT)
	for x in [615, 729, 844, 960]:
		c.draw_texture_rect_region(timber, Rect2(x - 4, 525, 8, 39), Rect2(198, 410, 26, 179))
	c.draw_texture_rect_region(timber, Rect2(604, 518, 368, 8), Rect2(312, 616, 548, 31))
	c.draw_line(Vector2(1042,790),Vector2(1165,790),Color("#fff2cf"),2,true)
