extends RefCounted
## Muzzle centers measured on the six fitted 256px suit cells.
const AIM_ROOT := "res://assets/world/ride-boss-entrance/sprite-suits/aim/"
static var aim_parts: Dictionary = {}

static func prepare() -> void:
	if not aim_parts.is_empty(): return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(AIM_ROOT+"manifest.json"))
	for key: String in data.modes:
		var part: Dictionary = data.modes[key].duplicate(true)
		for field in ["arm","body","rider_mask"]: part[field] = load(AIM_ROOT+str(part[field]))
		aim_parts[key] = part

static func parts(host: Node2D) -> Dictionary:
	return aim_parts[str(host.employee.id)+"-"+str(host.difficulty)]

const PUFF = preload("res://assets/world/ride-boss-entrance/bfp-fx/puff.png")

const RING = preload("res://assets/world/ride-boss-entrance/bfp-fx/charge-ring.png")
const ARMED = preload("res://assets/world/ride-boss-entrance/bfp-fx/armed-glow.png")
const FLARE = preload("res://assets/world/ride-boss-entrance/bfp-fx/muzzle-flare.png")
const BODY = preload("res://assets/world/ride-boss-entrance/bfp-fx/beam-body.png")
const TIP = preload("res://assets/world/ride-boss-entrance/bfp-fx/beam-tip.png")

static func arm_geometry(host: Node2D, view: Node3D) -> Dictionary:
	var part := parts(host)
	var pivot := Vector2(part.pivot[0],part.pivot[1])
	var local_pivot := Vector3(pivot.x-128,224-pivot.y,0)*.005
	var anchor: Vector2 = view.camera.unproject_position(view.suit.to_global(local_pivot))
	var adjacent: Vector2 = view.camera.unproject_position(view.suit.to_global(local_pivot+Vector3(.005,0,0)))
	var scale := anchor.distance_to(adjacent)
	return {"pivot":pivot,"anchor":anchor,"scale":scale}

static func beam_segment(host: Node2D, view: Node3D, gun: RefCounted) -> Dictionary:
	if not is_instance_valid(view) or not view.configured or not view.suit.visible: return {"active":false}
	var geometry := arm_geometry(host,view)
	var part := parts(host)
	var muzzle := Vector2(part.muzzle[0],part.muzzle[1])-Vector2(geometry.pivot)
	var start: Vector2 = geometry.anchor+muzzle.rotated(gun.direction.angle())*geometry.scale
	var reach: float = viewport_reach(start,gun.direction,host.get_viewport_rect())*gun.reach()
	return {"start":start,"end":start+gun.direction*reach,"direction":gun.direction,
		"release_id":gun.release_id,"active":gun.effect == "beam" and gun.thickness() > 0 and reach > 0}

static func mouth_hit(host: Node2D, view: Node3D, gun: RefCounted, pose: Dictionary) -> bool:
	var ray := beam_segment(host,view,gun)
	return ray.active and pose.get("mouth",false) and beam_contact(ray.start,ray.end,pose).has("entry")

static func draw(host: Node2D, view: Node3D, gun: RefCounted, clock: float) -> void:
	if not is_instance_valid(view) or not view.configured or not view.suit.visible: return
	var geometry := arm_geometry(host,view)
	var part := parts(host)
	var pivot: Vector2 = geometry.pivot
	var anchor: Vector2 = geometry.anchor
	var scale: float = geometry.scale
	var aim: Vector2 = gun.direction
	# Screen-space articulation keeps the illustrated bore and beam on exactly the same ray.
	host.draw_set_transform(anchor,aim.angle(),Vector2.ONE*scale)
	host.draw_texture(part.arm,-pivot)
	host.draw_set_transform(Vector2.ZERO)
	if not gun.held and gun.effect == "": return
	var muzzle := Vector2(part.muzzle[0],part.muzzle[1])-pivot
	var start: Vector2 = anchor+muzzle.rotated(aim.angle())*scale
	host.draw_set_transform(start,aim.angle())
	if gun.effect == "beam":
		var reach: float = viewport_reach(start,aim,host.get_viewport_rect())*gun.reach()
		var encounter = host.flush.ride.get("ayce")
		if encounter != null and not encounter.drawn_head.is_empty():
			reach = visible_reach(start,start+aim*reach,encounter.drawn_head)
		draw_beam(host,reach,gun.thickness(),gun.age)
	elif gun.effect == "puff":
		var t: float = clampf(gun.age/gun.PUFF_SECONDS,0,1)
		var size := Vector2(14,12).lerp(Vector2(39,31),t)
		var center := Vector2(4+29*t,-7*t*t)
		host.draw_texture_rect(PUFF,Rect2(center-size*.5,size),false,Color(1,1,1,1.0-smoothstep(.55,1,t)))
	if gun.held:
		draw_charge(host,gun.charge/gun.CHARGE_SECONDS,clock)
	host.draw_set_transform(Vector2.ZERO)

