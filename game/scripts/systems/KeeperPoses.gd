extends RefCounted

# Frames 0..11 are painted keys. Each pair has two registered inbetweens,
# stored once and played backwards when the same limb retracts.
const LINKS := [1,12,23,3,34,45,56,36,7,37,57,38,89,39,9,35,28,2,46,59,79,4,6,5]
const QUARTERS := preload("res://scripts/enemies/pose_links.json")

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
	sprite.frame = sprite.hframes+3*pair+(step-1 if a<b else 3-step)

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
