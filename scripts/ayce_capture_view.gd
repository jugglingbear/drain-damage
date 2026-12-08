extends RefCounted
## Frozen contact geometry keeps the death continuous with either camera and every suit.
const Jaw = preload("res://scripts/ride_ayce_bite.gd")
const Contact = preload("res://scripts/ayce_capture_contact.gd")
const Arm = preload("res://scripts/ride_bfp_view.gd")
const Damage = preload("res://scripts/ayce_damage_art.gd")
const HEAD = preload("res://assets/world/ride-boss-entrance/head.png")
const CLOSED = preload("res://assets/world/ride-ayce/bite/head-closed.png")
const NATIVE := Vector2(1312,1199)

static func begin(host: Node2D, ride: RefCounted, view: Node3D) -> Dictionary:
	var pose: Dictionary = ride.ayce.drawn_head.duplicate()
	if pose.is_empty():
		pose = {"rect":ride.ayce.head_rect,"texture":HEAD,"mirror":ride.ayce.mirrored}
	pose.damage_stage = Damage.stage(ride.ayce)
	if DisplayServer.get_name() == "headless": return {"head":pose}
	var layers: Array[Dictionary] = []
	var source_layers: Array = Contact.layers(host,view)
	# Source order is body, cannon, pods, base. Paint skin first and armor last.
	for layer: Dictionary in source_layers:
		if layer.has("board"): layers.append(freeze_layer(layer))
	for index in range(2,source_layers.size()):
		if not source_layers[index].has("board"): layers.append(freeze_layer(source_layers[index]))
	layers.append(freeze_layer(source_layers[0]))
	var geometry := Arm.arm_geometry(host,view)
	var part := Arm.parts(host)
	var center: Vector2 = view.camera.unproject_position(view.suit.to_global(Vector3(0,.55,0)))
	return {"head":pose,"layers":layers,"center":center,
		"arm":part.arm,"pivot":geometry.pivot,"anchor":geometry.anchor,"scale":geometry.scale,
		"aim":float(ride.boss_entrance.cannon.direction.angle())}

static func freeze_layer(layer: Dictionary) -> Dictionary:
	var texture: Texture2D = layer.texture
	var source: Rect2 = layer.get("source",Rect2(0,0,1,1))
	if layer.has("board"):
		var dimensions := Vector2i(texture.get_size()*source.size)
		var masked := Image.create(dimensions.x,dimensions.y,false,Image.FORMAT_RGBA8)
		for y in dimensions.y:
			for x in dimensions.x:
				var uv := (Vector2(x,y)+Vector2(.5,.5))/Vector2(dimensions)
				var color := Contact.sample(texture,source.position+uv*source.size)
				color.a = Contact.layer_alpha(layer,uv)
				masked.set_pixel(x,y,color)
		texture = ImageTexture.create_from_image(masked)
		source = Rect2(0,0,1,1)
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		points.append(layer.transform*corner)
		uv.append(source.position+corner*source.size)
	return {"points":points,"uv":uv,"texture":texture}

