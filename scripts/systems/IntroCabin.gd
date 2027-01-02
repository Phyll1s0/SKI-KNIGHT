extends "res://scripts/systems/BaseMap.gd"

const Foothills := preload("res://scripts/systems/FoothillVista.gd")
const JOINERY := preload("res://assets/generated/foregrounds/hearth_joinery.webp")
const Lantern := preload("res://scripts/systems/PassLantern.gd")
const PANES := [Rect2(357, 170, 478, 427), Rect2(1699, 318, 102, 140)]
@onready var _flurries := Node2D.new()
@onready var _bell: Area2D = $PracticeBell
var _answer: Tween
const Relic := preload("res://scripts/systems/Heirloom.gd")
var _chimes: Array[Sprite2D] = []

func _ready() -> void:
	super._ready()
	var homecoming := GameManager.has_story_flag("descent_homecoming_complete")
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
	for bell in Relic.BELLS:
		if not GameManager.has_story_flag(bell.flag):
			continue
		var chime := $PracticeBell/Bronze.duplicate() as Sprite2D
		chime.name = bell.flag
		chime.position = Vector2(bell.x, bell.y)
		chime.scale = Vector2.ONE * (0.37 - _chimes.size() * 0.045)
		chime.set_meta("note", bell.note)
		_bell.add_child(chime)
		_chimes.append(chime)
	$Player/AttackArea.area_entered.connect(_touch_bell)
	$Player/Camera2D.offset.y = 0
	$Player/Camera2D.limit_top = 294
	$DoorPortal.hide()
	$SavePointStart/TrailProp.hide()
	var lamp := Sprite2D.new()
	lamp.name = "HearthLamp"
	Lantern.fit(lamp, Lantern.PENDANT, 124, Vector2(158, 0))
	lamp.position = Vector2($SavePointStart.position.x, 534)
	lamp.z_index = -2
	add_child(lamp)
	Lantern.spill(self, lamp.position + Lantern.glass(lamp)*lamp.scale, Vector2(178,224), Lantern.AMBER, 0.38, -10, -3)
	$MapLoft.z_index = -2
	$LoftStep.z_index = -2
	var scenery := Node2D.new()
	scenery.name = "Joinery"
	scenery.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	scenery.z_index = -4
	scenery.draw.connect(_draw_joinery.bind(scenery))
	add_child(scenery)
	preload("res://scripts/systems/LoftPortrait.gd").hang(self)
	if homecoming:
		Lantern.spill(self, Vector2(293, 702), Vector2(346, 163), Lantern.AMBER, 0.34, -10, -3)

func _draw_cord() -> void:
	for chime in _chimes:
		_bell.draw_line(Vector2.ZERO, chime.position, Color("#9c553c"), 2, true)
	_bell.draw_line(Vector2.ZERO, Vector2(0, 134), Color("#231515"), 4, true)
	_bell.draw_line(Vector2(-0.6, 1), Vector2(-0.6, 134), Color("#a13d29"), 2, true)
	for turn in range(3, 134, 5):
		_bell.draw_line(Vector2(-1.4, turn), Vector2(0.6, turn + 1.5), Color("#e69558aa"), 1, true)
	_bell.draw_circle(Vector2.ZERO, 5, Color("#251810"), true, -1, true)
	_bell.draw_circle(Vector2(-1, -1), 2.6, Color("#b57439"), true, -1, true)


func _touch_bell(area: Area2D) -> void:
	if area != _bell or (_answer and _answer.is_running()):
		return
	if has_node("Supper") and not GameManager.has_story_flag("cabin_bell_answered"):
		GameManager.set_story_flag("cabin_bell_answered")
		$HUD.show_echo("头一声落进屋里，第二声顺着窗缝滑向了山口。", "山脚小屋")
		SaveSystem.save()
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
	for chime in _chimes:
		_answer.tween_callback(_ring.bind(chime)).set_delay(0.26)


func _ring(chime: Sprite2D) -> void:
	SoundManager.play_pipe_note(chime.get_meta("note"))
	var sway := chime.create_tween()
	sway.tween_property(chime, "rotation", 0.33, 0.1)
	sway.tween_property(chime, "rotation", -0.15, 0.21)
	sway.tween_property(chime, "rotation", 0.0, 0.25)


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
	var timber: Texture2D = $Background.texture
	c.draw_texture_rect_region(timber, Rect2(0, 818, 1186, 25), Rect2(0, 796, 1881, 40))
	var floor_y: float = $Floor.position.y - $Floor/CollisionShape2D.shape.size.y * 0.5
	var top: Vector2 = $Table/CollisionShape2D.shape.size
	_furnish(c, $Table.position - top * 0.5, top.x, floor_y, Rect2(1001, 121, 523, 187), 13)
	_furnish(c, $LoftStep.position, $LoftStep.profile[-1].x, floor_y, Rect2(1101, 363, 308, 465), 6)
	_furnish(c, $MapLoft.position, $MapLoft.profile[-1].x, floor_y, Rect2(8, 86, 962, 844), 182)
	c.draw_texture_rect_region(JOINERY, Rect2(1040, floor_y - 5, 124, 9), Rect2(990, 880, 530, 44))


# Pin the usable top to the collision surface, leaving the rail above it.
func _furnish(c: Node2D, top: Vector2, span: float, floor_y: float, cell: Rect2, rail: float) -> void:
	var scale_y := (floor_y + 1.0 - top.y) / (cell.size.y - rail)
	var target := Rect2(top - Vector2.DOWN * rail * scale_y, Vector2(span, cell.size.y * scale_y))
	c.draw_texture_rect_region(JOINERY, Rect2(target.position + Vector2(4, 3), target.size),
			cell, Color("#120d195c"))
	c.draw_texture_rect_region(JOINERY, target, cell)
