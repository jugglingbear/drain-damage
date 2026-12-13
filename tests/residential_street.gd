extends SceneTree
## Exercise the ordinary host, input, projectiles, retry and endpoint without a rendering dependency.
const Game = preload("res://scripts/integrated_first_call.gd")
const Street = preload("res://scripts/residential_street.gd")
const DT := 1.0/120
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok: failures.append(message)

func jump_works(game) -> void:
	var x: float = game.player.x+13
	if game.grounded and ((x >= 766 and x < 800) or (x >= 6825 and x < 6840)):
		game.jump_buffer = .12

func check_hydrant_edge_shots(game,street,actor) -> void:
	var radius: float = game.PLUNGER_RADIUS if game.employee.id == "sean" else 2.0
	# Only the outer pixel of each projectile overlaps the full-size target.
	for offset in [Vector2(-40,-62-radius),Vector2(-26-radius,-76),Vector2(26+radius,-76)]:
		var direction := Vector2.RIGHT if offset.x == -40 else Vector2.DOWN
		var hp_before: int = actor.hp
		game.shots.append({"pos":actor.feet+offset,"dir":direction,"distance":0.0,"range":80.0,
			"speed":80.0,"damage":game.weapon.damage})
		street.advance_shots(game,1.0)
		check(actor.hp == hp_before-int(game.weapon.damage),"Grazing starter shot hits outer cap or side")

