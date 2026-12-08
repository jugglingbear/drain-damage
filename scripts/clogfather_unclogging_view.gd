extends RefCounted
## Authored fatberg poses and discharge layers retain the existing arena/portal geography.
const ROOT := "res://assets/bestiary/the-clogfather/unclogging-v1/"
const OUTLET := Vector2(866,420)
var bodies: Array[Texture2D] = []
var effects: Array[Texture2D] = []
var props: Array[Texture2D] = []
# Last opaque root row (exclusive) in each 512px pose. Transparent padding varies.
const ROOT_BOTTOM := [476,476,477,476,474]
const FLOOR := 443.0
var ribbon_edges: Array[Vector2] = []

func prepare() -> void:
	if not bodies.is_empty(): return
	for i in 6: bodies.append(load(ROOT+"body-%d.png" % i))
	for i in 8: effects.append(load(ROOT+"fx-%d.png" % i))
	for i in 4: props.append(load(ROOT+"prop-%d.png" % i))
	# Measure the painted width once so the narrow tail stays visible inside the pipe.
	var ribbon := bodies[5].get_image()
	for row in 65:
		var y := roundi(lerpf(16,479,row/64.0))
		var right := 511
		while right > 0 and ribbon.get_pixel(right,y).a < .39: right -= 1
		var left := right
		for x in range(right,-1,-1):
			if ribbon.get_pixel(x,y).a >= .39 and x >= right-250: left = x
		ribbon_edges.append(Vector2(left,right+1))

func grounded_center(index: int, x: float, height: float) -> Vector2:
	return Vector2(x,FLOOR-height*(ROOT_BOTTOM[index]/512.0-.5))

func stamp(canvas: Node2D, texture: Texture2D, origin: Vector2, center: Vector2,
		size: Vector2, rotation := 0.0, alpha := 1.0) -> void:
	if alpha <= 0: return
	canvas.draw_set_transform(origin+center,rotation)
	canvas.draw_texture_rect(texture,Rect2(-size*.5,size),false,Color(1,1,1,alpha))
	canvas.draw_set_transform(origin)

func draw(canvas: Node2D, art: RefCounted, snapshot: Dictionary, origin: Vector2) -> void:
	var t: float = clampf(snapshot.elapsed,0,15) if snapshot.state == "collapse" else 15.0
	var remains: float = snapshot.get("remains_alpha",1.0)
	if t < 10:
		var index := 0
		var blend := 0.0
		if t >= 1.3 and t < 2.5:
			index = 0
			blend = smoothstep(1.3,1.6,t)
		elif t >= 2.5 and t < 6:
			index = 1
			blend = smoothstep(2.5,3.0,t)
		elif t >= 6 and t < 7.5:
			index = 2
			blend = smoothstep(6,6.5,t)
		elif t >= 7.5 and t < 8.5:
			index = 3
			blend = smoothstep(7.5,8.2,t)
		elif t >= 8.5:
			index = 4
			blend = smoothstep(8.5,9.0,t)
		var size := Vector2(325,355)
		var x := 810.0+sin(t*37)*minf(2,t*3)
		var reveal := smoothstep(.35,.65,t)
		if reveal < 1:
			art.frame(canvas,"damage_body_near_death",origin,Vector2.ZERO,Vector2.ONE,0,1-reveal)
			art.frame(canvas,"sludge_relaxed",origin,Vector2.ZERO,Vector2.ONE,0,1-reveal)
			art.frame(canvas,"weak_closed",origin,Vector2.ZERO,Vector2.ONE,0,(1-art.opening)*(1-reveal))
			art.frame(canvas,"weak_open",origin,Vector2.ZERO,Vector2.ONE,0,art.opening*(1-reveal))
			art.frame(canvas,"weak_high_closed",origin,Vector2.ZERO,Vector2.ONE,0,(1-art.high_opening)*(1-reveal))
			art.frame(canvas,"weak_high_open",origin,Vector2.ZERO,Vector2.ONE,0,art.high_opening*(1-reveal))
		if t < 8.5:
			stamp(canvas,bodies[index],origin,grounded_center(index,x,size.y),size,0,(1-blend)*reveal)
			stamp(canvas,bodies[index+1],origin,grounded_center(index+1,x,size.y),size,0,blend*reveal)
		else:
			stamp(canvas,bodies[4],origin,grounded_center(4,x,size.y),size,0,1-blend)
			stamp(canvas,props[0],origin,OUTLET+Vector2(8,7),Vector2(52,43),0,remains)
			draw_funnel(canvas,origin,t,blend)
	if t >= 8.5 and t < 10:
		# Only the lower lip occludes the ribbon once it enters the opening.
		var texture := props[0]
		var cut := 14.5/43.0
		canvas.draw_texture_rect_region(texture,Rect2(OUTLET.x-18,OUTLET.y,52,28.5),
			Rect2(0,texture.get_height()*cut,texture.get_width(),texture.get_height()*(1-cut)))
	else:
		stamp(canvas,props[0],origin,OUTLET+Vector2(8,7),Vector2(52,43),0,remains)
	# Clean water stops when the root visibly seals the low pipe in the second authored pose.
	if t >= .6 and t < 1.6:
		stamp(canvas,props[3],origin,Vector2(851,365),Vector2(24+3*sin(t*30),114),0,smoothstep(.6,.7,t))
	if t >= 2.5 and t < 7.5:
		for i in 5:
			var strength := smoothstep(2.5+i*.35,3.0+i*.35,t)*(1-smoothstep(6.7,7.5,t))
			var root := Vector2(730+(i%2)*155,254+i*31)
			var direction := Vector2(-1 if i%2 == 0 else 1,.4)
			var reach := 70+22*sin(t*13+i)
			stamp(canvas,effects[5],origin,root+direction*reach*.45,
				Vector2(reach,45),direction.angle(),strength)
	if t >= 3.1 and t < 11.8:
		for i in 18:
			var age := t-3.1-i*.18
			if age < 0: continue
			var start := Vector2(800,270)
			var end := Vector2(550+(i%7)*48,433)
			var flight := clampf(age/.8,0,1)
			var position := start.lerp(end,flight)+Vector2(0,-sin(flight*PI)*(35+i%3*15))
			if t >= 10: position = end.lerp(OUTLET,smoothstep(10,11.8,t))
			stamp(canvas,effects[7 if i%3 == 0 else 6 if i%3 == 1 else 4],origin,
				position,Vector2(30+i%3*8,22),minf(age,.8)*.8,1-smoothstep(11.5,11.8,t))
	if t >= 6 and t < 8:
		for i in 4:
			var snap := clampf((t-6-i*.22)/.8,0,1)
			if snap <= 0 or snap >= 1: continue
			stamp(canvas,effects[6],origin,Vector2(690+i*60,410-sin(snap*PI)*55),
				Vector2(80,22),snap*(i-2),1-snap)
	if t >= 9.8 and t < 11:
		var pulse := sin(PI*clampf((t-9.8)/1.2,0,1))
		stamp(canvas,effects[4],origin,OUTLET,Vector2(75,45)*pulse,0,pulse)
	if t >= 4 and t < 12:
		var drain := smoothstep(10,12,t)
		for i in 5:
			var pool := Vector2(645+i*43,438).lerp(OUTLET,drain)
			stamp(canvas,effects[4],origin,pool,Vector2(100*(1-drain),18*(1-drain)),0,.8)
	if t >= 12:
		var fall := smoothstep(12,14.6,t)
		var center := Vector2(688+sin(fall*TAU)*38,160+fall*275)
		var settled := smoothstep(14.4,14.8,t)
		stamp(canvas,props[1],origin,center,Vector2(122,95),sin(fall*TAU)*.3,(1-settled)*remains)
		stamp(canvas,props[2],origin,Vector2(688,435),Vector2(125,54),0,settled*remains)

