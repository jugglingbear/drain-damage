extends RefCounted
## The wall fixture and the first live frame use the same texture and foot registration.
const Actor = preload("res://scripts/residential_monster.gd")
const ROOT := "res://assets/bestiary/"
const COMMON := {"entry":4,"idle":2,"brace":4,"attack":4,"recover":3,"death":4}
const BURNOUT_SMOKE := preload("res://assets/bestiary/hose-beast/burnout-smoke.png")
const WALL_SCALE := 0.6
const PIVOT := Vector2(64,120)
static var sheets: Dictionary = {}

static func prepare() -> bool:
	for kind in [Actor.VIPER,Actor.HOSE]:
		var counts := COMMON.duplicate()
		if kind == Actor.HOSE:
			counts.dormant = 1
		else:
			counts.jet = 2
			counts.burrow = 8
		var group := {}
		for strip: String in counts:
			var path: String = ROOT+kind+"/"+strip+".png"
			if not ResourceLoader.exists(path,"Texture2D"): return false
			var sheet := load(path) as Texture2D
			var height := 40 if strip == "jet" else 256
			if strip == "burrow": height = 128
			if sheet == null or sheet.get_size() != Vector2(counts[strip]*256,height):
				push_error("Invalid residential strip: "+path)
				return false
			group[strip] = sheet
		sheets[kind] = group
	return true

static func _pose(canvas: Node2D, sheet: Texture2D, index: int, feet: Vector2,
		mirror: bool, tint: Color, scale := 1.0) -> void:
	var dest := Rect2((feet-PIVOT*scale).round(),Vector2(-128 if mirror else 128,128)*scale)
	canvas.draw_texture_rect_region(sheet,dest,Rect2(index*256,0,256,256),tint)

static func draw_dormant(canvas: Node2D, feet: Vector2, offset := Vector2.ZERO) -> void:
	_pose(canvas,sheets[Actor.HOSE].dormant,0,feet+offset,false,Color.WHITE,WALL_SCALE)

static func _stream(canvas: Node2D, actor: Actor, offset: Vector2) -> void:
	var length := actor.whip_length()
	if length <= 0: return
	var root := actor.mouth()+offset
	var tip := root+actor.aim*length
	var edge := actor.aim.orthogonal()*10
	var points := PackedVector2Array([root-edge,tip-edge,tip+edge,root+edge])
	var u := float(int(actor.age*18)%2)*0.5
	var uv := PackedVector2Array([Vector2(u+.5,0),Vector2(u,0),Vector2(u,1),Vector2(u+.5,1)])
	canvas.draw_colored_polygon(points,Color.WHITE,uv,sheets[Actor.VIPER].jet)

# Both animations use brace time so pausing freezes the coil and its smoke together.
static func _burnout(canvas: Node2D, actor: Actor, feet: Vector2, tint: Color) -> void:
	var progress := clampf(actor.age / Actor.HOSE_BURNOUT, 0.0, 1.0)
	var mirror := actor.facing > 0
	var origin := Vector2(80 if mirror else 48,56)
	var dest := Rect2((feet-origin).round(),Vector2(-128 if mirror else 128,64))
	var phase := int(actor.age*12.0) % 4
	canvas.draw_texture_rect_region(BURNOUT_SMOKE,dest,Rect2(phase*256,0,256,128),
		Color(1,1,1,smoothstep(0.0,0.12,actor.age)))
	# The roll sheet moves the brass nozzle around the coil, making rotation readable.
	var frame := int(4.0 * (0.6 * progress + 2.8 * progress * progress)) % 4
	_pose(canvas,sheets[Actor.HOSE].attack,frame,feet,actor.facing > 0,tint)

static func draw(canvas: Node2D, actor: Actor, offset := Vector2.ZERO) -> void:
	var group: Dictionary = sheets[actor.species]
	var feet := actor.feet+offset
	if actor.species == Actor.HOSE and actor.state == "entry" and actor.age < actor.duration*0.1:
		draw_dormant(canvas,feet)
		return
	if actor.state == "escaped": return
	if actor.state == "crack":
		var phase := mini(7,int(actor.age*8/Actor.CRACK))
		canvas.draw_texture_rect_region(group.burrow,Rect2(feet-Vector2(64,32),Vector2(128,64)),
			Rect2(phase*256,0,256,128))
		return
	if actor.state in ["burrow","rise"]:
		var flash := Color(1,0.55,0.55) if actor.hit_flash > 0 else Color.WHITE
		_pose(canvas,group.entry,actor.pose(),feet,actor.facing>0,flash)
		return
	var strip := "attack" if actor.rolling else actor.state
	var tint := Color(1,0.55,0.55) if actor.hit_flash > 0 else Color.WHITE
	if actor.species == Actor.HOSE and actor.state == "brace":
		_burnout(canvas,actor,feet,tint)
		return
	var scale := 1.0
	if actor.species == Actor.HOSE and actor.state == "entry":
		scale = lerpf(WALL_SCALE,1.0,smoothstep(0.2,1.0,actor.age/actor.duration))
	_pose(canvas,group[strip],actor.pose(),feet,actor.facing > 0,tint,scale)
	if actor.species == Actor.VIPER:
		_stream(canvas,actor,offset)
