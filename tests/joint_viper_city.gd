extends SceneTree

const Game = preload("res://scripts/integrated_first_call.gd")
const Street = preload("res://scripts/residential_street.gd")
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func exercise(game, mode: String) -> void:
	game.residential = null
	game.difficulty = mode
	game.reset_game()
	var street = Street.new()
	game.residential = street
	if not street.configure(game):
		failures.append("City configuration")
		return
	street.start(game)
	street.age = street.LID_CLOSED
	game.dialogue.finish()
	game.dialogue.awaiting_release = false
	game.restart_guard_device = -1
	game.dispenser.actions_locked = false
	game.player = Vector2(2000-13,street.layout.floor_y-game.PLAYER_SIZE.y)
	game._physics_process(1.0/120)
	var actor = street.encounters.actors[0]
	var label := str(game.employee.id)+"/"+mode
	var dt := 1.0/120
	Input.action_press("right")
	Input.action_press("shoot")
	for frame in 120*6:
		game._physics_process(dt)
		if actor.state == "escaped": break
	for action in ["right","shoot"]: Input.action_release(action)
	if actor.state != "escaped" or actor.hp != 144 or actor.feet.x+64 > game.camera_x:
		failures.append(label+" failed to outrun while firing")
	street.start(game,true)
	game.player.x = 1987
	game._physics_process(dt)
	actor = street.encounters.actors[0]
	var initial: int = game.health
	var attacks := 0
	var prior := ""
	var carried := 144
	var paused := false
	for frame in 120*18:
		if actor.state == "crack" and not paused:
			var age: float = actor.age
			game.set_paused(true)
			for wait_frame in 60: game._physics_process(dt)
			game.set_paused(false)
			if actor.age != age: failures.append(label+" warning advanced during pause")
			paused = true
		if actor.state != prior:
			prior = actor.state
			if prior == "attack":
				attacks += 1
				if attacks == 2 and actor.hp != carried: failures.append(label+" lost damage")
			if prior == "crack": carried = actor.hp
		if game.health < initial and attacks == 1 and actor.hp == 144:
			Input.action_press("left")
			Input.action_press("shoot")
		elif attacks >= 2 and game.health <= initial-2:
			if actor.state in ["brace","rise","attack","recover"]:
				Input.action_press("left" if actor.feet.x < game.player.x+13 else "right")
			Input.action_press("shoot")
		else:
			Input.action_release("shoot")
		if game.facing == -1: Input.action_release("left")
		if game.facing == 1: Input.action_release("right")
		game._physics_process(dt)
		if actor.dead: break
	for action in ["left","right","shoot"]: Input.action_release(action)
	print(label," attacks=",attacks," hp=",actor.hp," hero=",game.health," carried=",carried)
	if attacks < 2 or carried >= 144 or not actor.dead or game.kills != 1:
		failures.append(label+" repeat and defeat")
	street.start(game,true)
	if not street.encounters.actors.is_empty(): failures.append(label+" retry retained Viper")

func run() -> void:
	var game = Game.new()
	game.hide()
	root.add_child(game)
	while not game.startup_complete: await process_frame
	game.set_physics_process(false)
	game.set_process(false)
	for employee in game.Crew.EMPLOYEES:
		game.employee = employee
		for mode in ["easy","normal","hard"]: exercise(game,mode)
	game.queue_free()
	await process_frame
	print(JSON.stringify({"failures":failures}))
	quit(0 if failures.is_empty() else 1)
