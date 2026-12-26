extends AudioStreamPlayer
## One cue, optionally with a second arrangement sharing its downbeat.

const PHASE_SECONDS := 0.48
const FORK_SECONDS := 3.0
const BETWEEN := 0.46

var cue := ""
var gain := 0.0
var phase := 0.0
var _trail := false
var _web_rise: AudioStreamPlayer
var _playhead := 0.0
var _held := false
var _web_context: JavaScriptObject
static var _sample_users := {}


func begin(key: String, calm: AudioStreamOggVorbis, rise: AudioStreamOggVorbis, raised: bool, looping := true) -> void:
	release()
	if calm == null:
		return
	cue = key
	if OS.has_feature("web"):
		_web_context = JavaScriptBridge.get_interface("window").trailAudioContext
		for part in [calm, rise]:
			if part:
				_sample_users[part] = _sample_users.get(part, 0) + 1
	calm.loop = looping
	stream = calm
	if not looping and OS.has_feature("web"):
		playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE
	if rise != null:
		rise.loop = true
		if OS.has_feature("web"):
			_prepare_samples(calm, rise)
		else:
			# Never seek the second track using a reported playback time. It can
			# lag the actual beat, especially after pausing or looping.
			var duet := AudioStreamSynchronized.new()
			duet.stream_count = 2
			duet.set_sync_stream(0, calm)
			duet.set_sync_stream(1, rise)
			stream = duet
	first_bar(1.0 if raised else 0.0)


func first_bar(weight: float) -> void:
	# Only re-strike after a through-composed pause, never on a normal
	# phase blend. Both stems must return to the same sample.
	apply_mix(0.0, weight)
	start_together()


func begin_trail(key: String, main: AudioStreamOggVorbis, side: AudioStreamOggVorbis) -> void:
	begin(key, main, side, false)
	_trail = side != null


func follow_trail(side: bool, delta: float) -> void:
	if _trail:
		# The same pair keeps playing through every room in the district.
		phase = move_toward(phase, 1.0 if side else 0.0, delta / FORK_SECONDS)


func start_together(offset := 0.0) -> void:
	_held = false
	_playhead = offset
	# The browser also uses samples for default single-stem trail cues.
	set_process(OS.has_feature("web"))
	if DisplayServer.get_name() != "headless":
		play(offset)
		if _web_rise and _web_rise.stream:
			_web_rise.play(offset)


func _process(delta: float) -> void:
	if playing and (not _web_context or _web_context.state == "running"):
		_playhead += delta


func hold(held: bool, at := -1.0) -> void:
	if OS.has_feature("web"):
		_hold_samples(held,at)
	elif stream_paused != held:
		stream_paused = held


func _hold_samples(held: bool, at: float) -> void:
	# Web samples count previous pauses again on a second resume. Stop
	# both stems and give them one offset measured only while playing.
	if held and playing:
		_held = true
		if at >= 0.0:
			_playhead = at
		if stream is AudioStreamOggVorbis and stream.loop:
			_playhead = fposmod(_playhead,stream.get_length())
		stop()
		if _web_rise:
			_web_rise.stop()
	elif not held and _held:
		_held = false
		if _playhead < stream.get_length():
			start_together(_playhead)


func _prepare_samples(calm: AudioStreamOggVorbis, rise: AudioStreamOggVorbis) -> void:
	# A single-threaded Web export can starve the software mixer during
	# map loads. Decode both parts before starting either on the browser clock.
	if not _web_rise:
		_web_rise = AudioStreamPlayer.new()
		_web_rise.bus = bus
		_web_rise.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE
		add_child(_web_rise)
	_web_rise.stream = rise
	playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE
	for part in [calm, rise]:
		if not AudioServer.is_stream_registered_as_sample(part):
			AudioServer.register_stream_as_sample(part)


func apply_mix(level: float, progress: float) -> void:
	gain = level
	phase = progress
	var weight := smoothstep(0.0, 1.0, phase)
	# Keep the same transition and downbeat on native and browser playback.
	var calm_gain := 1.0 - weight
	var rise_gain := weight * 0.83
	if _trail:
		# The variations share a quiet bass. Compensate for the two different
		# leads without doubling the bass or dipping by 2.5 dB at the fork.
		var scale := 1.0 + 1.2 * weight * calm_gain
		calm_gain *= scale
		rise_gain = weight * scale
	if _web_rise and _web_rise.stream:
		volume_linear = level * calm_gain
		_web_rise.volume_linear = level * rise_gain
	else:
		volume_linear = level
		if stream is AudioStreamSynchronized:
			var duet := stream as AudioStreamSynchronized
			duet.set_sync_stream_volume(0, linear_to_db(maxf(0.0001, calm_gain)))
			duet.set_sync_stream_volume(1, linear_to_db(maxf(0.0001, rise_gain)))


func advance(raised: bool, delta: float, between := false) -> void:
	var target := BETWEEN if between else (1.0 if raised else 0.0)
	if phase != target:
		apply_mix(gain, move_toward(phase, target, delta / PHASE_SECONDS))


func release() -> void:
	_held = false
	_trail = false
	set_process(false)
	hold(false)
	stop()
	if _web_rise: _web_rise.stop()
	if OS.has_feature("web"):
		# Crossfades may still have the same stem on the other player.
		for part in [stream, _web_rise.stream if _web_rise else null]:
			if not _sample_users.has(part): continue
			_sample_users[part] -= 1
			if _sample_users[part] == 0:
				_sample_users.erase(part)
				if AudioServer.is_stream_registered_as_sample(part):
					# 4.6 exposes registration but not its inverse to GDScript.
					JavaScriptBridge.eval("window.releaseTrailSample?.('%s')" % str(part.get_instance_id()), true)
		_web_context = null
	stream = null
	if _web_rise: _web_rise.stream = null
	playback_type = AudioServer.PLAYBACK_TYPE_DEFAULT
	cue = ""
	gain = 0.0
	phase = 0.0
