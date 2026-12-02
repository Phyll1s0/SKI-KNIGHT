extends "res://scripts/systems/BaseMap.gd"

const VIEWS := preload("res://assets/generated/backgrounds/traverse_faces.webp")
const STONE := preload("res://assets/generated/terrain/back_mountain_schist.webp")
const BRIDGE := preload("res://scripts/systems/SnowCrossing.gd")
const WEST_BED := [Vector2(0,738),Vector2(420,738),Vector2(920,750),Vector2(1360,812),Vector2(1730,869),Vector2(2140,923),Vector2(2420,956),Vector2(2800,934),Vector2(3130,924),Vector2(3510,881),Vector2(3880,849),Vector2(4350,795),Vector2(4790,751),Vector2(5240,718),Vector2(5660,699),Vector2(5880,699)]
const EAST_BED := [Vector2(0,700),Vector2(190,700),Vector2(565,733),Vector2(1000,795),Vector2(1250,834),Vector2(1620,871),Vector2(2050,943),Vector2(2310,957),Vector2(2580,930),Vector2(2940,905),Vector2(3360,858),Vector2(3780,821),Vector2(4190,834),Vector2(4650,796),Vector2(5090,771),Vector2(5420,741),Vector2(5870,674),Vector2(6240,663)]
# Each strip can be passed underneath. Stone balconies end in a thin lip; timber spans bridge them.
const WEST_STRIPS := [
	["SnowCorbel",false,[Vector2(905,677),Vector2(1260,608),Vector2(1630,538),Vector2(1875,471)]],
	["PostWalk",true,[Vector2(1875,471),Vector2(2100,458),Vector2(2320,460)]],
	["BellSpan",true,[Vector2(2434,468),Vector2(2790,466),Vector2(3115,502)]],
	["WindTerrace",false,[Vector2(3115,502),Vector2(3640,533),Vector2(4190,554),Vector2(4590,598),Vector2(5050,656)]],
	["CatchBench",false,[Vector2(2160,646),Vector2(2480,661),Vector2(2780,745),Vector2(3135,842)]],
]
const EAST_STRIPS := [
	["HoistHead",true,[Vector2(1580,507),Vector2(1980,482),Vector2(2240,490)]],
	["Cornice",false,[Vector2(2240,490),Vector2(2630,467),Vector2(3020,416),Vector2(3355,424)]],
	["NorthBridge",true,[Vector2(3468,432),Vector2(3750,459),Vector2(4020,522)]],
	["IceTongue",false,[Vector2(4020,522),Vector2(4400,576),Vector2(4740,628),Vector2(5160,686)]],
	["MinerStair",false,[Vector2(2740,839),Vector2(3020,763),Vector2(3370,706),Vector2(3660,636),Vector2(3915,584)]]
]
@export var north := false
var bed: PackedVector2Array
var strips: Array
var sky: Sprite2D
var width: float

