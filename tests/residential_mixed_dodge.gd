extends SceneTree
## Actual host movement and damage against scheduled, unmodified new actors.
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

func exercise(game: Node2D, mode: String, hz: int, species: String, response: String, side: int) -> void:
	release()
	game.residential = null
	game.difficulty = mode
	game.reset_game()
	var street = Street.new()
	require(street.configure(game),"Configure street")
	var fixture: Dictionary = street.layout.duplicate(true)
	var spec: Dictionary = {}
	for candidate: Dictionary in fixture.encounters:
		if candidate.species == species:
			spec = candidate.duplicate(true)
			break
	require(not spec.is_empty(),"Missing authored "+species)
	if spec.is_empty(): return
	fixture.encounters = [spec]
	require(street.encounters.configure(fixture,mode,42),"Configure species fixture")
	game.residential = street
	street.start(game)
	street.age = street.LID_CLOSED
	game.dialogue.finish()
	game.dialogue.awaiting_release = false
	game.restart_guard_device = -1
	game.dispenser.actions_locked = false
	game.player = Vector2(float(spec.trigger)+60-13,street.layout.floor_y-game.PLAYER_SIZE.y)
	var dt := 1.0/hz
	for frame in (1 if species == "joint-viper" else hz*2): game._physics_process(dt)
	var label: String = game.employee.id+"/"+mode+"/"+str(hz)+"/"+species+"/"+response+"/"+str(side)
	require(street.encounters.actors.size() == 1,label+" admission")
	if street.encounters.actors.size() != 1: return
	var actor = street.encounters.actors[0]
	# Re-arm after entry so the locked warning targets the tested approach side.
	actor.set_suspended(true)
	actor.set_suspended(false)
	if species == "joint-viper":
		game.facing = side
	else:
		game.player.x = actor.feet.x+side*120-13
	game.velocity = Vector2.ZERO
	game.invulnerable = 0
	var health: int = game.health
	for frame in hz*3:
		game._physics_process(dt)
		if actor.state == "brace": break
	require(actor.state == "brace",label+" warning")
	if actor.state != "brace": return
	var acted := false
	var attacked := false
	var airborne := false
	for frame in hz*3:
		if not acted and actor.state == "brace":
			if response == "retreat" and actor.age >= .25:
				Input.action_press("left" if side < 0 else "right")
				acted = true
			elif response == "jump" and actor.age >= (1.05 if species == "joint-viper" else 1.15):
				game.jump_buffer = .14
				Input.action_press("jump")
				acted = true
		game._physics_process(dt)
		airborne = airborne or game.player.y+game.PLAYER_SIZE.y < street.layout.floor_y-10
		attacked = attacked or actor.state == "attack"
		if game.life_state != "alive" or (attacked and actor.state in ["idle","burrow","escaped"]): break
	release()
	if response == "stand": require(game.health < health,label+" negative witness never hit")
	else:
		require(acted and game.health == health,label+" escape failed")
		if response == "jump": require(airborne and attacked,label+" never jumped through an attack")
		else:
			require(attacked or absf(game.player.x+13-actor.feet.x) > 215,
				label+" retreat neither evaded attack nor cleared its reach")
	cases += 1

func run() -> void:
	var game = Game.new()
	game.seed_override = 42
	root.add_child(game)
	while not game.startup_complete: await process_frame
	game.hide()
	game.set_process(false)
	game.set_physics_process(false)
	for employee in game.Crew.EMPLOYEES:
		game.employee = employee
		for mode in ["easy","normal","hard"]:
			for hz in [30,60,120]:
				for species in ["joint-viper","hose-beast"]:
					for response in ["jump","retreat","stand"]:
						for side in [-1,1]: exercise(game,mode,hz,species,response,side)
	game.queue_free()
	await create_timer(.5).timeout
	print(JSON.stringify({"cases":cases,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
