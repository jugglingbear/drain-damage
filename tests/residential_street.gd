extends SceneTree
## Exercise the ordinary host, input, projectiles, retry and endpoint without a rendering dependency.
const Game = preload("res://scripts/integrated_first_call.gd")
const Street = preload("res://scripts/residential_street.gd")
const DT := 1.0/120
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok: failures.append(message)

func run() -> void:
	var game = Game.new()
	game.seed_override = 42
	game.hide()
	root.add_child(game)
	while not game.startup_complete: await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	for hero in game.Crew.EMPLOYEES:
		for mode in ["easy","normal","hard"]:
			game.residential = null
			game.employee = hero
			game.difficulty = mode
			game.reset_game()
			var street = Street.new()
			check(street.configure(game),"Street configuration")
			game.residential = street
			street.start(game)
			game.set_paused(true)
			game._physics_process(.2)
			check(street.age == 0,"Paused arrival")
			game.set_paused(false)
			Input.action_press("right")
			for i in 120: game._physics_process(DT)
			check(game.player.x+13 == street.layout.spawn_x,"Control before arrival")
			for i in 1400:
				game._physics_process(DT)
				if game.player.x >= 930: break
			Input.action_release("right")
			for i in 360: game._physics_process(DT)
			var actors: Array = street.encounters.actors
			check(actors.size() == 1,"Single admission")
			if actors.is_empty(): continue
			var actor = actors[0]
			check(actor.active,"Arrival completed")
			game.health = 1
			game.invulnerable = 0
			game.player = actor.feet-Vector2(13,46)
			game._physics_process(DT)
			check(game.lives == 2 and game.life_state == "dying","Contact removes one life")
			for i in 240: game._physics_process(DT)
			game.update_death_popup_guard(1)
			game.resume_or_retry()
			check(game.lives == 2 and game.health == hero.max_health and street.encounters.actors.is_empty(),"Retry")
			Input.action_press("right")
			Input.action_press("shoot")
			for i in 4800:
				if game.player.x >= 980 and game.kills == 0: Input.action_release("right")
				if game.kills > 0: Input.action_press("right")
				game._physics_process(DT)
				if game.won or game.life_state != "alive": break
			Input.action_release("right")
			Input.action_release("shoot")
			print(hero.id," ",mode," seconds=",street.active_seconds," kills=",game.kills," x=",game.player.x)
			check(game.kills == 1 and game.player_kills == 1,"Starter shot kill")
			var center: float = game.player.x+game.PLAYER_SIZE.x*.5
			check(game.won and game.grounded and absf(center-street.layout.door_x) <= 12,
				"Preview ends at the apartment entrance")
			check(street.layout.door_x == 2640 and street.layout.spill_x == 2760,"Apartment and spill anchors")
			check(street.encounters.actors.size() == 1 and street.encounters.actors[0].dead,"Persistent remains")
			game.reset_game()
			check(not game.won and game.lives == 3 and street.age == 0,"Fresh street restart")
			street.age = street.ARRIVAL
			game.player = Vector2(street.layout.door_x-game.PLAYER_SIZE.x*.5,300)
			game.grounded = false
			game._physics_process(DT)
			check(street.doorway_time == 0 and not game.won,"Jumping past the apartment does not finish the preview")
			game.player = Vector2(street.layout.door_x-game.PLAYER_SIZE.x*.5,street.layout.floor_y-game.PLAYER_SIZE.y)
			game.velocity = Vector2.ZERO
			game.grounded = true
			game.lives = 1
			game.health = 1
			game.hurt_player()
			for i in 240: game._physics_process(DT)
			check(game.life_state == "game_over","Last life")
			game.update_death_popup_guard(1)
			game.resume_or_retry()
			check(game.residential == street and game.lives == 3 and not game.paused,"Restart preview")
			var limit = street.move(Vector2(street.layout.spill_x-40,300),Vector2(400,-100),game.PLAYER_SIZE,.5)
			check(limit.pos.x+game.PLAYER_SIZE.x == street.layout.spill_x,"Airborne spill boundary")
	game.queue_free()
	await create_timer(.5).timeout
	print("Residential failures: ",failures)
	quit(0 if failures.is_empty() else 1)
