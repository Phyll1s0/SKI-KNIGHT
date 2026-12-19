extends Node2D

# The two places from the last journal spread frame the original letter.
const BOWL := preload("res://assets/generated/foregrounds/home_bowl.webp")
const BRONZE := preload("res://assets/generated/foregrounds/training_bell_foreground.png")
const PLACES := [256.0, 380.0]
const Fate := preload("res://scripts/systems/SummitFate.gd")
const Relic := preload("res://scripts/systems/Heirloom.gd")
const Plate := preload("res://scripts/systems/GlassPlate.gd")
const Reunion := preload("res://scripts/systems/HearthReunion.gd")
const WELCOME := [
	"",
	"炉上的汤还冒着热气。这回，两只碗都是满的。",
	"窗框那根红绳绷得直直的，一路连向山腰五盏亮着的灯。",
	"白夜散尽了。极光正落在窗格上，五张旧底片晾在炉边，木架相机已经对准了门外。"
]
const EXPOSURE := "镜头里没见师父。门边的红围巾还在晃。\n第六张，轮到我按快门了。\n极光照着新雪，窗上蒙着一层薄雾。\n底片晾干，我才看清，那两只热气腾腾的碗，\n一只也没搁在桌上。"
var _steam := 0.0
var _bells: Array[Sprite2D] = []
var _shutter: Tween
var _camera: Sprite2D
var _scarf: Sprite2D
var _mentor: Reunion
@onready var _hud = $"../HUD"

func _ready() -> void:
	var homecoming := GameManager.has_story_flag(Fate.HOME)
	name = "Supper" if homecoming else "Breakfast"
	z_index = -3
	texture_filter = TEXTURE_FILTER_LINEAR
	for x in PLACES:
		var bowl := Sprite2D.new()
		bowl.name = "Bowl%d" % x
		bowl.texture = BOWL
		bowl.scale = Vector2.ONE * 0.18
		bowl.position = Vector2(x, 702)
		bowl.flip_h = x > 318
		add_child(bowl)
	if not homecoming:
		return
	var soup = Relic.place(self,"TwoBowls",Vector2(252,729),"察看",
		_echo.bind("两只粗陶碗并排摆在桌心，碗沿都烫手。勺柄一左一右，刚好够着两把椅子。"))
	soup.countertop = $"../Table"
	# The letter between the bowls must win focus from either direction.
	soup.reach = 62.0
	var tier := Fate.ending()
	_mentor = Reunion.new()
	_mentor.name = "HearthReunion"
	add_child(_mentor)
	if tier == Fate.Tier.DAWN:
		_hang_bell(264,512,Color("#603828"))
		_hang_bell(483,482,Color("#b32b1d"))
	else:
		_duty_board(tier == Fate.Tier.AURORA)
	if tier == Fate.Tier.AURORA:
		_camera = Plate.mount(self,Plate.CAMERA,Vector2(570,792),115)
		Relic.place(self,"Shutter",Vector2(570,752),"留影",_take_picture)
		_scarf = Relic.prop(self,Relic.SCARF,Reunion.HOOK,84)
		_scarf.offset.y = _scarf.region_rect.size.y * 0.5
		_scarf.name = "DoorScarf"
		_scarf.visible = GameManager.has_story_flag(Fate.PRINT) and not GameManager.has_story_flag(Fate.SCARF)
		GameManager.story_flag_changed.connect(_on_flag_changed)
	StoryLogManager.entry_read.connect(_book.unbind(1))
	_book()
	_greet.call_deferred(tier)

func _on_flag_changed(flag: String, worn: bool) -> void:
	if flag == Fate.SCARF:
		_scarf.visible = GameManager.has_story_flag(Fate.PRINT) and not worn


func _echo(line: String) -> void:
	_hud.show_echo(line, "山脚小屋")


func _greet(tier: int) -> void:
	if SceneManager.is_transitioning():
		await SceneManager.scene_transition_finished
	else:
		await get_tree().process_frame
	var flag := "hearth_greeting_%d" % tier
	if get_tree().current_scene == get_parent() and not GameManager.has_story_flag(flag):
		GameManager.set_story_flag(flag)
		_echo(WELCOME[tier])
		SaveSystem.save()


func _book() -> void:
	if has_node("Colophon") or not Fate.Book.complete():
		return
	const Studies := preload("res://scripts/ui/KeepsakeSpread.gd")
	var page := Sprite2D.new()
	page.texture = Studies.STUDIES
	page.region_enabled = true
	page.region_rect = Studies.CUTS.highland_survey_fieldbook
	page.region_filter_clip_enabled = true
	page.position = Vector2(398,692)
	page.scale = Vector2(0.14,0.12)
	add_child(page)
	var journal = Relic.place(self,"Colophon",Vector2(410,727),"翻开",func():
		var reader := get_tree().get_first_node_in_group("story_log_ui")
		if reader: reader.open_colophon()
	)
	journal.countertop = $"../Table"
	journal.reach = 62.0