func _ready() -> void:
	bed=PackedVector2Array(EAST_BED if north else WEST_BED)
	strips=EAST_STRIPS if north else WEST_STRIPS
	width=bed[-1].x
	camera_limit_right=int(width)
	var floor_shape := bed.duplicate()
	floor_shape.append_array(PackedVector2Array([Vector2(width,1430),Vector2(0,1430)]))
	_mass("SnowBed",floor_shape)
	for x: float in [0.0,width-18]:
		_mass("EndButtress",PackedVector2Array([Vector2(x,-220),Vector2(x+18,-220),Vector2(x+18,1220),Vector2(x,1220)]))
	_build_sky()
	var scenery := Node2D.new()
	scenery.name="Cutaway"
	scenery.z_index=-3
	scenery.texture_repeat=CanvasItem.TEXTURE_REPEAT_MIRROR
	scenery.draw.connect(_draw_terrain.bind(scenery,floor_shape))
	add_child(scenery)
	for spec: Array in strips: _add_strip(spec)
	if north:
		var hoist = preload("res://scenes/systems/CableCar.tscn").instantiate()
		hoist.name="Incline"
		hoist.position=Vector2(1180,surface_at(1180)+16)
		hoist.travel_offset=Vector2(1555,517)-hoist.position
		hoist.speed=154
		hoist.wait_time=2.2
		hoist.first_boarding_time=1.5
		hoist.pass_from_below=true
		add_child(hoist)
	_place_rest(4380 if north else 3420)
	_place_record()
	var defs: Array[Dictionary]=[]
	if north:
		_room(defs,"north_col","双尖峰北口","鞍口背面的双齿界碑",0,1440)
		_room(defs,"north_fan","冰碛扇","地下铸链厂的卸料轨",1440,3960)
		_room(defs,"north_foot","望星坡脚","雪峰方向的圆顶观象台",3960,width)
		_room(defs,"north_rail","悬斗冰檐","斜升斗与背阴冰唇",1570,3980,559)
		_room(defs,"north_steps","矿工踏脊","沿冰碛斜切向高架的窄脊",2990,3800,782,563)
		_join(defs,"north_col","north_fan",Vector2(1440,836),"right")
		_join(defs,"north_fan","north_foot",Vector2(3960,794),"right")
		_join(defs,"north_col","north_rail",Vector2(1180,surface_at(1180)-24),"up",Vector2(1600,479))
		_join(defs,"north_fan","north_steps",Vector2(2740,881),"up",Vector2(3040,731))
		_join(defs,"north_steps","north_rail",Vector2(3760,585),"up",Vector2(3860,461))
		_join(defs,"north_rail","north_foot",Vector2(3925,472),"right",Vector2(5155,659))
	else:
		_room(defs,"pack_yard","驮铃西场","山邮双齿路牌",0,1570)
		_room(defs,"pack_basin","石拱沉谷","桥腹的背风驿舍",1570,3920)
		_room(defs,"pack_col","枕木鞍口","通向北壁的一列旧枕木",3920,width)
		_room(defs,"pack_crown","驮铃高架","凌空石拱与断开的索栏",1580,4710,615)
		_room(defs,"pack_shelf","接橇台","断口下的砾石缓台",2150,2970,811,616)
		_join(defs,"pack_yard","pack_basin",Vector2(1570,824),"right")
		_join(defs,"pack_basin","pack_col",Vector2(3920,816),"right")
		_join(defs,"pack_yard","pack_crown",Vector2(905,726),"up",Vector2(1620,518))
		_join(defs,"pack_basin","pack_shelf",Vector2(3140,896),"up",Vector2(2920,752))
		_join(defs,"pack_crown","pack_shelf",Vector2(2375,440),"down",Vector2(2375,638))
		_join(defs,"pack_crown","pack_col",Vector2(4650,581),"right",Vector2(5060,709))
	setup_map_rooms(defs)
	super._ready()
	_refresh_room_membership()
	var cam := _player.get_node("Camera2D") as Camera2D
	cam.reset_smoothing()
	cam.force_update_scroll()

func _room(defs: Array[Dictionary], id: String, title: String, mark: String, left: float, right: float, bottom:=1180.0, top:=-150.0) -> void:
	var box:=Rect2(left,top,right-left,bottom-top)
	var cam_left:=maxf(0,left-480)
	var cam_right:=minf(width,right+480)
	defs.append({"id":id,"name":title,"landmark":mark,"rect":box,"camera":Rect2(cam_left,-150,cam_right-cam_left,1330),"exits":[]})

func _join(defs: Array[Dictionary], a: String, b: String, at: Vector2, dir: String, far:=Vector2.INF) -> void:
	var kind:="main" if dir=="right" else "branch"
	var back: String={"right":"left","up":"down","down":"up"}[dir]
	for r in defs:
		if r.id==a: r.exits.append(make_room_exit(a+"_"+b,at,dir,b,kind))
		if r.id==b: r.exits.append(make_room_exit(b+"_"+a,at if far==Vector2.INF else far,back,a,kind))

func surface_at(x: float) -> float:
	for i in range(1,bed.size()):
		if x<=bed[i].x: return remap(x,bed[i-1].x,bed[i].x,bed[i-1].y,bed[i].y)
	return bed[-1].y

