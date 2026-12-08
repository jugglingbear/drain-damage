extends RefCounted
## The jaws and debris share the projected leading edge of the physical opening.
const Damage = preload("res://scripts/ayce_damage_art.gd")
const HEAD = preload("res://assets/world/ride-boss-entrance/head.png")
const CLOSED = preload("res://assets/world/ride-ayce/bite/head-closed.png")
const PIECES = preload("res://assets/world/ride-ayce/bite/fragments-atlas.png")
const CONTACT := Vector2(.3163,.4771)

static func draw(host: Node2D, view: Node3D, boss: RefCounted, pose_only := false) -> void:
	var active: bool = boss.phase == "active"
	var edge: float = boss.bite_edge() if active else (80.0 if boss.phase == "approach" else 350.0)
	var anchor: Vector2 = view.camera.unproject_position(view.world(Vector2(edge,330)))
	var size := Vector2(338,309)
	var weight := 1.0
	if boss.phase == "approach": weight = smoothstep(.5,1,boss.progress())
	if boss.phase == "recover": weight = 1-smoothstep(0,.48,boss.progress())
	anchor.x = lerpf(-90,anchor.x,weight)
	var clock := fposmod(float(boss.age),.75) if active else 0.0
	var close := smoothstep(.25,.45,clock)*(1-smoothstep(.54,.74,clock))
	var elapsed: float = boss.bite_elapsed()
	var shut := elapsed < .115
	var center_y := CONTACT.y if shut else lerpf(.60,CONTACT.y,close)
	var origin := anchor-size*Vector2(1-CONTACT.x,center_y)
	boss.drawn_head = {"rect":Rect2(origin,size),"texture":CLOSED if shut else HEAD,
		"mirror":true,"close":0.0 if shut else close}
	if pose_only: return
	host.draw_set_transform(origin+Vector2(size.x,0),0,Vector2(-1,1))
	if shut:
		host.draw_texture_rect(Damage.paint(Damage.stage(boss),"closed",CLOSED),Rect2(Vector2.ZERO,size),false)
	else:
		draw_jaw(host,size,close,Damage.paint(Damage.stage(boss),"open",HEAD))
	host.draw_set_transform(Vector2.ZERO)
	if active and not shut and close < .96:
		# Show the live channel between the teeth, including any previously removed strip.
		var aperture := (1-close)*size.y
		var points := PackedVector2Array([anchor+Vector2(-42,0),anchor+Vector2(-20,-.055*aperture),
			anchor+Vector2(82,-.115*aperture),anchor+Vector2(82,.115*aperture),
			anchor+Vector2(-20,.06*aperture)])
		var uv := PackedVector2Array()
		for point in points: uv.append(point/Vector2(960,540))
		host.draw_polygon(points,PackedColorArray([Color.WHITE]),uv,view.get_viewport().get_texture())
	if active:
		# Lever the intact coping into the teeth before it breaks. Keep the debris
		# on the exposed side of the lips until the lower jaw opens to swallow it.
		if clock < .45 and elapsed > .4:
			var lift := smoothstep(.10,.34,clock)
			var bank: Vector2 = view.camera.unproject_position(view.world(Vector2(edge,426)))
			var seat := anchor+Vector2(46,2)
			var center := bank.lerp(seat,lift)
			var slab_size := Vector2(104,68)*smoothstep(.03,.16,clock)
			if slab_size.x > 0:
				host.draw_set_transform(center,lerpf(-.35,.32,lift))
				host.draw_texture_rect_region(PIECES,Rect2(-slab_size*.5,slab_size),Rect2(384,0,128,128))
				host.draw_set_transform(Vector2.ZERO)
		if elapsed < .36: draw_fragments(host,anchor,elapsed)

static func jaw_point(uv: Vector2, size: Vector2, close: float) -> Vector2:
	# Close at the front teeth, tapering displacement to zero behind the hinge.
	var influence := 1-smoothstep(.35,.79,uv.x)
	var shift := -.30*smoothstep(.42,.78,uv.y)*close*influence
	return (uv+Vector2(0,shift))*size

static func draw_jaw(host: Node2D, size: Vector2, close: float, artwork: Texture2D) -> void:
	if close <= .001:
		host.draw_texture_rect(artwork,Rect2(Vector2.ZERO,size),false)
		return
	var xs := [0.0,.35,.46,.57,.68,.79,1.0]
	var ys := [0.0,.14,.38,.42,.60,.78,1.0]
	for x in range(1,xs.size()):
		for y in range(1,ys.size()):
			var uv := PackedVector2Array([Vector2(xs[x-1],ys[y-1]),Vector2(xs[x],ys[y-1]),
				Vector2(xs[x],ys[y]),Vector2(xs[x-1],ys[y])])
			var points := PackedVector2Array()
			for v in uv: points.append(jaw_point(v,size,close))
			host.draw_polygon(points,PackedColorArray([Color.WHITE]),uv,artwork)

static func draw_fragments(host: Node2D, anchor: Vector2, elapsed: float) -> void:
	for i in 7:
		var t := clampf(elapsed/(.29+.022*(i%4)),0,1)
		if t >= 1: continue
		var scatter := sin(PI*minf(1,t*1.35))
		var swallow := smoothstep(.48,1,t)
		var start := Vector2(22+i*8,3)
		var spread := Vector2(42+8*(i%3),(i-3)*13)
		var point := anchor+(start+spread*scatter).lerp(Vector2(-32,2),swallow)
		var size := Vector2.ONE*(25+7*(i%3))*(1-smoothstep(.69,1,t))
		host.draw_set_transform(point,(i-3)*1.1*t)
		host.draw_texture_rect_region(PIECES,Rect2(-size*.5,size),Rect2((i%4)*128,0,128,128))
	host.draw_set_transform(Vector2.ZERO)
