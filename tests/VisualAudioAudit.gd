extends Node2D

const MAP_VISUAL_HELPER := preload("res://scripts/systems/MapVisualHelper.gd")
const PLAYER_SCENE := preload("res://scenes/player/Player.tscn")
const REST_MENU_SCENE := preload("res://scenes/ui/RestMenu.tscn")
const HIT_EFFECT_SCENE := preload("res://scenes/effects/HitEffect.tscn")
const ANIMATION_ASSETS: Array[Dictionary] = [
	{"path": "res://assets/generated/animation/player_heroine_timeline_12x256.png", "cell_width": 256, "height": 192},
	{"path": "res://assets/generated/animation/player_heroine_blonde_timeline_12x256.png", "cell_width": 256, "height": 192},
	{"path": "res://assets/generated/animation/ice_lynx_timeline_12x320.png", "cell_width": 320, "height": 220},
	{"path": "res://assets/generated/animation/frozen_guard_timeline_12x320.png", "cell_width": 320, "height": 220},
	{"path": "res://assets/generated/animation/avalanche_giant_timeline_12x320.png", "cell_width": 320, "height": 220},
	{"path": "res://assets/generated/animation/snow_king_timeline_12x320.png", "cell_width": 320, "height": 220},
	{"path": "res://assets/generated/animation/armored_ice_bear_timeline_12x320.png", "cell_width": 320, "height": 220},
]
const BOSS_SCENES: Array[String] = [
	"res://scenes/enemies/IceLynx.tscn",
	"res://scenes/enemies/FrozenGuard.tscn",
	"res://scenes/enemies/AvalancheGiant.tscn",
	"res://scenes/enemies/SnowKing.tscn",
	"res://scenes/enemies/ArmoredIceBear.tscn",
]
const MAP_SCENES: Array[Dictionary] = [
	{
		"path": "res://scenes/maps/TestMap.tscn",
		"particle": "GeneratedEntryValleyWorld/TrainingBellForegroundSet/RegionParticles",

	},
	{
		"path": "res://scenes/maps/GlacierMaze.tscn",
		"particle": "GeneratedGlacierWorld/GlacierCrystalForegroundSet/RegionParticles",

	},
	{
		"path": "res://scenes/maps/BlizzardHighlands.tscn",
		"particle": "GeneratedHighlandWorld/BlizzardFlagForegroundSet/RegionParticles",

	},
	{
		"path": "res://scenes/maps/IceCave.tscn",
		"particle": "GeneratedCaveWorld/CaveLanternForegroundSet/RegionParticles",

	},
	{
		"path": "res://scenes/maps/SnowyPeak.tscn",
		"particle": "GeneratedPeakWorld/SummitCrownForegroundSet/RegionParticles",

	},
]
const AUDIO_NODES: Array[String] = [
	"PlayerAttack", "EnemyHurt", "ShieldBind", "CounterCut", "PostureBreak", "EnemyDie", "SkillIceBlade",
	"EnemySwish", "EnemyRush", "EnemyHeavy", "EnemyFrost", "ListeningBell", "PlayerHurt",
	"HomeBell", "ReplyBell", "OrganPipe",
	"SkiLoop", "WindLoop", "CaveLoop", "BrakeSnow", "LandingSnow",
	"IceCrack", "BossTelegraph", "NarrativeChime", "PlayerJump", "Portal", "Pickup",
]
const VFX_ASSETS: Array[String] = [
	"res://assets/generated/effects/ski_spray_effect.png",
	"res://assets/generated/effects/brake_spray_effect.png",
	"res://assets/generated/effects/landing_puff_effect.png",
	"res://assets/generated/effects/ice_slash_effect.png",
	"res://assets/generated/effects/ice_crack_burst_effect.png",
	"res://assets/generated/effects/blizzard_streak_effect.png",
	"res://assets/generated/effects/boss_warning_rune_effect.png",
	"res://assets/generated/effects/story_chime_motes_effect.png",
]

var _failures: Array[String] = []
var _story_flags_snapshot: Dictionary = {}
var _respawn_snapshot: Dictionary = {}


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	_take_snapshot()
	_test_animation_assets()
	_test_player_timeline_and_skin()
	_test_boss_timelines()
	_test_common_pose_registration()
	_test_rest_skin_switch()
	_test_audio_runtime()
	_test_score_transitions()
	await _test_vfx_runtime()
	await _test_rider_spray()
	await _test_map_visual_runtime()
	_test_imported_scenery()
	_restore_snapshot()
	_cleanup_children()
	SoundManager._release_all_audio_for_shutdown()
	await get_tree().process_frame
	if _failures.is_empty():
		print("VISUAL_AUDIO_AUDIT_OK")
		get_tree().quit(0)
		return
	for failure in _failures:
		push_error("VISUAL_AUDIO_AUDIT: %s" % failure)
	get_tree().quit(1)


