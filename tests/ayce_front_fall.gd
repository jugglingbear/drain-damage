extends SceneTree
## Miss the actual front bite, check the failed jets, pause and one-life outcome.
const Game = preload("res://scripts/integrated_first_call.gd")
const Launch = preload("res://scripts/playtest_launch.gd")
const Boss = preload("res://scripts/ride_ayce.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func _initialize() -> void:
	call_deferred("run")

func seed_for(attack: String) -> int:
	for seed_value in 1000:
		var boss := Boss.new()
		boss.begin(seed_value)
		if boss.attack == attack: return seed_value
	return -1

func run() -> void:
	root.size = Vector2i(960,540)
	var game = Game.new()
	root.add_child(game)
	while not game.startup_complete: await process_frame
	await game.flush.prepare_bowl(game)
	await game.flush.prepare_ride(game)
	AudioServer.set_bus_mute(0,false)
	game.set_process(false)
	game.set_physics_process(false)
	var view = game.flush.world_view
	view.set_process(false)
	var args := OS.get_cmdline_user_args()
	var movie := args.size() == 1
	for index in 2:
		if movie and index != int(args[0]): continue
		game.flush.active = false
		game.employee = game.Crew.EMPLOYEES[index]
		game.difficulty = "normal"
		game.reset_game()
		game.run_seed = seed_for("head-on-hunger")
		Launch.initialize(game,Launch.parse(PackedStringArray(["--level=2-boss-entrance"])).target)
		game.flush.input_guard = false
		view.yaw = 18 if index == 0 else -18
		view.target_yaw = view.yaw
		var ride = game.flush.ride
		game.invincible = false
		for i in 1800:
			game.flush.tick(game,1.0/60,Vector2.ZERO,false,false)
			view._process(1.0/60)
			if ride.ayce.mouth_open: break
		game.lives = 2-index
		var starts := int(ride.audio.starts.get("fall_panic",0))
		var flush_starts := int(game.hero_death_audio.starts)
		var bursts := 0
		var lit := false
		var lowest := 0.0
		for frame in 210:
			if game.paused: game.set_paused(false)
			for step in 3:
				if game.life_state == "alive":
					game.flush.tick(game,1.0/60,Vector2.LEFT,false,false)
					if game.life_state == "dying":
						print("FALL ",frame," ",ride.ayce.front_fall," ",ride.ayce.phase)
						check(ride.ayce.front_fall.has_area() and ride.capture.is_empty(),"Wrong death")
						check(ride.audio.voices.fatal.playing,"Missing scream")
						game.paused = true
						game.flush.process_audio(game,.01)
						game.step_death(2)
						check(game.death_time == 0 and ride.audio.voices.fatal.stream_paused,"Pause")
						game.paused = false
						game.flush.process_audio(game,.01)
						check(not ride.audio.voices.fatal.stream_paused,"Resume")
				else:
					game.step_death(1.0/60)
				view._process(1.0/60)
				if game.life_state == "dying":
					var gas: bool = view.shoulder_jets.exhaust[0].visible
					if gas and not lit: bursts += 1
					lit = gas
					if game.death_time > .53: check(not gas,"Jets restarted")
					lowest = minf(lowest,view.rider.position.y)
					if game.death_time >= 1.23:
						check(not view.rider.visible and not view.suit.visible and not view.shoulder_jets.visible,
							"Suit reappeared below the masonry")
			game.flush.process_audio(game,.05)
			if movie:
				game.queue_redraw()
				await process_frame
			if game.life_state in ["death_popup","game_over"]: break
		check(bursts == 3 and lowest < -2,"Failed ignition or descent")
		check(ride.audio.starts.get("fall_panic",0) == starts+1,"Scream count")
		check(game.hero_death_audio.starts == flush_starts,"Generic flush overlapped scream")
		check(game.lives == 1-index and game.health == 0,"Life accounting")
		check(game.death_time >= 1.65 and game.death_time < 1.68,"Popup timing")
		check(game.life_state == ("death_popup" if index == 0 else "game_over"),"Outcome")
		if movie:
			for i in 8: await process_frame
		if index == 0:
			game.respawn_after_death()
			check(not ride.ayce.front_fall.has_area() and game.life_state == "alive" and game.lives == 1,"Retry")
	game.queue_free()
	await process_frame
	print("Front fall failures ",failures)
	quit(1 if failures else 0)
