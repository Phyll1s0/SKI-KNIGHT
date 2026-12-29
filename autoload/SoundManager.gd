extends Node

const ScorePlayer := preload("res://scripts/systems/ScorePlayer.gd")

# SoundManager — Autoload
# 统一管理短音效、滑雪连续声和区域环境声。

# ── 音效槽 ────────────────────────────────────────────────────
# 每个槽一个专用 AudioStreamPlayer（避免同帧多音效互相打断）
@onready var _player_attack:  AudioStreamPlayer = $PlayerAttack
@onready var _player_hurt:    AudioStreamPlayer = $PlayerHurt
@onready var _player_jump:    AudioStreamPlayer = $PlayerJump
@onready var _enemy_hurt:     AudioStreamPlayer = $EnemyHurt
@onready var _enemy_die:      AudioStreamPlayer = $EnemyDie
@onready var _skill_iceblade: AudioStreamPlayer = $SkillIceBlade
@onready var _portal:         AudioStreamPlayer = $Portal
@onready var _pickup:         AudioStreamPlayer = $Pickup
@onready var _music:          ScorePlayer = $Music
@onready var _ski_loop:       AudioStreamPlayer = $SkiLoop
@onready var _wind_loop:      AudioStreamPlayer = $WindLoop
@onready var _cave_loop:      AudioStreamPlayer = $CaveLoop
@onready var _brake_snow:     AudioStreamPlayer = $BrakeSnow
@onready var _brake_level := _brake_snow.volume_db
@onready var _landing_snow:   AudioStreamPlayer = $LandingSnow
@onready var _ice_crack:      AudioStreamPlayer = $IceCrack
@onready var _boss_telegraph: AudioStreamPlayer = $BossTelegraph
@onready var _narrative_chime: AudioStreamPlayer = $NarrativeChime

const Impact := preload("res://scripts/systems/BladeImpact.gd")
var _contact_kind := Impact.Kind.MISS
var _contact_heavy := false
var _finish := false

var _other_music := ScorePlayer.new()
var _reeds: Array[AudioStreamPlayer] = []
var _next_reed := 0
var _score_key := ""
var _mix_time := 0.0
var _mix_duration := 1.25
var _from_gain := 0.0
var _to_gain := 0.0
var _music_target := 0.0
var _trail_trim_db := 0.0
# Landings can occur between two render frames. Read the turn's physics
# clock instead of reusing the previous frame's weather attenuation.
var _turn: Node
var _turn_trim_db: float:
	get:
		if _score_key == CODA:
			return -13.0
		return _turn.snow_trim_db() if is_instance_valid(_turn) and not _turn.is_queued_for_deletion() else 0.0
var _bell_hold := 0.0
var _bell_trim_db := 0.0
var _score_shutdown := false
var _quitting := false
var _ski_target_db := -80.0
var _glide_db := -80.0
var _wind_db := -80.0
var _cave_db := -80.0
var _combat_focus := 0.0
var _ambient_trim := 0.0
var _ski_target_pitch := 1.0
var _ski_motion_age := 1.0
var _brake_cooldown := 0.0
var _landing_cooldown := 0.0
var _ice_crack_cooldown := 0.0
var _strike_cooldown := 0.0
enum Action { SWISH, RUSH, HEAVY, FROST, BELL }
@onready var _actions: Array[AudioStreamPlayer] = [$EnemySwish, $EnemyRush, $EnemyHeavy, $EnemyFrost, $ListeningBell]
var _action_levels: Array[float] = []
var _action_cooldown := 0.0
var _boss_telegraph_cooldown := 0.0
var _narrative_cooldown := 0.0
var _pickup_cooldown := 0.0
var _paper_cooldown := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for channel in get_children():
		if channel is AudioStreamPlayer:
			channel.bus = "Score" if channel == _music else "Trail"
	for channel in _actions:
		channel.bus = "Combat"
		_action_levels.append(channel.volume_db)
	for channel in [_player_attack, _player_hurt, _enemy_hurt, _enemy_die, _skill_iceblade,
			$ShieldBind, $CounterCut, $PostureBreak, $IceStrike, _boss_telegraph]:
		channel.bus = "Combat"
	# Changing pitch on one player also bends the tails of its earlier notes.
	_reeds.append($OrganPipe)
	for i in 4:
		var pipe := $OrganPipe.duplicate() as AudioStreamPlayer
		pipe.name = "OrganPipe%d" % (i + 2)
		add_child(pipe)
		_reeds.append(pipe)
	_other_music.bus = _music.bus
	_other_music.name = "ScoreB"
	add_child(_other_music)
	_set_stream_looping(_ski_loop.stream)
	_set_stream_looping(_wind_loop.stream)
	_set_stream_looping(_cave_loop.stream)
	var tree := get_tree()
	tree.root.tree_exiting.connect(_release_all_audio_for_shutdown)
	if not OS.has_feature("web"):
		tree.root.close_requested.connect(request_quit)
		tree.auto_accept_quit = false

