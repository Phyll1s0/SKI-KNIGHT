extends RefCounted

# Frames 0..11 are painted keys. Each pair has two registered inbetweens,
# stored once and played backwards when the same limb retracts.
const LINKS := [1,12,23,3,34,45,56,36,7,37,57,38,89,39,9,35,28,2,46,59,79,4,6,5]
const QUARTERS := preload("res://scripts/enemies/pose_links.json")

# The walkers share the same 0 -> 1 -> 2 weight transfer but use two
# different atlas layouts. Unwind the last planted step within the tell.
const WALK := [0, 12, 13, 1, 14, 15, 2]
const CROWN_WALK := [0, 12, 13, 14, 1, 15, 16, 17, 2]
const BEAR_WALK := [0, 12, 13, 14, 1, 15, 16, 17, 2, 18, 19, 20, 3, 23, 22, 21, 0]

static func windup(sprite: Sprite2D, keys: Array, elapsed: float, duration: float,
		entry_frame: int, actor := "") -> void:
	var gait := WALK
	if actor in ["king","seal"]: gait = CROWN_WALK
	if actor == "bear": gait = BEAR_WALK
	var step := maxi(0, gait.find(entry_frame))
	var reverse := actor == "bear" and step > 8
	if reverse:
		step = gait.size() - 1 - step
	var gather := minf(duration * 0.23, step / 60.0)
	if elapsed < gather:
		var slot := roundi(step * (1.0 - elapsed / gather))
		sprite.frame = gait[-1 - slot if reverse else slot]
		return
	if not actor.is_empty():
		quarter(sprite, actor, keys, smoothstep(gather, duration, elapsed))
	else:
		play(sprite, keys, elapsed - gather, duration - gather)

static func quarter(sprite: Sprite2D, actor: String, keys: Array, progress: float) -> void:
	var links: Array = QUARTERS.data[actor]
	var beat := clampf(progress,0,1)*(keys.size()-1)
	var i := mini(floori(beat),keys.size()-2)
	var a: int = keys[i]
	var b: int = keys[i+1]
	var step := roundi((beat-i)*4)
	if step==0 or step==4 or a==b:
		sprite.frame = b if step==4 else a
		return
	var pair := links.find([minf(a,b),maxf(a,b)])
	assert(pair>=0, "missing pose link %s %d -> %d" % [actor,a,b])
	# The wind mage shares the first 60 staff cells, then six shield
	# keys and their own registered inbetweens.
	var first := 66 if actor == "seal" else sprite.hframes
	sprite.frame = first+3*pair+(step-1 if a<b else 3-step)

static func play(sprite: Sprite2D, keys: Array, elapsed: float, duration: float, loop := false) -> void:
	var count := keys.size()-1
	var t := elapsed/maxf(duration,0.001)
	var beat := (fposmod(t,1) if loop else clampf(t,0,1))*count
	var i := mini(floori(beat),count-1)
	var a: int = keys[i]
	var b: int = keys[i+1]
	var step := clampi(roundi((beat-i)*3),0,3)
	if step==0 or step==3 or a==b:
		sprite.frame = b if step==3 else a
		return
	var link := LINKS.find(mini(a,b)*10+maxi(a,b))
	assert(link>=0,"unregistered keeper pose pair")
	sprite.frame = 12+2*link+(step-1 if a<b else 2-step)