func _take_snapshot() -> void:
	_story_flags_snapshot = GameManager.story_flags.duplicate(true)
	_respawn_snapshot = {
		"position": GameManager.respawn_position,
		"scene": GameManager.respawn_scene,
	}


func _restore_snapshot() -> void:
	GameManager.story_flags = _story_flags_snapshot.duplicate(true)
	GameManager.respawn_position = _respawn_snapshot.get("position", Vector2.ZERO)
	GameManager.respawn_scene = String(_respawn_snapshot.get("scene", ""))


func _test_animation_assets() -> void:
	for definition in ANIMATION_ASSETS:
		var path := String(definition.get("path", ""))
		var texture := load(path) as Texture2D
		_expect(texture != null, "%s loads through Godot's importer" % path)
		if texture == null:
			continue
		_expect(int(texture.get_width()) == int(definition.get("cell_width", 0)) * 12, "%s contains twelve equal horizontal frames" % path)
		_expect(int(texture.get_height()) == int(definition.get("height", 0)), "%s has its normalized anchor height" % path)
		var image := texture.get_image()
		_expect(image != null and image.detect_alpha() != Image.ALPHA_NONE, "%s preserves alpha" % path)
		if image != null:
			_expect(image.get_pixel(0, 0).a <= 0.02 and image.get_pixel(image.get_width() - 1, image.get_height() - 1).a <= 0.02, "%s has transparent outer corners" % path)
			var baselines := _get_frame_alpha_baselines(image, int(definition.get("cell_width", 0)), 12)
			_expect(baselines.size() == 12 and baselines.max() - baselines.min() <= 2, "%s keeps all pose baselines within two pixels" % path)


func _test_player_timeline_and_skin() -> void:
	GameManager.story_flags = {}
	var player := PLAYER_SCENE.instantiate()
	_expect(player.get_script() != null, "player scene instantiates with its gameplay script")
	if player.get_script() == null:
		player.free()
		return
	add_child(player)
	player.set_physics_process(false)
	_expect(player.sprite.scale.is_equal_approx(Vector2(0.4, 0.4)) and
			player.get_node("CollisionShape2D").shape.size == Vector2(28,48), "rider art is smaller without shrinking the physics body")
	_expect(player.sprite.hframes * player.sprite.vframes == 84, "rider has 84 registered artwork frames")
	_expect(player.anim != null, "player has an AnimationPlayer")
	for animation_name in ["idle", "run", "ski", "brake", "jump", "attack", "hurt", "dead"]:
		_expect(player.anim.has_animation(animation_name), "player AnimationPlayer contains %s" % animation_name)
	var default_path: String = String(player.sprite.texture.resource_path)
	_check_painted_floor(player,0)
	var attack: Animation = player.anim.get_animation("attack")
	_expect(attack.track_get_key_count(0)==14, "fourteen sword keys share the gameplay clock")
	var strip := PLAYER_SCENE.instantiate()
	strip.get_node("AnimationPlayer").free()
	add_child(strip)
	strip.set_physics_process(false)
	var seen := {}
	for i in 19:
		player._attack_visual_timer = maxf(0.0,player._ATTACK_POSE_DURATION-i/60.0)
		player._play_anim("attack")
		strip._attack_visual_timer = player._attack_visual_timer
		strip._play_anim("attack")
		_expect(strip.sprite.frame == player.sprite.frame, "fallback swing matches key at tick " + str(i))
		seen[player.sprite.frame] = true
	strip._play_anim("jump_again")
	strip._play_anim("jump_again", 0.024)
	_expect(strip.sprite.frame == 43, "the fallback restarts a new gesture after a swing")
	strip.free()
	_expect(seen.size()==14, "each sword drawing is visible at 60 Hz")
	var skis = player.sprite.get_node("TwinSkis")
	_expect(player.anim.get_animation("ski").track_get_key_count(0)==12 and is_equal_approx(player.anim.get_animation("ski").length,0.63),"twice as many skiing poses without accelerating the cycle")
	for frame in 84:
		var fore: Vector2 = skis._mount(frame,true)
		var aft: Vector2 = skis._mount(frame,false)
		_expect(fore.distance_to(aft)>19.0,"separate ski bindings at frame "+str(frame))
	player.take_damage(1)
	_expect(player._flinch_timer > 0.0 and player._flinch_timer < player._invincible_timer, "regaining a riding pose does not end damage protection")
	player.sprite.frame = 58
	GameManager.set_story_flag("heroine_blonde_skin_unlocked", true)
	GameManager.set_story_flag("heroine_blonde_skin_equipped", true)
	player.refresh_cosmetic_skin()
	_expect(player.sprite.frame == 58, "changing hair keeps the active in-between drawing")
	_expect(default_path != player.sprite.texture.resource_path and player.sprite.texture.resource_path.contains("blonde"), "blonde skin swaps the runtime atlas")
	_check_painted_floor(player,0)
	player.free()