func _duty_board(developed: bool) -> void:
	Relic.prop(self,Relic.DUTY,Vector2(700,716),120)
	Relic.place(self,"RollCall",Vector2(700,736),"细看",
		_echo.bind("值班表的格子画得宽宽的。铁匠铺、邮站、山脚小屋，每行后头都按了枚还带体温的指印。"))
	var cord := Line2D.new()
	cord.width = 2.7
	cord.default_color = Color("#b64432")
	cord.antialiased = true
	cord.add_point(Vector2(222,405))
	add_child(cord)
	for i in 5:
		var x := 254 + 58 * i
		cord.add_point(Vector2(x,405))
		_hang_bell(x,450+absf(i-2)*19,cord.default_color)
		if developed:
			var slide := Plate.mount(self,Plate.SLIDE,Vector2(x,434),27)
			slide.rotation = 0.05 if i%2 else -0.07
	cord.add_point(Vector2(522,405))


func _take_picture() -> void:
	if _mentor.busy() or (_shutter and _shutter.is_running()):
		return
	var first := not GameManager.has_story_flag(Fate.PRINT)
	# Let the real shutter, not the earlier autosave, expose the plate.
	add_to_group("story_echo")
	var retake := StoryLogManager.is_read("home_negatives")
	if retake:
		StoryLogManager.revise_body("home_negatives",EXPOSURE)
	else:
		StoryLogManager.record_entry("home_negatives","第六张底片",EXPOSURE,"山脚小屋","底片",false,false)
	GameManager.set_story_flag(Fate.PRINT)
	SaveSystem.save()
	$"../Player".reach_for_keepsake(_camera.global_position)
	_shutter = create_tween()
	_mentor.step_out(_shutter, _scarf)
	_shutter.tween_callback(_expose.bind(retake))
	_shutter.tween_property(_camera,"modulate",Color(2.2,2.0,1.6),0.065)
	_shutter.tween_property(_camera,"modulate",Color.WHITE,0.25)
	StoryLogManager.moon_song.reply(_shutter,_chime)
	if first:
		# The reward waits for the print, not the other way around.
		var notice := create_tween()
		notice.tween_interval(4.02)
		const Wrap := preload("res://scripts/player/NorthScarf.gd")
		notice.tween_callback(NotificationManager.show_item_acquired.bind("北岭红围巾", "", "", Wrap.icon()))

func _expose(retake: bool) -> void:
	remove_from_group("story_echo")
	SoundManager.play_narrative_chime()
	# The first exposure already shows the image and its caption in the margin.
	if retake:
		_hud.show_echo(EXPOSURE.get_slice("\n", 0)
				if _scarf.visible else "门外那行新脚印，倒是拍得很清楚。","第六张底片")


func _chime(index: int) -> void:
	var bell := _bells[index]
	var chime := create_tween()
	chime.tween_property(bell,"rotation",0.37,0.09)
	chime.parallel().tween_property(bell,"modulate",Color(1.8,2.4,2.6),0.09)
	chime.tween_property(bell,"rotation",-0.18,0.24)
	chime.tween_property(bell,"rotation",0.0,0.23)
	chime.parallel().tween_property(bell,"modulate",Color.WHITE,0.23)


func _hang_bell(x: float, y: float, color: Color) -> void:
	var rope := Line2D.new()
	rope.points = PackedVector2Array([Vector2(x, 405), Vector2(x, y)])
	rope.width = 2.5
	rope.default_color = color
	rope.antialiased = true
	add_child(rope)
	var bell := Sprite2D.new()
	bell.texture = BRONZE
	bell.region_enabled = true
	bell.region_rect = Rect2(256, 105, 62, 111)
	bell.region_filter_clip_enabled = true
	bell.scale = Vector2.ONE * 0.39
	bell.position = Vector2(x, y + 13)
	add_child(bell)
	_bells.append(bell)

func _process(delta: float) -> void:
	_steam += delta
	queue_redraw()

func _draw() -> void:
	for x in PLACES:
		for offset in [-5, 5]:
			var prev := Vector2(x + offset, 695)
			for i in range(1, 13):
				var t := i / 12.0
				var curl := sin(t * 7 - _steam * 1.6 + x + offset)
				var point := Vector2(x + offset + curl * (1 + 4 * t), 695 - t * (39 + 5 * sin(_steam + x)))
				draw_line(prev, point, Color(1.0, 0.96, 0.83, 0.22 * (1 - t)), 1.6 + t, true)
				prev = point
