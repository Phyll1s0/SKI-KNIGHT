extends AudioStreamPlayer
## One cue, optionally with a second arrangement sharing its downbeat.

const PHASE_SECONDS := 0.48
const BETWEEN := 0.46

var cue := ""
var gain := 0.0
var phase := 0.0
var _web_rise: AudioStreamPlayer


func begin(key: String, calm: AudioStreamOggVorbis, rise: AudioStreamOggVorbis, raised: bool) -> void:
	release()
	if calm == null:
		return
	cue = key
	calm.loop = true
	stream = calm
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
	if DisplayServer.get_name() != "headless":
		play()
		if _web_rise and _web_rise.stream:
			_web_rise.play()


func hold(held: bool) -> void:
	if stream_paused != held:
		stream_paused = held
		if _web_rise and _web_rise.stream:
			_web_rise.stream_paused = held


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
	if _web_rise and _web_rise.stream:
		volume_linear = level * (1.0 - weight)
		_web_rise.volume_linear = level * weight
	else:
		volume_linear = level
		if stream is AudioStreamSynchronized:
			var duet := stream as AudioStreamSynchronized
			duet.set_sync_stream_volume(0, linear_to_db(maxf(0.0001, 1.0 - weight)))
			duet.set_sync_stream_volume(1, linear_to_db(maxf(0.0001, weight)))


func advance(raised: bool, delta: float, between := false) -> void:
	var target := BETWEEN if between else (1.0 if raised else 0.0)
	if phase != target:
		apply_mix(gain, move_toward(phase, target, delta / PHASE_SECONDS))


func release() -> void:
	hold(false)
	stop()
	stream = null
	if _web_rise:
		_web_rise.stop()
		_web_rise.stream = null
	playback_type = AudioServer.PLAYBACK_TYPE_DEFAULT
	cue = ""
	gain = 0.0
	phase = 0.0