func _mass(id: String, poly: PackedVector2Array) -> void:
	var body:=StaticBody2D.new()
	body.name=id
	var col:=CollisionPolygon2D.new()
	col.polygon=poly
	body.add_child(col)
	add_child(body)

func _add_strip(spec: Array) -> void:
	var pts:=PackedVector2Array(spec[2])
	if spec[1]:
		var bridge:=BRIDGE.new()
		bridge.name=spec[0]
		bridge.position=pts[0]
		for p in pts: bridge.profile.append(p-bridge.position)
		bridge.rope_rail=true
		bridge.z_index=-1
		add_child(bridge)
		return
	var shelf:=StaticBody2D.new()
	shelf.name=spec[0]
	for i in range(1,pts.size()):
		var col:=CollisionPolygon2D.new()
		col.one_way_collision=true
		col.polygon=PackedVector2Array([pts[i-1],pts[i],pts[i]+Vector2.DOWN*16,pts[i-1]+Vector2.DOWN*16])
		shelf.add_child(col)
	add_child(shelf)

func _build_sky() -> void:
	sky=Sprite2D.new()
	var crop:=AtlasTexture.new()
	crop.atlas=VIEWS
	var h:=VIEWS.get_height()/2.0
	crop.region=Rect2(1,h+1 if north else 1,VIEWS.get_width()-2,h-2)
	crop.filter_clip=true
	sky.texture=crop
	sky.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	sky.z_index=-15
	add_child(sky)

func _process(delta: float) -> void:
	super._process(delta)
	if not is_instance_valid(_player): return
	var cam:=_player.get_node("Camera2D") as Camera2D
	var center:=cam.get_screen_center_position()
	var span:=get_viewport_rect().size/cam.zoom
	var sky_size:=Vector2(maxf(1780,span.x+width*0.16+64),maxf(635,span.y+155))
	sky.scale=sky_size/sky.texture.get_size()
	sky.position=Vector2(center.x+(width/2-center.x)*0.16,center.y+25+(600-center.y)*0.12)

func _place_rest(x: float) -> void:
	var fire=preload("res://scenes/systems/SavePoint.tscn").instantiate()
	fire.name="TraverseRest"
	fire.position=Vector2(x,surface_at(x)-24)
	add_child(fire)

func _place_record() -> void:
	var cache=preload("res://scenes/systems/HiddenCache.tscn").instantiate()
	cache.name="SurveyRecord"
	cache.position=Vector2(3200,400) if north else Vector2(2140,437)
	cache.cache_id="north_divide_bearing" if north else "pack_arch_bearing"
	cache.cache_title="背面的测绘片" if north else "向阳面的测绘片"
	cache.cache_description="红标的右边是山邮，左边是王庭。同一根石针，从北壁看，方向全倒过来了。" if north else "两根石针中间点着一粒红漆。测绘员把它当作南北共用的原点。"
	cache.gold_reward=28
	cache.contributes_to_trail=false
	cache.interaction_radius=80
	add_child(cache)

func _rock(c: Node2D, poly: PackedVector2Array, color: Color) -> void:
	var uv:=PackedVector2Array()
	for p in poly: uv.append(p/Vector2(875,660))
	c.draw_colored_polygon(poly,color,uv,STONE)
	var tint:=color.darkened(0.38)
	tint.a=0.64
	c.draw_colored_polygon(poly,tint)