static func draw_charge(host: Node2D, progress: float, clock: float) -> void:
	var armed := progress >= .99999
	var pulse := sin(clock * (16.0 if armed else 8.0))
	var size := Vector2(28,35) * (.44 + .56 * progress + .04 * pulse)
	var texture: Texture2D = ARMED if armed else RING
	host.draw_texture_rect(texture,Rect2(-size*.5,size),false,Color(1,1,1,.55+.45*progress))

# The head is drawn immediately before the beam. Undo its rotation/reflection
# for the silhouette test, preserving distances in viewport pixels.
static func visible_reach(start: Vector2, end: Vector2, pose: Dictionary) -> float:
	var hit := beam_contact(start,end,pose)
	return hit.get("distance",start.distance_to(end))

static func beam_contact(start: Vector2, end: Vector2, pose: Dictionary) -> Dictionary:
	var rect: Rect2 = pose.rect
	var center := rect.get_center()
	var angle := float(pose.get("angle",0))
	var flip := Vector2(-1,1) if pose.get("mirror",false) else Vector2.ONE
	var a := center+(start-center).rotated(-angle)*flip
	var b := center+(end-center).rotated(-angle)*flip
	var hit := preload("res://scripts/ayce_mouth.gd").trace(a,b,rect,pose.texture,
		pose.get("mouth",false),pose.get("visible",1.0),pose.get("curve",0.0),pose.get("close",0.0))
	hit.distance = a.distance_to(hit.get("stop",b))
	return hit

static func draw_beam(host: Node2D, reach: float, thickness: float, age: float) -> void:
	if reach <= 0 or thickness <= 0: return
	var scale_y := .44 * thickness * (1.0 + .035 * sin(age * 32.0))
	var flare_width := minf(43.0, reach * .52)
	var flare_end := flare_width - 1.5
	var tip_scale := minf(.30, (reach - flare_end) / 245.0)
	var join := reach - 245.0 * tip_scale
	var flare_y := scale_y * .84
	host.draw_texture_rect(FLARE, Rect2(-1.5, -35*flare_y, flare_width, 64*flare_y), false)
	draw_flow(host, maxf(0, flare_end - flare_width*.14), join+1.5, 32*scale_y, age)
	var tip_y := scale_y * .68
	host.draw_texture_rect(TIP,Rect2(join,-74*tip_y,256*tip_scale,134*tip_y),false)

## Mirror successive strips so the illustrated strand flows continuously across texture boundaries.
static func draw_flow(host: Node2D, start: float, end: float, half_height: float, age: float) -> void:
	const STRIP_WIDTH := 180.0
	const FLOW_SPEED := 165.0
	var left := start
	while left < end:
		var phase := fposmod(left - age * FLOW_SPEED, 2.0 * STRIP_WIDTH) / STRIP_WIDTH
		var forward := phase < 1.0
		var u := phase if forward else 2.0 - phase
		var remaining := (1.0 - u if forward else u) * STRIP_WIDTH
		var right := minf(end, left + maxf(.01, remaining))
		var next_u := clampf(u + (1.0 if forward else -1.0) * (right - left) / STRIP_WIDTH, 0.0, 1.0)
		host.draw_polygon(PackedVector2Array([
			Vector2(left,-half_height),Vector2(right,-half_height),
			Vector2(right,half_height),Vector2(left,half_height)]), PackedColorArray([Color.WHITE]),
			PackedVector2Array([Vector2(u,0),Vector2(next_u,0),Vector2(next_u,1),Vector2(u,1)]), BODY)
		left = right

static func viewport_reach(start: Vector2, direction: Vector2, bounds: Rect2) -> float:
	var reach := INF
	for axis in range(2):
		if absf(direction[axis]) < 0.000001: continue
		var edge: float = bounds.end[axis] if direction[axis] > 0 else bounds.position[axis]
		reach = minf(reach,(edge-start[axis])/direction[axis])
	return maxf(0,reach) if is_finite(reach) else 0.0
