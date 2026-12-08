extends RefCounted
## AYCE presentation only; encounter state owns timing, motion and collision.
const SHADOW = preload("res://assets/world/ride-ayce/water/contact-shadow.png")
const CREST = preload("res://assets/world/ride-ayce/water/foreground-crest.png")
const RIPPLE = preload("res://assets/world/ride-ayce/water/expanding-ripple.png")
const Damage = preload("res://scripts/ayce_damage_art.gd")
const HEAD = preload("res://assets/world/ride-boss-entrance/head.png")
const PURSED = preload("res://assets/world/ride-ayce/head-pursed.png")
# Opaque bounds inside each atlas cell. Keep transparent fringes while registering the food itself.
const FOOD_BOUNDS := [Rect2(7,16,47,34),Rect2(10,17,42,31),Rect2(10,17,44,30),
	Rect2(7,16,46,35),Rect2(15,16,32,34),Rect2(14,14,40,38)]
const SUSHI = preload("res://assets/world/ride-ayce/sushi-atlas.png")
const TONGUE = preload("res://assets/world/ride-ayce/tongue.png")
const NOSE = preload("res://assets/world/ride-ayce/nose.png")
const CLOSED = preload("res://assets/world/ride-ayce/bite/head-closed.png")
const BAR = preload("res://assets/world/ride-ayce/plate-quake/bar-empty.png")
const FILL = preload("res://assets/world/ride-ayce/plate-quake/fill.png")
const FILL_BOUNDS := Rect2(220,183,1660,65)
const NATIVE := Vector2(1312,1199)

static func draw(host: Node2D, ride: RefCounted, view: Node3D) -> void:
	if not is_instance_valid(view) or not view.configured or ride.ayce == null: return
	var boss: RefCounted = ride.ayce
	draw_head_and_hazards(host,view,boss)
	preload("res://scripts/ayce_barrage_view.gd").draw(host,view,boss)
	# The last volley can still be crossing the track after the next head pose
	# has submerged or moved off screen.
	var has_food := false
	for food: Dictionary in boss.hazards:
		if food.kind in ["float","incoming"]: has_food = true
		if food.kind == "sushi":
			draw_food(host,view,food,boss.head_rect)
			has_food = true
	if has_food and not boss.front_fall.has_area(): restore_rider(host,view)

