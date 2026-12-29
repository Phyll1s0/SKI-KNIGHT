extends Node

# The broken crown, not a second quest menu, is the challenge selector.
const Fate := preload("res://scripts/systems/SummitFate.gd")
const Relic := preload("res://scripts/systems/Heirloom.gd")
const Mentor := preload("res://scripts/systems/HomewardMentor.gd")
const King := preload("res://scenes/enemies/SnowKing.tscn")
const Echo := preload("res://scripts/enemies/WhiteNightEcho.gd")
const Hall := preload("res://scripts/systems/KeeperChamber.gd")
const Ice := preload("res://scripts/enemies/IceBall.gd")
const FLOOR_Y := Hall.THRESHOLD.y
var crown: Relic
var peak
var guide: Mentor
var shadow: Echo
var active := false
var _returning := false

func _first_entry() -> bool:
	return not GameManager.has_story_flag(Fate.ENTERED) and not GameManager.has_story_flag(Fate.CLEAR)


func _crown_verb() -> String:
	if GameManager.has_story_flag(Fate.RIFT):
		return "踏入裂口" if _first_entry() else "重入裂口"
	if GameManager.has_story_flag(Fate.CLEAR):
		return "再战师父"
	match Fate.qualified():
		Fate.Tier.AURORA: return "叩问断冠"
		Fate.Tier.LAMPS: return "再战师父" if GameManager.has_story_flag(Fate.LIGHTS) else "回铃"
	return "再试一程"


func _ready() -> void:
	peak = get_parent()
	crown = Relic.place(peak, "BrokenCrown", Vector2(3460,FLOOR_Y-14), _crown_verb(), challenge)
	crown.z_index = -1
	Relic.prop(crown, Relic.CROWN, Vector2.DOWN*23, 55)
	crown.visible = GameManager.has_story_flag("final_boss_defeated")
	if GameManager.has_story_flag(Fate.CLEAR):
		peak.get_node("KeeperChamber").open_sky(true, true)


func challenge() -> void:
	if active or not crown.visible or not GameManager.has_story_flag("final_boss_defeated"):
		return
	_seal()
	_returning = true
	if GameManager.has_story_flag(Fate.RIFT):
		_rift(not _first_entry())
		return
	var king = King.instantiate()
	king.name = "SnowKingBoss"
	king.position = Vector2(3980,FLOOR_Y-64)
	king.arena_min_x = Hall.BOUNDS.position.x + 60
	king.arena_max_x = Hall.BOUNDS.end.x - 60
	peak._snow_king = king
	peak.add_child(king)
	king.defeated.connect(after_crown, CONNECT_ONE_SHOT)
	var line := "她拔出插在雪里的旧剑：「又上来了？好，让我看看这回停得稳不稳。」"
	var tier := Fate.qualified()
	if GameManager.has_story_flag(Fate.CLEAR):
		line = "「还记得白夜散开时的风吗？这回，换你先出剑。」"
	elif tier == Fate.Tier.AURORA:
		line = "「底片里那道白光，你也看见了？这一回，别只盯着我的剑。」"
	elif tier == Fate.Tier.LAMPS and GameManager.has_story_flag(Fate.LIGHTS):
		line = "「山腰的灯还亮着呢。来，咱们再走一趟。」"
	elif tier == Fate.Tier.LAMPS:
		line = "「信都拼齐了，五站灯也全亮了？那这回，我用老队长的手试你一程。」"
	peak.get_node("HUD").show_echo(line, "师父")
	king.play_narrative_intro_pose()


func _seal() -> void:
	peak._player.return_scarf()
	if is_instance_valid(guide):
		guide.hide()
		guide.name = "RetiringMentor"
		guide.queue_free()
	active = true
	peak.refresh_home_pass()
	crown.hide()
	peak.get_node("CourtReturn").rider = null
	peak.get_node("CourtReturn").mouth.set_barred(true)


func _release(wait_for_mentor := false) -> void:
	active = false
	crown.prompt_label.text = _crown_verb()
	peak.get_node("CourtReturn").rider = peak._player
	peak.get_node("CourtReturn").mouth.set_barred(false)
	# Do not let a buffered interaction restart a just-finished encounter.
	if wait_for_mentor:
		guide.tree_exited.connect(_uncover_crown, CONNECT_ONE_SHOT)
	else:
		create_tween().tween_callback(crown.show).set_delay(2.5)


