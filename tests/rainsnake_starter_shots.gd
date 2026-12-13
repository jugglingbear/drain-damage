extends SceneTree
## Real City muzzle positions and swept shots against a moving sidewalk Rainsnake.
const Game = preload("res://scripts/integrated_first_call.gd")
const Street = preload("res://scripts/residential_street.gd")
const Air = preload("res://scripts/residential_air_actor.gd")
const DT := 1.0/120
var misses := 0
var cases := 0
var failures := 0

func _initialize() -> void: call_deferred("run")

func exercise(game, street, spec: Dictionary, direction: int, frame: int) -> void:
	var actor = Air.new(spec)
	actor.feet = actor.home
	actor.facing = -direction
	actor.scale_factor = 1
	actor.state = "pursue"
	# A graze above the old 33px coil is a shot target, never contact damage or a taller health bar.
	var graze := Rect2(actor.feet+Vector2(-2,-45),Vector2(4,6))
	for pose in ["turn","pursue"]:
		actor.state = pose
		if actor.hurts(graze) or actor.body_rect().position.y != actor.feet.y-33: failures += 1
		if not actor.shot_rects()[1].intersects(graze): failures += 1
	street.encounters.actors.clear()
	street.encounters.actors.append(actor)
	game.shots.clear()
	game.grounded = true
	game.velocity = Vector2.ZERO
	game.facing = direction
	game.player = actor.feet-Vector2(13+direction*210,46)
	game.animation_state = "idle"
	game.animation_time = 0
	game.landing_time = 0
	game.fire_timer = 0
	var action := "right" if direction > 0 else "left"
	if frame >= 0:
		Input.action_press(action)
		for i in 12: game.step_player(DT)
		game.animation_time = (frame+.5)*.09
	Input.action_press("shoot")
	game.step_player(DT)
	Input.action_release("shoot")
	Input.action_release(action)
	if game.shots.size() != 1 or not game.grounded or game.shots[0].dir != Vector2(direction,0):
		failures += 1
		return
	if frame >= 0 and game.world_art.hero_aim_art.selected_pose(game).body_frame != frame: failures += 1
	var height: float = actor.feet.y-game.shots[0].pos.y
	var high = game.shots[0].duplicate()
	high.pos.y = actor.feet.y-70
	game.shots.append(high)
	for i in 100:
		actor.step(DT,game.player+Vector2(13,23),Vector2(5100,6100),5400)
		street.advance_shots(game,DT)
		if high.pos.x*direction > actor.feet.x*direction+60: break
	cases += 1
	if actor.hp == 72: misses += 1
	elif actor.hp != 72-game.weapon.damage or game.shots.size()!=1 or game.shots[0] != high: failures += 1
	print(game.employee.id," ",game.difficulty," ",direction," ",frame," ",height," ",actor.hp)

func run() -> void:
	var g = Game.new()
	g.hide()
	root.add_child(g)
	while not g.startup_complete: await process_frame
	g.set_process(false)
	g.set_physics_process(false)
	for employee in g.Crew.EMPLOYEES:
		for mode in ["normal","easy","hard"]:
			g.residential = null
			g.employee = employee
			g.difficulty = mode
			g.reset_game()
			var s = Street.new()
			if not s.configure(g):
				quit(1)
				return
			g.residential = s
			s.start(g)
			s.age = s.LID_CLOSED
			var spec = s.layout.encounters.filter(func(item): return item.species=="rainsnake")[0]
			for direction in [-1,1]:
				for frame in range(-1,6): exercise(g,s,spec,direction,frame)
			s.dispose_audio()
	g.queue_free()
	await process_frame
	print("cases=",cases," misses=",misses," failures=",failures)
	quit(0 if cases==84 and not misses and not failures else 1)
