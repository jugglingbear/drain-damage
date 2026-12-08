extends RefCounted
## Authored finale artwork and registered hero layers follow the approved fifteen-second beat map.
const Capture = preload("res://scripts/ayce_capture_view.gd")
const HEAD = preload("res://assets/world/ride-ayce/damage/critical/open.png")
const BULGE := [preload("res://assets/world/ride-ayce/finale/bulge-0.png"),
	preload("res://assets/world/ride-ayce/finale/bulge-1.png"),
	preload("res://assets/world/ride-ayce/finale/bulge-2.png"),
	preload("res://assets/world/ride-ayce/finale/bulge-3.png")]
const PORTAL = preload("res://assets/world/ride-ayce/finale/portal-0.png")
const RIM = preload("res://assets/world/ride-ayce/finale/portal-1.png")
const SWIRL = preload("res://assets/world/ride-ayce/finale/portal-2.png")
const DEBRIS := [preload("res://assets/world/ride-ayce/finale/debris-0.png"),
	preload("res://assets/world/ride-ayce/finale/debris-1.png"),
	preload("res://assets/world/ride-ayce/finale/debris-2.png"),
	preload("res://assets/world/ride-ayce/finale/debris-3.png"),
	preload("res://assets/world/ride-ayce/finale/debris-4.png"),
	preload("res://assets/world/ride-ayce/finale/debris-5.png")]
const FOOD = preload("res://assets/world/ride-ayce/sushi-atlas.png")
const GAS = preload("res://assets/world/ride-boss-entrance/shoulder-jets/gas.png")
const Beam = preload("res://scripts/ride_bfp_view.gd")
const BAR = preload("res://assets/world/ride-ayce/plate-quake/bar-empty.png")
const PORTAL_RECT := Rect2(525,100,380,380)
const INLET := Vector2(715,270)

static func begin(host: Node2D, ride: RefCounted, view: Node3D) -> Dictionary:
	var state := {"hero":str(host.employee.id),"costume":str(host.difficulty),"duration":15.0}
	if DisplayServer.get_name() == "headless" or not is_instance_valid(view):
		state["headless"] = true
		return state
	state.merge(Capture.begin(host,ride,view))
	var ray := Beam.beam_segment(host,view,ride.boss_entrance.cannon)
	if ray.get("active",false):
		state["ray"] = ray
		state["ray_reach"] = Beam.visible_reach(ray.start,ray.end,state.head)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
		"res://assets/world/first-call/portal-departure-manifest-v1.json"))
	var normal: Dictionary = data.heroes[state.costume][state.hero]
	state["ordinary_texture"] = load("res://"+str(normal.path))
	var s: Array = normal.source_rect
	state["ordinary_source"] = Rect2(s[0],s[1],s[2],s[3])
	return state

static func draw(host: Node2D, ride: RefCounted, _view: Node3D, elapsed: float) -> void:
	var state: Dictionary = ride.finale
	if state.is_empty() or state.get("headless",false): return
	var t := clampf(elapsed,0,15)
	if t >= 4.7: draw_portal(host,t,false)
	if t < 4.2: draw_head(host,state,t)
	if t < 1.4: draw_bar(host,t)
	if t >= 2 and t < 4.2:
		for i in 4:
			var a := maxf(0,t-2-i*.22)
			if a > 0:
				stamp(host,DEBRIS[3],Vector2(600+i*20,275+a*a*90),Vector2(18,24),a*2,1-smoothstep(.8,1.4,a))
	if t >= 4.2: draw_burst(host,t)
	draw_hero(host,state,t)
	if t >= 14.78:
		host.draw_rect(Rect2(0,0,960,540),Color(0,0,0,smoothstep(14.78,14.98,t)))
	host.draw_set_transform(Vector2.ZERO)

static func stamp(host: Node2D, texture: Texture2D, center: Vector2, size: Vector2,
		angle := 0.0, alpha := 1.0) -> void:
	if alpha <= 0: return
	host.draw_set_transform(center,angle)
	host.draw_texture_rect(texture,Rect2(-size*.5,size),false,Color(1,1,1,alpha))
	host.draw_set_transform(Vector2.ZERO)

