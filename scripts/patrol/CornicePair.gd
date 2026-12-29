extends Node2D

const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Land := preload("res://scripts/patrol/Relief.gd")

var path: PackedVector2Array
var rider: CharacterBody2D
var key: String
var _posts: Array[Sprite2D] = []
var _bank := 0
var _airborne := false

func _ready() -> void:
	z_index=-1
	for point in [2,3]:
		var side := 1.0 if point==2 else -1.0
		var foot := Land.foot(path,path[point].x-64*side)
		var marker := Goods.at(self,Goods.PENNANT,foot+Vector2.DOWN*6,107)
		marker.flip_h = point==3
		_posts.append(marker)
		_tint(marker,false)
	if GameManager.has_story_flag(key): _finish()

func _tint(post: Sprite2D, live: bool) -> void:
	post.modulate=Color(1.24,1.09,0.95) if live else Color("#a6b3c7")
	post.rotation=0.0 if live else (-0.26 if post.flip_h else 0.26)

func _finish() -> void:
	set_physics_process(false)
	for post in _posts: _tint(post,true)

func _physics_process(_dt: float) -> void:
	if not is_instance_valid(rider) or rider._is_dead or rider.is_traversing_depth(): return
	var foot := to_local(rider.global_position)+Vector2.DOWN*24
	var exit: bool= foot.x<path[0].x-45 or foot.x>path[5].x+45 or foot.y>path[2].y+90
	if exit:
		if _bank!=0: _tint(_posts[_bank-1],false)
		_bank=0
		_airborne=false
		return
	if not rider.is_on_floor():
		if _bank!=0 and foot.y<path[2].y-30: _airborne=true
		return
	var bank := 1 if foot.x<=path[2].x+14 else (2 if foot.x>=path[3].x-14 else 0)
	if bank==0 or absf(Land.foot(path,foot.x).y-foot.y)>18: return
	if _airborne and _bank!=0 and bank!=_bank:
		_finish()
		GameManager.set_story_flag(key)
		SoundManager.play_home_bell(true)
		SaveSystem.save()
		return
	_airborne=false
	_bank=bank
	_tint(_posts[bank-1],true)
