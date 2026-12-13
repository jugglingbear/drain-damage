extends SceneTree
## Keep the authored outlets and real hero controls. Isolate runoff from other sources of damage.
const Game = preload("res://scripts/integrated_first_call.gd")
const Street = preload("res://scripts/residential_street.gd")
var failures: Array[String] = []
var cases := 0
var label := ""

func _initialize() -> void: call_deferred("run")

func check(ok: bool, reason: String) -> void:
	if not ok and label+" "+reason not in failures: failures.append(label+" "+reason)

func release() -> void:
	for action in ["left","right","shoot"]: Input.action_release(action)

func exercise(game, street, spout, hz: int, direction: int, response: String) -> void:
	label = str([game.employee.id,game.difficulty,spout.id,hz,direction,response])
	release()
	street.start(game,true)
	var dt := 1.0/hz
	var hp: int = game.health
	var x: float = spout.outlet.x
	var action := "left" if direction < 0 else "right"
	var crossing := response == "cross"
	game.player.x = x-13-(direction*105 if crossing else 0)
	game.facing = direction
	var warned := false
	var pouring := false
	var passed := false
	var moved := false
	var drained := false
	for frame in hz*6:
		if spout.state == "drip":
			warned = true
			if response == "evade" and spout.age >= .85:
				Input.action_press(action)
				moved = true
		if spout.state == "pour":
			pouring = true
			if crossing and spout.age >= .4: Input.action_press("shoot")
		if spout.state == "drain":
			Input.action_release("shoot")
			drained = true
		if drained and spout.state == "dry" and crossing:
			Input.action_press(action)
			moved = true
		if (game.player.x+13-x)*direction >= 70: Input.action_release(action)
		game._physics_process(dt)
		if spout.state in ["dry","drip"] and not pouring: check(game.health == hp,"premature damage")
		if game.health < hp:
			check(response == "stand" and spout.state == "pour" and spout.tip_y > street.layout.floor_y-46,
				"unexpected damage")
			break
		if crossing and spout.state == "pour":
			for shot in game.shots:
				if (shot.pos.x-x)*direction > 16: passed = true
		if drained and spout.state == "dry" and (game.player.x+13-x)*direction >= 65: break
	release()
	check(warned and pouring,"missing warning or runoff")
	if response == "stand":
		check(game.health == hp-1,"stationary hero never hit")
	else:
		check(moved and drained and game.health == hp and (game.player.x+13-x)*direction >= 65,
			"failed to clear runoff")
		if crossing: check(passed and game.kills == 0,"shots could not pass through active water")
	game.respawn_after_death()
	check(spout.state == "dry" and spout.age == 0 and spout.tip_y == spout.outlet.y,"retry retained water")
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
		for mode in ["easy","normal","hard"]:
			game.residential = null
			game.employee = employee
			game.difficulty = mode
			game.reset_game()
			var street := Street.new()
			if not street.configure(game):
				push_error("City configuration failed")
				quit(1)
				return
			var layout: Dictionary = street.layout.duplicate(true)
			layout.encounters = []
			check(street.encounters.configure(layout,mode,42),"counter fixture")
			game.residential = street
			game.restart_guard_device = -1
			game.dispenser.actions_locked = false
			check(street.spouts.size() == 2,"both outlets")
			for spout in street.spouts:
				for hz in [30,60,120]:
					exercise(game,street,spout,hz,1,"stand")
					for direction in [-1,1]:
						for response in ["evade","cross"]: exercise(game,street,spout,hz,direction,response)
			street.dispose_audio()
	release()
	game.queue_free()
	await create_timer(.5).timeout
	print(JSON.stringify({"cases":cases,"failures":failures.size(),"examples":failures.slice(0,8)}))
	quit(0 if failures.is_empty() and cases == 180 else 1)