static func draw_head(host: Node2D, state: Dictionary, t: float) -> void:
	var original: Rect2 = state.head.rect
	var settle := smoothstep(0,.8,t)
	var center := original.get_center().lerp(Vector2(680,280),settle)
	var size := original.size.lerp(Vector2(390,356),settle)
	if t < .8:
		stamp(host,HEAD,center,size)
		if state.has("ray") and t < .35:
			var ray: Dictionary = state.ray
			host.draw_set_transform(ray.start,Vector2(ray.direction).angle())
			Beam.draw_beam(host,float(state.ray_reach),1-smoothstep(.1,.35,t),t)
			host.draw_set_transform(Vector2.ZERO)
		return
	var phase := clampf((t-.8)/2.6*3,0,3)
	var index := mini(2,int(phase))
	var fraction := phase-index
	if t >= 3.4:
		index = 3
		fraction = 0
	center += Vector2(sin(t*48),cos(t*41))*smoothstep(2,3.4,t)*2
	var art_size := Vector2(size.x*1.32,size.y*1.32)
	stamp(host,BULGE[index],center,art_size)
	if fraction > 0: stamp(host,BULGE[index+1],center,art_size,0,fraction)
	if t >= 3.7:
		var puff := smoothstep(3.7,4.15,t)
		stamp(host,GAS,center+Vector2(155+25*puff,60),Vector2(18,12)*(1+puff),0,1-puff)
	# The cyan hint precedes the reveal; this is an interior glint, not a second portal.
	if t < 1.2: stamp(host,SWIRL,center+Vector2(-40,15),Vector2(20,20),t,1-smoothstep(.8,1.2,t))

static func draw_bar(host: Node2D, t: float) -> void:
	var size := BAR.get_size()*(60.0/BAR.get_height())
	var origin := Vector2((host.get_viewport_rect().size.x-size.x)*.5,2)
	for i in 12:
		var age := maxf(0,t-i*.035)
		var source := Rect2(i*BAR.get_width()/12.0,0,BAR.get_width()/12.0,BAR.get_height())
		var position := origin+Vector2((i+.5)*size.x/12,size.y*.5)
		position += Vector2((i-5)*age*5,age*age*110)
		host.draw_set_transform(position,(i-6)*age*.25)
		var cell := Vector2(size.x/12,size.y)
		host.draw_texture_rect_region(BAR,Rect2(-cell*.5,cell),source,Color(1,1,1,1-smoothstep(.5,1.4,t)))
	host.draw_set_transform(Vector2.ZERO)

static func draw_portal(host: Node2D, t: float, foreground: bool) -> void:
	var reveal := smoothstep(4.7,5.5,t)
	if foreground:
		# Only detached equipment passes behind the inlet.
		stamp(host,SWIRL,INLET,Vector2(215,230),t*.55)
		stamp(host,RIM,PORTAL_RECT.get_center(),PORTAL_RECT.size)
		return
	stamp(host,PORTAL,PORTAL_RECT.get_center(),PORTAL_RECT.size,0,reveal)
	stamp(host,SWIRL,INLET,Vector2(210,225),t*.55,reveal*.78)
	stamp(host,RIM,PORTAL_RECT.get_center(),PORTAL_RECT.size,0,reveal)

static func draw_burst(host: Node2D, t: float) -> void:
	var out := smoothstep(4.2,5.25,t)
	var inward := smoothstep(7,8.5,t)
	for i in 48:
		var angle := i*2.39996
		var radius := 85.0+float(i%7)*34
		var start := Vector2(680,270)+Vector2(cos(angle)*125,sin(angle)*105)
		var end := Vector2(680,270)+Vector2(cos(angle)*radius*1.3,sin(angle)*radius*.85)
		var center := start.lerp(end,out)
		if t >= 7:
			center = INLET+(end-INLET).rotated(inward*2.5)*(1-inward)
		var alpha := 1-smoothstep(.8,1,inward)
		var size := Vector2.ONE*(23+float(i%5)*8)
		if i%3 == 0:
			host.draw_set_transform(center,angle+(t-4.2)*1.4)
			host.draw_texture_rect_region(FOOD,Rect2(-size*.5,size),Rect2((i%6)*64,0,64,64),Color(1,1,1,alpha))
			host.draw_set_transform(Vector2.ZERO)
		else:
			var item := 4 if i%3 == 1 else 2 if i%2 == 0 else 3
			stamp(host,DEBRIS[item],center,size,angle+(t-4.2)*1.2,alpha)
	# Two eyes hold a readable exchanged glance before joining the reversal.
	if t < 8.5:
		for i in 2:
			var eye_pos := Vector2(520+i*90,210).lerp(INLET,inward)
			var texture: Texture2D = DEBRIS[1-i] if t >= 6 else DEBRIS[i]
			stamp(host,texture,Vector2(680,270).lerp(eye_pos,out),Vector2(48,48),0,1-inward)
	if t >= 8.5 and t < 9.2:
		var u := smoothstep(8.5,9.2,t)
		stamp(host,DEBRIS[5],Vector2(455,310).lerp(INLET,u)+Vector2(0,-sin(u*PI)*48),Vector2(52,48),u*3,1-smoothstep(.8,1,u))

