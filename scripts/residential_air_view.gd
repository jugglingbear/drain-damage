extends RefCounted
## Authored perch hardware persists after the creature leaves or dies.
const Actor = preload("res://scripts/residential_air_actor.gd")
const ROOT := "res://assets/bestiary/"
const SUPPORT_ROOT := "res://assets/world/residential/air-supports-v1/"
const PIVOT := Vector2(64,120)
static var sheets: Dictionary = {}
static var supports: Dictionary = {}

static func prepare() -> bool:
	for kind in [Actor.RATTLE,Actor.RAIN]:
		var names := ["perch","warning","flight","recuperate","death"] if kind == Actor.RATTLE else [
			"perch","warning","launch","landing","pursue","death"]
		var group := {}
		for name: String in names:
			var path: String = ROOT+kind+"/"+name+".png"
			if not ResourceLoader.exists(path,"Texture2D"): return false
			var texture := load(path) as Texture2D
			if texture == null or texture.get_size() != Vector2(1024,256): return false
			group[name] = texture
		sheets[kind] = group
	for name in ["wire","tree","branch"]:
		var path: String = SUPPORT_ROOT+name+".png"
		if not ResourceLoader.exists(path,"Texture2D"): return false
		supports[name] = load(path) as Texture2D
	return true

static func _pose(canvas: Node2D, kind: String, strip: String, frame: int,
		feet: Vector2, scale: float, facing: int, tint: Color, spin := 0.0) -> void:
	if not sheets.has(kind): return
	# Rotate around the compact body, not the transparent cell's bottom edge.
	var center := feet+Vector2(0,-21)*scale
	var position := -PIVOT*scale+Vector2(0,21)*scale
	var size := Vector2(128,128)*scale
	var points := PackedVector2Array()
	for corner: Vector2 in [position,position+Vector2(size.x,0),position+size,position+Vector2(0,size.y)]:
		points.append(center+corner.rotated(spin))
	var u := float(clampi(frame,0,3))/4.0
	var left := u+0.25 if facing > 0 else u
	var right := u if facing > 0 else u+0.25
	# World-space vertices preserve the host's camera transform, including during spin.
	canvas.draw_colored_polygon(points,tint,PackedVector2Array([
		Vector2(left,0),Vector2(right,0),Vector2(right,1),Vector2(left,1)]),sheets[kind][strip])

static func draw_perch(canvas: Node2D, spec: Dictionary, occupied: bool) -> void:
	var source := Vector2(spec.arrival.source[0],spec.arrival.source[1])
	var rain: bool = spec.species == Actor.RAIN
	var support: String = "tree" if rain else "wire"
	if supports.has(support):
		var anchor := Vector2(180,132) if rain else Vector2(90,27)
		var size := Vector2(195,270) if rain else Vector2(180,220)
		canvas.draw_texture_rect(supports[support],Rect2(source-anchor,size),false)
	if rain and supports.has("branch"):
		var scale: float = Actor.PERCH_SCALE
		canvas.draw_texture_rect(supports.branch,Rect2(source-PIVOT*scale,Vector2(128,128)*scale),false)
	if occupied:
		_pose(canvas,spec.species,"perch",0,source,Actor.PERCH_SCALE if rain else 1.0,-1,Color.WHITE)

# Project the open mouth onto the glass, then return to the ordinary flight path before lane contact.
static func draw_foreground(canvas: Node2D, actor: Actor, camera: float) -> void:
	var approach := clampf(actor.age/Actor.IMPACT,0,1)
	var retreat := smoothstep(Actor.REBOUND,Actor.LANE_ENTRY,actor.age)
	var depth := approach*approach*(1-retreat)
	var scale := lerpf(actor.scale_factor,5.6,depth)
	var jaw := Vector2(14*actor.facing,-45)
	var feet := (actor.feet-Vector2(camera,0)).lerp(actor.impact_point-jaw*scale,depth)
	feet.y -= 60*sin(PI*retreat)
	var frame := mini(2,int(approach*3))
	_pose(canvas,Actor.RAIN,"launch",frame,feet,scale,actor.facing,Color.WHITE)

static func draw(canvas: Node2D, actor: Actor) -> void:
	var strip: String = actor.state
	var frame := 0
	var spin := 0.0
	match actor.state:
		"perch": frame = int(actor.age*4)%4
		"warning": frame = mini(3,int(actor.age/Actor.WARNING*4))
		"outbound","returning":
			strip = "flight"
			frame = int(actor.age*12)%4
			spin = actor.spin
		"recuperate": frame = mini(3,int(actor.age/Actor.REST*4))
		"launch": frame = mini(3,int(actor.flight_progress()*4))
		"landing": frame = mini(3,int(actor.age/0.18*4))
		"pursue": frame = int(actor.age*10)%4
		"turn":
			strip = "pursue"
			frame = mini(2,int(actor.age*6))
		"death": frame = mini(3,int(actor.age/0.65*4))
		_: strip = "perch"
	var tint := Color(1,0.55,0.55) if actor.hit_flash > 0 else Color.WHITE
	# The supported branch-wrap has a fixed authored limb; mirror only detached poses.
	var facing: int = -1 if actor.species == Actor.RAIN and actor.state in ["perch","warning"] else actor.facing
	_pose(canvas,actor.species,strip,frame,actor.feet,actor.scale_factor,facing,tint,spin)
