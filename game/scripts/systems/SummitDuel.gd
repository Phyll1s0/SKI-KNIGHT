extends Node

# The broken crown, not a second quest menu, is the challenge selector.
const Fate := preload("res://scripts/systems/SummitFate.gd")
const Relic := preload("res://scripts/systems/Heirloom.gd")
const King := preload("res://scenes/enemies/SnowKing.tscn")
const Echo := preload("res://scripts/enemies/WhiteNightEcho.gd")
const Hall := preload("res://scripts/systems/KeeperChamber.gd")
const Ice := preload("res://scripts/enemies/IceBall.gd")
const FLOOR_Y := Hall.THRESHOLD.y
var crown: Relic
var peak
var guide: Sprite2D
var shadow: Echo
var active := false
var _returning := false


func _ready() -> void:
	peak = get_parent()
	crown = Relic.place(peak, "BrokenCrown", Vector2(3460,FLOOR_Y-14), "再试一程", _challenge)
	crown.z_index = -1
	Relic.prop(crown, Relic.CROWN, Vector2.DOWN*23, 55)
	crown.visible = GameManager.has_story_flag("final_boss_defeated")
	if GameManager.has_story_flag(Fate.CLEAR):
		peak.get_node("KeeperChamber").open_sky(true, true)


func _challenge() -> void:
	if active or not crown.visible or not GameManager.has_story_flag("final_boss_defeated"):
		return
	if GameManager.has_story_flag(Fate.RIFT):
		retry()
		return
	_seal()
	_returning = true
	var king = King.instantiate()
	king.name = "SnowKingBoss"
	king.position = Vector2(3980,FLOOR_Y-64)
	king.arena_min_x = Hall.BOUNDS.position.x + 60
	king.arena_max_x = Hall.BOUNDS.end.x - 60
	peak._snow_king = king
	peak.add_child(king)
	king.defeated.connect(after_crown, CONNECT_ONE_SHOT)
	var line := "她拔出插在雪里的旧剑：「又上来了？好，让我看看这回停得稳不稳。」"
	if Fate.qualified() >= Fate.Tier.LAMPS:
		line = "「信都拼齐了，五站灯也全亮了？那这回，我用老队长的手试你一程。」"
	peak.get_node("HUD").show_echo(line, "师父")
	king.play_narrative_intro_pose()


func _seal() -> void:
	active = true
	crown.hide()
	peak.get_node("CourtReturn").rider = null
	peak.get_node("CourtReturn").mouth.set_barred(true)


func _release() -> void:
	active = false
	peak.get_node("CourtReturn").rider = peak._player
	peak.get_node("CourtReturn").mouth.set_barred(false)
	# Do not let a buffered interaction restart a just-finished encounter.
	create_tween().tween_callback(crown.show).set_delay(2.5)


func after_crown() -> void:
	var tier := Fate.crown_broken()
	# No late snowball can land during the handover or follow the rider out.
	for child in peak.get_children():
		if child is Ice and Hall.BOUNDS.has_point(child.global_position):
			child.queue_free()
	if tier == Fate.Tier.AURORA:
		_seal()
		if _returning:
			_rift(false)
		else:
			create_tween().tween_callback(_rift.bind(false)).set_delay(3.1)
	else:
		_release()
		if _returning:
			var answer := "她收剑归鞘，掸了掸袖上的雪：「比上回稳多了。快下山吧，别让汤凉了。」"
			if tier == Fate.Tier.LAMPS:
				answer = "她扯了扯雪里的红绳，松开手：「行。明天早班，我先去扫村口。」"
			peak.get_node("HUD").show_echo(answer, "师父")
	peak.refresh_home_pass()
	SaveSystem.save()


func retry() -> void:
	if active or not GameManager.has_story_flag(Fate.RIFT):
		return
	_seal()
	_rift.call_deferred(true)


func _rift(again: bool) -> void:
	peak.get_node("KeeperChamber").open_sky(false, again)
	guide = Relic.prop(peak, Relic.MENTOR, Vector2(4325,FLOOR_Y+2), 135)
	guide.z_index = -3
	guide.modulate = Color(0.67,0.77,0.93,0.0)
	var mist := create_tween()
	mist.tween_property(guide, "modulate:a", 1.0, 0.45 if again else 1.4)
	if again:
		mist.tween_callback(_send_in)
	else:
		peak.get_node("HUD").show_echo("「十年前，它只会冻住路牌。这些年，它连我们的板痕和剑步都学去了。」", "师父")
		mist.tween_callback(_last_word).set_delay(1.85)
		mist.tween_callback(_send_in).set_delay(2.75)


func _last_word() -> void:
	peak.get_node("HUD").show_echo("「门我替你撑着。去吧，小骑士。把它彻底留在今晚。」", "师父")


func _send_in() -> void:
	var rider = peak._player
	if not is_instance_valid(rider) or rider._is_dead:
		return
	GameManager.heal(GameManager.player_max_hp)
	shadow = Echo.new()
	shadow.name = "WhiteNightEcho"
	shadow.rider = rider
	shadow.position = Vector2(4060 if rider.position.x < Hall.BOUNDS.get_center().x else 3260, FLOOR_Y)
	shadow.defeated.connect(_clear_sky, CONNECT_ONE_SHOT)
	peak.add_child(shadow)


func _clear_sky() -> void:
	Fate.echo_broken()
	peak.get_node("KeeperChamber").open_sky(true)
	peak.get_node("HUD").show_echo("最后一剑落定，漫天白雾碎成了细亮的光。风雪退尽，头顶亮起一整片极光。", "雪山顶峰")
	_release()
	peak.refresh_home_pass()
	SaveSystem.save()
	var parting := create_tween()
	parting.tween_property(guide, "modulate", Color.WHITE, 1.4)
	parting.tween_callback(_hand_over).set_delay(1.8)
	parting.tween_property(guide,"modulate:a",0.0,1.1).set_delay(1.3)
	parting.tween_callback(guide.queue_free)


func _hand_over() -> void:
	if not active and peak._active_map_room_id == "crown_sanctum":
		peak.get_node("HUD").show_echo("她把那截铅笔头放进我掌心，又解下红围巾披到我肩上：「风真停了。走吧，咱们一起滑下山。」", "师父")
