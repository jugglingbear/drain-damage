extends SceneTree
const Game = preload("res://scripts/integrated_first_call.gd")

func _initialize() -> void: call_deferred("run_checks")

func open_window(game: Node, index: int) -> void:
	for tick in range(120*30):
		if game.clogfather.encounter.recovery_index == index and game.clogfather.encounter.damageable(): return
		game.clogfather.advance(game,1.0/120)
	assert(false,"Missing recovery window")

func run_checks() -> void:
	create_timer(50).timeout.connect(func() -> void: quit(1))
	for hero in [0,1]:
		var game = Game.new()
		game.employee = game.Crew.EMPLOYEES[hero]
		game.seed_override = 42
		root.add_child(game)
		while not game.startup_complete: await process_frame
		game.boss_intro.seen = {"cockroach-swarm": true, "clogfather": true}
		game.hide()
		game.set_process(false)
		game.set_physics_process(false)
		game.dispenser.cancel()
		game.dispenser.actions_locked = false
		game.dispenser.just_finished = false
		game.dialogue.finish()
		game.dialogue.release_guard = 0
		game.dialogue.awaiting_release = false
		game.restart_guard_device = -1
		game.checkpoint_index = 1
		game.skitterling.restore_completed()
		game.player = Vector2(14150+500,394)
		game.invulnerable = 1000
		game.clogfather.advance(game,0)
		var boss = game.clogfather.encounter
		open_window(game,1)
		assert(boss.snapshot().weak_point_level == "low" and boss.weak_point_rect() == Rect2(626,377,48,42))
		open_window(game,2)
		# Isolate mouth trajectory: persistent destructible gas can legitimately absorb the shot.
		boss.hazards.clear()
		assert(boss.snapshot().weak_point_level == "high" and boss.weak_point_rect() == Rect2(692,304,48,42))
		# Both trajectories are actual weapon projectiles. An otherwise valid ground-fired high hit is armored.
		var previous: int = boss.hp
		game.player = Vector2(14150+500,394)
		game.velocity = Vector2.ZERO
		game.grounded = true
		game.facing = 1
		game.current_aim = Vector2(1,-1).normalized()
		var muzzle: Vector2 = game.world_art.hero_aim_art.muzzle(game)
		var offset: float = muzzle.x-game.player.x
		game.player.x = 14150+716-(muzzle.y-325)-offset
		Input.action_press("right")
		Input.action_press("move_up")
		Input.action_press("shoot")
		game.fire_timer = 0
		game._physics_process(1.0/120)
		Input.action_release("shoot")
		Input.action_release("right")
		Input.action_release("move_up")
		for tick in range(100):
			game._physics_process(1.0/120)
			if game.shots.is_empty(): break
		assert(game.shots.is_empty() and boss.hp == previous,"Ground diagonals must not bypass jump requirement")
		for lane in [400.0,610.0]:
			previous = boss.hp
			game.player = Vector2(14150+lane,394)
			game.velocity = Vector2.ZERO
			game.grounded = true
			game.facing = 1
			game.jump_buffer = 0.14
			# Tony jumps higher than Sean: the same elapsed time puts his muzzle above the mouth.
			# Wait for the actual descending muzzle to cross the center of the high opening.
			var aligned := false
			game.current_aim = Vector2.RIGHT
			for tick in range(240):
				game._physics_process(1.0/120)
				var shot_y: float = game.world_art.hero_aim_art.muzzle(game).y
				if not game.grounded and game.velocity.y > 0 and shot_y >= 323 and shot_y <= 329:
					aligned = true
					break
			assert(aligned,"Actual jump never lined up with high mouth")
			game.current_aim = Vector2.RIGHT
			Input.action_press("right")
			Input.action_press("shoot")
			game.fire_timer = 0
			game._physics_process(1.0/120)
			Input.action_release("shoot")
			Input.action_release("right")
			assert((game.shots.size() == 1 and game.shots[0].fired_airborne) or boss.hp == previous-int(game.weapon.damage))
			for tick in range(100):
				game._physics_process(1.0/120)
				if game.shots.is_empty(): break
			assert(boss.hp == previous-int(game.weapon.damage),"Actual jump shot must reach high mouth before shell")
		open_window(game,3)
		assert(boss.snapshot().weak_point_level == "low" and boss.weak_point_rect() == Rect2(626,377,48,42))
		boss.reset(42)
		assert(boss.recovery_index == 0 and boss.snapshot().weak_point_level == "low")
		game.queue_free()
		await process_frame
	print("PASS: both heroes actual horizontal jump high hits, ground rejection, low/high/low order and retry reset")
	quit()
