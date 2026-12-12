extends RefCounted
## Street works share the route's world coordinates. Only the car changes support during play.

const BURN := 7.0
const CAR_SCALE := 1.33
const CAR_WIDTH := 188*CAR_SCALE
const CAR_HEIGHT := 70*CAR_SCALE
const CAR_HITS := 9
const CAR_ROOT := "res://assets/world/residential/car-v2/"
const ROOT := "res://assets/world/residential/works-v1/"
const SCAFFOLD_ROOT := "res://assets/world/residential/scaffolds-v2/"
const SIZES := {"trench":Vector2(136,112),"scaffold-1":Vector2(256,120),"scaffold-2":Vector2(256,120),
	"car":Vector2(188,96),"wreck":Vector2(188,96),
	"aftermath":Vector2(188,96),
	"damage-1":Vector2(188,96),"damage-2":Vector2(188,96),
	"damage-3":Vector2(188,96),"damage-4":Vector2(188,96),
	"blast":Vector2(1536,224),"arcs":Vector2(1536,224),"fire":Vector2(1536,448)}
var hits := 0
var arc_age := 0.0
var art := {}
var destroyed := false
var elapsed := 0.0
var voice: AudioStreamPlayer
var sound: AudioStream

static func floor_at(geometry: Dictionary, x: float, base: float) -> float:
	for left in geometry.get("buckles",[]):
		var span := absf(x-float(left)-96)
		if span < 96: return base-18*(1-span/96)
	return base

static func slab_angle(geometry: Dictionary, center: float, radius: float) -> float:
	# Sample both ends of the shadow so its tilt eases across the crest and flat joins.
	var rise := floor_at(geometry,center+radius,0)-floor_at(geometry,center-radius,0)
	return atan2(rise,2*radius)

static func over_gap(geometry: Dictionary, x: float, width: float) -> bool:
	for pit in geometry.get("pits",[]):
		var overlap := minf(x+width,pit[1])-maxf(x,pit[0])
		if overlap >= width*.65: return true
	return false

func prepare() -> bool:
	for key in SIZES:
		var directory := SCAFFOLD_ROOT if key.begins_with("scaffold-") else ROOT
		if key.begins_with("damage-") or key in ["arcs","fire"]: directory = CAR_ROOT
		var texture: Texture2D = load(directory+key+".png")
		if texture == null or texture.get_size()!=SIZES[key]*2: return false
		var filtered := CanvasTexture.new()
		filtered.diffuse_texture = texture
		filtered.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		art[key] = filtered
	sound = load("res://assets/audio/sfx/city-car-v1/blast.wav")
	return sound != null

func reset() -> void:
	stop()
	hits = 0
	arc_age = 0.0
	destroyed = false
	elapsed = 0

func stop() -> void:
	if is_instance_valid(voice):
		voice.stop()
		voice.stream_paused = false

func set_paused(value: bool) -> void:
	if not is_instance_valid(voice): return
	if AudioServer.is_bus_mute(0): stop()
	else: voice.stream_paused = value

func dispose() -> void:
	stop()
	if is_instance_valid(voice): voice.queue_free()
	voice = null

# Count landed projectiles locally so the two starters share the same fuse.
func hit_car(host: Node) -> void:
	if destroyed: return
	hits += 1
	if hits == CAR_HITS: ignite(host)

func damage_stage() -> int:
	return hits >> 1

func ignite(host: Node) -> void:
	if destroyed: return
	destroyed = true
	if sound == null or AudioServer.is_bus_mute(0): return
	if not is_instance_valid(voice):
		voice = AudioStreamPlayer.new()
		voice.volume_db = -3
		voice.stream = sound
		host.add_child(voice)
	voice.play()

func advance(delta: float) -> void:
	if not destroyed and damage_stage() >= 2: arc_age = fmod(arc_age+delta,1.0)
	if not destroyed or elapsed >= BURN: return
	elapsed += delta
	if elapsed >= BURN-.000001:
		elapsed = BURN
		stop()

func burns(layout: Dictionary, hero: Rect2) -> bool:
	if not destroyed or elapsed >= BURN: return false
	var center := float(layout.geometry.car_x)+CAR_WIDTH*.5
	var floor_y := float(layout.floor_y)
	if elapsed < .5: return hero.intersects(Rect2(center-100,floor_y-213,200,213))
	# Keep the upper corners clear where only intermittent sparks are visible.
	return hero.intersects(Rect2(center-73,floor_y-120,146,120)) or hero.intersects(
		Rect2(center-42,floor_y-190,84,190))

func car_parts(layout: Dictionary) -> Array[Rect2]:
	var parts: Array[Rect2] = []
	if destroyed or not layout.geometry.has("car_x"): return parts
	var x := float(layout.geometry.car_x)
	var y := float(layout.floor_y)
	parts.append(Rect2(x,y-40*CAR_SCALE,CAR_WIDTH,40*CAR_SCALE))
	parts.append(Rect2(x+54*CAR_SCALE,y-CAR_HEIGHT,80*CAR_SCALE,30*CAR_SCALE))
	return parts