func _test_court_art(actor: Sprite2D, file: String) -> void:
	var atlas := actor.texture.get_image()
	_expect(actor.texture.resource_path.get_file() == file, "the right actor wears " + file)
	var size := atlas.get_size() / Vector2i(actor.hframes,actor.vframes)
	for y in actor.vframes:
		for x in actor.hframes:
			var cell := atlas.get_region(Rect2i(Vector2i(x,y)*size,size))
			# Ignore near-transparent WebP noise when measuring painted bounds.
			cell.convert(Image.FORMAT_RGBA4444)
			var box := cell.get_used_rect()
			_expect(box.size.y > size.y/3 and box.position.x > 0 and box.end.x < size.x,
					"%s clean silhouette at %d/%d" % [file,x,y])


func _test_boss_timelines() -> void:
	for scene_path in BOSS_SCENES:
		var packed := load(scene_path) as PackedScene
		var enemy := packed.instantiate()
		add_child(enemy)
		enemy.set_physics_process(false)
		var enemy_sprite := enemy.get_node_or_null("Sprite2D") as Sprite2D
		var lynx := scene_path.ends_with("IceLynx.tscn")
		var mage := scene_path.ends_with("FrozenGuard.tscn")
		var poses_expected := 117 if lynx else (96 if mage else 60)
		_expect(enemy_sprite != null and enemy_sprite.hframes*enemy_sprite.vframes == poses_expected, "%s uses its full pose atlas" % scene_path.get_file())
		if mage or scene_path.ends_with("SnowKing.tscn"):
			_test_court_art(enemy_sprite,"wind_sorcerer_motion.webp" if mage else "rime_crown_motion.webp")
			_test_court_art(enemy._pivot,"sceptre_turn.webp" if mage else "rime_crown_turn.webp")
		if lynx:
			var image := enemy_sprite.texture.get_image()
			_expect(image.get_size()==Vector2i(2592,2080),"vault atlas cell dimensions match the sprite")
			for i in 117:
				var cell := image.get_region(Rect2i((i%9)*288,floori(i/9.0)*160,288,160))
				var bounds := cell.get_used_rect()
				_expect(bounds.has_area() and cell.get_pixel(0,0).a==0, "clean transparent lynx pose %d"%i)
		_check_painted_floor(enemy, 0)
		var states: Dictionary = enemy.get_script().get_script_constant_map().get("State", {})
		if scene_path.ends_with("SnowKing.tscn"):
			for action in ["CLEAVE_WINDUP","CLEAVE","BLIZZARD_CAST","SLAM_AIR","CHARGE_WINDUP"]:
				enemy._change_state(states[action])
				var poses := {}
				for tick in 48:
					enemy._state_timer = tick/60.0
					enemy._update_visual()
					poses[enemy_sprite.frame] = true
				_expect(poses.size() >= (5 if action == "CLEAVE" else 8), "king moves through "+action)
				_expect(not poses.has(9), "no landing eruption during "+action)
			enemy._change_state(states.SLAM_LAND)
			_expect(enemy_sprite.frame == 9,"ice erupts at impact")
		if states.has("DEAD") and enemy.has_method("_change_state"):
			enemy.call("_change_state", int(states.get("DEAD")))
			_expect(enemy_sprite.frame == (62 if lynx else 11), "%s has a dedicated final death frame" % scene_path.get_file())
		enemy.free()


func _test_common_pose_registration() -> void:
	for entry in [["SnowmanSoldier",6,256],["IceTurret",3,512],["IceCat",5,256]]:
		var enemy: Node = load("res://scenes/enemies/%s.tscn" % entry[0]).instantiate()
		add_child(enemy)
		var sprite: Sprite2D = enemy.get_node("Sprite2D")
		_expect(sprite.hframes == entry[1] and sprite.texture.get_width() == entry[2] * sprite.hframes, "%s plays only complete poses" % entry[0])
		var samples := [0,8,14,17,23,26,29,32] if entry[0]=="SnowmanSoldier" else [0,1,2]
		if entry[0] == "IceCat":
			_expect(sprite.vframes == 4,"twenty planted cat poses")
			samples = range(20)
			samples.erase(4) # defeat pose lies on its side
		for frame in samples:
			_check_painted_floor(enemy, frame)
		enemy.free()

func _check_painted_floor(enemy: Node, frame: int) -> void:
	var sprite: Sprite2D = enemy.get_node("Sprite2D")
	var col: CollisionShape2D = enemy.get_node("CollisionShape2D")
	var image := sprite.texture.get_image()
	var width := roundi(float(image.get_width()) / sprite.hframes)
	var height := image.get_height()/sprite.vframes
	var painted_sole := -1
	for y in range(height-1,-1,-1):
		for x in range(width/3,width*2/3):
			if image.get_pixel((frame%sprite.hframes)*width+x,(frame/sprite.hframes)*height+y).a>0.5:
				painted_sole = y+1
				break
		if painted_sole >= 0:
			break
	var visible_y := sprite.position.y + (sprite.get_rect().position.y + painted_sole) * sprite.scale.y
	var floor_y := col.position.y + col.shape.get_rect().end.y
	_expect(painted_sole > 0 and absf(visible_y - floor_y) <= 2.5, "%s pose %d: painted foot %.1f vs physical floor %.1f" % [enemy.name, frame, visible_y, floor_y])

