extends Node2D

const Timber := preload("res://scripts/patrol/Timber.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Medicine := preload("res://scripts/patrol/PineMedicine.gd")
const SHEET := "res://assets/generated/foregrounds/post_relay.webp"
const FRAME := Rect2(73, 1, 496, 608)
const BAG := Rect2(663, 9, 524, 601)
const STANDARD := Rect2(40, 622, 563, 628)
const LEGS := ["post_incline", "forage", "wind_fir"]
const RECEIPT := "白信坡那辆红橇上，三个袋口都用绿线缝过。\n翻到药签背面，三个不同的笔迹，都写着「收到了」。"

var _rider: CharacterBody2D
var _bag: Sprite2D
var _sled: Sprite2D
var _leg: String


static func icon() -> Texture2D:
	var image := AtlasTexture.new()
	image.atlas = load(SHEET)
	image.region = BAG
	image.filter_clip = true
	return image


static func carried() -> int:
	var count := 0
	for leg in LEGS:
		if GameManager.has_story_flag("mail_lifted_" + leg) and not GameManager.has_story_flag("mail_sent_" + leg):
			count += 1
	return count


static func add_receipt() -> void:
	for leg in LEGS:
		if not GameManager.has_story_flag("mail_sent_" + leg): return
	StoryLogManager.add_postscript("undelivered_mail", RECEIPT)


func _ready() -> void:
	var hill := get_parent()
	var route: Dictionary = hill.route
	_rider = hill.rider
	_leg = route.id
	if route.has("outgoing"):
		position = route.outgoing
		_sled = Timber.mail_sled(self, Vector2.DOWN * 4, false)
		_sled.rotation = hill._pitch(position.x, 87)
		for leg in LEGS:
			if GameManager.has_story_flag("mail_sent_" + leg): _load_bag(leg, false)
		if GameManager.has_story_flag(EquipmentManager.PINE_WAX):
			Medicine.cargo(self, _sled.rotation)
		set_physics_process(carried() > 0 or Medicine.waiting())
		return
	position = route.pouch
	var road: PackedVector2Array = hill._support(position)
	var foot := _piece(FRAME, Vector2(0, 4), 132)
	foot.rotation = (Land.foot(road, position.x + 37) - Land.foot(road, position.x - 37)).angle()
	var cloth := _piece(STANDARD, route.standard - position + Vector2(18, 5), 104)
	cloth.offset.x = 144
	if GameManager.has_story_flag("mail_lifted_" + _leg):
		set_physics_process(false)
		return
	_bag = _piece(BAG, foot.position + Vector2(0, -57).rotated(foot.rotation), 45)
	_bag.rotation = foot.rotation


func _piece(cut: Rect2, at: Vector2, height: float) -> Sprite2D:
	var item := Sprite2D.new()
	item.texture = load(SHEET)
	item.region_enabled = true
	item.region_filter_clip_enabled = true
	item.region_rect = cut
	item.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	item.scale = Vector2.ONE * height / cut.size.y
	item.offset.y = -cut.size.y * 0.5
	item.position = at
	item.z_index = -2
	add_child(item)
	return item


func _physics_process(_dt: float) -> void:
	if not is_instance_valid(_rider) or _rider._is_dead or _rider.is_traversing_depth(): return
	var gap := _rider.global_position - global_position
	if absf(gap.x) > 66 or gap.y < -104 or gap.y > -4: return
	set_physics_process(false)
	if _sled:
		receive()
	else:
		GameManager.set_story_flag("mail_lifted_" + _leg)
		SoundManager.play_pipe(LEGS.find(_leg))
		var lift := create_tween()
		lift.tween_method(_catch.bind(_bag.position), 0.0, 1.0, 0.33)
		lift.tween_callback(_bag.queue_free)
	# The rack is on surveyed snow even if the handoff happens mid-jump.
	get_parent().world.make_camp(global_position + Vector2.UP * 30)
	SaveSystem.save()


func receive() -> void:
	_deliver()
	Medicine.deliver(self, _sled.rotation)


func _catch(t: float, start: Vector2) -> void:
	var end := to_local(_rider.global_position) + Vector2(-14 * _rider._facing, -9)
	_bag.position = start.lerp(end, smoothstep(0, 1, t)) + Vector2.UP * sin(t * PI) * 32
	_bag.modulate.a = 1.0 - smoothstep(0.64, 1, t)


func _deliver() -> void:
	var delivered := 0
	for leg in LEGS:
		if GameManager.has_story_flag("mail_sent_" + leg) or not GameManager.has_story_flag("mail_lifted_" + leg):
			continue
		GameManager.set_story_flag("mail_sent_" + leg)
		_load_bag(leg, true)
		delivered += 1
	if delivered == 0: return
	GameManager.heal(delivered * 3)
	_rider.hp = GameManager.player_hp
	SoundManager.play_home_bell(true)
	add_receipt()


func _load_bag(leg: String, animate: bool) -> void:
	var slot := LEGS.find(leg)
	var rest := Vector2(-21 + slot * 32, -61).rotated(_sled.rotation)
	var bag := _piece(BAG, rest, 41)
	bag.rotation = _sled.rotation + (slot - 1) * 0.09
	bag.z_index = -3
	if animate:
		bag.position.y -= 66
		bag.modulate.a = 0.0
		var drop := create_tween()
		drop.tween_interval(slot * 0.046)
		drop.tween_property(bag, "modulate:a", 1.0, 0.11)
		drop.parallel().tween_property(bag, "position", rest, 0.31).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