static func draw_head_and_hazards(host: Node2D, view: Node3D, boss: RefCounted, pose_only := false) -> void:
	boss.drawn_head = {}
	var sweep: Array[Dictionary] = []
	if boss.attack == "": return
	for hazard: Dictionary in boss.hazards:
		if hazard.kind in ["hole","sushi","debris"]: continue
		if hazard.kind == "tongue":
			sweep.append(hazard)
			continue
		if not pose_only and hazard.kind == "nose": draw_nose(host,view,hazard,boss)
	if boss.attack == "shark-attack" and boss.phase == "active": return
	if boss.attack == "rear-end-buffet" and boss.mirrored:
		preload("res://scripts/ride_ayce_bite.gd").draw(host,view,boss,pose_only)
		return
	var rect: Rect2 = boss.head_rect
	var level := Damage.stage(boss)
	var opened := Damage.paint(level,"open",HEAD)
	var texture: Texture2D = PURSED if boss.attack == "sushi-buffet" else HEAD
	var mirrored: bool = boss.mirrored
	if boss.jaw_close > 0:
		boss.drawn_head = {"rect":rect,"texture":CLOSED if boss.jaw_close >= .98 else HEAD,
			"close":0.0 if boss.jaw_close >= .98 else boss.jaw_close}
		if pose_only: return
		host.draw_set_transform(rect.position)
		if boss.jaw_close >= .98:
			host.draw_texture_rect(Damage.paint(level,"closed",CLOSED),Rect2(Vector2.ZERO,rect.size),false)
		else:
			preload("res://scripts/ride_ayce_bite.gd").draw_jaw(host,rect.size,boss.jaw_close,opened)
		host.draw_set_transform(Vector2.ZERO)
		return
	var turn: float = boss.overhead_weight()
	if turn > 0:
		var center := rect.get_center()
		var angle := -.58*turn
		boss.drawn_head = {"rect":Rect2(center-rect.size*.5,rect.size),"texture":HEAD,"angle":angle}
		if pose_only: return
		host.draw_set_transform(center,angle)
		host.draw_texture_rect(opened,Rect2(-rect.size*.5,rect.size),false)
		host.draw_set_transform(Vector2.ZERO)

	else:
		var visible := 1.0-float(boss.immersion)
		var line := rect.position+rect.size*Vector2(.5,visible)
		if visible == 1: line.y = boss.water_y
		if not pose_only and (visible < 1 or boss.attack == "sushi-buffet"):
			draw_ripples(host,line,rect.size.x,boss)
		if visible < .10: return
		var origin := Vector2.ZERO if mirrored else rect.position
		var wet := smoothstep(0,.05,1-visible)
		var crest := Vector2(rect.size.x*1.23,72+48*float(boss.splash))
		boss.drawn_head = {"rect":rect,"texture":texture,"mirror":mirrored,"visible":visible,
			"curve":wet*crest.y*.38/rect.size.y,"mouth":texture == HEAD and not mirrored}
		if pose_only: return
		if mirrored: host.draw_set_transform(Vector2(rect.end.x,rect.position.y),0,Vector2(-1,1))
		# Clip the beard along the near arc of the illustrated wave.
		var uv := PackedVector2Array([Vector2.ZERO,Vector2.RIGHT])
		for i in range(24,-1,-1):
			var x := i/24.0
			var curve := (2*x-1)*(2*x-1)
			uv.append(Vector2(x,visible-wet*curve*crest.y*.38/rect.size.y))
		var points := PackedVector2Array()
		for v in uv: points.append(origin+v*rect.size)
		var tint := Color.WHITE.lerp(Color(1,.42,.35),clampf(boss.hit_flash/.32,0,1))
		host.draw_polygon(points,PackedColorArray([tint]),uv,opened if texture == HEAD else Damage.paint(level,"pursed",PURSED))
		if mirrored: host.draw_set_transform(Vector2.ZERO)
		if wet > 0:
			host.draw_texture_rect(CREST,Rect2(line-crest*Vector2(.5,.76),crest),false,Color(1,1,1,wet))
	if boss.attack == "industrial-inhalation" and boss.phase == "active":
		preload("res://scripts/ride_ayce_intake_view.gd").draw(host,view,boss)
	if sweep.size() == 2:
		# Draw the bend back into the mouth once both damaging sections are beyond the rider.
		var retreat := 1-smoothstep(-95,110,sweep[0].rect.end.x)
		draw_sweep(host,view,rect,sweep,1-retreat)
	elif boss.attack == "tongue-tripwire" and boss.phase == "active" and boss.age >= 2.08 and boss.age < 2.4:
		# Wind out toward the two incoming heights before the tip crosses the playable track.
		for low in [true,false]:
			var far: bool = (boss.bank < 330) == low
			sweep.append({"rect":Rect2(970,250 if far else 330,100,80),"height":18 if low else 86})
		draw_sweep(host,view,rect,sweep,smoothstep(2.08,2.4,boss.age))

static func draw_nose(host: Node2D, view: Node3D, hazard: Dictionary, boss: RefCounted) -> void:
	var rect: Rect2 = hazard.rect
	var water: Vector2 = view.camera.unproject_position(view.world(rect.get_center()))
	var wake := Vector2(118,36)*(1+.09*sin(float(boss.age)*16))
	var visible := 1-smoothstep(0,.6,boss.age) if boss.phase == "recover" else smoothstep(0,.16,boss.age)
	host.draw_texture_rect(RIPPLE,Rect2(water-wake*.5,wake),false)
	if visible <= .01: return
	var size := Vector2(76,54*visible)
	host.draw_texture_rect_region(Damage.paint(Damage.stage(boss),"nose",NOSE),Rect2(water-Vector2(38,size.y-8),size),
		Rect2(Vector2.ZERO,NOSE.get_size()*Vector2(1,visible)))
	host.draw_texture_rect(CREST,Rect2(water-Vector2(52,20),Vector2(104,32)),false)

