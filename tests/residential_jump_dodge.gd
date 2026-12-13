extends SceneTree
## Real host movement/contact against the scheduler actor; input edges injected at the jump buffer boundary.
const Game = preload("res://scripts/integrated_first_call.gd")
const Street = preload("res://scripts/residential_street.gd")
var failures: Array[String] = []
var cases := 0
func _initialize() -> void: call_deferred("run")
func require(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)
func release() -> void:
	for action in ["left","right","jump","shoot"]: Input.action_release(action)
func exercise(game: Node2D, mode: String, hz: int, response: String) -> void:
	release()
	game.residential = null
	game.difficulty = mode
	game.reset_game()
	var street = Street.new()
	require(street.configure(game),"Configure street")
	game.residential = street
	street.start(game)
	street.age = street.ARRIVAL
	game.dialogue.finish()
	game.dialogue.awaiting_release = false
	game.restart_guard_device = -1
	game.dispenser.actions_locked = false
	game.player = Vector2(620-13,street.layout.floor_y-game.PLAYER_SIZE.y)
	var dt := 1.0/hz
	for frame in hz*3: game._physics_process(dt)
	var label: String = game.employee.id+"/"+mode+"/"+str(hz)+"/"+response
	require(street.encounters.actors.size() == 1,label+" admission")
	if street.encounters.actors.is_empty(): return
	var actor = street.encounters.actors[0]
	game.player.x = actor.feet.x-130-13
	game.velocity = Vector2.ZERO
	game.invulnerable = 0
	var health: int = game.health
	for frame in hz*3:
		game._physics_process(dt)
		if actor.state == "brace": break
	require(actor.state == "brace",label+" missing warning")
	if actor.state != "brace": return
	var acted := false
	var crossed := false
	var min_clearance := INF
	var peak := 0.0
	var saw_burst := false
	for frame in hz*3:
		# Brake on supported sidewalk before the utility trench.
		if response == "retreat" and game.player.x <= 955: Input.action_release("left")
		if not acted and actor.state == "brace":
			if response == "retreat" and actor.age >= .25:
				Input.action_press("left")
				acted = true
			elif response == "jump" and actor.age >= .9:
				game.jump_buffer = .14
				Input.action_press("right")
				acted = true
		game._physics_process(dt)
		peak = maxf(peak,street.layout.floor_y-(game.player.y+game.PLAYER_SIZE.y))
		if actor.state == "burst": saw_burst = true
		var body: Rect2 = actor.footprint_rect()
		if game.player.x < body.end.x and game.player.x+26 > body.position.x:
			crossed = true
			min_clearance = minf(min_clearance,body.position.y-(game.player.y+game.PLAYER_SIZE.y))
		if game.life_state != "alive" or (saw_burst and actor.state == "waddle"): break
	release()
	if response == "stand": require(game.health < health,label+" negative witness never hit")
	else:
		require(acted and saw_burst and game.health == health,label+" dodge damaged hero or failed to challenge")
		if response == "jump":
			require(crossed and min_clearance > 0,label+" did not actually clear enlarged body")
			print(label," peak=",peak," minimum_crossing_clearance=",min_clearance)
	cases += 1
func run() -> void:
	var game = Game.new()
	game.seed_override = 42
	root.add_child(game)
	while not game.startup_complete: await process_frame
	game.hide()
	game.set_process(false)
	game.set_physics_process(false)
	for hero in game.Crew.EMPLOYEES:
		game.employee = hero
		for mode in ["easy","normal","hard"]:
			for hz in [30,60,120]:
				for response in ["jump","retreat","stand"]: exercise(game,mode,hz,response)
	game.queue_free()
	await create_timer(.5).timeout
	print(JSON.stringify({"cases":cases,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
