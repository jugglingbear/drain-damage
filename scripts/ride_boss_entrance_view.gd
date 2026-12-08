extends RefCounted
## Only the approaching head is screen-space artwork. The suit shares the rider's world transform.
const HEAD = preload("res://assets/world/ride-boss-entrance/head.png")

static func draw_head(host: Node2D, entrance: RefCounted) -> void:
	var phase: String = entrance.phase
	var age: float = entrance.age
	if phase not in ["reveal","ready"]: return
	var arrival := smoothstep(0,entrance.REVEAL_SECONDS,age) if phase == "reveal" else 1.0
	var size := HEAD.get_size()*(360.0/HEAD.get_height())
	var position := Vector2(lerpf(1000,555,arrival),140)
	var rect := Rect2(position,size)
	host.draw_texture_rect(HEAD,rect,false,Color(1,1,1,arrival))
