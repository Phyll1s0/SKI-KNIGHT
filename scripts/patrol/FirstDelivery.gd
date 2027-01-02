extends "res://scripts/systems/InteractionTarget.gd"

# On the short run the skier keeps the sled through the mail gate. The
# upper bridge is a chance to carry a reply, never a lock on the low run.
const Land := preload("res://scripts/patrol/Relief.gd")
const Timber := preload("res://scripts/patrol/Timber.gd")
const Harness := preload("res://scripts/patrol/MailHarness.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Post := preload("res://scripts/patrol/SwallowPost.gd")
const Bird := preload("res://scripts/effects/PaperSwallow.gd")
const ATLAS := preload("res://assets/generated/animation/mail_keeper.png")
const FRAMES := [Rect2(149, 8, 500, 705), Rect2(748, 8, 557, 705), Rect2(1454, 8, 610, 705)]
const PINS := [174, 284, 350]
const DOCK := 159.0
const REPLY := "post_ice_reply"
const HIGH := "post_bridge_return"
var _side: Node2D
var _rider: CharacterBody2D
var _relay: Node2D
var _wagon: Sprite2D
var _rope: Harness
var _clerk: Sprite2D
var _paper := Bird.new()
var _envelope: Sprite2D
var _rail: PackedVector2Array
var _launch := Vector2.ZERO
var _age := 0.0
var _raised := false
var _clock := 0.0


static func underway() -> bool:
	return GameManager.has_story_flag("post_sled_on_pass") and not GameManager.has_story_flag("post_sled_delivered")


static func install(side, relay: Node2D) -> void:
	var keeper := new()
	keeper.name = "Postmistress"
	keeper._rider = side.rider
	keeper._side = side
	keeper._relay = relay
	keeper.position = Land.foot(side.ground, relay.position.x + DOCK)
	keeper.approach_name = "收信人"
	keeper.collision_layer = 0
	keeper.collision_mask = 0
	var label := Label.new()
	label.name = "PromptLabel"
	keeper.add_child(label)
	side.add_child(keeper)


func _ready() -> void:
	_clerk = Sprite2D.new()
	_clerk.texture = ATLAS
	_clerk.region_enabled = true
	_clerk.region_filter_clip_enabled = true
	_clerk.centered = false
	_clerk.scale = Vector2.ONE * 83.0 / 705.0
	_clerk.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_clerk.z_index = -1
	add_child(_clerk)
	_rail = _side.route.run.banks[-1]
	_launch = Land.foot(_rail, 20465)
	var rack := Timber.plant(_side, Timber.RACK, _launch, 86)
	rack.rotation = (Land.foot(_rail, _launch.x + 40) - Land.foot(_rail, _launch.x - 40)).angle()
	_envelope = Goods.at(_side, Goods.LETTERS, _launch - Vector2(10, 41), 43, -1)
	_paper.z_index = 2
	_paper.hide()
	_side.add_child(_paper)
	if underway():
		_relay.hide()
		_relay.set_physics_process(false)
		_wagon = Timber.mail_sled(_side, Vector2.ZERO, false)
		var at: Vector2 = _side.to_local(_rider.global_position)
		_seat(at.x - Harness.REACH)
		_rope = Harness.new()
		_rope.attach(_side, _wagon)
	_update_clerk()


func _pose(index: int) -> void:
	_clerk.region_rect = FRAMES[index]
	_clerk.offset = Vector2(-PINS[index], -691)


func _has_letter() -> bool:
	return GameManager.has_story_flag(HIGH) or Post.stamps() > 0


func _update_clerk() -> void:
	var replied := GameManager.has_story_flag(REPLY)
	_envelope.visible = not replied and not GameManager.has_story_flag(HIGH)
	var waiting := not replied and _has_letter()
	prompt_label.text = "交邮橇" if _rope else ("送信" if waiting else "和收信人说话")
	_pose(1 if waiting else 0)


func _seat(x: float) -> void:
	var near := clampf(x, 138, _relay.position.x)
	_wagon.position = Land.foot(_side.ground, near) + Vector2.DOWN * 4
	_wagon.rotation = _side._pitch(near, 52)


func _arrive() -> void:
	if _rope:
		_rope.hide()
		_rope.queue_free()
		_rope = null
		# Hand the load over where the runners actually stopped. The
		# player can talk from either side of the keeper's loading bay.
		_relay.position = Land.foot(_side.ground, _wagon.position.x)
		_relay.rotation = _side._pitch(_wagon.position.x, 52) - _relay._sled.rotation
		_wagon.hide()
		_wagon.queue_free()
		_wagon = null
		_relay.show()
		GameManager.set_story_flag("post_sled_delivered")
		_relay.receive()
		SoundManager.play_home_bell(false)
	if _has_letter() and not GameManager.has_story_flag(REPLY):
		GameManager.set_story_flag(REPLY)
		_age = 0.001
		_rider.warm_runners()
		SoundManager.play_page()
	_side.world.make_camp(global_position + Vector2.UP * 26)
	SaveSystem.save()
	_update_clerk()


func can_focus() -> bool:
	if not is_instance_valid(_rider) or not _rider.is_on_floor():
		return false
	var gap := _rider.global_position - global_position
	return absf(gap.y + 24) < 67 and absf(gap.x) < 138 and within_reach(_rider, 158)


func use_focused() -> void:
	if not can_focus(): return
	if _rope or (_has_letter() and not GameManager.has_story_flag(REPLY)):
		_arrive()
	var text := "往右过红绸门，就到冰川了。\n回头看，断桥上的信架还有封信。捎来好吗？"
	if GameManager.has_story_flag(REPLY):
		text = "你的信我收到了。再往右走，过门就是冰川。\n上游来水后，跟着分流塔的金鳟起跳。它会托你滑过碎冰。"
	read_aloud(_rider, "收信人", text)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider) or _rider._is_dead or _rider.is_traversing_depth():
		return
	var here: Vector2 = _side.to_local(_rider.global_position)
	var foot := here + Vector2.DOWN * 24
	if _rope:
		var step := _rope.follow(_wagon, here, dt)
		_seat(_wagon.position.x + step)
		_rope.trace_snow(_wagon, dt, step)
		_rope.visible = absf(_wagon.position.x - here.x) < Harness.REACH + 10
		_rope.update_rope(_wagon, here)
		# The hitch catches at the timber post even if the player missed
		# the prompt while skiing. A stationary rope cannot do this.
		if _wagon.position.x >= _relay.position.x - 1.0 and here.x >= position.x and step > 0:
			_arrive()
	if _envelope.visible:
		if _rider.velocity.x > 0.0 and _rider.is_on_floor():
			var span: PackedVector2Array = _side.route.run.banks[0]
			if foot.x > 18060 and foot.x < span[0].x:
				_side.world.lesson.fork(self, "jump", "按住跳上断桥取信")
			elif foot.x > span[-1].x - 430 and foot.x <= span[-1].x \
					and absf(Land.foot(span, foot.x).y - foot.y) < 10:
				_side.world.lesson.fork(self, "jump", "按住跳过桥缝")
		if absf(foot.x - _launch.x) < 87 and _rider.is_on_floor() \
				and absf(Land.foot(_rail, foot.x).y - foot.y) < 9:
			GameManager.set_story_flag(HIGH)
			_update_clerk()
			_rider.warm_runners()
			SoundManager.play_clasp()
			SaveSystem.save()
	_clock += dt
	_clerk.position.y = 2.0 * sin(2.45 * _clock)
	if _age > 0.0:
		_age += dt
		_pose(2 if _age < 0.59 else 0)
		if _age > 0.59:
			_paper.show()
			var t := _age - 0.59
			_paper.scale = Vector2(-0.54, 0.54) * minf(1.0, t * 4 + 0.42)
			_paper.pose(position + Vector2(-30 - 250 * t, -78 - 134 * t - 19 * sin(t * 4)), t * 21, 0.22)
		if _age > 3.4:
			_age = 0.0
			_paper.hide()