# Upper silhouette of the hatchback, in logical pixels measured from the left edge.
const ROOF := [Vector2(8,30),Vector2(22,40),Vector2(53,52),Vector2(86,68),Vector2(103,70),
	Vector2(126,68),Vector2(150,62),Vector2(174,53),Vector2(180,36)]

func car_height(layout: Dictionary, center: float) -> float:
	if destroyed or not layout.geometry.has("car_x"): return 0
	var x := (center-float(layout.geometry.car_x))/CAR_SCALE
	if x < ROOF[0].x: return 0
	for i in range(1,ROOF.size()):
		var a: Vector2 = ROOF[i-1]
		var b: Vector2 = ROOF[i]
		if x <= b.x: return CAR_SCALE*lerpf(a.y,b.y,inverse_lerp(a.x,b.x,x))
	return 0

func support(layout: Dictionary, center: float, feet: float) -> float:
	var y := floor_at(layout.geometry,center,layout.floor_y)
	for deck in layout.geometry.one_way:
		if center >= deck[0] and center <= deck[0]+deck[2] and feet <= deck[1]+.1:
			y = minf(y,deck[1])
	y = minf(y,layout.floor_y-car_height(layout,center))
	return y

func move(layout: Dictionary, pos: Vector2, velocity: Vector2, size: Vector2, delta: float) -> Dictionary:
	var next := pos+velocity*delta
	var limit := float(layout.barrier_x)-size.x
	if next.x < 0 or next.x > limit: velocity.x = 0
	next.x = clampf(next.x,0,limit)
	var feet := pos.y+size.y
	var prior_height := car_height(layout,pos.x+size.x*.5)
	var riding := prior_height > 0 and absf(feet+prior_height-layout.floor_y) < .1
	for part in car_parts(layout):
		if riding or feet <= part.position.y+.1: continue
		if pos.x+size.x <= part.position.x and next.x+size.x > part.position.x:
			next.x = part.position.x-size.x
			velocity.x = 0
		elif pos.x >= part.end.x and next.x < part.end.x:
			next.x = part.end.x
			velocity.x = 0
	var floor_y := support(layout,next.x+size.x*.5,feet)
	var on_slope := is_equal_approx(feet,floor_at(layout.geometry,pos.x+size.x*.5,layout.floor_y))
	var follow_roof := riding and car_height(layout,next.x+size.x*.5) > 0
	var landing := velocity.y >= 0 and (next.y+size.y >= floor_y or on_slope or follow_roof)
	var falling := landing and over_gap(layout.geometry,next.x,size.x)
	# A long grounded step must still catch the first lethal overlap along its path.
	if on_slope and landing and absf(next.x-pos.x) > size.x:
		for pit in layout.geometry.pits:
			var rim := float(pit[0])-.35*size.x if next.x > pos.x else float(pit[1])-.65*size.x
			if (pos.x-rim)*(next.x-rim) <= 0:
				next.x = rim+signf(velocity.x)*.01
				falling = true
				break
	if landing and not falling:
		next.y = floor_y-size.y
		velocity.y = 0
	return {"pos":next,"velocity":velocity,"grounded":landing and not falling,"falling":falling}

func draw(host: Node2D, layout: Dictionary) -> void:
	var geo: Dictionary = layout.geometry
	var y := float(layout.floor_y)
	for pit in geo.pits:
		host.draw_texture_rect(art.trench,Rect2(pit[0]-16,y-28,136,112),false)
	for i in geo.one_way.size():
		var deck: Array = geo.one_way[i]
		host.draw_texture_rect(art["scaffold-%d" % (i+1)],Rect2(deck[0],deck[1]-48,256,120),false)

func draw_car(host: Node2D, layout: Dictionary) -> void:
	var car := float(layout.geometry.car_x)
	var y := float(layout.floor_y)
	var body := Rect2(car,y-88*CAR_SCALE,CAR_WIDTH,96*CAR_SCALE)
	if destroyed and elapsed >= BURN:
		host.draw_texture_rect(art.aftermath,body,false)
		return
	var stage := damage_stage()
	var panel: Texture2D = art.car if stage == 0 else art["damage-%d" % stage]
	host.draw_texture_rect(art.wreck if destroyed else panel,body,false)
	var origin := Vector2(car+CAR_WIDTH*.5,y)
	if not destroyed:
		if stage >= 2:
			var intensity := 0.7+0.15*(stage-2)
			_effect(host,art.arcs,origin,floori(arc_age*12)%6,intensity)
		return
	# Vary the flame cadence independently of the electrical flashes, keeping the poses in order.
	var flame_phase := elapsed*12+0.65*sin(elapsed*4.1)+0.35*sin(elapsed*6.7)
	_effect(host,art.fire,origin,floori(flame_phase)%12)
	if elapsed < .5: _effect(host,art.blast,origin,floori(elapsed*12))
	if elapsed < 3.3: _effect(host,art.arcs,origin,floori(elapsed*16)%6)

func _effect(host: Node2D, strip: Texture2D, origin: Vector2, frame: int, intensity := 1.0) -> void:
	var scale := CAR_SCALE*intensity
	var dest := Rect2(origin-Vector2(128,208)*scale,Vector2(256,224)*scale)
	host.draw_texture_rect_region(strip,dest,Rect2((frame%6)*512,floori(frame/6.0)*448,512,448))
