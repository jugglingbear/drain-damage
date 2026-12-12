extends SceneTree
const Actor = preload("res://scripts/residential_air_actor.gd")
var failures: Array[String] = []

func check(ok: bool, label: String) -> void:
	if not ok: failures.append(label)

func exercise(kind: String, side: int, hz: int) -> void:
	var dt := 1.0/hz
	var limits := Vector2(800,1100)
	var actor := Actor.new({"id":kind,"species":kind,"arrival":{"source":[950,250],"home":[950,456]}})
	if kind == Actor.RAIN:
		var branch_tip := actor.source+Vector2(52,-62)*Actor.PERCH_SCALE
		for region in actor.shot_rects(): check(not region.has_point(branch_tip),"Exposed wood is not a target")
	var target := Vector2(950+side*65,433)
	var phases := {}
	var max_scale := 0.0
	var min_loop_y := INF
	var max_loop_x := 0.0
	for tick in hz*4:
		actor.step(dt,target,limits,400)
		phases[actor.state] = true
		check(actor.feet.x >= limits.x and actor.feet.x <= limits.y,"Patrol excursion")
		if actor.state in ["perch","warning","recuperate"]:
			check(not actor.hurts(actor.footprint_rect()),"Harmless supported warning")
		if actor.state in ["outbound","returning"]:
			check(actor.hurts(actor.footprint_rect()),"Both directions dangerous")
			if actor.state == "returning":
				min_loop_y = minf(min_loop_y,actor.feet.y)
				max_loop_x = maxf(max_loop_x,absf(actor.feet.x-actor.source.x))
		if actor.state == "launch":
			max_scale = maxf(actor.scale_factor,max_scale)
			check(actor.hurts(actor.footprint_rect()) == (actor.age >= Actor.LANE_ENTRY),"Depth contact")
		if actor.state == "pursue": check(actor.feet.y == 456,"Supported pursuit")
	if kind == Actor.RATTLE:
		check(phases.has("returning") and phases.has("recuperate") and min_loop_y < 300 and max_loop_x > 65,
			"Curved return to perch")
	else:
		check(max_scale == 1 and phases.has("pursue"),"Foreshortened approach reaches lane")
	var health := actor.hp
	actor.take_hit(1)
	actor.set_suspended(true)
	actor.step(1,target,limits,400)
	check(actor.body_rect() == Rect2() and actor.hp == health-1,"Suspension suppresses collision")
	actor.set_suspended(false)
	check(actor.take_hit(144) and not actor.take_hit(144),"Single lethal transition")
	for i in hz*2: actor.step(dt,target,limits,400)
	check(actor.feet.y == 456 and actor.dead and actor.shot_rects().is_empty(),"Harmless supported remains")

func _initialize() -> void:
	for kind in [Actor.RATTLE,Actor.RAIN]:
		for side in [-1,1]:
			for hz in [30,60,120]: exercise(kind,side,hz)
	print("Residential air actor failures: ",failures)
	quit(0 if failures.is_empty() else 1)
