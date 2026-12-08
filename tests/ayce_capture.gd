extends SceneTree
## Exercise real approaches, including a final life and a checkpoint-free retry.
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
		var scenarios := ["rear","front"]
		if not movie: scenarios.append_array(["priority","air","pit","intake","stop_short","escape"])
		for scenario in scenarios:
			var attack := "head-on-hunger" if scenario == "front" else "rear-end-buffet"
			if scenario == "intake": attack = "industrial-inhalation"
			if scenario == "stop_short": attack = "head-on-hunger"
			var rear: bool = attack == "rear-end-buffet"
			game.flush.active = false
			game.employee = game.Crew.EMPLOYEES[index]
			game.difficulty = "normal"
			game.reset_game()
			game.run_seed = seed_for(attack)
			Launch.initialize(game,Launch.parse(PackedStringArray(["--level=2-boss-entrance"])).target)
			game.flush.input_guard = false
			view.yaw = 18 if index == 0 else -18
			view.target_yaw = view.yaw
			var ride = game.flush.ride
			game.invincible = false
			for i in 1200:
				game.flush.tick(game,1.0/60,Vector2.ZERO,false,false)
				view._process(1.0/60)
				if ride.ayce.attack != "": break
			check(ride.ayce.attack == attack,"Wrong attack")
			game.lives = 2 if rear else 1
			game.invulnerable = 20
			var overridden := false
			var starts: Dictionary = ride.audio.starts.duplicate()
			game.invincible = scenario == "priority"
			print("START ",index," ",attack," seed ",game.run_seed," frame ",Engine.get_frames_drawn())
			var frames := 220
			if scenario == "stop_short": frames = 93
			if scenario == "escape": frames = 114
			for frame in frames:
				if game.paused and game.life_state in ["alive","dying"]: game.set_paused(false)
				for step in 3:
					if game.life_state == "alive":
						var launch: bool = scenario == "air" and frame == 19 and step == 0
						if launch: Input.action_press("jump")
						if scenario == "pit" and frame == 1:
							ride.ayce.emit_hazard("hole",Rect2(0,200,900,260),Vector2.ZERO)
						var steering := Vector2.LEFT if rear else Vector2.RIGHT
						if scenario == "escape": steering = Vector2.RIGHT
						if not rear and not ride.ayce.mouth_open: steering = Vector2.ZERO
						if scenario == "stop_short" and ride.position.x+ride.boss_entrance.flight_offset.x >= 625:
							steering = Vector2.ZERO
						if scenario == "rear":
							# Stay ahead of the first two track bites before the jaws catch up.
							var x: float = ride.position.x+ride.boss_entrance.flight_offset.x
							steering.x = clampf((340-x)/45,-1,1)
						game.flush.tick(game,1.0/60,steering,launch,false)
						if game.invincible and ride.CaptureContact.touches(game,view):
							check(game.life_state == "alive","Developer immunity ignored")
							overridden = true
							game.invincible = false
							ride.ayce.emit_hazard("hole",Rect2(0,200,900,260),Vector2.ZERO)
						if game.life_state == "dying":
							print("CONTACT ",frame," ",ride.ayce.phase," ",ride.ayce.age," captured ",not ride.capture.is_empty())
							game.paused = true
							game.step_death(3)
							check(game.death_time == 0,"Pause advanced capture")
							game.paused = false
					else:
						game.step_death(1.0/60)
					view._process(1.0/60)
				game.flush.process_audio(game,.05)
				if movie:
					game.queue_redraw()
					await process_frame
				if game.life_state in ["death_popup","game_over"]: break
			Input.action_release("jump")
			if scenario == "escape":
				check(ride.ayce.phase == "recover" and game.life_state == "alive","Rear escape hit returning head")
				check((ride.position+ride.boss_entrance.flight_offset).x <= 650,"Rear escape exceeded normal limit")
				continue
			if scenario == "stop_short":
				check(game.life_state == "alive" and ride.capture.is_empty(),"Captured short of the lips")
				continue
			if not rear:
				check(ride.ayce.phase == "active" and ride.ayce.age < 2,"Entry waited for the lunge")
			if scenario == "pit":
				check(ride.capture.is_empty() and game.life_state == "death_popup","Ordinary pit became capture")
				continue
			if scenario == "priority": check(overridden,"No simultaneous pit witness")
			if scenario == "air": check(ride.boss_entrance.jump_height > 5,"No airborne witness")
			check(not ride.capture.is_empty(),"Missed capture "+scenario)
			for cue in ["capture_panic","capture_clamp","capture_swallow"]:
				check(ride.audio.starts.get(cue,0) == starts.get(cue,0)+1,"Expected one "+cue)
			check(not ride.music.voice.playing,"Capture retained combat music")
			check(game.health == 0 and game.lives == (1 if rear else 0),"Life accounting")
			check(game.death_time >= 2.6 and game.death_time < 2.62,"Popup timing")
			check(game.life_state == ("death_popup" if rear else "game_over"),"Wrong popup")
			if movie:
				for i in 10: await process_frame
			if rear:
				game.respawn_after_death()
				check(ride.capture.is_empty() and game.life_state == "alive" and game.lives == 1,"Retry")
	game.queue_free()
	await process_frame
	print("Capture failures ",failures)
	quit(1 if failures else 0)
