extends RefCounted

# This pilot only submits player inputs. The duel owns all motion, parries and damage.
const W := preload("res://scripts/enemies/WhiteNightEcho.gd")
const T := W.Tempest
var moves := {}
var modes := {}
var _old := -1
var _frame := 0
var _since := 0
var _jump := -1
var _run := KEY_D
var _swing := -100


func _cut(keys: Array) -> void:
	if _frame-_swing >= 33:
		keys.append(KEY_J)
		_swing = _frame


func _parry(keys: Array, boss: W) -> void:
	for blade in boss._echoes:
		if not is_instance_valid(blade) or blade.returned or blade.is_queued_for_deletion():
			continue
		var gap: Vector2 = blade.position-boss.rider.position
		if gap.dot(blade.direction)<0 and gap.length() < blade.speed*0.12+60:
			_cut(keys)
			return


func keys_for(boss: W) -> Array:
	var rider := boss.rider
	var gap := boss.position.x - rider.position.x
	var dx := absf(gap)
	var toward := KEY_D if gap > 0 else KEY_A
	var away := KEY_A if gap > 0 else KEY_D
	var move := boss.move
	var state := boss.state
	_frame += 1
	if _old != state:
		_since = 0
		_old = state
		if state == W.State.COIL:
			moves[move] = moves.get(move,0)+1
	var age := _since
	_since += 1
	var close := [toward] if dx > 84 else [KEY_S]
	if rider.is_on_floor() and dx < 84 and rider._facing*gap < 0:
		close = [toward,KEY_S]
	var keys := close
	var remaining := boss.duration - boss.time
	if state == W.State.TEMPEST:
		return _storm(boss,close,toward)
	if state in [W.State.STORM,W.State.REVEAL]:
		return [toward,KEY_S]
	var catch_ice := move in [W.Move.BLADES,W.Move.LAST_EDGE] and state not in [W.State.BREAK,W.State.OPEN]
	if move in [W.Move.TRACE,W.Move.CARVE,W.Move.TALONS] and state == W.State.COIL and remaining < 0.29:
		_jump = _frame + 12
	if state == W.State.COIL and remaining < 0.39 and move in [W.Move.TRACE,W.Move.CARVE,W.Move.TALONS,W.Move.SHIELD]:
		keys = [KEY_S]
	if state in [W.State.PASS,W.State.SET,W.State.TURN] or not rider.is_on_floor():
		keys = [KEY_S]
		if rider.velocity.y>=0 and dx<160 and gap*rider._facing < 0:
			keys.append(toward)
	if state == W.State.SET:
		if move == W.Move.REAP and remaining < 0.23:
			_jump = _frame + 14
		if move == W.Move.TALONS and age >= 7:
			_jump = _frame + 16
		if move in [W.Move.TRACE,W.Move.CARVE] and remaining < 0.17:
			_jump = _frame + 2
	if move == W.Move.SHIELD and state == W.State.COIL:
		# Release and press again: one jump does not clear the raised shield.
		if remaining >= 0.33:
			_jump = _frame + 1
		elif remaining > 0.26:
			_jump = _frame - 1
		else:
			_jump = _frame + 17
	if move == W.Move.HAMMER:
		if state == W.State.VAULT and age<34:
			if age == 0:
				_run = KEY_D if rider.position.x < W.CENTER else KEY_A
			keys = [_run]
		if (state == W.State.VAULT and age >= 34) or state == W.State.DROP:
			keys = [KEY_S]
			_jump = _frame + 14
		if state == W.State.OPEN:
			if age == 0:
				_run = away
			keys = [_run] if age < 43 else [KEY_S]
			# Leave time to land before the claw sequence. A late jump clears
			# the second fracture but costs the aerial dodge on the return.
			if boss.time >= W.Weather.SECOND_FALL-0.25 and rider.is_on_floor():
				_jump = _frame + 22
	if catch_ice:
		if state in [W.State.CAST,W.State.VAULT]:
			keys = [toward,KEY_S]
			_jump = -1
		if move == W.Move.LAST_EDGE and dx < 148 + absf(rider.velocity.x)*0.09:
			keys = [toward,KEY_S]
		if move == W.Move.BLADES and boss.phase == 2:
			for wave in boss._weather._waves:
				var x: float = wave.x + boss._weather.position.x
				if wave.age < -0.42 and absf(x-rider.position.x) < 125:
					# Keep a fast approach instead of reversing back into the hammer.
					var drift := rider.velocity.x
					if absf(drift) > 170 and x + signf(drift)*250 > W.LEFT and x + signf(drift)*250 < W.RIGHT:
						_run = KEY_D if drift > 0 else KEY_A
					elif absf(x-rider.position.x) < 45:
						_run = KEY_D if x < W.CENTER else KEY_A
					keys = [_run]
				elif wave.age < 0 and (absf(rider.velocity.x) > 45 or rider._facing * gap > 0):
					keys = [KEY_S]
				if wave.age > -0.14 and wave.age < 0.0:
					_jump = _frame + 16
		_parry(keys,boss)
		if move == W.Move.LAST_EDGE and state == W.State.COIL and age>=16 and dx<112:
			_cut(keys)
	else:
		if dx < 118 and rider.position.y >= W.BED-140 and rider._facing*gap>0 and state not in [W.State.PASS, W.State.TURN]:
			_cut(keys)
	if _frame <= _jump:
		keys.append(KEY_SPACE)
	return keys


func _storm(boss: W, close: Array, toward: Key) -> Array:
	var t := boss.tempest
	var p := boss.rider
	modes[t.mode] = true
	var keys := [KEY_S]
	if t.mode == T.Mode.AVALANCHE:
		var d := absf(t._surge_x()-p.position.x)
		if t.time>=T.SHEAR_TIME and d<288 and (p.position.x-t._surge_x())*t._wind_dir > 0:
			_jump = _frame + 13
		# Release the first jump and spring over the returning bank.
		if t._backwash and t.time >= t._backwash_at:
			var incoming := (p.position.x - t._backwash_x()) * t._backwash_dir
			if incoming > 0 and incoming < 271:
				_jump = _frame + 12
	elif t.mode == T.Mode.CORNICE:
		if absf(t._fall_x-p.position.x) < 142:
			keys = [KEY_D if t._fall_x < W.CENTER else KEY_A]
	elif t.mode == T.Mode.OPEN:
		keys = close
		if absf(p.position.x-boss.position.x) < 133:
			_cut(keys)
	else:
		keys = [KEY_S,toward]
		if t.mode == T.Mode.VOLLEY and t._high and t._next-t.time < 0.14 and p.is_on_floor():
			_jump = _frame + 34
		_parry(keys,boss)
	if t._fall_age < T.SHEAR_TIME:
		if absf(t._fall_x-p.position.x) < 90:
			keys = [KEY_D if t._fall_x < W.CENTER else KEY_A]
		elif absf(p.velocity.x) > 45:
			# Brake before turning: a simultaneous input carves back under the ice.
			keys = [KEY_S]
	if _frame <= _jump:
		keys.append(KEY_SPACE)
	return keys
