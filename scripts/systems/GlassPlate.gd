extends "res://scripts/systems/InteractionTarget.gd"

const ATLAS := preload("res://assets/generated/foregrounds/survey_camera.webp")
const CAMERA := Rect2(88, 10, 479, 590)
const BELL := Rect2(670, 4, 546, 595)
const SLIDE := Rect2(65, 678, 524, 526)
const SIGNAL := Rect2(741, 629, 431, 598)
const TRAIL := ["plate_post", "plate_ice", "plate_wind", "plate_forge", "plate_lune"]

# Old journals store IDs, never texture paths or image bytes.
const VIEWS := {
	"plate_wind": "spillway_sails",
	"plate_ice": "haul_gallery",
	"plate_post": "postal_sunrise",
	"plate_forge": "hollow_belfry",
	"furnace": "blue_bell_foundry",
	"plate_lune": "lunar_observatory",
	"home_negatives": "foothill_reunion",
}

var rider: CharacterBody2D
var entry: String
var title: String
var caption: String
var place: String
var camera: Sprite2D
var slide: Sprite2D

static func can_develop() -> bool:
	for plate in TRAIL:
		if not StoryLogManager.is_read(plate):
			return false
	return true

static func view_for(id: String) -> Texture2D:
	if preload("res://scripts/systems/BellChronicle.gd").postscribed(id):
		return load("res://assets/generated/backgrounds/saddle_reply.webp")
	if not VIEWS.has(id):
		return preload("res://scripts/patrol/SnowPrints.gd").develop(id)
	return load("res://assets/generated/backgrounds/%s.webp" % VIEWS[id])

static func icon() -> AtlasTexture:
	var crop := AtlasTexture.new()
	crop.atlas = ATLAS
	crop.region = SLIDE
	crop.filter_clip = true
	return crop

static func mount(parent: Node2D, region: Rect2, at: Vector2, height: float) -> Sprite2D:
	var object := Sprite2D.new()
	object.texture = ATLAS
	object.region_enabled = true
	object.region_rect = region
	object.region_filter_clip_enabled = true
	object.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	object.position = at
	object.offset = Vector2.UP * region.size.y * 0.5
	object.scale = Vector2.ONE * height / region.size.y
	parent.add_child(object)
	return object

func _init() -> void:
	var prompt := Label.new()
	prompt.name = "PromptLabel"
	add_child(prompt)
	collision_layer = 0
	collision_mask = 0
	z_index = -1

func _ready() -> void:
	add_to_group("story_point")
	camera = mount(self, CAMERA, Vector2.DOWN * 4, 116)
	slide = mount(self, SLIDE, Vector2(-18,-78), 38)
	slide.rotation = -0.1
	slide.visible = not StoryLogManager.is_read(entry)
	if not slide.visible: camera.self_modulate = Color("#acc3ce")
	prompt_label.text = "取片"

func is_unread() -> bool:
	return not StoryLogManager.is_read(entry)

func approach_radius() -> float:
	return 99.0 if is_instance_valid(rider) and is_unread() else 0.0

func can_focus() -> bool:
	return is_unread() and is_instance_valid(rider) and rider.is_on_floor() and not rider.is_traversing_depth() \
		and within_reach(rider, approach_radius())

func use_focused() -> void:
	if not can_focus(): return
	rider.reach_for_keepsake(global_position)
	if not StoryLogManager.record_entry(entry,title,caption,place,"底片"): return
	SoundManager.play_narrative_chime()
	if can_develop() and not GameManager.has_story_flag("aurora_homecoming"):
		var hud := get_tree().current_scene.get_node_or_null("HUD")
		if hud: hud.show_echo("五张底片叠在一起，雪峰上露出一道断冠。", place)
	var draw_out := create_tween().set_trans(Tween.TRANS_SINE)
	draw_out.tween_property(slide,"position:y",-148.0,0.31).set_ease(Tween.EASE_OUT)
	draw_out.parallel().tween_property(slide,"scale",slide.scale*1.75,0.31)
	draw_out.parallel().tween_property(slide,"rotation",0.14,0.41)
	draw_out.tween_interval(0.25)
	draw_out.tween_property(slide,"modulate:a",0.0,0.27)
	draw_out.parallel().tween_property(camera,"self_modulate",Color("#acc3ce"),0.27)
	draw_out.tween_callback(slide.hide)