static func draw_sweep(host: Node2D, view: Node3D, head: Rect2, segments: Array[Dictionary], amount: float) -> void:
	if amount <= .01: return
	# Map one illustration through the two live bank heights. Shared edges keep the bend connected.
	if segments[0].rect.position.y > segments[1].rect.position.y: segments.reverse()
	var knots := PackedVector2Array([head.position+head.size*Vector2(.49,.66)])
	for segment in segments:
		knots.append(view.camera.unproject_position(view.world(segment.rect.get_center(),segment.height)))
	var near_piece: Rect2 = segments[1].rect
	knots.append(view.camera.unproject_position(view.world(Vector2(near_piece.position.x,near_piece.end.y),segments[1].height)))
	for i in range(1,knots.size()): knots[i] = knots[0].lerp(knots[i],amount)
	var tangents := PackedVector2Array()
	for i in knots.size():
		var incoming := (knots[i]-knots[maxi(0,i-1)]).normalized()
		var outgoing := (knots[mini(i+1,knots.size()-1)]-knots[i]).normalized()
		tangents.append((incoming+outgoing).normalized())
	var line := PackedVector2Array()
	var sides := PackedVector2Array()
	var u := PackedFloat32Array()
	var sections := PackedFloat32Array([1.0,.54,.21,0.0])
	for i in range(knots.size()-1):
		var end := knots[i+1]
		var radius := minf(26,knots[i].distance_to(end)*.32)
		var handle1 := knots[i]+tangents[i]*radius
		var handle2 := end-tangents[i+1]*radius
		for j in range(0 if i == 0 else 1,9):
			var t := j/8.0
			line.append(knots[i].bezier_interpolate(handle1,handle2,end,t))
			var direction := knots[i].bezier_derivative(handle1,handle2,end,t).normalized()
			sides.append(direction.orthogonal()*20.0)
			u.append(lerpf(sections[i],sections[i+1],t))
	for i in range(line.size()-1):
		var j := i+1
		var quad := PackedVector2Array([line[i]-sides[i],line[j]-sides[j],line[j]+sides[j],line[i]+sides[i]])
		var uv := PackedVector2Array([Vector2(u[i],0),Vector2(u[j],0),Vector2(u[j],1),Vector2(u[i],1)])
		# A tight bend may fold a quad. Two explicit triangles remain drawable in either orientation.
		for corners in [[0,1,2],[0,2,3]]:
			var a: int = corners[0]
			var b: int = corners[1]
			var c: int = corners[2]
			if absf((quad[b]-quad[a]).cross(quad[c]-quad[a])) < .01: continue
			host.draw_polygon(PackedVector2Array([quad[a],quad[b],quad[c]]),PackedColorArray([Color.WHITE]),
				PackedVector2Array([uv[a],uv[b],uv[c]]),TONGUE)

static func draw_foreground(host: Node2D, ride: RefCounted, view: Node3D) -> void:
	if not is_instance_valid(view) or ride.ayce == null: return
	var boss: RefCounted = ride.ayce
	if not boss.drawn_head.get("mouth",false): return
	# Repaint only canonical foreground lip/teeth regions after the beam, leaving the cavity visible.
	var top := PackedVector2Array([Vector2(0,0),Vector2(1312,0),Vector2(1312,650),
		Vector2(780,650),Vector2(650,600),Vector2(550,580),Vector2(470,570),
		Vector2(380,535),Vector2(280,505),Vector2(0,505)])
	var cutoff := 921.0
	var bottom := PackedVector2Array([Vector2(0,920),Vector2(280,920),Vector2(370,920),
		Vector2(490,910),Vector2(620,850),Vector2(770,820),Vector2(1312,820),
		Vector2(1312,cutoff),Vector2(0,cutoff)])
	var far_side := PackedVector2Array([Vector2(770,600),Vector2(1312,600),
		Vector2(1312,850),Vector2(770,850)])
	for polygon in [top,bottom,far_side]:
		var positions := PackedVector2Array()
		var uv := PackedVector2Array()
		for point: Vector2 in polygon:
			var normalized := point/NATIVE
			uv.append(normalized)
			positions.append(boss.head_rect.position+normalized*boss.head_rect.size)
		var tint := Color.WHITE.lerp(Color(1,.42,.35),clampf(boss.hit_flash/.32,0,1))
		host.draw_polygon(positions,PackedColorArray([tint]),uv,Damage.paint(Damage.stage(boss),"open",HEAD))

static func draw_health(host: Node2D, boss: RefCounted) -> void:
	# Fit the entire frame in the upper HUD strip, clear of the hero's vitals.
	var scale := 60.0/BAR.get_height()
	var size := BAR.get_size()*scale
	var origin := Vector2((host.get_viewport_rect().size.x-size.x)*.5,2)
	host.draw_texture_rect(BAR,Rect2(origin,size),false)
	var fraction := clampf(float(boss.max_hits-boss.hits)/boss.max_hits,0,1)
	if fraction <= 0: return
	var clip := Vector2(fraction,1)
	host.draw_texture_rect_region(FILL,Rect2(origin+FILL_BOUNDS.position*scale,FILL_BOUNDS.size*scale*clip),
		Rect2(Vector2.ZERO,FILL.get_size()*clip),Color.WHITE if boss.accepts_beam() else Color(.55,.55,.55))

