extends SceneTree
const Actor = preload("res://scripts/residential_monster.gd")
const LIMITS := Vector2(80,880)
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func spawn(kind: String) -> Actor:
	var start := [480,440] if kind == Actor.VIPER else [540,370]
	var duration := 0.5 if kind == Actor.VIPER else 1.0
	return Actor.new({"id":"sample","species":kind,"arrival":{"source":start,"home":[480,440],"duration":duration}})

func exercise(kind: String, side: int, hz: int, high: bool) -> void:
	var actor := spawn(kind)
	var dt := 1.0/hz
	var target := Vector2(480+side*125,330 if high else 417)
	if kind == Actor.VIPER:
		actor.start_ambush(target.x,side,LIMITS)
		for frame in hz*4:
			actor.step(dt,target,LIMITS,0)
			if actor.state == "brace": break
	else:
		actor.step(0.5,target,LIMITS,0)
		check(not actor.hurts(actor.footprint_rect()) and not actor.take_hit(999),"entry protected")
		if kind == Actor.HOSE: check(actor.feet.y > 370 and actor.feet.y < 440,"continuous wall descent")
		actor.step(0.6,Vector2(480,417),LIMITS,0)
		check(not actor.active and actor.feet == Vector2(480,440),"hold harmless until clear")
		actor.step(dt,target,LIMITS,0)
		check(actor.state == "brace" and actor.facing == side,"aim on activation")
		actor.step(1.1,target,LIMITS,0)
		actor.step(0.2,target,LIMITS,450)
		check(actor.state == "idle","lost warning cancels")
		target.x = actor.feet.x+side*125
		actor.step(dt,target,LIMITS,0)
	check(actor.state == "brace" and actor.facing == side,"aim after visible warning")
	var start := actor.feet
	target.x = 480-side*125
	for tick in roundi(hz*(0.3 if kind == Actor.VIPER else 1.0)):
		actor.step(dt,target,LIMITS,0)
		check(actor.state == "brace" and actor.facing == side,"full visible warning and direction lock")
	actor.step(0.4,target,LIMITS,0)
	check(actor.state == "attack" and actor.hurts(actor.body_rect()),"active contact")
	if kind == Actor.VIPER:
		check(actor.feet == start,"root remains fixed")
		check((actor.aim.y < 0) == high,"elevation lock")
		if high:
			var corner := actor.mouth()+Vector2(side*90,-5)
			check(not actor.hurts(Rect2(corner,Vector2.ONE)),"diagonal empty corner safe")
		var hit := Rect2(actor.mouth()+actor.aim*105-Vector2.ONE,Vector2(2,2))
		check(actor.hurts(hit) and not actor.body_rect().intersects(hit),"connected damaging whip separate from body")
		check(not actor.hurts(Rect2(actor.mouth()+actor.aim*155,Vector2.ONE)),"finite reach")
	else:
		check((actor.feet.x-start.x)*side > 90,"committed rolling rush")
	actor.step(0.62,target,LIMITS,0)
	if kind == Actor.HOSE:
		check(absf(absf(actor.feet.x-start.x)-345.6) < 0.05,"bounded charge and braking")
	check(actor.whip_length() == 0,"no lingering stream")
	check(not actor.take_hit(12) and actor.hp == actor.max_hp-12,"ordinary damage")
	check(actor.take_hit(999) and not actor.take_hit(999),"one lethal transition")
	var wreck := actor.feet
	actor.step(5,target,LIMITS,0)
	check(not actor.hurts(actor.footprint_rect()) and actor.feet == wreck and actor.pose() == 3,"inert remains")

func suspension(kind: String) -> void:
	var actor := spawn(kind)
	var target := Vector2(360,417)
	actor.step(0.4,target,LIMITS,0)
	var old := actor.feet
	actor.set_suspended(true)
	actor.step(10,target,LIMITS,0)
	check(actor.feet == old and actor.state == "entry","paused arrival preserves position")
	actor.set_suspended(false)
	actor.step(0.7,target,LIMITS,0)
	actor.step(1.1,target,LIMITS,0)
	actor.take_hit(1)
	actor.set_suspended(true)
	check(not actor.active and actor.whip_length() == 0,"offscreen threats disarm")
	actor.set_suspended(false)
	actor.step(0.02,target,LIMITS,0)
	actor.step(1.1,target,LIMITS,0)
	check(actor.state == "brace" and actor.hp == actor.max_hp-1,"resume preserves damage and restarts warning")
	actor.step(0.2,target,LIMITS,0)
	check(actor.state == "attack","attack after fresh warning")
	actor.take_hit(999)
	check(actor.whip_length() == 0 and not actor.hurts(actor.footprint_rect()),"death interrupts attack")

func _initialize() -> void:
	# Joint Viper starts underground. Its three-cycle tests live in joint_viper_ambush.gd.
	suspension(Actor.HOSE)
	for hz in [30,60,120]:
		for side in [-1,1]:
			exercise(Actor.VIPER,side,hz,false)
			exercise(Actor.VIPER,side,hz,true)
			exercise(Actor.HOSE,side,hz,false)
	print("Residential species failures: ",failures)
	quit(1 if failures else 0)