func _test_rest_skin_switch() -> void:
	GameManager.story_flags = {"heroine_blonde_skin_unlocked": true}
	var rest_menu := REST_MENU_SCENE.instantiate()
	add_child(rest_menu)
	_expect(rest_menu.toggle_cosmetic_skin(false), "rest menu can equip the unlocked blonde skin")
	_expect(GameManager.has_story_flag("heroine_blonde_skin_equipped"), "rest skin choice writes a persistent story flag")
	_expect(rest_menu.toggle_cosmetic_skin(false), "rest menu can switch back to the default skin")
	_expect(not GameManager.has_story_flag("heroine_blonde_skin_equipped"), "rest skin toggle is reversible")
	rest_menu.free()


func _test_vfx_runtime() -> void:
	for path in VFX_ASSETS:
		var texture := load(path) as Texture2D
		_expect(texture != null and texture.get_width() >= 128 and texture.get_height() >= 128, "%s is imported at gameplay resolution" % path.get_file())
		if texture == null:
			continue
		var image := texture.get_image()
		_expect(image != null and image.detect_alpha() != Image.ALPHA_NONE, "%s preserves transparent edges" % path.get_file())
	var hit_effect := HIT_EFFECT_SCENE.instantiate()
	add_child(hit_effect)
	var slash := hit_effect.get_node_or_null("IceSlash") as Sprite2D
	_expect(hit_effect.get_script() != null and slash != null and slash.texture != null, "hit effect uses the generated ice slash texture")
	hit_effect.free()
	var conversation := SceneManager._conversation
	_expect(conversation.motes.get_parent() == conversation and conversation.is_inside_tree()
		and conversation.motes.texture == preload("res://assets/generated/effects/story_chime_motes_effect.png"),
		"the conversation owns the generated chime motes and fades with them")
	var ice := preload("res://scenes/systems/BreakableIcePlatform.tscn").instantiate()
	add_child(ice)
	ice.break_delay = 0.10
	ice.respawn_delay = 0.10
	ice._crack()
	var burst := ice.get_node_or_null("GeneratedIceCrackBurst") as Sprite2D
	_expect(burst != null and burst.is_visible_in_tree()
		and burst.texture == preload("res://assets/generated/effects/ice_crack_burst_effect.png"),
		"cracking ice paints the imported burst on the platform")
	await get_tree().create_timer(0.4).timeout
	_expect(not is_instance_valid(burst) and ice.visual.visible, "the shelf returns without stale ice fragments")
	ice.free()
	var cue := BossAttackTelegraph.new()
	add_child(cue)
	cue.boss_audio = false
	var foot := Vector2(-14, 22)
	cue.gather(foot,0.6)
	_expect(cue.visible and cue.position == foot and cue.get_child_count()==0, "anticipation belongs to the planted foot")
	cue.cast(foot,0.5)
	_expect(cue.position == foot, "a cast starts at its hand, not on a predicted landing")
	cue.hide_warning()
	_expect(not cue.visible, "no persistent prediction cue")
	cue.free()


func _test_rider_spray() -> void:
	var lane := Node2D.new()
	add_child(lane)
	var rider = PLAYER_SCENE.instantiate()
	lane.add_child(rider)
	rider.set_physics_process(false)
	for action: String in ["ski", "brake", "landing"]:
		var start := lane.get_child_count()
		var landing := action == "landing"
		rider.velocity.x = -210.0 if action == "brake" else 210.0
		rider._brake_held = action == "brake"
		rider._snow_spray_timer = 0.0
		if landing:
			rider._spawn_snow_spray(1.0, true)
		else:
			rider._update_environment_feedback(true)
		_expect(lane.get_child_count() > start + 1, action + " raises a plume and loose flecks")
		if lane.get_child_count() <= start:
			continue
		var plume := lane.get_child(start) as Sprite2D
		var effect: String = "landing_puff" if landing else action + "_spray"
		_expect(plume and plume.texture.resource_path.ends_with(effect + "_effect.png")
				and plume.flip_h == (rider.velocity.x < 0) and plume.region_enabled == landing,
				action + " shows the correct texture behind the boards")
	rider.free()
	await get_tree().create_timer(0.45).timeout
	_expect(lane.get_child_count() == 0, "all snow fades even when the rider leaves first")
	lane.free()


