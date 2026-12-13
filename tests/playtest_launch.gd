extends SceneTree
const Launch = preload("res://scripts/playtest_launch.gd")
const Game = preload("res://scripts/integrated_first_call.gd")

func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
	assert(ProjectSettings.get_setting("display/window/size/mode") == Window.MODE_WINDOWED)
	assert(ProjectSettings.get_setting("display/window/size/window_width_override") == 960)
	assert(ProjectSettings.get_setting("display/window/size/window_height_override") == 540)
	assert(Launch.maximize_window([],[],""))
	assert(Launch.maximize_window([],["--level=2"],""))
	assert(not Launch.maximize_window([],["--agent-test"],""))
	assert(not Launch.maximize_window(["--script","capture.gd"],[],""))
	assert(not Launch.maximize_window(["-s","capture.gd"],[],""))
	assert(not Launch.maximize_window([],[],"capture.avi"))
	assert(Launch.parse([]).is_empty())
	assert(Launch.parse(["--boss=clogfather-finale"]).target.initializer == "clogfather-final-hit")
	assert(Launch.parse(["--level=1-boss"]).target.initializer == "clogfather-entrance")
	assert(Launch.parse(["--level=2-boss"]).target.id == "2-boss-entrance")
	assert("City boss" in Launch.parse(["--level=3-boss"]).error)
	for number in [1,2,3]:
		assert("--level=%d-boss " % number in Launch.listing())
	assert(Launch.parse(["--level=2"]).target.initializer == "level-two-flush")
	assert(Launch.parse(["--level=2.1"]).target.initializer == "level-two-landing")
	assert(Launch.parse(["--level=camera-test"]).target.initializer == "camera-test")
	assert(Launch.parse(["--level=1.1"]).target.initializer == "three-screen-trial")
	assert(Launch.parse(["--level=1.2"]).target.initializer == "section-one-two")
	assert(Launch.parse(["--agent-test"]).is_empty())
	assert(Launch.parse(["--list-playtest-targets"]).list)
	for selector in ["city","3","3-city","3-residential"]:
		assert(Launch.parse(["--level="+selector]).target.id == "city")
	for arguments in [["--level=99"],["--boss=clogfather"],["--miniboss=none"],
		["--level=1","--boss=clogfather"],["--level=1","--level=1"],["--level="],
		["--hero=sean"],["--level=1","--hero=unknown"],["--level=1","--difficulty=unknown"],
		["--level=1","--seed=-1"],["--level=1","--seed=2147483648"],["--unknown"],
		["--verify-playtest-launch"],["--list-playtest-targets","--level=1"]]:
		assert(Launch.parse(PackedStringArray(arguments)).has("error"),"Invalid launch must fail clearly")
	for hero in [0,1]:
		for mode in ["easy","normal","hard"]:
			var game = Game.new()
			game.employee = game.Crew.EMPLOYEES[hero]
			game.difficulty = mode
			game.seed_override = 913
			root.add_child(game)
			while not game.startup_complete: await process_frame
			await game.flush.prepare_bowl(game)
			await game.flush.prepare_ride(game)
			game.hide()
			game.set_process(false)
			game.set_physics_process(false)
			for target in Launch.registry().targets:
				# Isolated 3D proof requires its own scene; covered by camera_test_integration.gd.
				if target.initializer in ["camera-test", "three-screen-trial", "section-one-two"]: continue
				var options := Launch.parse(PackedStringArray(["--%s=%s" % [target.kind,target.id],
					"--hero="+["tony","sean"][hero],"--difficulty="+mode,"--seed=913"]))
				assert(not options.has("error"))
				game.residential = null
				game.flush.reset()
				game.reset_game()
				var starting_damage: int = game.weapon.damage
				if target.initializer == "residential":
					var prepared: bool = await game.prepare_residential()
					assert(prepared)
				Launch.initialize(game,target)
				assert(game.employee.id == options.hero and game.run_seed == 913 and game.difficulty == mode)
				assert(game.weapon.damage == starting_damage)
				assert(game.health == game.employee.max_health and game.lives == 3 and game.dispenser.stocked)
				assert(not game.dialogue.active and not game.dispenser.active and game.dialogue.release_guard == 0)
				if target.initializer not in Launch.CLOGFATHER_TARGETS:
					assert(game.skitterling.encounter.hp == game.skitterling.Encounter.MAX_HP and not game.skitterling.entered)
				if target.initializer == "clogfather-entrance":
					var boss = game.clogfather.encounter
					assert(game.clogfather.entered and boss.active and boss.phase == 1)
					assert(boss.hp == boss.max_hp and boss.hp > 1 and not boss.exit_open)
					assert(game.boss_intro.blocking() and game.boss_intro.boss_id == "clogfather")
					assert(game.camera_x == game.ClogfatherRoom.START and game.player.x == game.ClogfatherRoom.COMMIT)
					assert(game.checkpoint_active and game.respawn_point.x == game.ClogfatherRoom.CHECKPOINT)
					assert(game.enemies.is_empty() and game.actors.is_empty() and game.hostile_shots.is_empty())
					assert(Launch.summary(game,options).boss_hp == boss.max_hp)
				elif target.initializer == "clogfather-final-hit":
					assert(game.clogfather.entered and game.clogfather.encounter.hp == 1)
					assert(game.clogfather.encounter.damageable() and not game.clogfather.encounter.exit_open)
				elif target.initializer == "residential":
					assert(game.residential != null and not game.flush.active)
					assert(game.player.x+13 == game.residential.layout.spawn_x)
				elif target.id == "2":
					assert(game.flush.active and game.flush.clock == 0 and game.checkpoint_index == -1)
				elif target.id == "2.1":
					assert(game.flush.active and game.flush.state == "landing" and game.flush.clock == 45)
					assert(not game.checkpoint_active and game.flush.hazards.is_empty() and not game.won)
					assert(game.flush.project(game.flush.position).is_equal_approx(Vector2(480,385)))
					assert(not game.flush.radio.current.is_empty() and game.flush.landing_clock == 0)
				elif target.initializer.begins_with("ride-"):
					assert(game.flush.state == "ride" and game.flush.ride.continuous)
				elif target.initializer == "level-one":
					assert(game.player.x == 85 and game.checkpoint_index == -1 and game.respawn_origin == 85)
				else:
					assert(game.player.x == 6410 and game.checkpoint_index == 0 and game.respawn_origin == 4650)
					assert(game.enemies.is_empty() and game.actors.is_empty() and game.swarms.actors.is_empty())
					game.respawn_after_death()
					assert(game.player.x == 4650 and not game.skitterling.entered and game.run_seed == 913)
					assert(not game.dispenser.stocked)
					for spec in game.campaign.specs:
						assert(game.ledger[spec.id] == ("pending" if mode in spec.enabled_difficulties and spec.owner_origin >= 4650 else "excluded"))
			game.queue_free()
			await process_frame
	print("PASS: launch registry, invalid/conflicting/unimplemented targets, both heroes/all difficulties and checkpoint reset")
	quit()
