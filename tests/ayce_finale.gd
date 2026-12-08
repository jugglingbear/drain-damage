extends SceneTree
## Real host lifecycle; rendering and subjective finale timing are reviewed separately.
const Game = preload("res://scripts/integrated_first_call.gd")
const Launch = preload("res://scripts/playtest_launch.gd")
const Bfp = preload("res://scripts/ride_bfp_view.gd")
var failures := []
var checks := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	root.size = Vector2i(960,540)
	var game := Game.new()
	root.add_child(game)
	while not game.startup_complete: await process_frame
	await game.flush.prepare_bowl(game)
	await game.flush.prepare_ride(game)
	game.set_process(false)
	game.set_physics_process(false)
	var view = game.flush.world_view
	view.set_process(false)
	for employee in game.Crew.EMPLOYEES:
		for mode in ["easy","normal","hard"]:
			game.flush.active = false
			game.employee = employee
			game.difficulty = mode
			game.reset_game()
			game.run_seed = 0
			Launch.initialize(game,Launch.parse(PackedStringArray(["--level=2-last-supper"])).target)
			game.flush.input_guard = false
			game.invincible = true
			var ride = game.flush.ride
			for frame in 1200:
				game.flush.tick(game,1.0/60,Vector2.ZERO,false,false)
				view._process(1.0/60)
				if ride.ayce.attack != "": break
			check(not game.won and ride.finale.is_empty(),"Finale started before lethal hit")
			ride.ayce.attack = "industrial-inhalation"
			ride.ayce.phase = "active"
			ride.ayce.age = 1
			ride.ayce.length = 5.4
			ride.ayce.mouth_open = true
			check(ride.ayce.hits == ride.ayce.max_hits-1,"Last Supper selector did not leave one hit")
			ride.ayce.hazards.clear()
			ride.advance_ayce(game,0)
			view._process(1.0/60)
			var gun = ride.boss_entrance.cannon
			gun.effect = "beam"
			gun.age = .2
			gun.release_id = 999
			var pose: Dictionary = ride.ayce.drawn_head
			var target: Vector2 = pose.rect.position+pose.rect.size*Vector2(320.0/1312,720.0/1199)
			for iteration in 5:
				var ray := Bfp.beam_segment(game,view,gun)
				gun.direction = (target-Vector2(ray.start)).normalized()
			check(Bfp.mouth_hit(game,view,gun,pose),"Final shot fixture did not enter mouth")
			ride.advance_ayce(game,0)
			check(ride.ayce.hits == ride.ayce.max_hits,"Final shot was not counted")
			check(not ride.finale.is_empty() and not game.won and not ride.complete,"Lethal shot skipped finale")
			if ride.finale.is_empty(): continue
			var costume: String = game.difficulty
			var hero: String = game.employee.id
			game.paused = true
			var age: float = ride.finale_age
			ride.tick(game,1,Vector2.RIGHT,true,true)
			check(ride.finale_age == age and not game.won,"Pause advanced finale")
			game.paused = false
			for frame in 899:
				ride.tick(game,1.0/60,Vector2.RIGHT,true,true)
				check(not game.won,"Victory occurred before fifteen seconds")
				check(game.difficulty == costume and game.employee.id == hero,"Finale changed selected costume")
			check(not ride.finale.is_empty(),"Finale cleared early")
			ride.tick(game,1.0/60,Vector2.ZERO,false,false)
			check(game.won and ride.complete and ride.finale.is_empty(),"Finale did not enter existing victory")
			game.update_completion_button()
			check(game.pause_menu.visible and not game.resume_button.visible,"Existing completion menu missing")
			check(game.title_button.disabled,"Victory release guard missing")
			game.dialogue.awaiting_release = false
			game.dialogue.release_guard = 0
			game.update_completion_button()
			check(not game.title_button.disabled,"Return-to-title action stayed locked")
			game.reset_game()
			check(game.flush.ride.finale.is_empty() and game.flush.ride.finale_age == 0 and not game.won,"Reset retained finale")
	# Interrupt a fresh finale during armor peel, rather than resetting an already completed win.
	game.flush.active = false
	game.run_seed = 0
	Launch.initialize(game,Launch.parse(PackedStringArray(["--level=2-last-supper"])).target)
	game.flush.input_guard = false
	game.invincible = true
	var interrupted = game.flush.ride
	for frame in 1200:
		game.flush.tick(game,1.0/60,Vector2.ZERO,false,false)
		view._process(1.0/60)
		if interrupted.ayce.attack != "": break
	var muted := AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0,false)
	interrupted.begin_finale(game)
	interrupted.tick(game,11.0,Vector2.ZERO,false,false)
	check(not interrupted.finale.is_empty() and is_equal_approx(interrupted.finale_age,11.0),
		"Interrupted fixture never reached active peel")
	check(interrupted.audio.finale_begun and interrupted.audio.voices.transformation.playing,
		"Interrupted fixture had no active finale voice")
	game.reset_game()
	check(interrupted.finale.is_empty() and interrupted.finale_age == 0 and not game.won,
		"Mid-peel reset retained finale state")
	check(not interrupted.audio.finale_begun and not interrupted.audio.voices.transformation.playing,
		"Mid-peel reset retained finale voice")
	for frame in 960:
		game._process(1.0/60)
		game._physics_process(1.0/60)
		check(not game.won and interrupted.finale.is_empty() and interrupted.finale_age == 0,
			"Reset finale produced delayed victory")
	check(not interrupted.audio.voices.transformation.playing,"Finale voice restarted after reset")
	AudioServer.set_bus_mute(0,muted)
	game.queue_free()
	await process_frame
	print(JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
