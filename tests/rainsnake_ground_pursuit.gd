extends SceneTree
## Exercise real hero running/jumping and City contact against an isolated authored encounter.
const Game = preload("res://scripts/integrated_first_call.gd")
const Street = preload("res://scripts/residential_street.gd")
var failures: Array[String] = []
var baseline := false

func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	if not ok: failures.append(label)

func exercise(g, side: int, hz: int, release_after_cross: bool) -> void:
	var dt := 1.0/hz
	g.residential = null
	g.reset_game()
	var s = Street.new()
	check(s.configure(g),"City configure")
	var solo = s.layout.duplicate(true)
	solo.encounters = solo.encounters.filter(func(x): return x.species == "rainsnake")
	check(s.encounters.configure(solo,"normal",42),"Snake configure")
	g.residential = s
	s.start(g)
	s.age = s.LID_CLOSED
	var spec: Dictionary = solo.encounters[0]
	var floor_y: float = s.layout.floor_y
	var hero := Rect2(float(spec.trigger)+60,floor_y-46,26,46)
	s.encounters.tick(dt,hero,hero.get_center().x-320)
	var a = s.encounters.actors[0]
	hero.position.x = float(spec.arrival.source[0])+side*40-13
	for i in hz*5:
		s.encounters.tick(dt,hero,hero.get_center().x-320)
		if a.state == "pursue": break
	check(a.state == "pursue","landed after branch attack")
	# Establish the approach from either side with a normal ground run-up.
	g.player = Vector2(a.feet.x+side*180-13,floor_y-46)
	g.velocity = Vector2.ZERO
	g.grounded = true
	var health: int = g.health
	var action := "left" if side==1 else "right"
	Input.action_press(action)
	var jumped := false
	var crossed := false
	var crossed_age := 0.0
	var reversal := -1.0
	var landed := false
	var landing_health := health
	var strike_distance := 0.0
	for i in hz*3:
		var dx: float = g.player.x+13-a.feet.x
		if not jumped and dx*side < 123:
			g.jump_buffer = .14
			Input.action_press("jump")
			jumped = true
		g._physics_process(dt)
		if jumped and not crossed and (g.player.x+13-a.feet.x)*side < 0:
			crossed = true
		if crossed:
			crossed_age += dt
			# Release movement shortly after clearing the centre of the snake.
			if release_after_cross and crossed_age >= 0.09: Input.action_release(action)
			if a.facing == -side and reversal < 0: reversal = crossed_age
		if crossed and g.grounded and not landed:
			landed = true
			landing_health = g.health
			strike_distance = absf(g.player.x+13-a.feet.x)
			Input.action_release(action)
			Input.action_release("jump")
		if landed and reversal>=0: break
	Input.action_release(action)
	Input.action_release("jump")
	var label := str(g.employee.id)+"/"+str(side)+"/"+str(hz)+"/release="+str(release_after_cross)
	print(label," landing_distance=",strike_distance," reversal_s=",reversal," health=",health,"->",landing_health)
	check(crossed and landed,label+" ordinary jump did not cross and land")
	if not baseline:
		check(health==landing_health and strike_distance>35,label+" jump landing unsafe")
		check(reversal>=0.6,label+" instant turn")
	# Beyond the old patrol, keep the hero within view while moving along real supported street.
	# The long eastward chase needs a clear street beyond the car.
	if side == -1:
		s.works.destroyed = true
		s.works.elapsed = s.works.BURN
		s.encounters.car_destroyed = true
	var initial: float = a.feet.x
	for i in hz*13:
		hero.position.x = a.feet.x-side*170-13
		s.encounters.tick(dt,hero,hero.get_center().x-320)
	var travel: float = (initial-a.feet.x)*side
	print(label," chase_distance=",travel)
	if baseline: check(travel<210,label+" expected old patrol stop")
	else:
		check(travel>1050 and a.feet.y==floor_y,label+" pursuit stopped near old branch")
		# A standing hero directly in its path remains vulnerable.
		g.player = Vector2(a.feet.x-side*120-13,floor_y-46)
		g.velocity = Vector2.ZERO
		g.invulnerable = 0
		health = g.health
		for i in hz*2:
			g._physics_process(dt)
			if g.health < health: break
		check(g.health<health,label+" failed to catch stationary hero")
		if hz == 60 and release_after_cross:
			var frozen: Vector2 = a.feet
			s.encounters.tick(dt,hero,hero.get_center().x-320,true)
			check(a.feet == frozen,label+" moved while paused")
			s.encounters.tick(dt,hero,0 if frozen.x>2000 else 6000)
			check(a.suspended and a.feet == frozen,label+" failed to sleep in place")
			for frame in 4200:
				hero.position.x = a.feet.x-side*170-13
				s.encounters.tick(dt,hero,clampf(a.feet.x-320,0,solo.width-960))
			var bounds: Rect2 = a.footprint_rect()
			check(not a.suspended and a.feet.y == floor_y,label+" lost grounded pursuit on wake")
			if side == -1:
				check(absf(bounds.end.x-solo.barrier_x)<1,label+" crossed or stopped before barricade")
			else:
				var lip: float = solo.geometry.pits[0][1]
				check(absf(bounds.position.x-lip)<1,label+" failed to stop at trench")
	s.start(g,true)
	check(s.encounters.actors.is_empty(),label+" retry retained pursuer")

func run() -> void:
	baseline = "--baseline" in OS.get_cmdline_user_args()
	var g = Game.new()
	g.hide()
	g.seed_override = 42
	root.add_child(g)
	while not g.startup_complete: await process_frame
	g.set_physics_process(false)
	g.set_process(false)
	for employee in g.Crew.EMPLOYEES:
		g.employee = employee
		for hz in [30,60,120]:
			for side in [-1,1]:
				for early_release in [false,true]: exercise(g,side,hz,early_release)
	g.queue_free()
	await process_frame
	print(JSON.stringify({"baseline":baseline,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
