extends RefCounted
## Only the last, harmless part of each flight leaves the track projection.
const STREAK = preload("res://assets/world/ride-ayce/suction/current-streaks.png")
const DEBRIS = preload("res://assets/world/ride-ayce/suction/debris-atlas.png")
const SHADOW = preload("res://assets/world/ride-ayce/water/contact-shadow.png")
const Mouth = preload("res://scripts/ayce_mouth.gd")

static func draw(host: Node2D, view: Node3D, boss: RefCounted) -> void:
	var head: Rect2 = boss.head_rect
	var inlet := head.position+head.size*Vector2(Mouth.PORTAL_X,725)/Mouth.SOURCE_SIZE
	var throat := head.position+head.size*Vector2(Mouth.INTERIOR_X,745)/Mouth.SOURCE_SIZE
	var strength := smoothstep(0,.16,boss.age)*(1-smoothstep(5.15,5.4,boss.age))
	for i in 24:
		var lane := 243.0+(i%6)*34
		var source: Vector2 = view.camera.unproject_position(view.world(Vector2(-150,lane),35+(i%3)*13))
		var t := fposmod(float(boss.age)*(.83+.09*(i%4))+i*.38197,1)
		var travel := t*(.48+.52*t)
		var center := source.lerp(inlet,travel)
		var size := Vector2(155+44*(i%3),43)*lerpf(1,.42,travel)
		var alpha := strength*.98*smoothstep(0,.12,t)*(1-smoothstep(.88,1,t))
		host.draw_set_transform(center,source.direction_to(inlet).angle())
		host.draw_texture_rect(STREAK,Rect2(-size*.5,size),false,Color(1.7,2.3,2.4,alpha))
	host.draw_set_transform(Vector2.ZERO)
	for h in boss.hazards:
		if h.kind != "debris": continue
		var point: Vector2 = h.rect.get_center()
		var floor_pos: Vector2 = view.camera.unproject_position(view.world(point))
		var center: Vector2 = view.camera.unproject_position(view.world(point,h.height))
		var t := clampf((float(h.flight_age)-boss.INTAKE_RUN)/boss.INTAKE_SWALLOW,0,1)
		# Enter through the opening before shrinking behind the foreground teeth.
		var lip := inlet-Vector2(head.size.x*.135,0)
		if t < .55: center = center.lerp(lip,t/.55)
		else: center = lip.lerp(throat,(t-.55)/.45)
		var shadow := Vector2(60,20)
		host.draw_texture_rect(SHADOW,Rect2(floor_pos-shadow*.5,shadow),false,Color(.18,.26,.3,1-smoothstep(0,.42,t)))
		var size := Vector2.ONE*71*(1-.32*smoothstep(.25,.65,t))*(1-smoothstep(.76,1,t))
		host.draw_set_transform(center,float(h.flight_age)*1.8+t*2)
		host.draw_texture_rect_region(DEBRIS,Rect2(-size*.5,size),Rect2(int(h.variant)%6*128,0,128,128))
		host.draw_set_transform(Vector2.ZERO)