func _process(delta: float) -> void:
	if _score_shutdown:
		return
	_update_score(delta)
	if _contact_kind != Impact.Kind.MISS:
		_play_contact()
	_action_cooldown = maxf(0, _action_cooldown - delta)
	_ski_motion_age += delta
	_brake_cooldown = maxf(_brake_cooldown - delta, 0.0)
	_landing_cooldown = maxf(_landing_cooldown - delta, 0.0)
	_ice_crack_cooldown = maxf(_ice_crack_cooldown - delta, 0.0)
	_strike_cooldown = maxf(0.0, _strike_cooldown - delta)
	_boss_telegraph_cooldown = maxf(_boss_telegraph_cooldown - delta, 0.0)
	_narrative_cooldown = maxf(_narrative_cooldown - delta, 0.0)
	_pickup_cooldown = maxf(_pickup_cooldown - delta, 0.0)
	_paper_cooldown = maxf(_paper_cooldown - delta, 0.0)
	if _ski_motion_age > 0.22:
		_ski_target_db = -80.0
	var release := 140.0 if _brake_cooldown > 0.0 and _ski_target_db < _glide_db else 52.0
	_glide_db = move_toward(_glide_db, maxf(-80.0, _ski_target_db+_turn_trim_db), release * delta)
	var trim := _step_ambient_trim(delta)
	_ski_loop.volume_db = maxf(-80.0, _glide_db + trim)
	_ski_loop.pitch_scale = move_toward(_ski_loop.pitch_scale, _ski_target_pitch, 0.65 * delta)
	var environment := _get_environment_targets()
	environment.x = maxf(-80.0, environment.x + _turn_trim_db)
	_wind_db = move_toward(_wind_db, environment.x, 30.0 * delta)
	_cave_db = move_toward(_cave_db, environment.y, 30.0 * delta)
	_wind_loop.volume_db = maxf(-80.0, _wind_db + trim)
	_cave_loop.volume_db = maxf(-80.0, _cave_db + trim)
	_update_loop_playback(_ski_loop, _ski_target_db)
	_update_loop_playback(_wind_loop, float(environment[0]))
	_update_loop_playback(_cave_loop, float(environment[1]))

# Only sustained snow and weather move behind a tell. Use the undimmed
# glide for the score so a strike cannot be mistaken for a stop.
func _step_ambient_trim(delta: float) -> float:
	if _combat_focus <= 0.0 and is_zero_approx(_ambient_trim):
		return 0.0
	var level := clampf(float(TrailOptions.values.combat) / 50.0, 0.0, 1.0)
	if level == 0.0 or AudioServer.is_bus_mute(AudioServer.get_bus_index("Combat")):
		_combat_focus = 0.0
	var target := -8.5 * smoothstep(0.0, 0.32, _combat_focus) * level
	_ambient_trim = move_toward(_ambient_trim, target, delta * (196.0 if target < _ambient_trim else 43.0))
	_combat_focus = maxf(0.0, _combat_focus - delta)
	return _ambient_trim