func _test_audio_runtime() -> void:
	_expect(AudioServer.get_bus_name(0) == &"Master", "mix controls do not replace master")
	for bus in TrailOptions.MIX.values():
		var index := AudioServer.get_bus_index(bus)
		_expect(index > 0 and AudioServer.get_bus_send(index) == &"Master", bus + " feeds master independently")
	for channel in ["PlayerAttack","PlayerHurt","EnemyHurt","EnemyDie","EnemySwish","EnemyRush",
			"EnemyHeavy","EnemyFrost","SkillIceBlade","ListeningBell","IceStrike","ShieldBind",
			"CounterCut","PostureBreak","BossTelegraph"]:
		var voice := SoundManager.get_node(channel) as AudioStreamPlayer
		_expect(voice.bus == &"Combat" and voice.stream != null, channel + " follows the combat fader")
	for channel in ["HomeBell","ReplyBell","OrganPipe","SkiLoop","WindLoop","IceCrack","BrakeSnow","PlayerJump","Portal","Pickup"]:
		_expect(SoundManager.get_node(channel).bus == &"Trail", channel + " survives combat mute")
	for channel in ["PlayerJump","Portal","Pickup"]:
		_expect(SoundManager.get_node(channel).volume_db <= -15.0, channel + " stays under the foreground cues")
	var strike := SoundManager.get_node("IceStrike") as AudioStreamPlayer
	_expect(strike.stream != null and strike.stream != SoundManager.get_node("IceCrack").stream
			and strike.stream.get_length() < 0.55,
			"a short impact replaces the long crack in combat")
	for node_name in AUDIO_NODES:
		var player := SoundManager.get_node_or_null(node_name) as AudioStreamPlayer
		_expect(player != null and player.stream != null and player.stream.get_length() > 0.2, "%s has a real imported audio stream" % node_name)
	SoundManager.update_player_motion(0.8, false, true)
	var edge := SoundManager.get_node("BrakeSnow") as AudioStreamPlayer
	var pitch := SoundManager._ski_target_pitch
	SoundManager.update_player_motion(0.23, true, true)
	SoundManager.update_player_motion(0, false, true)
	_expect(is_equal_approx(SoundManager._ski_target_pitch, pitch), "stopping fades the glide without bending its pitch")
	SoundManager._brake_cooldown = 0.0
	SoundManager.play_brake_snow(0.15)
	var feather_db := edge.volume_db
	_expect(edge.stream.get_length() < 0.36 and SoundManager._brake_cooldown >= edge.stream.get_length() / edge.pitch_scale,
			"the edge releases before it can retrigger")
	SoundManager.play_brake_snow(1.0)
	_expect(is_equal_approx(edge.volume_db, feather_db), "another tap cannot swell a playing brush")
	edge.stop()
	SoundManager._brake_cooldown = 0.0
	SoundManager.play_brake_snow(1.0)
	_expect(edge.volume_db >= feather_db + 10.0 and edge.volume_db <= -10.0, "brakes follow approach speed with headroom")
	SoundManager.play_landing_snow(1.0)
	_expect(SoundManager.get_node("LandingSnow").volume_db <= -10, "hard landings leave headroom for breaking ice")
	SoundManager.play_ice_strike()
	_expect(SoundManager._strike_cooldown > 0, "shards share one attack onset")
	SoundManager._strike_cooldown = 0.04
	SoundManager.play_ice_strike()
	_expect(is_equal_approx(SoundManager._strike_cooldown, 0.04), "late shards cannot restart the first hit")
	SoundManager._narrative_cooldown = 0.0
	SoundManager.play_pickup()
	var hold := SoundManager._pickup_cooldown
	SoundManager.play_narrative_chime()
	_expect(hold > 0 and SoundManager._narrative_cooldown > hold, "a coin cannot suppress a story bell")
	SoundManager._narrative_cooldown = 0.0
	SoundManager.play_ice_crack()
	SoundManager.play_boss_telegraph()
	var combat := AudioServer.get_bus_index("Combat")
	var mix := AudioServer.get_bus_volume_db(combat)
	_expect(SoundManager._step_ambient_trim(0.06) < -7.5, "make room for the warning at normal volume")
	for tick in 60: SoundManager._step_ambient_trim(1.0 / 60)
	_expect(is_zero_approx(SoundManager._ambient_trim) and is_equal_approx(mix,AudioServer.get_bus_volume_db(combat)),
		"weather returns without changing the combat slider")
	var muted := AudioServer.is_bus_mute(combat)
	AudioServer.set_bus_mute(combat, true)
	SoundManager.play_player_attack()
	_expect(is_zero_approx(SoundManager._step_ambient_trim(0.05)), "muted sword does not pump the snow")
	AudioServer.set_bus_mute(combat, muted)
	SoundManager.play_narrative_chime()
	_expect(SoundManager._brake_cooldown > 0.0, "brake sound dispatches through its cooldown-protected channel")
	_expect(SoundManager._narrative_cooldown > 0.0, "narrative sound dispatches through its cooldown-protected channel")
	var narrative_hold := SoundManager._narrative_cooldown
	SoundManager.play_pickup()
	_expect(is_equal_approx(SoundManager._narrative_cooldown, narrative_hold), "pickup cannot double a story chime")
	for key in ["TestMap","GlacierMaze","BlizzardHighlands","IceCave","SnowyPeak"]:
		_expect(is_zero_approx(SoundManager._step_trail_trim(key,-80,4)),key+" keeps its melody at rest")
		var moving := SoundManager._step_trail_trim(key,-19,3)
		_expect(is_equal_approx(moving,-4.5),key+" leaves room for sustained ski noise")
		_expect(SoundManager._step_trail_trim(key,-80,0.1)<-4.0,key+" avoids a swell on a short hop")
		_expect(is_zero_approx(SoundManager._step_trail_trim(key,-80,3)),key+" restores the phrase once the skis settle")
		SoundManager._step_trail_trim(key,-19,3)
		_expect(is_zero_approx(SoundManager._step_trail_trim("KingRise",-19,0.01)),"combat does not inherit trail attenuation")