func press_door_control(control: String, pressed: bool) -> void:
	var event: InputEvent
	if control == "dpad":
		var button := InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_DPAD_UP
		button.pressed = pressed
		event = button
	elif control == "stick":
		var motion := InputEventJoypadMotion.new()
		motion.axis = JOY_AXIS_LEFT_Y
		motion.axis_value = -1.0 if pressed else 0.0
		event = motion
	else:
		var key := InputEventKey.new()
		key.keycode = KEY_UP if control == "arrow" else KEY_W
		key.physical_keycode = key.keycode
		key.pressed = pressed
		event = key
	Input.parse_input_event(event)
	Input.flush_buffered_events()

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
			# Keep the original ten-kill precision course. The pressure suite
			# exercises the complete live roster without isolating encounters.
			street.layout = street.layout.duplicate(true)
			street.layout.encounters = street.layout.encounters.filter(func(spec):
				var count := 1 if spec.species in ["rattlerang","rainsnake"] else 2
				return int(spec.id.right(2)) <= count)
			check(street.layout.encounters.size() == 10,"Original precision course")
			check(street.encounters.configure(street.layout,mode,42),"Precision course configuration")
			game.residential = street
			street.start(game)
			game.set_paused(true)
			game._physics_process(.2)
			check(street.age == 0,"Paused arrival")
			check(street.arrival_feet(street.ARRIVAL,456).is_equal_approx(Vector2(180,456)),"Landing registration")
			check(street.pressure(street.ARRIVAL) == 1 and street.pressure(3.25) == 1,"Two seconds after landing")
			check(is_equal_approx(street.pressure(4.05),.5) and street.pressure(4.85) == 0,"Gradual cutoff")
			check(street.DRY < street.LID_CLOSED,"Close lid after flow stops")
			for t in [.31,.45,.6]:
				var feet: Vector2 = street.arrival_feet(t,456)
				check(feet.is_equal_approx(Vector2(108,456-street.CONTACT_HEIGHT*street.pressure(t))),"Jet contact")
				check(is_equal_approx(street.jet_height(t),456-feet.y),"Crest supports launch")
			check(street.jet_height(.82) > 200 and street.jet_height(.82) < 265,"Half-height departure")
			check(street.jet_height(1.25) >= 456 and street.jet_height(3.25) >= 456,"Reach screen top")
			check(is_equal_approx(street.jet_height(4.05),234) and street.jet_height(4.85) == 0,"Tall taper")
			game.set_paused(false)
			street.age = 4.05
			game.set_paused(true)
			game._physics_process(.4)
			check(street.age == 4.05,"Pause freezes the receding jet")
			game.set_paused(false)
			street.age = 0
			Input.action_press("right")
			for i in 120: game._physics_process(DT)
			check(game.player.x+13 == street.layout.spawn_x,"Control before arrival")
			for i in 1400:
				jump_works(game)
				game._physics_process(DT)
				if game.player.x >= 930: break
			Input.action_release("right")
			for i in 360: game._physics_process(DT)
			var actors: Array = street.encounters.actors
			check(actors.size() == 1,"Single admission")
			if actors.is_empty(): continue
			var actor = actors[0]
			check(actor.active,"Arrival completed")
			check_hydrant_edge_shots(game,street,actor)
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
			var previous_hp := {}
			var landed_hits := {}
			for i in 10800:
				Input.action_release("move_up")
				Input.action_release("aim_up_right_stationary")
				Input.action_release("move_down")
				Input.action_release("plant_aim")
				var advance := true
				var face_left := false
				var retreat := false
				for enemy in street.encounters.actors:
					var ahead: float = enemy.feet.x-game.player.x
					if enemy is Street.Cobra:
						if enemy.dead: continue
						# Follow the moving hood. Plant the muzzle below its current position.
						var dx: float = ahead-13
						if dx >= 156 and dx <= 205:
							advance = false
							Input.action_press("aim_up_right_stationary")
							continue
						advance = dx > 14
						retreat = dx < -14
						face_left = game.facing < 0
						if not advance and not retreat:
							Input.action_press("plant_aim")
							Input.action_press("move_up")
						continue
					if enemy is Street.AirActor:
						if enemy.dead: continue
						if enemy.species == "rattlerang":
							if ahead >= 190 and ahead <= 232:
								advance = false
								Input.action_press("aim_up_right_stationary")
							elif game.player.x+13 >= enemy.source.x-hero.move_speed*hero.move_speed/3800.0-2:
								advance = false
								Input.action_press("move_up")
							continue
						if enemy.species == "rainsnake" and enemy.state in ["launch","landing","pursue"]:
							advance = false
							retreat = game.player.x+13 > enemy.source.x-245
							if hero.id == "tony" and enemy.state in ["turn","pursue"]:
								# Pressure shots pass over the low coil. Jump and fire down as it crosses.
								retreat = false
								if game.grounded and absf(ahead) < 100: game.jump_buffer = .12
								if not game.grounded: Input.action_press("move_down")
							face_left = ahead < 0
						elif hero.id == "tony" and game.player.x+13 >= enemy.source.x-176:
							advance = false
							Input.action_press("aim_up_right_stationary")
						elif game.player.x+13 >= enemy.source.x-45:
							advance = false
							face_left = ahead < 0
						continue
					if "joint-viper" in enemy.id and not enemy.dead:
						# Run clear once the fissure stops following, then turn and fire.
						advance = enemy.state == "crack" and enemy.age >= 1.66
						face_left = game.facing < 0 if enemy.state == "crack" else ahead < 0
						continue
					var spacing := 410 if "hose-beast" in enemy.id else 220
					if not enemy.dead and ahead > 0 and ahead < spacing: advance = false
					if enemy.id == "residential-hose-beast-02" and not enemy.dead:
						advance = false
						face_left = ahead < 0
				# Brake before the outlet if the stream could arrive during the crossing.
				for spout in street.spouts:
					var distance: float = spout.outlet.x-game.player.x-13
					if distance > 40 and distance < 120 and spout.state in ["drip","pour","drain"]:
						advance = false
				if retreat or (face_left and game.facing > 0): Input.action_press("left")
				else: Input.action_release("left")
				if not retreat and (advance or (not face_left and game.facing < 0)): Input.action_press("right")
				else: Input.action_release("right")
				jump_works(game)
				if street.works.destroyed and street.works.elapsed < 7 and game.player.x > 6760:
					Input.action_release("right")
				if absf(game.player.x+13-street.layout.door_x) <= 8: Input.action_press("move_up")
				game._physics_process(DT)
				for enemy in street.encounters.actors:
					var prior: int = previous_hp.get(enemy.id,enemy.max_hp)
					if enemy.hp < prior: landed_hits[enemy.id] = landed_hits.get(enemy.id,0)+1
					previous_hp[enemy.id] = enemy.hp
				if game.won or game.life_state != "alive": break
			Input.action_release("right")
			Input.action_release("shoot")
			Input.action_release("move_up")
			print(hero.id," ",mode," seconds=",street.active_seconds," kills=",game.kills," x=",game.player.x)
			var expected: int = street.layout.encounters.size()
			check(game.kills == expected and game.player_kills == expected,"Each starter shot kill counts once")
			var center: float = game.player.x+game.PLAYER_SIZE.x*.5
			check(game.won and game.grounded and absf(center-street.layout.door_x) <= 12,
				"Preview ends at the apartment entrance")
			check(street.layout.door_x == 7440 and street.layout.sinkhole_x == 7560,"Apartment and sinkhole anchors")
			check(game.camera_x+960-street.layout.sinkhole_x == 320,"Full sinkhole reveal at the door")
			check(street.encounters.actors.size() == expected,"Retain every defeated actor")
			for enemy in street.encounters.actors:
				check(enemy.dead and not enemy.body_rect().has_area(),"Persistent harmless remains")
				if enemy is Street.AirActor or enemy is Street.Cobra:
					var hp: int = 96 if enemy.species == "rattlerang" else 72
					check(enemy.max_hp == hp,"Air encounter health")
					check(landed_hits.get(enemy.id,0) == ceili(float(hp)/game.weapon.damage),
						"Starter shots to defeat "+enemy.species)
					continue
				if "joint-viper" in enemy.id: continue
				print(hero.id," ",mode," ",enemy.id," HP=",enemy.max_hp," hits=",landed_hits.get(enemy.id,0))
				check(enemy.max_hp == 144,"Updated street enemy health")
				check(landed_hits.get(enemy.id,0) == (12 if hero.id == "tony" else 8),"Starter hits to defeat")
			game.reset_game()
			check(not game.won and game.lives == 3 and street.age == 0,"Fresh street restart")
			street.age = street.ARRIVAL
			game.player = Vector2(street.layout.door_x-game.PLAYER_SIZE.x*.5,300)
			game.grounded = false
			Input.action_press("move_up")
			game._physics_process(DT)
			Input.action_release("move_up")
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
			for height in [300,456]:
				var limit = street.move(Vector2(street.layout.barrier_x-40,height-game.PLAYER_SIZE.y),
					Vector2(400,0),game.PLAYER_SIZE,.5)
				check(limit.pos.x+game.PLAYER_SIZE.x == street.layout.barrier_x,"Stop at sawhorse")
				check(limit.velocity.x == 0 and limit.grounded == (height == 456),"Barrier preserves vertical motion")
			street.start(game,true)
			check(street.age == street.LID_CLOSED and street.pressure(street.age) == 0,"Retry skips fountain")
			game.player.x = street.layout.door_x-80
			Input.action_press("move_up")
			Input.action_press("right")
			for i in 180: game._physics_process(DT)
			Input.action_release("right")
			check(game.grounded and game.player.x+game.PLAYER_SIZE.x == street.layout.barrier_x,
				"Walk past doorway with Up held to reach barricade")
			check(game.lives == 3 and game.health == game.employee.max_health and not game.won,"Nonlethal stop")
			Input.action_release("move_up")
			Input.action_press("left")
			for i in 120:
				if game.player.x+13 <= street.layout.door_x+16: break
				game._physics_process(DT)
			Input.action_release("left")
			for i in 120: game._physics_process(DT)
			check(absf(game.player.x+13-street.layout.door_x) <= 12,"Stopped at apartment entrance")
			check(street.doorway_time == 0 and not game.won,"Standing at the door after returning does not enter")
			var control := "arrow" if hero.id == "tony" else "w"
			if mode == "normal": control = "dpad"
			if mode == "hard": control = "stick"
			press_door_control(control,true)
			game._physics_process(DT)
			press_door_control(control,false)
			for i in 90: game._physics_process(DT)
			check(game.won,control+" enters after returning from barricade")
			# Measure identical uninterrupted movement to both entrance thresholds without combat or dialogue.
			street.start(game,true)
			Input.action_press("right")
			var original := 0.0
			var elapsed := 0.0
			while game.player.x+13 < street.layout.door_x-12 and elapsed < 60:
				jump_works(game)
				game.step_player(DT)
				elapsed += DT
				if original == 0 and game.player.x+13 >= 2640-12: original = elapsed
			Input.action_release("right")
			print(hero.id," uninterrupted seconds ",original," -> ",elapsed)
			check(original > 0 and elapsed < 60 and absf(elapsed-3*original) < .12*original,"Triple travel")
	game.queue_free()
	await create_timer(.5).timeout
	print("Residential failures: ",failures)
	quit(0 if failures.is_empty() else 1)
