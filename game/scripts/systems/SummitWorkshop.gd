extends Node2D

const RIDGE := preload("res://scripts/systems/RidgeContour.gd")
const ART := preload("res://scripts/systems/AlpineStructures.gd")
const DOOR := preload("res://scenes/systems/RescueDoor.tscn")
const PLATE := preload("res://assets/generated/backgrounds/summit_workshops.png")
const FOUNDATIONS := preload("res://assets/generated/terrain/workshop_foundations.webp")
const IBEX := "res://scenes/enemies/RimeIbex.tscn"
const MINER := "res://scenes/enemies/CinderMole.tscn"
const SHELL := "res://scenes/enemies/EchoShell.tscn"
const DANCER := "res://scenes/enemies/MirrorSkater.tscn"
const ORACLE := "res://scenes/enemies/CrownOracle.tscn"
const ELITES := [
	"res://scenes/enemies/RedSailCaptain.tscn",
	"res://scenes/enemies/MillOverseer.tscn",
	"res://scenes/enemies/AstralPriestess.tscn",
]
const SPLIT := 1810
const WIDTH := 3550
const PLANS := [
	{"names":["晾帆坡","红翼工棚"],"ports":[725,785],"slot":EquipmentManager.Slot.SNOWBOARD,
	"trace":"师父药橇上的红帆，缝线和这里的一样。","mark":ART.PENNANT,
	"grade":[470,525,655,699,633,585],"arc":[395,375,435,505],"patrol":[[980,IBEX]]},
	{"names":["引水槽","水轮炉心"],"ports":[1050,1070],"slot":EquipmentManager.Slot.HELMET,
	"trace":"闸轮下压着一段烧焦的头盔衬带。","mark":ART.SERAC,
	"grade":[560,545,700,712,692,585],"arc":[453,402,427,475],"patrol":[[895,MINER],[1450,SHELL]]},
	{"names":["子午阶","旧观星台"],"ports":[790,818],"slot":EquipmentManager.Slot.GOGGLES,
	"trace":"镜架上最后一道刻度，对准了山脚的灯。","mark":ART.STAR,
	"grade":[638,609,682,665,570,585],"arc":[517,418,392,450],"patrol":[[755,DANCER],[1350,ORACLE]]},
]

var rider: CharacterBody2D
var style: int
var plan: Dictionary
var snow: PackedVector2Array
var sky := Sprite2D.new()
var flag: String

static func install(map: Node2D, rooms: Array[Dictionary], well: Node2D) -> void:
	var wing := new()
	wing.name = "SummitWorkshop"
	wing.position = Vector2(180,-14500)
	wing.rider = well.rider
	wing.style = well.route.mark
	wing.plan = PLANS[wing.style]
	wing.flag = EquipmentManager.FITTINGS[wing.plan.slot].flag
	map.add_child(wing)
	wing._build(map,rooms,well)

func _build(map: Node2D, rooms: Array[Dictionary], well: Node2D) -> void:
	var g: Array = plan.grade
	snow = PackedVector2Array([Vector2(0,g[0]),Vector2(280,g[0]),Vector2(480,g[1]),
		Vector2(780,g[2]),Vector2(1090,g[3]),Vector2(1470,g[4]),Vector2(SPLIT,g[5]),Vector2(WIDTH,g[5])])
	var shell := snow.duplicate()
	shell.append_array(PackedVector2Array([Vector2(WIDTH,1100),Vector2(0,1100)]))
	var bed := StaticBody2D.new()
	add_child(bed)
	var base := CollisionPolygon2D.new()
	base.polygon = shell
	bed.add_child(base)
	bed.z_index = -3
	bed.draw.connect(_draw_cutaway.bind(bed,shell))
	for x in [-10,WIDTH+10]:
		var end := CollisionShape2D.new()
		end.shape = RectangleShape2D.new()
		end.shape.size = Vector2(20,1600)
		end.position = Vector2(x,350)
		bed.add_child(end)
	var arc: Array = plan.arc
	var high := RIDGE.new()
	high.position.x = 443
	high.profile = PackedVector2Array([Vector2(0,arc[0]),Vector2(320,arc[1]),Vector2(700,arc[2]),Vector2(1110,arc[3])])
	high.stone = [RIDGE.Stone.TIMBER,RIDGE.Stone.ICE,RIDGE.Stone.WIND][style]
	high.thickness = 42
	high.z_index = -2
	add_child(high)
	for x in [325,810]:
		var bottom := RIDGE.height_at(snow,x+443)
		var support: Rect2 = [ART.TIMBER_PIER,ART.CRAG,ART.STONE_PIER][style]
		ART.place(self,"Pillar",support,Vector2(x+443,bottom+14),Vector2(98,bottom-high.surface_y(x)+22),Color("#91aabc"),-5)
	var band := AtlasTexture.new()
	band.atlas = PLATE
	var h := PLATE.get_height()/3.0
	band.region = Rect2(1,style*h+4,PLATE.get_width()-2,h-8)
	band.filter_clip = true
	sky.texture = band
	sky.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sky.z_index = -8
	sky.modulate = Color("#cedae2")
	var atmosphere := ShaderMaterial.new()
	atmosphere.shader = preload("res://scripts/effects/WorkshopAir.gdshader")
	atmosphere.set_shader_parameter("saturation",[0.52,0.65,0.74][style])
	atmosphere.set_shader_parameter("haze",[Color("#34495f"),Color("#24475b"),Color("#343750")][style])
	sky.material = atmosphere
	add_child(sky)
	_register(map,rooms,well)
	for spawn: Array in plan.patrol:
		var guard := (load(spawn[1]) as PackedScene).instantiate()
		guard.name = "Sentry"+str(spawn[0])
		var half: float = guard.get_node("CollisionShape2D").shape.get_rect().end.y
		guard.position = Vector2(spawn[0],RIDGE.height_at(snow,spawn[0])-half-14)
		add_child(guard)
	if not GameManager.has_story_flag(flag):
		var warden := (load(ELITES[style]) as PackedScene).instantiate()
		warden.name = "WorkshopWarden"
		var height: float = warden.get_node("CollisionShape2D").shape.get_rect().end.y
		warden.position = Vector2(2610,585-height-2)
		warden.defeated.connect(_restore,CONNECT_ONE_SHOT)
		add_child(warden)