static func draw_hero(host: Node2D, state: Dictionary, t: float) -> void:
	state["gas_draw"] = []
	var stage := smoothstep(.8,2,t)
	var center: Vector2 = Vector2(state.center).lerp(Vector2(280,330),stage)
	center.y += sin(t*4)*3*stage
	if t >= 9.2: center.x += smoothstep(9.2,12.4,t)*80
	center.y -= 72*smoothstep(10.4,12.4,t)
	var scale := lerpf(1,2.3,stage)
	if t < 12.4:
		for li in state.layers.size():
			var layer: Dictionary = state.layers[li]
			if li == 0 and t >= 11.05: continue
			draw_suit_layer(host,state,layer,center,scale,t,li)
		var arm_amount := smoothstep(10.7,12.2,t)
		if arm_amount < .98:
			var arm_pos: Vector2 = center+(Vector2(state.anchor)-Vector2(state.center))*scale
			arm_pos = arm_pos.lerp(INLET,arm_amount)
			host.draw_set_transform(arm_pos,float(state.aim)+arm_amount*2,
				Vector2.ONE*float(state.scale)*scale)
			host.draw_texture(state.arm,-Vector2(state.pivot))
			host.draw_set_transform(Vector2.ZERO)

	for puff: Dictionary in state.gas_draw:
		stamp(host,GAS,puff.center,puff.size,PI*.5,puff.alpha)

	if t >= 10.4: draw_portal(host,t,true)
	if t < 11.05 or t >= 14.8: return

	# Keep the rider in front, at full size until the torso crosses the left rim.
	var source: Rect2 = state.ordinary_source
	var size := source.size/source.size.y*190
	var pull := smoothstep(13.9,14.8,t)
	center = center.lerp(INLET,pull)
	var depth := smoothstep(565.0,INLET.x,center.x)
	var angle := sin(t*5)*.06 + TAU*depth
	host.draw_set_transform(center,angle,Vector2.ONE*(1.0-depth))
	host.draw_texture_rect_region(state.ordinary_texture,Rect2(-size*.5,size),source,Color.WHITE)
	host.draw_set_transform(Vector2.ZERO)

static func draw_suit_layer(host: Node2D, state: Dictionary, layer: Dictionary,
		center: Vector2, scale: float, t: float, index: int) -> void:
	var p: PackedVector2Array = layer.points
	var uv: PackedVector2Array = layer.uv
	var pod: bool = index > 0 and index < state.layers.size()-1
	# Whole pods detach as physical objects; irregular triangular armor pieces avoid a tile grid.
	var pieces: Array = [[Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]]
	if not pod and index != 0 and t >= 10.4:
		var hub := Vector2(.43,.48)
		pieces = [[Vector2.ZERO,Vector2.RIGHT,hub],[Vector2.RIGHT,Vector2.ONE,hub],
			[Vector2.ONE,Vector2.DOWN,hub],[Vector2.DOWN,Vector2.ZERO,hub]]
	for piece_index in pieces.size():
		var delay := float(piece_index+index)*.08
		var amount := smoothstep(10.4 if pod else 10.4+delay,12.25,t)
		if index == 0: amount = 0
		var local_middle := Vector2.ZERO
		for unit: Vector2 in pieces[piece_index]:
			var source_point := p[0]+(p[1]-p[0])*unit.x+(p[3]-p[0])*unit.y
			local_middle += center+(source_point-Vector2(state.center))*scale
		local_middle /= pieces[piece_index].size()
		var displacement := (INLET-local_middle)*amount
		displacement.y += sin(amount*PI)*(-65 if index == 1 else 65 if pod else index*20-50)
		if amount >= .975: continue
		var corners := PackedVector2Array()
		var tex := PackedVector2Array()
		var middle := Vector2.ZERO
		for unit: Vector2 in pieces[piece_index]:
			var original := p[0]+(p[1]-p[0])*unit.x+(p[3]-p[0])*unit.y
			var local := center+(original-Vector2(state.center))*scale
			var dest := local+displacement
			corners.append(dest)
			middle += dest
			tex.append(uv[0]+(uv[1]-uv[0])*unit.x+(uv[3]-uv[0])*unit.y)
		middle /= corners.size()
		if Geometry2D.triangulate_polygon(corners).size() > 0:
			host.draw_polygon(corners,PackedColorArray([Color.WHITE]),tex,layer.texture)
		if amount > .1:
			stamp(host,DEBRIS[4],middle,Vector2(35+amount*95,26),
				middle.direction_to(INLET).angle(),sin(amount*PI))
		if pod and t < 11.6:
			var strength := .25 if t < 9.2 else 1.0
			if t >= 10.4: strength *= (.25+.75*maxf(0,sin(t*36)))*(1-smoothstep(11.35,11.6,t))
			# Outlet follows its own detached pod, with distinct downward exhaust on each shoulder.
			for puff in 3:
				var age := fposmod(t*2.8+puff/3.0,1.0)
				var outlet := middle+Vector2(-12,16)
				var trail := Vector2(-25,70)*age
				state.gas_draw.append({"center":outlet+trail,"size":Vector2(42,30)*(1+age),
					"alpha":strength*(1-age)})