func _snow(c: Node2D, pts: PackedVector2Array, thick: float) -> void:
	var edge:=PackedVector2Array()
	for i in range(1,pts.size()):
		var a:=pts[i-1]
		var b:=pts[i]
		var n:=ceili((b.x-a.x)/23)
		for j in n:
			var p:=a.lerp(b,float(j)/n)
			edge.append(p+Vector2.DOWN*(thick+3*sin(p.x*0.019)+2*cos(p.x*0.061)))
	edge.append(pts[-1]+Vector2.DOWN*thick)
	var brim:=pts.duplicate()
	edge.reverse()
	brim.append_array(edge)
	c.draw_colored_polygon(brim,Color("#c5dbea") if north else Color("#dae7e4"))
	c.draw_polyline(edge,Color("#88a8b6"),2.5,true)
	c.draw_polyline(pts,Color("#eff8f4"),3.5,true)
	var rng:=RandomNumberGenerator.new()
	rng.seed=int(pts[0].x+pts[0].y)
	var x:=pts[0].x+7
	while x<pts[-1].x-78:
		var length:=rng.randf_range(12,69)
		var y:=rng.randf_range(2.5,thick*0.73)
		var a:=Vector2(x,_deck_y(pts,x)+y)
		var b:=Vector2(x+length,_deck_y(pts,x+length)+y)
		c.draw_polyline(PackedVector2Array([a,a.lerp(b,0.54)+Vector2.UP*rng.randf_range(1,3),b]),Color(0.48,0.74,0.84,0.55) if north else Color(0.70,0.79,0.80,0.66),1.25,true)
		x+=length+rng.randf_range(7,55)

func _stone_arcade(c: Node2D, pts: PackedVector2Array) -> void:
	var left:=pts[0].x+16
	var right:=pts[-1].x-16
	var bays:=maxi(1,roundi((right-left)/235))
	var step:=(right-left)/bays
	for i in bays+1:
		var x:=left+step*i
		var y:=_deck_y(pts,x)+12
		var foot:=surface_at(x)+2
		var pier:=PackedVector2Array([Vector2(x-10,y),Vector2(x+11,y),Vector2(x+17,foot),Vector2(x-16,foot)])
		_rock(c,pier,Color("#aca899"))
		c.draw_line(Vector2(x-8,y+3),Vector2(x-13,foot),Color("#b2aa97"),2,true)
		for yy in range(int(y)+16,int(foot),24):
			c.draw_line(Vector2(x-10,yy),Vector2(x+11,yy+1),Color("#747568"),1.3,true)
		if i==bays: continue
		for j in 13:
			var t0:=j/13.0
			var t1:=(j+1)/13.0
			var a:=Vector2(x+step*t0,_deck_y(pts,x+step*t0)+21+64*(1-sin(t0*PI)))
			var b:=Vector2(x+step*t1,_deck_y(pts,x+step*t1)+21+64*(1-sin(t1*PI)))
			var topa:=Vector2(a.x,_deck_y(pts,a.x)+9)
			var topb:=Vector2(b.x,_deck_y(pts,b.x)+9)
			c.draw_colored_polygon(PackedVector2Array([topa,topb,b,a]),Color("#77766b"))
			var joint:=PackedVector2Array([a+Vector2.UP*11,b+Vector2.UP*11,b,a])
			c.draw_colored_polygon(joint,Color("#b7ab95").darkened(0.055*((i*3+j*7)%5)))
			c.draw_line(a+Vector2.UP*11,a,Color("#69695f"),1.4,true)

func _ice_trestle(c: Node2D, pts: PackedVector2Array) -> void:
	var first:=pts[0].x+25
	var count:=maxi(1,roundi((pts[-1].x-first)/246))
	for i in count+1:
		var x:=lerpf(first,pts[-1].x-28,float(i)/count)
		var y:=_deck_y(pts,x)+7
		var foot:=surface_at(x)
		for side: int in [-1,1]:
			var a:=Vector2(x+side*6,y)
			var b:=Vector2(x+side*21,foot)
			c.draw_line(a,b,Color("#51565c"),6,true)
			c.draw_line(a+Vector2(1,2),b+Vector2.RIGHT,Color("#857a70"),1.5,true)
			if i>0 or side==1:
				if i<count or side==-1:
					c.draw_line(Vector2(x,y+40),Vector2(x+side*48,_deck_y(pts,x+side*48)+9),Color("#6d665f"),5,true)
		for yy in range(int(y)+14,int(foot)-20,76):
			c.draw_line(Vector2(x-10,yy),Vector2(x+10,yy+16),Color("#58616a"),3,true)

