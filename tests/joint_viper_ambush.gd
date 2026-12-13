extends SceneTree
const Actor = preload("res://scripts/residential_monster.gd")
const LIMITS := Vector2(64,7400)
var failures: Array[String] = []

func check(ok: bool, message: String) -> void:
	if not ok and not failures.has(message): failures.append(message)

func exercise(spec: Dictionary, hz: int, direction: int, high: bool) -> void:
	var actor := Actor.new(spec)
	var target := Vector2(2000,340 if high else 433)
	var dt := 1.0/hz
	actor.start_ambush(target.x,direction,LIMITS)
	for cycle in 3:
		var camera := target.x-320
		var count := 0
		var ticks := {"rise":0,"brace":0,"attack":0}
		var poses := {"rise":{},"brace":{}}
		var hit := false
		var visible := false
		var start := actor.feet
		for tick in hz*6:
			if ticks.has(actor.state): ticks[actor.state] += 1
			if poses.has(actor.state): poses[actor.state][actor.pose()] = true
			if actor.state == "crack":
				count += 1
				check(actor.shot_rects().is_empty() and not actor.take_hit(18),"underground damage")
			var old := actor.feet
			actor.step(dt,target,LIMITS,camera)
			check(absf(actor.feet.x-old.x)<=Actor.HUNT_SPEED*dt+.01,"underground teleport")
			if actor.state == "rise" and actor.pose()>0: visible = not actor.shot_rects().is_empty()
			if actor.state == "attack":
				check(actor.facing == direction,"rear facing")
				check((actor.aim.y < 0) == high,"elevation")
				hit = hit or actor.hurts(Rect2(actor.mouth()+actor.aim*100,Vector2.ONE))
			if actor.state == "recover": break
		check(count>=2*hz and count<=2*hz+1 and visible and hit,"incomplete warning or attack")
		var label := "%s %dHz cycle %d" % [actor.id,hz,cycle+1]
		check(ticks.rise*2 == hz and ticks.brace*2 == hz,label+" popup timing "+str(ticks))
		check(poses.rise.size() == 4 and poses.brace.size() == 4,label+" skipped animation pose")
		check(ticks.attack == ceili(0.42*hz),label+" strike timing")
		check(absf(target.x-actor.feet.x-116*direction)<1,"rear site")
		if high:
			check(not actor.hurts(Rect2(actor.mouth()+Vector2(direction*90,-5),Vector2.ONE)),"diagonal empty corner")
		check(not actor.hurts(Rect2(actor.mouth()+actor.aim*155,Vector2.ONE)),"whip exceeds reach")
		if cycle>0: check(actor.feet != start,"failed to follow reversal")
		check(not actor.take_hit(18) and actor.hp == 144-18*(cycle+1),"HP persistence")
		for tick in hz*2:
			actor.step(dt,target,LIMITS,camera)
			if actor.state == "crack": break
		direction *= -1
		actor.hero_facing = direction
	actor.step(1,target,LIMITS,target.x-320)
	actor.step(dt,target,LIMITS,actor.feet.x-20)
	check(actor.state == "crack" and actor.age == 0,"clipped warning")
	actor.step(dt,target,LIMITS,actor.feet.x+64)
	actor.step(3,target,LIMITS,target.x-320)
	check(actor.state == "escaped" and not actor.active and not actor.dead,"left exit or resurrection")

func committed_escape(hz: int) -> void:
	var actor := Actor.new({"id":"viper","species":"joint-viper",
		"arrival":{"source":[2500,456],"home":[2500,456],"duration":0.5}})
	var target := Vector2(2000,433)
	actor.start_ambush(target.x,1,LIMITS)
	var site := actor.feet
	var attacked := false
	for tick in hz*5:
		if tick == int(1.8*hz): target.x += 180
		actor.step(1.0/hz,target,LIMITS,1550)
		check(actor.feet == site,"sliding committed site")
		check(not actor.hurts(Rect2(target-Actor.HERO_HALF,Actor.HERO_HALF*2)),"late escape hit")
		if actor.state == "attack": attacked = true
		# The next ambush is free to follow the hero to a different site.
		if actor.state == "burrow": break
	check(attacked,"waited for range after lock")

func _initialize() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/residential.json"))
	var vipers: Array = layout.encounters.filter(func(spec): return spec.species == Actor.VIPER)
	check(vipers.size() == 2,"expected both City vipers")
	for hz in [30,60,120]:
		committed_escape(hz)
		for spec in vipers:
			for side in [-1,1]:
				for high in [false,true]: exercise(spec,hz,side,high)
	print(JSON.stringify({"cases":27,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
