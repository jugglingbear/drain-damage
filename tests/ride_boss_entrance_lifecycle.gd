extends SceneTree
const Launch = preload("res://scripts/playtest_launch.gd")
var failures: Array = []
var cases := 0
func _initialize() -> void: call_deferred("checks")
func require(value: bool, message: String) -> void:
	if not value: failures.append(message)
func advance(game: Node2D, seconds: float) -> void:
	for frame in ceili(seconds*60): game.flush.tick(game,1.0/60,Vector2.ZERO,false,false)
func check_retry(game: Node2D, label: String) -> void:
	var ride: RefCounted = game.flush.ride
	game.flush.input_guard = false
	for frame in 720:
		if ride.boss_entrance.phase == "ready": break
		advance(game,1.0/60)
	require(ride.boss_entrance.phase == "ready",label+" never reached ready")
	ride.process_audio(game,0)
	require(ride.music.voice.playing and ride.music.voice.stream == ride.music.boss_score,label+" missing score")
	require(not game.boss_intro.active(),label+" replayed the name card")
	require(not ride.ayce.attack.is_empty() and ride.ayce.hits == 0 and ride.ayce.max_hits == 12,
		label+" did not start combat with full HP on the first ready frame")
	var scroll: float = ride.encounter_scroll
	advance(game,1.0/60)
	require(ride.encounter_scroll > scroll,label+" retained the title delay")