func _crags(c: Node2D, pts: PackedVector2Array) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=int(pts[0].x)
	var x:=pts[0].x+rng.randf_range(40,110)
	while x<pts[-1].x-60:
		var length:=minf(rng.randf_range(95,250),pts[-1].x-4-x)
		var a:=Vector2(x,_deck_y(pts,x)+9)
		var b:=Vector2(x+length,_deck_y(pts,x+length)+9)
		var root:=a.lerp(b,rng.randf_range(0.32,0.72))
		var depth:=minf(rng.randf_range(67,146),surface_at(root.x)-root.y-14)
		var tip:=root+Vector2(length*0.06,depth)
		var knee:=b.lerp(tip,0.47)+Vector2(7,8)
		_rock(c,PackedVector2Array([a,b,knee,tip,a.lerp(tip,0.52)+Vector2(-12,4)]),Color("#879cab") if north else Color("#99988b"))
		c.draw_colored_polygon(PackedVector2Array([root,b,knee,tip]),Color(0.43,0.56,0.62,0.30))
		if north:
			for i in 6:
				var v:=a.lerp(tip,0.24+i*0.103)
				c.draw_colored_polygon(PackedVector2Array([v-Vector2(4,2),v+Vector2(5,0),v+Vector2(1,rng.randf_range(9,29))]),Color("#a0c7d4"))
		x+=length+rng.randf_range(68,210)

func _draw_terrain(c: Node2D, floor_shape: PackedVector2Array) -> void:
	var rock_color:=Color("#899eb0") if north else Color("#a49f91")
	_rock(c,floor_shape,rock_color)
	_snow(c,bed,23)
	for spec: Array in strips:
		var pts:=PackedVector2Array(spec[2])
		if not spec[1]:
			_crags(c,pts)
			var shell:=pts.duplicate()
			for i in range(pts.size()-1,-1,-1):
				var p:=pts[i]
				if i+1<pts.size(): shell.append(p.lerp(pts[i+1],0.57)+Vector2.DOWN*53)
				shell.append(p+Vector2.DOWN*(12 if i==0 or i==pts.size()-1 else 45))
			_rock(c,shell,rock_color.darkened(0.07))
			_snow(c,pts,8)
		elif north: _ice_trestle(c,pts)
		else: _stone_arcade(c,pts)
	var x:=4380.0 if north else 3420.0
	var base:=Vector2(x,surface_at(x))
	var timber:=Color("#60554d")
	c.draw_colored_polygon(PackedVector2Array([base+Vector2(-55,-72),base+Vector2(-14,-95),base+Vector2(50,-72),base+Vector2(49,-21),base+Vector2(-55,-19)]),Color("#766f60"))
	for dx in range(-49,47,13):
		c.draw_line(base+Vector2(dx,-70),base+Vector2(dx,-22),Color("#5d5a51"),2,true)
	c.draw_rect(Rect2(base+Vector2(-41,-59),Vector2(24,23)),Color("#d8ad72"))
	c.draw_line(base+Vector2(-29,-60),base+Vector2(-29,-34),timber,2,true)
	c.draw_rect(Rect2(base+Vector2(12,-60),Vector2(25,41)),Color("#454c4f"))
	c.draw_rect(Rect2(base+Vector2(33,-101),Vector2(12,22)),Color("#696861"))
	for dx in [-62,57]:
		c.draw_line(base+Vector2(dx,0),base+Vector2(dx,-72),timber,8,true)
	c.draw_colored_polygon(PackedVector2Array([base+Vector2(-78,-69),base+Vector2(-14,-102),base+Vector2(81,-74),base+Vector2(78,-65),base+Vector2(-14,-91)]),timber)
	c.draw_polyline(PackedVector2Array([base+Vector2(-78,-70),base+Vector2(-14,-103),base+Vector2(81,-75)]),Color("#e3e9db"),5,true)
	if north:
		c.draw_line(Vector2(1180,surface_at(1180)-65),Vector2(1555,436),Color("#766d63"),3,true)

func _deck_y(pts: PackedVector2Array,x: float) -> float:
	for i in range(1,pts.size()):
		if x<=pts[i].x: return remap(x,pts[i-1].x,pts[i].x,pts[i-1].y,pts[i].y)
	return pts[-1].y