func _test_score_transitions() -> void:
	var original := get_tree().current_scene
	var stop := Node.new()
	get_tree().root.add_child(stop)
	get_tree().current_scene = stop
	for place in ["PackTraverse","NorthTraverse","EndingVillage"]:
		stop.name = place
		var target := SoundManager._get_environment_targets()
		_expect(target.x >= -42.0 and target.x <= -30.0 and target.y == -80.0, "quiet outdoor wind at " + place)
	get_tree().current_scene = original
	stop.free()
	var previous := SoundManager._score_key
	var home := GameManager.has_story_flag("descent_homecoming_complete")
	GameManager.set_story_flag("descent_homecoming_complete", false)
	SoundManager.play_music_for_scene("MainMenu")
	var piano := SoundManager._music
	for scene in ["NewGameIntro", "IntroCabin"]:
		SoundManager.play_music_for_scene(SoundManager.score_for(scene, "", self))
		_expect(SoundManager._music == piano and SoundManager._score_key == "MainMenu", scene + " continues the prelude")
	_expect(SoundManager.score_for("EndingVillage", "", self) == "TestMap", "morning in the village opens the trail score")
	SoundManager.play_music_for_scene("TestMap")
	_expect(SoundManager.score_for("IntroCabin", "", self) == "TestMap", "returning for the letter does not restart the title")
	GameManager.set_story_flag("descent_homecoming_complete")
	for scene in ["Victory", "EndingVillage", "IntroCabin"]:
		_expect(SoundManager.score_for(scene, "", self) == "Hearth", scene + " keeps the homecoming variation")
	GameManager.set_story_flag("descent_homecoming_complete", home)
	SoundManager.play_music_for_scene(previous)

	var warning := SoundManager.get_node("ListeningBell") as AudioStreamPlayer
	var warning_pitch := warning.pitch_scale
	SoundManager.play_home_bell(false)
	SoundManager.play_home_bell(true)
	_expect(is_equal_approx(warning.pitch_scale, warning_pitch), "reply bells cannot bend a combat warning")
	if DisplayServer.get_name() == "headless":
		for channel in ["HomeBell", "ReplyBell"]:
			_expect(not SoundManager.get_node(channel).playing, "silent route checks must not start " + channel)
	_expect(is_equal_approx(SoundManager._step_bell_trim("Hearth", 0.14), -6.0), "make room for the bell")
	SoundManager._step_bell_trim("Hearth", 0.86)
	for pitch in [0, 2, 3, 1, 0]:
		SoundManager.play_pipe(pitch)
		_expect(is_equal_approx(SoundManager._step_bell_trim("Hearth", 0.48), -6.0), "no swell between the notes")
	SoundManager._step_bell_trim("Hearth", 0.50)
	_expect(SoundManager._step_bell_trim("Hearth", 0.10) < -5.0, "the last note decays before the piano returns")
	_expect(is_zero_approx(SoundManager._step_bell_trim("Hearth", 2.0)), "homecoming recovers from the bell")
	SoundManager.play_pipe(2)
	_expect(SoundManager._step_bell_trim("TestMap", 0.14) < -5.0, "the player's tune is audible on the trail")
	_expect(is_zero_approx(SoundManager._step_bell_trim("KingRise", 0.01)), "no bell attenuation in combat")