func _draw_cutaway(bed: Node2D, shell: PackedVector2Array) -> void:
	# Mirror the same painting at the threshold. A planar projection keeps
	# the braces upright and the masonry level even on the approach slope.
	var split := snow.size() - 2
	for section in [snow.slice(0,split+1),snow.slice(split)]:
		var face: PackedVector2Array = section
		face.append(Vector2(section[-1].x,shell[-1].y))
		face.append(Vector2(section[0].x,shell[-1].y))
		var uv := PackedVector2Array()
		for p in face:
			var u := absf(p.x-SPLIT)/SPLIT
			var v := (p.y-450.0)/(shell[-1].y-450.0)
			uv.append(Vector2(lerpf(0.003,0.997,u),(style + lerpf(0.018,0.982,v))/3.0))
		bed.draw_colored_polygon(face,Color("#c7d9ec"),uv,FOUNDATIONS)
	preload("res://scripts/systems/Firn.gd").crest(bed,snow,60.0,Color.WHITE)

func _register(map: Node2D, rooms: Array[Dictionary], well: Node2D) -> void:
	var prefix: String = "rescue_"+well.route.key+"_"
	var bounds := Rect2(position,Vector2(WIDTH,950))
	for i in 2:
		var id := prefix+("pass" if i==0 else "works")
		var host := prefix+("2" if i==0 else "0")
		var x: float = plan.ports[i]
		var edge := PackedVector2Array(well.route.ledges[2 if style==2 else 1] if i==0 else well.route.bed)
		var foot := Vector2(x,RIDGE.height_at(edge,x))
		var lock := "" if i==0 else flag
		var outside := _door(well,"WorkshopGate"+str(i),foot,lock)
		outside.sill = Vector2(RIDGE.height_at(edge,x-65),RIDGE.height_at(edge,x+65))-Vector2.ONE*foot.y
		var inside := _door(self,"Gate"+str(i),Vector2(146,snow[0].y) if i==0 else Vector2(3370,585),lock)
		inside.passage_verb = "返回"
		outside.other = inside
		inside.other = outside
		var kind := "branch" if i==0 else "shortcut"
		for room in rooms:
			if room.id == host:
				var link: Dictionary = map.make_room_exit(id+"_entry",outside.global_position,"up",id,kind,"",lock)
				link.passage_peer = inside.global_position
				room.exits.append(link)
		var back: Dictionary = map.make_room_exit(id+"_return",inside.global_position,"down",host,kind,"",lock)
		back.passage_peer = outside.global_position
		var through: Dictionary = map.make_room_exit(id+"_slope",position+Vector2(SPLIT-1+i*2,585),
			"right" if i==0 else "left",prefix+("works" if i==0 else "pass"),"branch")
		var rect := Rect2(position+Vector2(0 if i==0 else SPLIT,0),Vector2(SPLIT if i==0 else WIDTH-SPLIT,950))
		rooms.append({"id":id,"name":plan.names[i],"landmark":plan.names[1],"challenge":plan.trace,
			"challenge_flag":flag,"rect":rect,"camera":bounds,"show_title":false,"exits":[back,through]})

func _door(parent: Node2D, id: String, at: Vector2, lock: String) -> Area2D:
	var door := DOOR.instantiate()
	door.name = id
	door.position = at
	door.rider = rider
	door.into_wall = true
	door.timber_hatch = style==0
	door.unlock_flag = lock
	parent.add_child(door)
	ART.place(door,"Insignia",plan.mark,Vector2(20,-112 if style==0 else -67),Vector2(58,63),Color.WHITE,1)
	return door

func _restore() -> void:
	if GameManager.has_story_flag(flag): return
	GameManager.set_story_flag(flag)
	SaveSystem.save()
	var fit: Dictionary = EquipmentManager.FITTINGS[plan.slot]
	NotificationManager.record_entry(fit.label,fit.effect)
	preload("res://scripts/ui/GearReveal.gd").on_departure(rider, plan.slot, fit.label, fit.effect)

func _process(_delta: float) -> void:
	if not is_instance_valid(rider) or absf(rider.global_position.y-global_position.y)>1600: return
	var cam := rider.get_node("Camera2D") as Camera2D
	var center := to_local(cam.get_screen_center_position())
	var span := get_viewport_rect().size / cam.zoom
	var size := sky.texture.get_size()
	sky.scale = Vector2.ONE * maxf((span.x+760)/size.x,(span.y+66)/size.y)
	var travel := clampf((center.x-span.x*0.5)/maxf(1,WIDTH-span.x),0,1)
	sky.position = center + Vector2((0.5-travel)*(size.x*sky.scale.x-span.x-4),clampf((490-center.y)*0.20,-30,30))