# Food is drawn over the projected track. Composite the actual viewport back
# through the fitted suit outline before drawing the independently aimed arm.
static var rider_outlines := {}

static func restore_rider(host: Node2D, view: Node3D) -> void:
	if not view.suit.visible: return
	var body: Texture2D = view.suit_ink.get_shader_parameter("aim_body")
	restore_layer(host,view,view.suit,body,Vector2(128,224),.005,false,true)
	for pod: Sprite3D in view.shoulder_jets.pods:
		if pod.visible:
			restore_layer(host,view,pod,pod.texture,pod.texture.get_size()*.5,pod.pixel_size,pod.flip_h,false)

static func restore_layer(host: Node2D, view: Node3D, layer: Node3D, texture: Texture2D,
		pivot: Vector2, scale: float, mirror: bool, hood: bool) -> void:
	if not rider_outlines.has(texture):
		var image := texture.get_image()
		if image.is_compressed(): image.decompress()
		var mask := BitMap.new()
		mask.create_from_image_alpha(image,.3)
		# The hood surrounds a transparent opening for the original rider's face.
		# Close that opening without filling the gaps between legs.
		if hood:
			for y in range(100):
				var left := 0
				var right := 255
				while left < right and not mask.get_bit(left,y): left += 1
				while right > left and not mask.get_bit(right,y): right -= 1
				if right > left: mask.set_bit_rect(Rect2i(left,y,right-left+1,1),true)
		rider_outlines[texture] = mask.opaque_to_polygons(Rect2i(Vector2i.ZERO,image.get_size()),.75)
	var viewport: Viewport = view.get_viewport()
	var size := Vector2(viewport.get_visible_rect().size)
	for outline: PackedVector2Array in rider_outlines[texture]:
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		for pixel in outline:
			var offset := pixel-pivot
			var local := Vector3(-offset.x if mirror else offset.x,-offset.y,0)*scale
			var point: Vector2 = view.camera.unproject_position(layer.to_global(local))
			points.append(point)
			uv.append(point/size)
		host.draw_polygon(points,PackedColorArray([Color.WHITE]),uv,viewport.get_texture())

static func draw_food(host: Node2D, view: Node3D, food: Dictionary, head: Rect2) -> void:
	var age: float = food.flight_age
	var t := smoothstep(0,.26,age)
	var outlet := head.position+head.size*Vector2(299,519)/NATIVE
	var point: Vector2 = food.rect.get_center()
	var floor_pos: Vector2 = view.camera.unproject_position(view.world(point))
	var center: Vector2 = view.camera.unproject_position(view.world(point,food.height))
	center = outlet.lerp(center,t)-Vector2(0,16*sin(PI*t))
	var variant := int(food.variant)%6
	var bounds: Rect2 = FOOD_BOUNDS[variant]
	var edge: Vector2 = view.camera.unproject_position(view.world(point+Vector2(food.rect.size.x,0)))
	var width := absf(edge.x-floor_pos.x)
	var scale := lerpf(8,width,t)/bounds.size.x
	var shadow := Vector2(width,20)*t
	if t > 0:
		host.draw_texture_rect(SHADOW,Rect2(floor_pos-shadow*.5,shadow),false,Color(.22,.33,.34,t))
	host.draw_set_transform(center,sin(age*7+food.variant)*.18)
	host.draw_texture_rect_region(SUSHI,Rect2(-bounds.get_center()*scale,Vector2.ONE*64*scale),
		Rect2(variant*64,0,64,64))
	host.draw_set_transform(Vector2.ZERO)

static func draw_ripples(host: Node2D, center: Vector2, width: float, boss: RefCounted) -> void:
	for i in 2:
		var t := fposmod(float(boss.age)*.8+i*.5,1)
		var size := Vector2(width*1.35,63)*(1+t*.35+float(boss.splash)*.25)
		host.draw_texture_rect(RIPPLE,Rect2(center-size*.5,size),false,Color(1,1,1,1-t))
