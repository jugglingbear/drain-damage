extends SceneTree
const Game = preload("res://scripts/integrated_first_call.gd")
const Launch = preload("res://scripts/playtest_launch.gd")
var failures := []
var checks := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var options := Launch.parse(["--boss=clogfather-finale","--seed=42"])
	check(not options.has("error"),"Replay selector rejected")
	var game := Game.new()
	root.add_child(game)
	while not game.startup_complete: await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	for hero in game.Crew.EMPLOYEES:
		for mode in ["easy","normal","hard"]:
			game.employee = hero
			game.difficulty = mode
			game.reset_game()
			game.run_seed = 42
			Launch.initialize(game,options.target)
			var room = game.clogfather
			var boss = room.encounter
			check(room.entered and boss.hp == 1 and boss.phase == 3 and boss.damageable(),"Replay not ready for final hit")
			check(not boss.exit_open and not game.won,"Replay opened portal early")
			check(game.enemies.is_empty() and game.hostile_shots.is_empty(),"Replay retained prior enemies")
			game.fire_timer = 0
			Input.action_press("shoot")
			game._physics_process(1.0/120)
			Input.action_release("shoot")
			for frame in 240:
				if boss.state == "collapse": break
				game._physics_process(1.0/120)
			check(boss.state == "collapse" and boss.hp == 0,"Real shot did not start defeat "+str(hero.id)+mode)
			if boss.state != "collapse": continue
			check(room.shell_rect() == Rect2() and not boss.exit_open,"Lethal shell/portal timing wrong")
			var kills: int = game.kills
			game.set_paused(true)
			var age: float = boss.elapsed
			room.advance(game,2)
			room.process_audio(game,0)
			check(boss.elapsed == age and not boss.exit_open,"Pause advanced defeat")
			check(room.defeat_audio.voice.stream_paused,"Pause did not freeze defeat voice")
			game.set_paused(false)
			game.dialogue.release_guard = 0
			game.dialogue.awaiting_release = false
			room.process_audio(game,0)
			room.advance(game,14.99-boss.elapsed)
			check(not boss.exit_open and game.kills == kills,"Defeat ended before fifteen seconds")
			check(game.employee.id == hero.id and game.difficulty == mode,"Defeat changed hero or costume")
			room.advance(game,.02)
			check(boss.exit_open and boss.state == "complete" and game.kills == kills+1,"Defeat did not open portal once")
			check(not room.defeat_audio.voice.playing,"Defeat voice survived completion")
			room.advance(game,1)
			check(game.kills == kills+1,"Repeated completion awarded extra kill")
			game.player = Vector2(game.ClogfatherRoom.FINISH,394)
			game._physics_process(0)
			check(game.ending.state == "surge" and not game.dialogue.active,"Dialogue obscured incoming surge")
			game.set_paused(true)
			game._physics_process(2)
			check(game.ending.clock == 0,"Paused surge advanced")
			game.set_paused(false)
			game.dialogue.release_guard = 0
			game.dialogue.awaiting_release = false
			game._physics_process(game.ending.SURGE_SECONDS)
			check(game.ending.state == "dialogue" and not game.won,"Existing aftermath flow missing")
			game.dialogue.finish()
			game.dialogue.release_guard = 0
			game.dialogue.awaiting_release = false
			game._physics_process(0)
			game._physics_process(2.5)
			check(game.flush.active and game.ending.state == "complete" and not game.won,"Existing portal did not start Level 2")
			game.flush.reset()
			game.reset_game()
			Launch.initialize(game,options.target)
			boss.recovery_index = 2
			game.player.y = 270
			game.grounded = false
			game.velocity = Vector2.ZERO
			check(room.damage(game,10000,"airborne-reset-fixture",true) == 1,"Alternate airborne lethal hit rejected")
			room.advance(game,.4)
			check(game.player.y == 270,"Airborne lethal pose was not held briefly")
			room.advance(game,7)
			check(boss.state == "collapse","Mid-defeat reset fixture inactive")
			game.reset_game()
			check(not room.entered and not boss.exit_open and boss.hp == boss.max_hp,"Reset retained defeat state")
			check(not room.defeat_audio.voice.playing and not room.defeat_audio.begun,"Reset retained defeat sound")
			room.advance(game,20)
			check(not boss.exit_open and not game.won,"Reset caused delayed portal/win")
	game.queue_free()
	await process_frame
	print(JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