func update_player_motion(speed_ratio: float, is_braking: bool, is_grounded: bool) -> void:
	_ski_motion_age = 0.0
	var ratio := clampf(speed_ratio, 0.0, 1.0)
	_ski_target_db = lerpf(-40.0, -13.0, pow(ratio, 0.72)) if is_grounded and ratio > 0.04 else -80.0
	if _ski_target_db > -80.0:
		if is_braking:
			_ski_target_db -= 5.0
		else:
			_ski_target_pitch = lerpf(0.88, 1.10, ratio)

func play_brake_snow(speed_ratio: float) -> void:
	if _brake_cooldown > 0.0 or _brake_snow.playing or _brake_snow.stream == null:
		return
	var load_ratio := smoothstep(0.06, 0.90, speed_ratio)
	var pitch := lerpf(0.93, 1.04, load_ratio)
	_brake_cooldown = _brake_snow.stream.get_length() / pitch + 0.025
	_brake_snow.volume_db = _brake_level + _turn_trim_db + lerpf(-17.0, -2.0, load_ratio)
	_play_with_pitch(_brake_snow, pitch)

func play_landing_snow(intensity: float = 0.5) -> void:
	if _landing_cooldown > 0.0:
		return
	_landing_cooldown = 0.12
	_landing_snow.volume_db = lerpf(-19.0, -10.0, clampf(intensity, 0.0, 1.0)) + _turn_trim_db
	_play_with_pitch(_landing_snow, randf_range(0.90, 1.00))

func play_ice_crack() -> void:
	if _ice_crack_cooldown > 0.0:
		return
	_ice_crack_cooldown = 0.22
	_play_with_pitch(_ice_crack, randf_range(0.89, 0.99))

func play_ice_strike() -> void:
	# Multiple shards can land in one beat. Keep the first onset intact.
	if _strike_cooldown > 0.0: return
	_strike_cooldown = 0.115
	_play($IceStrike)

func play_combat_bell(reply: bool) -> void:
	# The same bell in the village still belongs to the environment.
	$ListeningBell.volume_db = _action_levels[Action.BELL] - (2.0 if reply else 0.0)
	_play_with_pitch($ListeningBell, 0.9074 if reply else 0.6798)

func play_enemy_action(source: Node2D, action: Action) -> void:
	if _action_cooldown > 0.0: return
	var screen := source.get_viewport_rect()
	var point := source.get_global_transform_with_canvas().origin
	if not screen.grow(64).has_point(point): return
	_action_cooldown = 0.075
	_combat_focus = maxf(_combat_focus, 0.28)
	var channel := _actions[action]
	var level := _action_levels[action]
	channel.volume_db = level - 7.0 * clampf(point.distance_to(screen.get_center()) / (screen.size.x * 0.5), 0, 1)
	_play_with_pitch(channel, randf_range(0.96, 1.03))

func play_boss_telegraph(pitch := 1.0) -> void:
	if _boss_telegraph_cooldown > 0.0:
		return
	_boss_telegraph_cooldown = 0.54
	_combat_focus = maxf(_combat_focus, 0.54)
	_play_with_pitch(_boss_telegraph, pitch * randf_range(0.96, 1.04))

func play_home_bell(reply: bool) -> void:
	_bell_hold = 1.25
	_play($ReplyBell if reply else $HomeBell)


func play_pipe(step: int) -> void:
	# Keep the mechanisms in the harmony of the local trail. The stored
	# five-jump phrase is absolute, even when heard from a different page.
	var scale: Array = [55, 57, 59, 62, 64, 67]
	match _score_key:
		"GlacierMaze": scale = [55, 57, 60, 62, 65, 67]
		"BlizzardHighlands": scale = [55, 57, 60, 62, 64, 67]
		"IceCave": scale = [55, 58, 60, 63, 65, 67]
	play_pipe_note(scale[clampi(step, 0, scale.size() - 1)])


