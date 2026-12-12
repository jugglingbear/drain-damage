extends SceneTree
const Actor = preload("res://scripts/plug_ugly.gd")
const View = preload("res://scripts/plug_ugly_view.gd")
const Entry = preload("res://scripts/monster_entry.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func spawn(side: int) -> Actor:
	var home := Vector2(500,440)
	var entry := Entry.create(home,32,0.5,"right" if side > 0 else "left",
		Vector2.ZERO,NAN,Vector2.INF,home+Vector2(side*600,0))
	return Actor.new({"id":"test","seed":42,"entry":entry})

func exercise(side: int, hz: int) -> void:
	var actor := spawn(side)
	var limits := Vector2(20,980)
	var target := Vector2(500-side*100,417)
	var dt := 1.0/hz
	actor.step(0.25,target,limits)
	check(not actor.active and not actor.hurts(actor.footprint_rect()),"entry harmless")
	check(actor.shot_rects() == [actor.footprint_rect()],"full projectile target on approach")
	check(not actor.take_hit(12) and actor.hp == Actor.MAX_HP-12,"approach accepts damage")
	actor.step(0.25,target,limits)
	check(actor.body_rect() == Rect2(473,377,54,63),"arrival activates at home")
	for tick in hz:
		if actor.state == "brace": break
		actor.step(dt,target,limits)
	check(actor.state == "brace","warn before burst")
	var start := actor.feet.x
	target.x = 500+side*200
	var saw_burst := false
	var saw_skid := false
	for tick in range(2*hz):
		actor.step(dt,target,limits)
		if actor.state == "waddle": break
		check(actor.facing == -side,"locked direction")
		check(actor.body_rect() == actor.footprint_rect(),"full projectile target throughout")
		var size := Vector2(26,46)
		check(not actor.hurts(Rect2(actor.feet+Vector2(-13,-100),size)),"boots graze cap safely")
		check(not actor.hurts(Rect2(actor.feet+Vector2(22,-46),size)),"right side graze")
		check(not actor.hurts(Rect2(actor.feet+Vector2(-48,-46),size)),"left side graze")
		check(actor.hurts(Rect2(actor.feet+Vector2(-13,-46),size)),"direct collision hurts")
		if actor.state == "burst":
			saw_burst = true
			check(not actor.body_rect().has_point(actor.feet+Vector2(side*30,-21)),"jet harmless")
		if actor.state == "settle":
			saw_skid = true
			if actor.age > Actor.SKID: break
	check(saw_burst and saw_skid,"charge then skid")
	check(absf(absf(actor.feet.x-start)-151.2) < 0.02,"frame-independent distance")
	check(not actor.take_hit(12) and actor.hp == Actor.MAX_HP-24,"ordinary hit")
	check(actor.take_hit(999) and not actor.take_hit(1),"one lethal transition")
	var remains := actor.feet
	actor.step(20,target,limits)
	check(actor.dead and actor.hp == 0 and not actor.active and not actor.hurts(actor.footprint_rect()),"dead harmless")
	check(actor.feet == remains and View.frame(actor) == 3,"persistent final pose")

func warning_check(side: int, hz: int) -> void:
	var actor := spawn(side)
	var limits := Vector2(20,980)
	var target := Vector2(500-side*110,417)
	var dt := 1.0/hz
	for tick in 2*hz:
		actor.step(dt,target,limits,0)
		if actor.state == "brace": break
	check(actor.state == "brace","initial warning visible")
	actor.step(1.15,target,limits,0)
	var edge := actor.feet.x-47 if side > 0 else actor.feet.x+47-960
	actor.step(0.06,target,limits,edge)
	check(actor.state != "burst" and actor.state != "brace","clipped warning cancels")
	var warned := 0.0
	var bursts := 0
	for tick in 12*hz:
		target.x = actor.feet.x-side*100 if actor.feet.x > 200 and actor.feet.x < 800 else 500
		var before := actor.state
		actor.step(dt,target,limits,0)
		if before == "brace": warned += dt
		if actor.state == "burst" and before != "burst":
			check(warned >= 1.2-0.00001,"every charge earns a fresh full warning")
			warned = 0.0
			bursts += 1
			if bursts == 2: break
	check(bursts == 2,"rearm and repeat after viewport loss")

func _initialize() -> void:
	check(View.prepare(),"all registered animation strips load at their authored sizes")
	var interrupted := spawn(1)
	for tick in 180:
		interrupted.step(1.0/60,Vector2(400,417),Vector2(20,980))
		if interrupted.state == "burst": break
	check(interrupted.state == "burst","reach propulsion phase")
	check(interrupted.take_hit(144) and interrupted.state == "death","lethal hit cancels jet")
	check(not interrupted.body_rect().has_area(),"collapse immediately harmless")
	for index in 4:
		check(View.frame(interrupted) == index,"collapse frame "+str(index))
		interrupted.step(0.151,Vector2.ZERO,Vector2(20,980))
	var arriving := spawn(1)
	arriving.set_suspended(true)
	check(arriving.shot_rects().is_empty() and not arriving.take_hit(144),"suspended entrance ignores damage")
	arriving.set_suspended(false)
	check(arriving.take_hit(144) and arriving.shot_rects().is_empty(),"entry kill removes target immediately")
	var blocked := spawn(1)
	blocked.step(1,Vector2(500,417),Vector2(400,600))
	check(not blocked.active and not blocked.hurts(blocked.footprint_rect()),"no activation inside hero")
	blocked.step(0.5,Vector2(560,417),Vector2(400,600))
	check(not blocked.active,"hold activation margin without moving home")
	blocked.step(0.01,Vector2(410,417),Vector2(400,600))
	check(blocked.active,"activate once clear")
	for side in [-1,1]:
		for hz in [30,60,120]:
			exercise(side,hz)
			warning_check(side,hz)
	var actor := spawn(1)
	for tick in 600:
		actor.step(0.05,Vector2(455,417),Vector2(450,520))
		if actor.active:
			check(actor.feet.x >= 450 and actor.feet.x <= 520 and actor.feet.y == 440,"patrol bounds")
	print("Plug Ugly failures: ",failures)
	quit(1 if failures else 0)