func checks() -> void:
	var options := Launch.parse(PackedStringArray(["--level=2-boss-entrance","--seed=17"]))
	if options.has("error"):
		print(JSON.stringify({"failures":[options.error]}))
		quit(1)
		return
	var title = load("res://main.tscn").instantiate()
	root.add_child(title)
	title.start_game(options)
	for frame in 6000:
		if title.card_ready: break
		await process_frame
	if not title.card_ready:
		print(JSON.stringify({"failures":["Selector preparation timed out"]}))
		quit(1)
		return
	var press := InputEventJoypadButton.new()
	press.pressed = true
	title._unhandled_input(press)
	var game = title.game
	game.set_process(false)
	game.set_physics_process(false)
	for hero in game.Crew.EMPLOYEES:
		game.employee = hero
		game.reset_game()
		Launch.initialize(game,options.target)
		game.flush.input_guard = false
		var ride: RefCounted = game.flush.ride
		advance(game,1.0/60)
		require(ride.boss_entrance.phase == "clear" and not game.won,"Selector did not enter clear travel")
		var seed_value: int = game.run_seed
		var before_howls: int = ride.audio.starts.get("boss_howl",0)
		advance(game,3)
		require(ride.boss_entrance.phase == "howl" and ride.audio.starts.get("boss_howl",0) == before_howls+1,
			"Actual audio did not start one howl")
		game.paused = true
		var age: float = ride.boss_entrance.age
		advance(game,1)
		ride.process_audio(game,1)
		require(ride.boss_entrance.age == age and ride.audio.voices.howl.stream_paused,"Pause failed on cinematic audio/state")
		game.paused = false
		ride.process_audio(game,0)
		require(not ride.audio.voices.howl.stream_paused,"Howl did not resume")
		var before_transform: int = ride.audio.starts.get("transformation",0)
		advance(game,2.4)
		var sound: AudioStreamPlayer = ride.audio.voices.transformation
		require(ride.boss_entrance.phase == "crawl" and sound.playing,"Assembly did not start with crawl")
		require(is_equal_approx(sound.stream.get_length(),5.0),"Transformation must last five seconds")
		game.paused = true
		ride.process_audio(game,0)
		require(sound.stream_paused,"Assembly did not pause")
		game.paused = false
		ride.process_audio(game,0)
		advance(game,2)
		require(ride.boss_entrance.phase == "reveal" and sound.playing and not sound.stream_paused,
			"Jet ignition interrupted the transformation")
		advance(game,2.98)
		require(not game.boss_intro.active() and ride.boss_entrance.phase == "reveal","Early title")
		require(ride.audio.starts.transformation == before_transform+1,"Transformation replayed")
		advance(game,.02)
		require(ride.boss_entrance.phase == "ready" and not game.won,"Reveal completed game or failed to settle")
		require(not sound.playing,"Transformation continued under title")
		require(game.boss_intro.boss_id == "ayce" and game.boss_intro.blocking(),
			"Plate Quake title did not begin after reveal")
		var scroll: float = ride.encounter_scroll
		advance(game,3.0)
		require(game.boss_intro.blocking() and ride.ayce.attack.is_empty() and ride.encounter_scroll == scroll,
			"Fight or track advanced during title hold")
		ride.process_audio(game,0)
		require(not ride.music.voice.playing,"Boss music started under the title hold")
		advance(game,.41)
		ride.process_audio(game,0)
		require(ride.music.voice.playing and ride.music.voice.stream == ride.music.boss_score,"Missing combat music")
		require(not game.boss_intro.blocking() and game.boss_intro.active() and not ride.ayce.attack.is_empty(),
			"Fight did not start during title fade-out")
		# Isolate controls and audio from live holes while this fixture holds the rider still.
		ride.ayce.next_spawn = INF
		ride.ayce.length = 60
		for action in ["right","move_up","left","move_down"]:
			var before: Vector2 = ride.boss_entrance.flight_offset
			Input.action_press(action)
			for frame in 15: game._physics_process(1.0/60)
			Input.action_release(action)
			var travel: Vector2 = ride.boss_entrance.flight_offset-before
			var direction: Vector2 = {"right":Vector2.RIGHT,"move_up":Vector2.UP,
				"left":Vector2.LEFT,"move_down":Vector2.DOWN}[action]
			require(travel.dot(direction) > .2,"Mapped flight action failed: "+action)
		var cannon: RefCounted = ride.boss_entrance.cannon
		var charge_starts: int = ride.audio.starts.get("bfp_charge",0)
		Input.action_press("shoot")
		game._physics_process(1.0/60)
		Input.action_release("shoot")
		game._physics_process(1.0/60)
		require(cannon.effect == "puff" and not ride.audio.voices.bfp_charge.playing,"Tap did not end the charge")
		Input.action_press("shoot")
		for frame in ceili(cannon.CHARGE_SECONDS*60): game._physics_process(1.0/60)
		require(cannon.held and is_equal_approx(cannon.charge,cannon.CHARGE_SECONDS),"Full hold did not arm")
		require(ride.audio.starts.bfp_charge == charge_starts+2 and ride.audio.voices.bfp_charge.playing,
			"Each press should start one charge that continues past the earlier puff")
		Input.action_release("shoot")
		game._physics_process(1.0/60)
		require(cannon.effect == "beam" and not ride.audio.voices.bfp_charge.playing,"Charged release did not fire")
		var shot_age: float = cannon.age
		game.paused = true
		game._physics_process(.5)
		require(cannon.age == shot_age,"Paused discharge advanced")
		game.paused = false
		var stock: int = game.specials.remaining()
		ride.sample_super(game,false)
		for frame in 10:
			ride.sample_super(game,true)
			game.flush.tick(game,1.0/60,Vector2.ONE,true,true)
		require(game.specials.remaining() == stock,"Frozen special consumed stock")
		game.health = 1
		game.invulnerable = 0
		game.hurt_player()
		require(not ride.music.voice.playing,"Death retained combat music")
		game.respawn_after_death()
		require(ride.boss_entrance.phase == "" and game.run_seed == seed_value and game.lives == 2,
			"Direct retry retained cinematic or changed life/seed policy")
		require(cannon.effect == "" and not cannon.held,"Retry retained BFP discharge")
		advance(game,1.0/60)
		require(ride.boss_entrance.phase == "clear","Direct retry did not restart entrance via finish")
		check_retry(game,"Direct death retry")
		game.reset_game()
		check_retry(game,"Same-run Level 2 restart")
		# A saved campaign retry must return to the formal checkpoint, not replay the entrance immediately.
		game.flush.wave_three_launch = ""
		ride.checkpoint.saved = true
		ride.checkpoint.course_finish = 42300
		var checkpoint_lives: int = game.lives
		game.health = 1
		game.invulnerable = 0
		game.hurt_player()
		game.respawn_after_death()
		require(ride.checkpoint.phase == "runout" and ride.boss_entrance.phase == "" and game.lives == checkpoint_lives-1,
			"Saved retry did not restore formal checkpoint")
		require(game.health == game.employee.max_health and game.run_seed == seed_value,"Saved retry changed healing/seed")
		# Advance past the intervening course using its ordinary final safe tick.
		ride.start_wave_three(game,0,false,true)
		ride.encounter_scroll = float(ride.definition.world_finish)-300
		ride.encounter_clock = ride.encounter_scroll/ride.scroll_speed
		ride.clock = ride.encounter_clock
		check_retry(game,"Checkpoint return")
		game.flush.reset()
		require(not ride.music.voice.playing,"Reset retained score")
		require(ride.boss_entrance.phase == "" and not ride.audio.voices.howl.playing,"Reset retained entrance/audio")
		cases += 1
	title.queue_free()
	await process_frame
	print(JSON.stringify({"cases":cases,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
