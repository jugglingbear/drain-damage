extends SceneTree
const Game = preload("res://scripts/integrated_first_call.gd")
const Launch = preload("res://scripts/playtest_launch.gd")
var failures: Array[String] = []

func _initialize() -> void: call_deferred("checks")

func require(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)

func start(game: Node2D, id: String) -> void:
	game.flush.active = false
	game.reset_game()
	Launch.initialize(game,Launch.parse(PackedStringArray(["--level="+id])).target)
	game.dialogue.awaiting_release = false
	game.paused = false

func die(game: Node2D) -> void:
	game.health = 1
	game.invulnerable = 0
	game.specials.budgets["level-two:"+game.employee.id] = 0
	game.hurt_player()
	game.respawn_after_death()
	require(game.life_state == "alive" and game.lives == 2,"Death failed to retain remaining lives")
	require(game.health == game.employee.max_health and game.run_seed == 42,"Retry lost health or seed")

func checks() -> void:
	var game = Game.new()
	game.seed_override = 42
	root.add_child(game)
	while not game.startup_complete: await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	for hero in game.Crew.EMPLOYEES:
		game.employee = hero
		start(game,"2")
		require(not game.flush.ride_entry_saved,"Fresh Flush inherited ride checkpoint")
		die(game)
		require(game.flush.state == "bowl","Pre-checkpoint death skipped Flush")
		start(game,"2")
		game.flush.enter_landing(game)
		die(game)
		require(game.flush.state == "landing" and game.flush.landing_clock == 0,"Interrupted landing replayed Flush")
		game.lives = 3
		# Exercise the ordinary landing-dialogue completion transition.
		game.flush.radio.next_index = game.flush.radio.entries.size()
		game.flush.radio.current = {}
		game.flush._tick_step(game,0.01,Vector2.ZERO,false,false)
		require(game.flush.state == "ride" and game.flush.ride_entry_saved,"Landing did not save ride entry")
		game.flush.ride.events["fall"] = true
		game.flush.ride.obstacle_knockoff = true
		game.flush.ride.encounter_scroll += 800
		die(game)
		require(game.flush.state == "ride" and game.flush.ride.encounter_scroll == 0,"Post-Flush death replayed Flush")
		require(game.specials.remaining() == 2 and not game.flush.ride.events.has("fall") and not game.flush.ride.obstacle_knockoff,
			"Ride retry retained fall presentation or spent specials")
		game.reset_game()
		require(game.flush.state == "bowl" and not game.flush.ride_entry_saved and not game.flush.landing_entry_saved,"Explicit restart retained ride save")
		start(game,"2")
		game.flush.enter_ride(game)
		game.flush.ride.checkpoint.stage(game.flush.ride,game)
		game.flush.ride.checkpoint.enter_phase("departure")
		game.flush.ride.checkpoint.tick(game.flush.ride,game,game.flush.ride.checkpoint.DEPARTURE_SECONDS,Vector2.ZERO)
		die(game)
		require(game.flush.ride.checkpoint.phase == "runout","Formal save failed to override ride entry")
	game.queue_free()
	await process_frame
	print("Level 2 checkpoint retry failures: ",failures.size())
	quit(0 if failures.is_empty() else 1)