func combat(canvas: Node2D, snapshot: Dictionary, origin: Vector2, clock: float) -> void:
	# Cosmetic hanging strands remain on the shell, outside either weak-point target.
	for i in 3:
		stamp(canvas,effects[6],origin,Vector2(860+i*21,280+i*38),
			Vector2(30,12),PI*.5+sin(clock*2+i)*.08,.85)
	for hazard: Dictionary in snapshot.hazards:
		if hazard.kind == "sludge":
			stamp(canvas,effects[int(hazard.age*10)%2],origin,hazard.pos,
				Vector2(43,30),hazard.velocity.angle())
		elif hazard.kind == "acid":
			var puddle: bool = float(hazard.get("age",0)) >= .6
			stamp(canvas,effects[3 if puddle else 2],origin,hazard.pos+Vector2(0,-7 if puddle else -13),
				Vector2(64,18) if puddle else Vector2(24,38))

func rope_point(v: float, source_x: float, u: float, height: float, travel: float) -> Vector2:
	# A continuous source centerline keeps shared strip edges joined while the ribbon funnels.
	var source_center := lerpf(70,485,v)
	var width_factor := .64*(1-.7*smoothstep(.25,1,v+u*.3))
	# Pin the current cut to the pipe lip as successive sections pass through it.
	var above := (1-v)*height-travel
	var lateral := -(1-v)*100*(1-u)+(source_x-source_center)*width_factor
	var row := mini(floori(v*64),63)
	var edges := ribbon_edges[row].lerp(ribbon_edges[row+1],v*64-row)
	var inlet := lerpf(-10,0,inverse_lerp(edges.x,edges.y,source_x))
	return OUTLET+Vector2(lerpf(inlet,lateral,smoothstep(0,65,above)),-above)

func draw_funnel(canvas: Node2D, origin: Vector2, t: float, alpha: float) -> void:
	var u := clampf((t-8.5)/1.5,0,1)
	var height := 300*(1+.1*sin(u*PI))
	var travel := pow(u,3)*380
	canvas.draw_set_transform(origin)
	for row in 64:
		var top := float(row)/64
		var bottom := minf(float(row+1)/64,1-travel/height)
		# A cut exactly on a row boundary can leave a subpixel sliver whose
		# vertices round together in the canvas triangulator.
		if (bottom-top)*height < .05: continue
		# Short horizontal spans keep triangle interpolation from shearing the
		# narrow tail when successive rows compress by different amounts.
		var a := lerpf(16.0/512,480.0/512,top)
		var b := lerpf(16.0/512,480.0/512,bottom)
		for column in 32:
			var left := column/32.0
			var right := (column+1)/32.0
			var vertices := PackedVector2Array([
				rope_point(top,left*512,u,height,travel),rope_point(top,right*512,u,height,travel),
				rope_point(bottom,right*512,u,height,travel),rope_point(bottom,left*512,u,height,travel)])
			var uv := PackedVector2Array([Vector2(left,a),Vector2(right,a),Vector2(right,b),Vector2(left,b)])
			canvas.draw_polygon(vertices,PackedColorArray([Color(1,1,1,alpha)]),uv,bodies[5])