static func draw(host: Node2D, ride: RefCounted, _view: Node3D, elapsed: float) -> void:
	var capture: Dictionary = ride.capture
	if capture.is_empty() or not capture.has("layers"): return
	var age := maxf(0,elapsed)
	var original: Dictionary = capture.head
	var rect: Rect2 = original.rect
	var settle := smoothstep(0,.65,age)
	var size := rect.size.lerp(Vector2(394,360),settle)
	var mirror: bool = original.get("mirror",false)
	var flip := Vector2(-1,1) if mirror else Vector2.ONE
	var angle := lerpf(float(original.get("angle",0)),0,settle)
	var center := rect.get_center().lerp(Vector2(300 if mirror else 660,295),settle)
	center += Vector2(sin(age*48),cos(age*41))*2.0*sin(PI*smoothstep(1.12,1.36,age))
	var gulp := sin(PI*smoothstep(1.55,2.05,age))
	size *= Vector2(1+.08*gulp,1+.09*gulp)
	center.y += 14*gulp
	var close := smoothstep(.93,1.15,age)
	# The last visible struggle is behind the lips; the swallowed hero never fades in open air.
	var mouth := center+((Vector2(.39,.64)-Vector2(.5,.5))*size*flip).rotated(angle)
	var pull := smoothstep(.40,1.10,age)
	var swallowed := smoothstep(1.35,1.75,age)
	var outside := mouth+Vector2(78 if mirror else -78,-8)
	var staged: Vector2 = capture.center.lerp(outside,smoothstep(0,.30,age))
	var victim_center: Vector2 = staged.lerp(mouth,pull)
	victim_center += Vector2(sin(age*37)*3,cos(age*29)*2)*(1-swallowed)*smoothstep(0,.12,age)
	var victim_scale := lerpf(1,.67,pull)*(1-swallowed)
	var victim_angle := sin(age*24)*.11*(1-swallowed)*smoothstep(0,.14,age)
	draw_head(host,center,size,flip,angle,close,original,settle,false)
	if victim_scale > .005 and close < .999:
		host.draw_set_transform(victim_center,victim_angle,Vector2.ONE*victim_scale)
		for layer: Dictionary in capture.layers:
			var points := PackedVector2Array()
			for point: Vector2 in layer.points: points.append(point-Vector2(capture.center))
			host.draw_polygon(points,PackedColorArray([Color.WHITE]),layer.uv,layer.texture)
		host.draw_set_transform(Vector2.ZERO)
		var arm_anchor: Vector2 = victim_center+(Vector2(capture.anchor)-Vector2(capture.center)).rotated(victim_angle)*victim_scale
		var flail := sin(age*19)*.65*smoothstep(0,.25,age)*(1-swallowed)
		host.draw_set_transform(arm_anchor,float(capture.aim)+victim_angle+flail,Vector2.ONE*float(capture.scale)*victim_scale)
		host.draw_texture(capture.arm,-Vector2(capture.pivot))
		host.draw_set_transform(Vector2.ZERO)
	if pull > .72:
		draw_head(host,center,size,flip,angle,close,original,settle,true)
	host.draw_set_transform(Vector2.ZERO)

static func draw_head(host: Node2D, center: Vector2, size: Vector2, flip: Vector2,
		angle: float, close: float, original: Dictionary, settle: float, foreground: bool) -> void:
	var level: String = original.get("damage_stage","")
	var opened := Damage.paint(level,"open",HEAD)
	var closed := Damage.paint(level,"closed",CLOSED)
	host.draw_set_transform(center,angle,flip)
	if close >= .999:
		host.draw_texture_rect(closed,Rect2(-size*.5,size),false)
	elif not foreground:
		# Preserve the contact pose before opening pursed or partly closed jaws.
		if settle < .001:
			var initial: Texture2D = original.get("texture",HEAD)
			var art := opened if initial == HEAD else closed if initial == CLOSED else Damage.paint(level,"pursed",initial)
			host.draw_texture_rect(art,Rect2(-size*.5,size),false)
		else:
			host.draw_set_transform(center-(size*.5*flip).rotated(angle),angle,flip)
			Jaw.draw_jaw(host,size,lerpf(float(original.get("close",0)),close,settle),opened)
	else:
		var regions := [PackedVector2Array([Vector2(0,0),Vector2(1312,0),Vector2(1312,650),
			Vector2(780,650),Vector2(650,600),Vector2(470,570),Vector2(280,505),Vector2(0,505)]),
			PackedVector2Array([Vector2(0,920),Vector2(280,920),Vector2(490,910),Vector2(620,850),
			Vector2(770,820),Vector2(1312,820),Vector2(1312,1199),Vector2(0,1199)]),
			PackedVector2Array([Vector2(770,600),Vector2(1312,600),Vector2(1312,850),Vector2(770,850)])]
		for region: PackedVector2Array in regions:
			var points := PackedVector2Array()
			var uv := PackedVector2Array()
			for point in region:
				var normalized := point/NATIVE
				uv.append(normalized)
				points.append(Jaw.jaw_point(normalized,size,close)-size*.5)
			host.draw_polygon(points,PackedColorArray([Color.WHITE]),uv,opened)
	host.draw_set_transform(Vector2.ZERO)