func play_pipe_note(midi: int) -> void:
	_bell_hold = maxf(_bell_hold, 0.92)
	var pipe := _reeds[_next_reed]
	_next_reed = (_next_reed + 1) % _reeds.size()
	# The recorded pipe sounds at G3.
	_play_with_pitch(pipe, pow(2.0, (clampi(midi, 55, 67) - 55) / 12.0))

func play_narrative_chime() -> void:
	if _narrative_cooldown > 0.0:
		return
	_narrative_cooldown = 0.52
	if _pickup.playing: _pickup.stop()
	_play_with_pitch(_narrative_chime, 1.0)

func _play_with_pitch(player: AudioStreamPlayer, pitch: float) -> void:
	if player == null or player.stream == null:
		return
	player.pitch_scale = pitch
	_play(player)

func _update_loop_playback(player: AudioStreamPlayer, target_db: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if target_db > -70.0:
		if not player.playing:
			player.play()
	elif player.playing and player.volume_db <= -70.0:
		player.stop()

func _set_stream_looping(stream: AudioStream) -> void:
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(round(wav.get_length() * float(wav.mix_rate)))

func _get_environment_targets() -> Vector2:
	if get_tree().has_group("victory_sequence"):
		return Vector2(-80.0, -80.0)
	var scene_name := ""
	if get_tree().current_scene != null:
		scene_name = get_tree().current_scene.name
	# Follow the same slow envelope as the score. Short hops must not
	# switch the weather, and the four duels retain their full ambience.
	var motion := -_trail_trim_db / SLIDE_TRIM_DB if _score_key in TRAIL_SCORES else 1.0
	match scene_name:
		"TestMap":
			if GameManager.current_room_id in ENTRY_OPEN_AIR:
				return Vector2(-31.0, -80.0)
		"BlizzardHighlands":
			var map := get_tree().current_scene
			var trim: float = map.weather_trim_db() if map.has_method("weather_trim_db") else 0.0
			return Vector2(lerpf(-29.0, -18.0, motion) + trim, -80.0)
		"SnowyPeak":
			return Vector2(lerpf(-27.0, -22.0, motion), -80.0)
		"GlacierMaze":
			return Vector2(-31.0, -80.0)
		"PackTraverse", "NorthTraverse":
			return Vector2(lerpf(-36.0, -30.0, motion), -80.0)
		"EndingVillage":
			return Vector2(-42.0, -80.0)
		"IceCave":
			return Vector2(-38.0, lerpf(-27.0, -21.0, motion))
	return Vector2(-80.0, -80.0)

func _stop_all_audio() -> void:
	for child in get_children():
		if child is ScorePlayer:
			child.release()
		elif child is AudioStreamPlayer:
			(child as AudioStreamPlayer).stop()

func request_quit() -> void:
	if _quitting:
		return
	_quitting = true
	var tree := get_tree()
	tree.paused = true
	var fade := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	var master := AudioServer.get_bus_volume_db(0)
	fade.tween_method(func(db: float): AudioServer.set_bus_volume_db(0, db), master, master - 60.0, 0.08) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await fade.finished
	_release_all_audio_for_shutdown()
	# The mixer drops its playback references asynchronously, after stop().
	await tree.create_timer(0.08, true, false, true).timeout
	tree.quit()


func _release_all_audio_for_shutdown() -> void:
	if _score_shutdown:
		return
	_score_shutdown = true
	for child in get_children():
		if child is ScorePlayer:
			child.release()
		elif child is AudioStreamPlayer:
			var player := child as AudioStreamPlayer
			player.stop()
			player.stream = null

# A single nine-beat reply, not a chapter loop.
var _coda_left := 0.0
const CODA := "WhiteNightCoda"
const DAYBREAK := preload("res://assets/sounds/music/white_night_daybreak.ogg")

# 片头、回村、五幕与四位守锁者的双阶段乐曲。
const MUSIC_MAP: Dictionary = {
	"Guard":             "res://assets/sounds/music/keepers.ogg",
	"GuardRise":         "res://assets/sounds/music/keepers_rise.ogg",
	"Lynx":              "res://assets/sounds/music/starfrost.ogg",
	"LynxRise":          "res://assets/sounds/music/starfrost_rise.ogg",
	"Giant":             "res://assets/sounds/music/diehammer.ogg",
	"GiantRise":         "res://assets/sounds/music/diehammer_rise.ogg",
	"King":              "res://assets/sounds/music/crownless.ogg",
	"KingRise":          "res://assets/sounds/music/crownless_rise.ogg",
	"WhiteNight":        "res://assets/sounds/music/white_night.ogg",
	"WhiteNightRise":    "res://assets/sounds/music/white_night_rise.ogg",
	"MainMenu":          "res://assets/sounds/music/main_menu.ogg",
	"Hearth":            "res://assets/sounds/music/hearth.ogg",
	"TestMap":           "res://assets/sounds/music/snow_entrance.ogg",
	"GlacierMaze":       "res://assets/sounds/music/glacier_maze.ogg",
	"BlizzardHighlands": "res://assets/sounds/music/blizzard.ogg",
	"IceCave":           "res://assets/sounds/music/ice_cave.ogg",
	"SnowyPeak":         "res://assets/sounds/music/snowy_peak.ogg",
}

# ── 工具 ─────────────────────────────────────────────────────
func _play(player: AudioStreamPlayer) -> void:
	if player and player.stream != null and DisplayServer.get_name() != "headless":
		player.play()

var _preview_at := 0

func preview_level(key: String) -> void:
	var now := Time.get_ticks_msec()
	if now < _preview_at:
		return
	_preview_at = now + 240
	if key == "combat":
		_play(_player_attack)
	else:
		play_landing_snow(0.5)

func play_player_attack() -> void:
	_combat_focus = maxf(_combat_focus, 0.21)
	_play(_player_attack)

func play_player_hurt()    -> void: _play_with_pitch(_player_hurt, randf_range(0.97, 1.03))
func play_player_jump() -> void:
	_player_jump.volume_db = -19.0 + _turn_trim_db
	_play(_player_jump)

func play_page() -> void:
	if _paper_cooldown > 0: return
	_paper_cooldown = 0.14
	_play($Page)

func play_clasp() -> void:
	_play($Clasp)

func play_skill_iceblade() -> void: _play(_skill_iceblade)
func play_portal()         -> void: _play(_portal)

func play_pickup() -> void:
	# Story bells take priority over coins, never the other way around.
	if _pickup_cooldown > 0.0 or _narrative_cooldown > 0.0: return
	_pickup_cooldown = 0.24
	_play(_pickup)

# One chord per swing, even when a cut or split ice blade catches a group.
func play_contact(hit: Impact) -> void:
	if hit.kind >= _contact_kind:
		_contact_kind = hit.kind
		_contact_heavy = hit.heavy
	_finish = _finish or hit.lethal

func _play_contact() -> void:
	if _contact_kind in [Impact.Kind.ANSWER, Impact.Kind.BREAK]:
		_combat_focus = maxf(_combat_focus, 0.29)
	match _contact_kind:
		Impact.Kind.BREAK: _play($PostureBreak)
		Impact.Kind.ANSWER: _play($CounterCut)
		Impact.Kind.ARMOUR: _play($ShieldBind)
		Impact.Kind.CUT: _play_with_pitch(_enemy_hurt, 0.85 if _contact_heavy else 1.0)
	if _finish:
		_play(_enemy_die)
	_contact_kind = Impact.Kind.MISS
	_contact_heavy = false
	_finish = false

const SECOND_PHASE_GROUP := &"guardian_second_phase"
const DUELS := {
	"star_vault":{"cue":"Lynx","flag":"boss1_defeated","actor":^"IceLynxBoss"},
	"wind_chapel":{"cue":"Guard","flag":"boss2_defeated","actor":^"FrozenGuardBoss"},
	"chain_crucible":{"cue":"Giant","flag":"boss3_defeated","actor":^"AvalancheGiantBoss"},
	"crown_sanctum":{"cue":"King","flag":"final_boss_defeated","actor":^"SnowKingBoss"},
}
const NEIGHBOURS := {"IntroCabin":"MainMenu","Victory":"Hearth",
	"ForestPost":"TestMap","RimeWorks":"GlacierMaze","WindAbbey":"BlizzardHighlands",
	"ChimeFault":"IceCave","MoonTraverse":"SnowyPeak",
	"NewGameIntro":"MainMenu","PackTraverse":"TestMap","NorthTraverse":"BlizzardHighlands"}
const TRAIL_SCORES := {
	"TestMap": "res://assets/sounds/music/snow_entrance_side.ogg",
	"GlacierMaze": "res://assets/sounds/music/glacier_maze_side.ogg",
	"BlizzardHighlands": "res://assets/sounds/music/blizzard_side.ogg",
	"IceCave": "res://assets/sounds/music/ice_cave_side.ogg",
	"SnowyPeak": "res://assets/sounds/music/snowy_peak_side.ogg",
}
const SLIDE_TRIM_DB := 4.5
const ENTRY_OPEN_AIR := ["training_yard","training_ridge","mountain_pass","cedar_valley","bell_hill",
	"lift_gorge","mentor_observatory","glacier_pass","post_cutting","mail_viaduct","east_post"]

func score_for(scene_name: String, room: String, scene: Node) -> String:
	if scene_name == "SnowyPeak" and scene and scene.get_tree().has_group("victory_sequence"):
		return "Hearth"
	# The prelude continues indoors. Re-entering from the snow is not a new game.
	if scene_name in ["IntroCabin", "EndingVillage"]:
		if GameManager.has_story_flag("descent_homecoming_complete"):
			return "Hearth"
		if scene_name == "EndingVillage" or _score_key == "TestMap":
			return "TestMap"
	if room == "crown_sanctum" and scene.has_node("WhiteNightEcho"):
		var shadow = scene.get_node("WhiteNightEcho")
		if shadow._is_dead:
			return CODA
		return "WhiteNightRise" if shadow.mountain_awake() else "WhiteNight"
	if room == "crown_sanctum" and _score_key == CODA and _coda_left > 0.0 and not scene.has_node("SnowKingBoss"):
		return CODA
	if DUELS.has(room) and (not GameManager.has_story_flag(DUELS[room].flag) \
			or (room == "crown_sanctum" and scene.has_method("can_retry_court") and scene.can_retry_court())):
		var actor := scene.get_node_or_null(DUELS[room].actor)
		if actor:
			return String(DUELS[room].cue) + ("Rise" if actor.is_in_group(SECOND_PHASE_GROUP) else "")
	var key: String = NEIGHBOURS.get(scene_name,scene_name)
	return key if MUSIC_MAP.has(key) else ""

func _update_score(delta: float) -> void:
	if not get_tree().paused:
		_coda_left = maxf(0.0, _coda_left - delta)
	var scene := get_tree().current_scene
	if scene:
		var room := GameManager.current_room_id if GameManager.current_room_scene == scene.scene_file_path else ""
		play_music_for_scene(score_for(scene.scene_file_path.get_file().get_basename(),room,scene))
	var shadow = scene.get_node_or_null("WhiteNightEcho") if _music.cue == "WhiteNight" and scene else null
	_turn = shadow.changeover if shadow else null
	var between: bool = shadow != null and _score_key == "WhiteNight" and shadow.phase >= 2
	if _music.cue == CODA or _other_music.cue == CODA:
		_music.hold(get_tree().paused)
		_other_music.hold(get_tree().paused)
		if get_tree().paused:
			return
	if _music.cue == "WhiteNight":
		_music.hold(_turn != null and get_tree().paused)
		if _turn and get_tree().paused:
			return
	if _turn and _turn.take_downbeat():
		_music.first_bar(ScorePlayer.BETWEEN if between else 1.0)
	elif _score_key in TRAIL_SCORES:
		if scene and not get_tree().paused:
			_music.follow_trail(scene.has_method("on_side_trail") and scene.on_side_trail(), delta)
	else:
		_music.advance(_score_key.ends_with("Rise"), delta, between)
	var trim := _step_trail_trim(_score_key,_glide_db,delta)
	trim += _step_bell_trim(_score_key,delta)
	var gain := _music_target*db_to_linear(trim)
	if _turn:
		gain *= _turn.score_gain()
	if _mix_time <= 0.0:
		if _turn or _score_key in TRAIL_SCORES or _score_key == "Hearth":
			_music.apply_mix(gain, _music.phase)
		return
	_mix_time = maxf(0.0,_mix_time-delta)
	var blend := smoothstep(0.0,1.0,1.0-_mix_time/_mix_duration)
	_music.apply_mix(lerpf(_to_gain, gain, blend), _music.phase)
	_other_music.apply_mix(_from_gain * (1.0 - blend), _other_music.phase)
	if _mix_time == 0.0:
		_other_music.release()


func _step_bell_trim(key: String, delta: float) -> float:
	if key not in TRAIL_SCORES and key != "Hearth":
		_bell_hold = 0.0
		_bell_trim_db = 0.0
		return 0.0
	# Make space for the player's tune. Five notes should cause a single dip.
	var sounding := _bell_hold > 0.0
	_bell_hold = maxf(0.0, _bell_hold - delta)
	_bell_trim_db = move_toward(_bell_trim_db, -6.0 if sounding else 0.0, delta * (48.0 if sounding else 3.8))
	return _bell_trim_db


func _step_trail_trim(key: String, snow_db: float, delta: float) -> float:
	if key not in TRAIL_SCORES:
		_trail_trim_db = 0.0
		return 0.0
	# Follow sustained ski contact, not individual footfalls or short hops.
	var target := -SLIDE_TRIM_DB * smoothstep(-37.0, -24.0, snow_db)
	_trail_trim_db = move_toward(_trail_trim_db,target,delta*(2.8 if target<_trail_trim_db else 1.6))
	return _trail_trim_db


func play_music_for_scene(key: String) -> void:
	if key == _score_key:
		return
	var old := _score_key.trim_suffix("Rise")
	var base := key.trim_suffix("Rise")
	_score_key = key
	if old == base:
		return

	var outgoing := _music
	_music = _other_music
	_other_music = outgoing
	_from_gain = outgoing.gain if outgoing.playing else 0.0
	# Turning back during a fade must not restart the receding phrase.
	var returning := _music.playing and _music.cue == base
	_to_gain = _music.gain if returning else 0.0
	var duet := MUSIC_MAP.has(base + "Rise")
	# Leave room for attacks above the drums without burying the trail themes.
	var level := -7.5 if duet else -9.0
	if base in ["Giant", "Guard"]: level = -8.5
	if base == "MainMenu": level = -11.0
	_music_target = db_to_linear(level)
	if not returning and base == CODA:
		_coda_left = DAYBREAK.get_length()
		_music.begin(CODA, DAYBREAK, null, false, false)
	elif not returning:
		var calm := load(MUSIC_MAP[base]) as AudioStreamOggVorbis if MUSIC_MAP.has(base) else null
		if base in TRAIL_SCORES:
			_music.begin_trail(base, calm, load(TRAIL_SCORES[base]))
		else:
			var rise := load(MUSIC_MAP[base + "Rise"]) as AudioStreamOggVorbis if duet else null
			_music.begin(base, calm, rise, key.ends_with("Rise"))
	_mix_duration = 1.25
	if key == CODA:
		_mix_duration = 0.18
	elif old == "MainMenu" and key == "TestMap":
		_mix_duration = 1.8
	elif key == "MainMenu" and _from_gain == 0.0:
		_mix_duration = 1.35
	_mix_time = _mix_duration


func stop_music() -> void:
	play_music_for_scene("")
