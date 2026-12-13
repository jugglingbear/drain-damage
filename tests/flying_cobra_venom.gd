extends SceneTree
## Projectile lifecycle independent of the art: pressure, visibility, pause, ground, retry.
const Scheduler = preload("res://scripts/residential_encounters.gd")
const Cobra = preload("res://scripts/flying_cobra.gd")
var failures := []

func check(ok: bool, reason: String) -> void:
	if not ok and reason not in failures: failures.append(reason)

func _initialize() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/residential.json"))
	layout.encounters = layout.encounters.filter(func(item): return item.id=="residential-flying-cobra-01")
	for hz in [30,60,120]:
		for action in ["floor","death","cancel","retry"]:
			exercise(layout,hz,action)
	print("Venom lifecycle failures ",failures)
	quit(0 if failures.is_empty() else 1)

func exercise(layout: Dictionary, hz: int, action: String) -> void:
	var scheduler := Scheduler.new()
	check(scheduler.configure(layout,"normal",42),"Configure")
	var dt := 1.0/hz
	scheduler.tick(dt,Rect2(1610,410,26,46),1300)
	var actor: Cobra = scheduler.actors[0]
	var target := Rect2(1990,410,26,46)
	for frame in hz*4:
		scheduler.tick(dt,target,1700)
		if actor.released == 2: break
	check(actor.globs.size()==2 and actor.state=="volley","Distinct releases")
	if actor.globs.size()!=2: return
	var snapshot := actor.globs.duplicate(true)
	scheduler.tick(1,target,1700,true)
	check(actor.globs == snapshot and actor.released==2,"Pause")
	var center: Vector2 = actor.globs[0].pos
	check(not actor.consume_hit(Rect2(center+Vector2(7,7),Vector2.ONE)),"Transparent corner")
	match action:
		"death":
			actor.take_hit(72)
			check(actor.dead and actor.globs.is_empty(),"Death")
		"cancel":
			scheduler.tick(dt,target,3200)
			check(actor.suspended and actor.globs.is_empty(),"Offscreen")
			for i in hz*3:
				scheduler.tick(dt,target,1700)
				if actor.state=="brace": break
			check(actor.state=="brace" and actor.age==0 and actor.released==2,"Reentry")
		"retry":
			scheduler.reset()
			check(scheduler.actors.is_empty() and scheduler.ledger[actor.id]=="pending","Retry")
		"floor":
			for i in hz*1.25:
				scheduler.tick(dt,target,1700)
				for shot in actor.globs:
					check(shot.pos.y+Cobra.RADIUS < layout.floor_y,"Through floor")
			check(actor.released==3 and actor.globs.is_empty() and not actor.hurts(target),"No puddle")