func _test_ice_edges(map: Node, section: MeshInstance2D) -> void:
	var vertices: PackedVector2Array = section.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for id in ["FloorMidB", "FloorMidC", "ChainMemoryFloor"]:
		var slab: CollisionShape2D = map.get_node(id + "/Col")
		var bounds := slab.shape.get_rect()
		for x in [bounds.position.x, bounds.end.x]:
			var lip := slab.to_global(Vector2(x, bounds.position.y))
			_expect(vertices.has(lip), id + " keeps the landing point at " + str(lip))
			_expect(not vertices.has(lip + Vector2.DOWN * bounds.size.y), id + " hides the square heel below " + str(lip))
	var ramp = map.get_node("CoreBridge")
	var bank: CollisionShape2D = map.get_node("FloorMidC/Col")
	var edge := bank.shape.get_rect()
	_expect(ramp.to_global(ramp.profile[0]) == bank.to_global(Vector2(edge.end.x, edge.position.y)),
		"the eastern rise meets the shelf at the same height")
	for point in ramp.profile:
		_expect(vertices.has(ramp.to_global(point)), "the eastern snowline follows the rise at " + str(point))

func _test_highland_edges(map: Node, section: MeshInstance2D) -> void:
	const RIDGE := preload("res://scripts/systems/RidgeContour.gd")
	var vertices: PackedVector2Array = section.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var saddle: Node2D = map.get_node("WindSaddle")
	var snow: PackedVector2Array = saddle.get_child(0).polygon
	for i in range(3, snow.size()-4):
		var point := saddle.position+snow[i]
		if vertices.has(point): continue
		# The mesh can coalesce collinear snow segments into one exact edge.
		var a := saddle.position+snow[i-1]
		var b := saddle.position+snow[i+1]
		_expect(vertices.has(a) and vertices.has(b) and
			Geometry2D.get_closest_point_to_segment(point,a,b).distance_to(point)<0.05,
			"wind saddle paint meets snow at "+str(point))
	for id in ["WatchEaves","BellLoft","TrenchGallery","WindShoulder","BelfrySpur","HighCorridor","LeeCrest"]:
		var ridge = map.get_node(id)
		_expect(ridge.get_script()==RIDGE and ridge.visible and ridge.externally_skinned
			and ridge.thickness>=40 and not ridge.valley_floor.is_empty(),id+" has a painted ridge")
		for point in ridge.profile:
			_expect(vertices.has(ridge.position+point),id+" snow drawn on ridge vertex "+str(point))
		var faces: Array = ridge.find_children("*","CollisionPolygon2D",false,false)
		_expect(faces.size()==ridge.profile.size()-1,id+" continuous collision")
		for i in faces.size():
			var face := faces[i] as CollisionPolygon2D
			_expect(face.one_way_collision and not face.disabled and face.polygon[0]==ridge.profile[i]
				and face.polygon[1]==ridge.profile[i+1],id+" paint follows ski edge "+str(i))
	var west = map.get_node("HighCorridor")
	var east = map.get_node("LeeCrest")
	var join: Vector2 = east.position+east.profile[0]-west.position-west.profile[-1]
	_expect(join.x >= 0 and join.x <= 32 and join.y >= 0 and join.y <= 28,"upper ridge clears at cruising speed")
	var lower = map.get_node("TrenchGallery")
	for p in east.profile:
		var x: float = p.x+east.position.x-lower.position.x
		if x > lower.profile[-1].x: break
		_expect(lower.surface_y(x)+lower.position.y-(p.y+east.position.y)>128,"clearance under the lee crest")

