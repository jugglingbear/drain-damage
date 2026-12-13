extends RefCounted
## World-space sprites for the hovering cobra and wall-mounted drains.
const Cobra = preload("res://scripts/flying_cobra.gd")
const Spout = preload("res://scripts/downspout.gd")
const ROOT := "res://assets/bestiary/"
const SIZES := {
	"flying-cobra/spit": Vector2(1024,256),
	"flying-cobra/glob": Vector2(256,64),
	"flying-cobra/poses": Vector2(1280,256),
	"flying-cobra/rotor": Vector2(96,96),
	"downspout/drop": Vector2(24,36),
	"downspout/pour": Vector2(512,304)
}
# Each house selects a matched back and front by name. The rectangles are
# logical pixels relative to the water outlet, independent of street position.
const MOUNT_ROOT := "downspout/mounts-v2/"
const MOUNTS := {
	"red": Rect2(-40,-108,112,120),
	"blue": Rect2(-40,-108,112,120)
}
const THROAT := 3.0
const HUB := [Vector2(36,-23),Vector2(38,-53),Vector2(36,-28)]
const UV := [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]
static var art: Dictionary = {}

static func prepare() -> bool:
	var sizes := SIZES.duplicate()
	for mount: String in MOUNTS:
		for suffix in ["","-lip"]:
			sizes[MOUNT_ROOT+mount+suffix] = MOUNTS[mount].size*2
	for key: String in sizes:
		var path := ROOT+key+".png"
		if not ResourceLoader.exists(path,"Texture2D"): return false
		var texture := load(path) as Texture2D
		if texture == null or texture.get_size() != sizes[key]:
			push_error("Invalid sky sprite: "+path)
			return false
		art[key] = texture
	return true

static func _rotor(canvas: Node2D, center: Vector2, angle: float, tint: Color) -> void:
	# Keep the host's world transform intact. Spin only the curled tail around its own hub.
	var points := PackedVector2Array()
	for corner: Vector2 in UV:
		points.append(center+((corner-Vector2(0.5,0.5))*42).rotated(angle))
	canvas.draw_colored_polygon(points,tint,PackedVector2Array(UV),art["flying-cobra/rotor"])

static func draw_cobra(canvas: Node2D, actor: Cobra) -> void:
	if art.is_empty(): return
	var pose := 0
	var spitting := actor.state in ["brace","volley"]
	var facing := actor.facing
	var feet := actor.feet
	var tint := Color(1,0.55,0.55) if actor.flash > 0 else Color.WHITE
	match actor.state:
		"brace": pose = 0 if actor.age < Cobra.WARNING*.45 else 1
		"volley":
			var phase := fmod(actor.age,Cobra.INTERVAL)
			pose = 2 if phase < .10 else (3 if phase < .19 else 1)
		"recoil":
			spitting = actor.age < .12
			if spitting: pose = 3
		"turn":
			var progress := actor.age/Cobra.TURN
			if progress >= 0.7: facing *= -1
			elif progress > 0.25: pose = 3
		"death","remains":
			pose = 4
			if actor.state == "death" and actor.age < 0.48:
				feet.x += 3*sin(actor.age*20)
	var size := Vector2(-128 if facing > 0 else 128,128)
	canvas.draw_texture_rect_region(art["flying-cobra/spit" if spitting else "flying-cobra/poses"],Rect2(feet-Vector2(64,120),size),
		Rect2(pose*256,0,256,256),tint)
	if spitting or pose < 3:
		var hub: Vector2 = HUB[0 if spitting else pose]
		hub.x *= -facing
		_rotor(canvas,feet+hub,actor.clock*22*facing,tint)

static func draw_globs(canvas: Node2D, actor: Cobra) -> void:
	if art.is_empty(): return
	for glob in actor.globs:
		var cell := int(glob.age*14)%4
		canvas.draw_texture_rect_region(art["flying-cobra/glob"],Rect2(glob.pos-Vector2(16,16),Vector2(32,32)),
			Rect2(cell*64,0,64,64))

static func _drips(canvas: Node2D, spout: Spout) -> void:
	for i in range(4):
		var t := (spout.age-i*0.25)/0.44
		if t < 0 or t >= 1: continue
		var bottom := lerpf(spout.outlet.y+10,spout.floor_y,t*t)
		var x := spout.outlet.x+(-5 if i%2 == 0 else 5)
		canvas.draw_texture_rect(art["downspout/drop"],Rect2(x-5,bottom-14,10,14),false)

static func mount_rect(spout: Spout) -> Rect2:
	var rect: Rect2 = MOUNTS[spout.mount]
	rect.position += spout.outlet
	return rect

static func draw_spout(canvas: Node2D, spout: Spout) -> void:
	if art.is_empty(): return
	var key := MOUNT_ROOT+spout.mount
	var rect := mount_rect(spout)
	canvas.draw_texture_rect(art[key],rect,false)
	if spout.state == "drip": _drips(canvas,spout)
	if spout.tip_y > spout.top_y: _pour(canvas,spout)
	canvas.draw_texture_rect(art[key+"-lip"],rect,false)

static func _pour(canvas: Node2D, spout: Spout) -> void:
	var time := spout.age+ (Spout.POUR if spout.state == "drain" else 0.0)
	var column := int(time*16)%4*128
	var x := spout.outlet.x-32
	# Start the texture inside the mouth. The detached trailing edge follows
	# the simulation and crops the same texture without stretching the water.
	var origin := spout.outlet.y-THROAT
	var top := origin if spout.state == "pour" else spout.top_y
	var length := spout.tip_y-top
	var ratio := 240.0/(spout.floor_y-origin)
	var start := (top-origin)*ratio
	# Crop to the simulation's moving edges. Foam spreads only on ground contact.
	canvas.draw_texture_rect_region(art["downspout/pour"],Rect2(x,top,64,length),
		Rect2(column,start,128,length*ratio))
	if spout.tip_y >= spout.floor_y:
		var splash := minf(1.0,length/24.0)
		canvas.draw_texture_rect_region(art["downspout/pour"],
			Rect2(x,spout.floor_y-26*splash,64,32*splash),Rect2(column,240,128,64))
