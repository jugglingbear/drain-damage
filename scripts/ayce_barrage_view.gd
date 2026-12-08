extends RefCounted
## Barrage art follows the model's landing footprints, including hazards left behind by the head.
const PROPS = preload("res://assets/world/level-two-flush-v2/props-v1.png")
const EFFECTS = preload("res://assets/world/level-two-flush-v2/effects-v1.png")
const PIECES = preload("res://assets/world/ride-ayce/bite/fragments-atlas.png")
const SHADOW = preload("res://assets/world/ride-ayce/water/contact-shadow.png")
const RIPPLE = preload("res://assets/world/ride-ayce/water/expanding-ripple.png")
# Tight authored silhouettes retain a small alpha fringe without shrinking inside large atlas cells.
const HEAVY := [Rect2(1158,62,361,411),Rect2(805,118,306,307)]
const LIGHT := [Rect2(28,121,351,304),Rect2(443,602,285,287),Rect2(1201,545,296,424)]
const FRAGMENTS := [Rect2(3,12,122,103),Rect2(131,22,122,83),
	Rect2(259,7,122,114),Rect2(387,16,122,95)]
const LANES := [263.0,330.0,397.0]
const EDGES := [205.0,295.0,365.0,455.0]
const IMPACT := .65

static func project(view: Node3D, point: Vector2) -> Vector2:
	return view.camera.unproject_position(view.world(point,0))

static func draw(host: Node2D, view: Node3D, boss: RefCounted) -> void:
	for h: Dictionary in boss.hazards:
		if not h.has("barrage_mask"): continue
		for lane in 3:
			if int(h.barrage_mask)&(1<<lane) == 0: continue
			draw_item(host,view,boss,h,lane)
	host.draw_set_transform(Vector2.ZERO)

static func draw_item(host: Node2D, view: Node3D, boss: RefCounted, h: Dictionary, lane: int) -> void:
	var rect: Rect2 = h.rect
	var heavy: bool = h.heavy
	var point := Vector2(rect.get_center().x,LANES[lane]) if heavy else rect.get_center()
	var target := project(view,point)
	var footprint := Rect2(rect.position.x,EDGES[lane],rect.size.x,EDGES[lane+1]-EDGES[lane]) if heavy else rect
	var age := float(h.flight_age)
	var elapsed := age-IMPACT
	var pool: Array = HEAVY if heavy else LIGHT
	var source: Rect2 = pool[posmod(int(h.variant)+lane,pool.size())]
	var size := source.size*(70.0 if heavy else 49.0)/maxf(source.size.x,source.size.y)
	var center := target-Vector2(0,size.y*.25)
	if elapsed < 0:
		draw_warning(host,view,footprint,age)
		var pose: Dictionary = boss.drawn_head
		if pose.is_empty(): return
		var head: Rect2 = pose.rect
		var mouth := head.get_center()+((Vector2(.51,.65)-Vector2(.5,.5))*head.size).rotated(float(pose.get("angle",0)))
		var t := clampf(age/IMPACT,0,1)
		# Accelerate from the jaw toward the landing point; an upward arc crosses the inverted forehead.
		center = mouth.lerp(center,.28*t+.72*t*t)
		size *= lerpf(.55,1,t)
	elif heavy:
		# The model cuts the real opening. Retire the object into it, never paint a replacement floor.
		if elapsed < .22:
			center.y += elapsed*110
			size *= 1-smoothstep(.04,.22,elapsed)
		else: size = Vector2.ZERO
	else:
		center.y += sin(age*5+lane)*2
	if size.x > .1:
		var spin := age*(2.8 if heavy else 1.6) if elapsed < 0 else sin(age*3)*.12
		host.draw_set_transform(center,spin)
		host.draw_texture_rect_region(PROPS,Rect2(-size*.5,size),source)
		host.draw_set_transform(Vector2.ZERO)
	if elapsed >= 0:
		draw_impact(host,target,elapsed,heavy)
		if not heavy:
			var ripple_size := Vector2(50,15)
			host.draw_texture_rect(RIPPLE,Rect2(target-ripple_size*.5,ripple_size),false,Color(1,1,1,.65))

static func draw_warning(host: Node2D, view: Node3D, rect: Rect2, age: float) -> void:
	var points := PackedVector2Array([project(view,rect.position),project(view,Vector2(rect.end.x,rect.position.y)),
		project(view,rect.end),project(view,Vector2(rect.position.x,rect.end.y))])
	var uv := PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
	var opacity := lerpf(.42,.92,clampf(age/IMPACT,0,1))
	host.draw_polygon(points,PackedColorArray([Color(.04,.13,.15,opacity)]),uv,SHADOW)

static func draw_impact(host: Node2D, target: Vector2, elapsed: float, heavy: bool) -> void:
	if elapsed > .70: return
	var source := Rect2(950,210,340,225) if elapsed < .08 else Rect2(1330,80,430,355)
	var fade := 1-smoothstep(.23,.55,elapsed)
	var size := Vector2(76,48) if heavy else Vector2(55,38)
	size *= lerpf(.65,1.15,clampf(elapsed/.35,0,1))
	host.draw_texture_rect_region(EFFECTS,Rect2(target-Vector2(size.x*.5,size.y*.85),size),source,Color(1,1,1,fade))
	if not heavy: return
	var chip_fade := 1-smoothstep(.42,.70,elapsed)
	for i in 7:
		var velocity := Vector2((i-3)*68,-130-22*(i%3))
		var center := target+Vector2((i-3)*5,0)+velocity*elapsed+Vector2(0,270*elapsed*elapsed)
		var fragment: Rect2 = FRAGMENTS[i%4]
		var chip := fragment.size/128*(35+7*(i%3))
		host.draw_set_transform(center,(i-2)*elapsed*5)
		host.draw_texture_rect_region(PIECES,Rect2(-chip*.5,chip),fragment,Color(1,1,1,chip_fade))
	host.draw_set_transform(Vector2.ZERO)
