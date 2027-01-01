extends Control

const DAWN := preload("res://assets/generated/cg/final_boss_remnant_cg.png")
const PASS := preload("res://assets/generated/cg/five_station_dawn.webp")
const REUNION := preload("res://assets/generated/backgrounds/foothill_reunion.webp")
const Fate := preload("res://scripts/systems/SummitFate.gd")
const Ink := preload("res://scripts/ui/SummitUI.gd")
const Folio := preload("res://scripts/ui/FieldFolio.gd")
const Art := preload("res://scripts/ui/ChronicleArt.gd")
const Lantern := preload("res://scripts/systems/PassLantern.gd")
var _seals: Control


func _ready() -> void:
	GameManager.game_completed.connect(_on_game_completed)
	$Dawn.texture = DAWN
	Ink.heading($VBox/Title, 54)
	Ink.style_button($VBox/EpilogueBtn)
	Ink.style_button($VBox/MenuBtn)


func _compose(tier: Fate.Tier) -> void:
	$Dawn.material = null
	match tier:
		Fate.Tier.LAMPS:
			$Dawn.texture = PASS
			Ink.set_title($VBox/Title, "灯火连山")
			$VBox/Sub.text = "五站灯火一路亮到山口，\n两道鞍口同时回了铃。"
			$VBox/EndingText.text = "铁匠铺的小伙计系好了牵绳，\n邮站的姑娘盖下第一枚早戳。\n炉边那根红绳轻轻一抖，\n这回，整条山路都听见了。"
			var dusk := ShaderMaterial.new()
			dusk.shader = preload("res://scripts/effects/PassLights.gdshader")
			$Dawn.material = dusk
			create_tween().tween_method(func(t: float): dusk.set_shader_parameter("reply", t), -0.1, 1.1, 3.2)
		Fate.Tier.AURORA:
			$Dawn.texture = REUNION
			Ink.set_title($VBox/Title, "第六张底片")
			$VBox/Sub.text = "白夜散尽了。极光落进山脚的窗子，\n第一辆药橇滑出了新痕。"
			$VBox/EndingText.text = "五张旧底片并排晾在炉火边。\n我支好木架，给师父留了个位置。\n今晚，整座山都不用再有人独守到天亮。"
		_:
			$Dawn.texture = DAWN
			Ink.set_title($VBox/Title, "第一束晨光")
			$VBox/Sub.text = "霜冠落进了深雪。天刚亮，\n第一辆药橇已经过了山口。"
			$VBox/EndingText.text = "我把岚爪交还的牵绳系上第二辆药橇。\n炉边摆着两只碗。\n这回，师父不用再一个人去顶风口了。"
	_stamp(tier)


func _stamp(tier: Fate.Tier) -> void:
	if _seals:
		_seals.free()
	_seals = Control.new()
	_seals.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_seals)
	_seals.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	_seals.size = Vector2(365, 78)
	_seals.position = size - _seals.size - Vector2(24, 23)
	var lamp := AtlasTexture.new()
	lamp.atlas = Lantern.PLATE
	lamp.region = Lantern.BRASS
	var images := [lamp, Art.piece(Art.THREAD), Fate.Plates.icon()]
	var totals := [Fate.Stations.FLAGS.size(), Fate.Book.VOLUMES.size(), Fate.Plates.TRAIL.size()]
	var counts := [Fate.Stations.FLAGS.filter(GameManager.has_story_flag).size(),
		range(totals[1]).filter(Fate.Book.ready).size(), Fate.Plates.TRAIL.filter(StoryLogManager.is_read).size()]
	var wash := GradientTexture2D.new()
	wash.gradient = Gradient.new()
	wash.gradient.offsets = PackedFloat32Array([0, 0.12, 0.88, 1])
	wash.gradient.colors = PackedColorArray([Color("#06151a00"), Color("#06151aaa"), Color("#06151aaa"), Color("#06151a00")])
	Folio.image(_seals, wash, Rect2(Vector2.ZERO, _seals.size)).stretch_mode = TextureRect.STRETCH_SCALE
	for i in images.size():
		var x := 18 + 112 * i
		Folio.image(_seals, images[i], Rect2(x, 16, 43, 44))
		var count := Folio.label(_seals, "%d / %d" % [counts[i], totals[i]], Rect2(x + 50, 15, 60, 45), 18, Ink.IVORY)
		count.add_theme_constant_override("outline_size", 4)
		count.add_theme_color_override("font_outline_color", Color("#06151a"))
	if tier != Fate.Tier.AURORA:
		Folio.image(_seals, Fate.Plates.icon(), Rect2(333, 16, 22, 24)).modulate = Color("#8798a58f")
	_seals.modulate.a = 0
	create_tween().tween_property(_seals, "modulate:a", 0.9, 1.1).set_delay(1.2)


func _on_game_completed() -> void:
	add_to_group("victory_sequence")
	await get_tree().create_timer(0.45, true).timeout
	get_tree().paused = true
	# The departing map owns this HUD. Cover its room title, snow and gauges
	# until the scene transition replaces it, but stay below the global fade.
	get_parent().layer = 90
	move_to_front()
	_compose(Fate.ending())
	$Dawn.modulate.a = 0.36
	show()
	$VBox/EpilogueBtn.grab_focus()
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).tween_property(
		$Dawn, "modulate:a", 1.0, 2.2)


func _on_main_menu_pressed() -> void:
	# The slot picker only reads disk. Keep the epilogue available while
	# the finish is still in memory, including during a paused retry.
	if not SaveSystem.flush_pending():
		var menu: Button = $VBox/MenuBtn
		if not SaveSystem.save_recovered.is_connected(_restore_menu):
			SaveSystem.save_recovered.connect(_restore_menu.bind(menu.text), CONNECT_ONE_SHOT)
		menu.text = "未能存档　重试"
		menu.grab_focus()
		return
	SceneManager.go_to("res://scenes/ui/MainMenu.tscn")


func _restore_menu(caption: String) -> void:
	$VBox/MenuBtn.text = caption


func _on_epilogue_pressed() -> void:
	SceneManager.go_to("res://scenes/maps/EndingVillage.tscn")