func _uncover_crown() -> void:
	if not is_inside_tree() or not is_instance_valid(crown):
		return
	# The invitation to ski home can outlast the mentor, especially after
	# a pause. A quick departure dismisses that line under the door fade.
	var farewell := peak.get_node_or_null("HUD/Echo") as Node
	if farewell:
		farewell.tree_exited.connect(crown.show, CONNECT_ONE_SHOT)
	else:
		crown.show()


func _mentor() -> Mentor:
	var actor := Mentor.new()
	actor.name = "HomewardMentor"
	actor.z_index = -2
	peak.add_child(actor)
	return actor


func after_crown() -> void:
	# An unfinished rift remembers the route, never a win for this attempt.
	if not is_instance_valid(peak._snow_king) or not peak._snow_king._is_dead:
		return
	var tier := Fate.crown_broken()
	# No late snowball can land during the handover or follow the rider out.
	for child in peak.get_children():
		if child is Ice and Hall.BOUNDS.has_point(child.global_position):
			child.queue_free()
	guide = _mentor()
	var x: float = peak._snow_king.position.x
	var player_x: float = peak._player.position.x
	x = clampf(x, player_x - 280, player_x + 280)
	if absf(x - player_x) < 78:
		x = player_x + (88 if player_x < Hall.BOUNDS.get_center().x else -88)
	GameManager.set_story_flag("mentor_unmasked")
	guide.unmask(Vector2(x,FLOOR_Y),player_x < x)
	peak._player.passage_covered.connect(guide.queue_free, CONNECT_ONE_SHOT)
	_release()
	if _returning:
		var answer := "她收剑归鞘，掸了掸袖上的雪：「比上回稳多了。快下山吧，别让汤凉了。」"
		if tier == Fate.Tier.AURORA:
			answer = "「裂口我守着。想先下山，就趁灯还亮着。」"
		elif tier == Fate.Tier.LAMPS and not GameManager.has_story_flag(Fate.LIGHTS):
			answer = "「沿着灯火滑出山口吧。最后一声铃，得在村口才听得见。」"
		peak.get_node("HUD").keeper_farewell(answer, "师父")
	else:
		peak.get_node("HUD").keeper_farewell(Fate.Book.LAST_GATE, "雪王", "师父")
	peak.refresh_home_pass()
	SaveSystem.save()


func _rift(again: bool) -> void:
	if not again:
		GameManager.set_story_flag(Fate.ENTERED)
		SaveSystem.save()
	Echo.Change.prepare_audio()
	# A cleared court already shows the aurora. Let the storm cover it
	# during the shadow's entrance, even on a shortened rematch.
	peak.get_node("KeeperChamber").open_sky(false, again and not GameManager.has_story_flag(Fate.CLEAR))
	guide = _mentor()
	guide.brace(Hall.THRESHOLD + Vector2.RIGHT*83, again)
	var mist := create_tween()
	mist.tween_interval(0.45 if again else 1.4)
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
	# The handover can finish at either wall. Leave room for both sets of skis
	# inside the camera, even if the rider stops moving during the handover.
	var side := 1.0 if rider.position.x < Hall.BOUNDS.get_center().x else -1.0
	shadow.position = Vector2(rider.position.x + side*466, Echo.BED)
	shadow.defeated.connect(_clear_sky, CONNECT_ONE_SHOT)
	peak.add_child(shadow)


func _clear_sky() -> void:
	Fate.echo_broken()
	# The storm itself peels away from the last hit. Put dawn behind it now.
	peak.get_node("KeeperChamber").open_sky(true, true)
	_release(true)
	peak.refresh_home_pass()
	SaveSystem.save()
	# The door is already usable. A quick exit ends the tableau under
	# cover, even if the skier comes straight back from the other side.
	peak._player.passage_covered.connect(guide.queue_free, CONNECT_ONE_SHOT)
	peak._player.passage_covered.connect(shadow.queue_free, CONNECT_ONE_SHOT)
	guide.offer(peak._player, _hand_over)


func _hand_over() -> void:
	if not active and peak._active_map_room_id == "crown_sanctum":
		peak.get_node("HUD").show_echo(Fate.Book.HOMEWARD, "师父")