func _test_map_visual_runtime() -> void:
	GameManager.story_flags = {
		"boss1_defeated": true,
		"boss2_defeated": true,
		"boss3_defeated": true,
		"final_boss_defeated": true,
	}
	for definition in MAP_SCENES:
		var path := String(definition.get("path", ""))
		var packed := load(path) as PackedScene
		var map := packed.instantiate()
		map.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(map)
		const CHART := preload("res://scripts/ui/MountainChart.gd")
		var atlas = map.get_node("HUD/Minimap/FullMap")
		atlas._collect_map_data()
		var rooms: Array[Dictionary] = atlas._rooms
		var links := CHART.paths(rooms)
		for room in rooms:
			_expect(CHART.STATIONS.has(room.id), "atlas station placed for "+room.id)
			# A line across an unrelated shelter looks like a traversable fork.
			var half := Vector2(CHART.node_radius(room)+9,33)/0.86
			var center := CHART.station(room)/half
			for link in links:
				if room.id in [link.a,link.b]: continue
				for i in range(1,link.line.size()):
					var closest := Geometry2D.get_closest_point_to_segment(
						center, link.line[i-1]/half, link.line[i]/half)
					_expect(closest.distance_to(center)>1.0, "false junction %s:%s through %s" % [link.a,link.b,room.id])
			for edge in room.exits:
				var to: String = edge.target_room
				if edge.has("destination_scene") or not atlas._room_ids.has(to): continue
				_expect(links.any(func(pair): return (pair.a==room.id and pair.b==to) or (pair.b==room.id and pair.a==to)),
					"atlas joins %s to %s" % [room.id,to])
		var particle := map.get_node_or_null(String(definition.get("particle", ""))) as CPUParticles2D
		var panel := map.get_node_or_null("MountainVista/Horizon") as Sprite2D
		var section := map.get_node_or_null("ExposedMountainside") as MeshInstance2D
		_expect(section != null and section.mesh != null and section.mesh.get_surface_count() == 1,
				"%s has a continuous painted snow-and-bedrock face" % path.get_file())
		var shelves := map.find_children("SnowShelf", "Sprite2D", true, false)
		if path.get_file() == "SnowyPeak.tscn":
			var vertices: PackedVector2Array = section.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for id in ["ShelfA", "ShelfB"]:
				var landing = map.get_node(id)
				_expect(landing.externally_skinned and landing.profile.size() >= 8, id+" uses a continuous sculpted landing")
				for pt in landing.profile:
					_expect(vertices.has(landing.position + pt), id+" has snow exactly on the riding edge at "+str(pt))
		elif path.get_file() == "BlizzardHighlands.tscn":
			_test_highland_edges(map,section)
		elif path.get_file() != "TestMap.tscn":
			_expect(not shelves.is_empty(), "%s has painted landings" % path.get_file())
		if path.get_file() == "IceCave.tscn":
			_test_ice_edges(map, section)
		for shelf: Sprite2D in shelves:
			var col := shelf.get_parent() as CollisionShape2D
			var width := shelf.region_rect.size.x * shelf.scale.x
			var top := shelf.position.y - shelf.region_rect.size.y * shelf.scale.y * 0.5
			_expect(is_equal_approx(width, col.shape.size.x) and absf(top + col.shape.size.y * 0.5) <= 1,
					"%s painted rim matches its collision span and height" % col.get_parent().name)
		_expect(particle != null and particle.texture != null and particle.amount >= 20, "%s creates its distinct particle field" % path.get_file())
		_expect(panel != null and panel.texture != null and panel.modulate.a > 0.10, "%s creates its mountain skyline" % path.get_file())
		var divide := map.get_node_or_null("MountainVista/NearDivide") as Sprite2D
		_expect(divide != null and divide.texture != panel.texture, "%s separates the near ridge from the horizon" % path.get_file())
		for body in map.find_children("*", "StaticBody2D", true, false):
			if body.is_in_group("enemy"):
				_expect(not body.has_node("CollisionShape2DVisual") and not body.has_node("CollisionShape2DVisualSurfaceSnow"),
						"%s must never wear terrain from the map" % body.name)
		for route_root in map.find_children("*Route", "Node2D", true, false):
			for route_line in route_root.find_children("Dash*", "Line2D", true, false):
				var dash := route_line as Line2D
				if dash != null and dash.points.size() >= 2:
					_expect(dash.points[0].distance_to(dash.points[1]) <= 35.0, "%s uses short route snow marks instead of map-spanning guide lines" % path.get_file())
		map.free()
		await get_tree().process_frame


func _test_imported_scenery() -> void:
	var foregrounds := [
		"training_bell_foreground.png",
		"glacier_crystal_foreground.png",
		"blizzard_flag_foreground.png",
		"ice_cave_lantern_foreground.png",
		"summit_relics.webp",
		"relay_lanterns.webp",
		"windward_slate.webp",
		"foundry_passages.webp",
		"lunar_passages.webp",
		"crown_piers.webp",
		"crown_terraces.webp",
		"bellward.webp",
		"astral_hoist.webp",
		"east_capstan.webp",
		"home_windlass.webp",
		"gallery_jambs.webp",
		"frozen_works.webp",
		"quiet_hollows.webp",
		"hearth_joinery.webp",
		"street_drifts.webp",
	]
	_expect(ResourceLoader.exists("res://assets/generated/backgrounds/blue_ladder.webp"),
		"the lunar traverse has its own backdrop")
	_expect(ResourceLoader.exists("res://assets/generated/backgrounds/alpenglow.webp"),
		"the caldera shares its horizon with the return pass")
	for foreground in foregrounds:
		_expect(ResourceLoader.exists("res://assets/generated/foregrounds/%s" % foreground), "%s is imported" % foreground)
	var storm := Node2D.new()
	MAP_VISUAL_HELPER.add_region_particles(storm, 2, Rect2(0,0,800,400), Color.WHITE)
	var flakes := storm.get_node_or_null("RegionParticles") as CPUParticles2D
	_expect(flakes != null and flakes.texture == preload("res://assets/generated/effects/blizzard_streak_effect.png"),
		"highland particles use the generated blizzard streak")
	storm.free()


func _cleanup_children() -> void:
	for child in get_children():
		child.free()


func _get_frame_alpha_baselines(image: Image, frame_width: int, frame_count: int) -> Array[int]:
	var baselines: Array[int] = []
	for frame_index in range(frame_count):
		var baseline := -1
		for y in range(image.get_height() - 1, -1, -1):
			for x in range(frame_index * frame_width, (frame_index + 1) * frame_width):
				if image.get_pixel(x, y).a > 0.02:
					baseline = y + 1
					break
			if baseline >= 0:
				break
		baselines.append(baseline)
	return baselines


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)
