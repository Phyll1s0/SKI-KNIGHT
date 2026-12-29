extends RefCounted

# Five notes, four intervals. Only the timing of the last complete run
# is kept, in milliseconds of active play, never a replay of player inputs.
# The first five melody notes of the piano prelude, D E F# D B.
const NOTES := [62, 64, 66, 62, 59]
const ANSWER := "moon_song_returned"
var intervals: Array[int] = []


func restore(saved: Variant) -> void:
	intervals.clear()
	if not saved is Array or saved.size() != NOTES.size() - 1:
		return
	for ms in saved:
		if not (ms is float or ms is int) or not is_finite(ms) or ms < 1.0 or ms > 10000:
			intervals.clear()
			return
		intervals.append(int(ms))


func reply(sequence: Tween, light: Callable) -> void:
	if intervals.is_empty():
		return
	# Fit a whole crossing into a bar. Keep the long and short beats,
	# including the player's braking, but never let a stop mute the answer.
	var total := 0
	for ms in intervals:
		total += ms
	for i in NOTES.size():
		if i > 0:
			var beat := 1.32 * intervals[i - 1] / total
			sequence.tween_interval(clampf(beat, 0.15, 0.56))
		sequence.tween_callback(SoundManager.play_pipe_note.bind(NOTES[i]))
		sequence.tween_callback(light.bind(NOTES.size() - 1 - i))
