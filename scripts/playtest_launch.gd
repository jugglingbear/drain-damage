extends RefCounted
## Source and exported games share the same implemented-target registry and initialization.
const REGISTRY_PATH := "res://data/playtest-targets.json"
const CLOGFATHER_TARGETS := ["clogfather-entrance","clogfather-final-hit"]

static func maximize_window(engine_args: PackedStringArray, user_args: PackedStringArray, movie: String) -> bool:
	return movie.is_empty() and "--agent-test" not in user_args and "--script" not in engine_args and "-s" not in engine_args

static func registry() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(REGISTRY_PATH))

static func parse(arguments: PackedStringArray) -> Dictionary:
	var values := {}
	var listing := false
	var verify := false
	for argument in arguments:
		if argument in ["--agent-test","--verify-combat-data"]: continue
		if argument == "--list-playtest-targets":
			listing = true
			continue
		if argument == "--verify-playtest-launch":
			verify = true
			continue
		var parts := argument.trim_prefix("--").split("=",true,1)
		if not argument.begins_with("--") or parts.size() != 2 \
				or parts[0] not in ["level","miniboss","boss","hero","difficulty","seed","screenshot-mode","invincible","hp"]:
			return {"error":"Unknown playtest argument: "+argument}
		if values.has(parts[0]) or parts[1].is_empty(): return {"error":"Duplicate or empty option: "+parts[0]}
		values[parts[0]] = parts[1]
	var selectors: Array = []
	for kind in ["level","miniboss","boss"]:
		if values.has(kind): selectors.append(kind)
	if listing:
		return {"error":"Target listing cannot be combined with launch options."} if not values.is_empty() \
			or verify else {"list":true}
	var screenshot: String = values.get("screenshot-mode","0")
	if screenshot not in ["0","1"]: return {"error":"Screenshot mode must be 0 or 1."}
	values.erase("screenshot-mode")
	var invincible: String = values.get("invincible","0")
	if invincible not in ["0","1"]: return {"error":"Invincible must be 0 or 1."}
	values.erase("invincible")
	var hp_text: String = values.get("hp","1")
	if not hp_text.is_valid_int() or int(hp_text) < 1 or int(hp_text) > 2147483647:
		return {"error":"HP must be a positive integer through 2147483647."}
	var starting_hp := int(hp_text) if values.has("hp") else 0
	values.erase("hp")
	if selectors.is_empty():
		if not values.is_empty() or verify: return {"error":"Choose exactly one level, miniboss or boss selector."}
		var options := {}
		if screenshot == "1": options.screenshot_mode = true
		if invincible == "1": options.invincible = true
		if starting_hp > 0: options.starting_hp = starting_hp
		return options
	if selectors.size() != 1: return {"error":"Choose exactly one level, miniboss or boss selector."}
	var data := registry()
	var requested: String = values[selectors[0]]
	if selectors[0] == "level" and data.unavailable_levels.has(requested):
		return {"error":"LEVEL="+requested+": "+data.unavailable_levels[requested]}
	var target: Dictionary = {}
	for candidate in data.targets:
		if candidate.kind == selectors[0] and (candidate.id == requested or requested in candidate.get("aliases",[])):
			target = candidate
	if target.is_empty():
		return {"error":"Unknown or unimplemented "+selectors[0]+": "+values[selectors[0]]+". Use --list-playtest-targets."}
	var hero: String = values.get("hero","tony")
	var difficulty: String = values.get("difficulty","normal")
	if hero not in data.heroes: return {"error":"Unknown hero: "+hero+". Choose tony or sean."}
	if difficulty not in data.difficulties: return {"error":"Unknown difficulty: "+difficulty}
	var seed_text: String = values.get("seed","42")
	if not seed_text.is_valid_int() or int(seed_text) < 0 or int(seed_text) > 2147483647:
		return {"error":"Seed must be an integer from0 through2147483647."}
	return {"starting_hp":starting_hp,"target":target,"hero":hero,"difficulty":difficulty,"seed":int(seed_text),"verify":verify,"invincible":invincible == "1","screenshot_mode":screenshot == "1"}

static func listing() -> String:
	var lines: PackedStringArray = ["Implemented playtest targets:"]
	var data := registry()
	for target in data.targets:
		for selector in [target.id]+target.get("aliases",[]):
			lines.append("  --%s=%s  %s" % [target.kind,selector,target.name])
	for selector in data.unavailable_levels:
		lines.append("  --level=%s  Unavailable: %s" % [selector,data.unavailable_levels[selector]])
	lines.append("HERO=tony|sean; DIFFICULTY=easy|normal|hard; SEED=0..2147483647.")
	return "\n".join(lines)

static func initialize(game: Node2D, target: Dictionary) -> void:
	game.dialogue.finish()
	game.dialogue.release_guard = 0
	game.dispenser.cancel()
	game.dispenser.just_finished = false
	if target.initializer == "residential":
		game.residential.start(game)
		return
	if target.initializer in ["level-two-flush","level-two-landing","ride-continuous","ride-wave-two","ride-checkpoint","ride-wave-three","ride-wave-three-full","ride-boss-entrance","ride-last-supper"]:
		game.begin_level_two()
		if target.initializer == "level-two-landing":
			game.flush.landing_launch = true
			game.flush.enter_landing(game)
		if target.initializer in ["ride-continuous","ride-wave-two","ride-checkpoint","ride-wave-three","ride-wave-three-full","ride-boss-entrance","ride-last-supper"]:
			game.flush.ride.continuous = true
			game.flush.debug_ride_start = preload("res://scripts/ride_continuous_course.gd").WAVE_TWO_ENTRY if target.initializer == "ride-wave-two" else 0
			game.flush.enter_ride(game,game.flush.debug_ride_start)
			if target.initializer in ["ride-wave-three","ride-wave-three-full","ride-boss-entrance","ride-last-supper"]:
				game.flush.wave_three_launch = target.initializer
				start_selected_wave_three(game)
			if target.initializer == "ride-checkpoint":
				game.flush.checkpoint_launch = true
				game.flush.ride.checkpoint.stage(game.flush.ride,game)
	if target.initializer in CLOGFATHER_TARGETS:
		# Both shortcuts enter the real room. Only the finale skips the introduction and weakens the boss.
		var finale: bool = target.initializer == "clogfather-final-hit"
		if finale: game.boss_intro.seen["clogfather"] = true
		game.checkpoint_active = true
		game.checkpoint_index = 1
		var floor_y: float = game.FLOOR_Y-game.PLAYER_SIZE.y
		game.respawn_point = Vector2(game.ClogfatherRoom.CHECKPOINT,floor_y)
		game.respawn_origin = int(game.ClogfatherRoom.CHECKPOINT)
		game.reset_observation()
		game.dialogue.awaiting_release = false
		game.player = Vector2(game.ClogfatherRoom.START+480 if finale else game.ClogfatherRoom.COMMIT,floor_y)
		game.velocity = Vector2.ZERO
		game.grounded = true
		game.facing = 1
		game.current_aim = Vector2.RIGHT
		game.clogfather.advance(game,0)
		if finale:
			var boss = game.clogfather.encounter
			boss.hp = 1
			boss.phase = 3
			boss.recovery_index = 0
			boss._enter("recovery")
			boss.hazards.clear()
			game.clogfather.flush_events(game)
		else:
			game.begin_pending_boss_intro()
	if target.initializer == "skitterling-approach":
		# Rebuild checkpoint ownership before placing the hero at the real walk-in approach.
		game.checkpoint_active = true
		game.checkpoint_index = 0
		game.respawn_point = Vector2(4650,394)
		game.respawn_origin = 4650
		game.reset_observation()
		game.player = Vector2(6410,394)
		game.camera_x = game.skitterling.camera_position(game.player.x)
		game.grounded = true
		game.velocity = Vector2.ZERO
		game.trial_clock = 2
		game.skitterling.clear_prior(game)
		# The shortcut has passed the pump pocket; it must not appear behind the player.
		game.campaign.expire(game.player.x)
	game.dialogue.release_guard = 0
	game.invulnerable = 1.0

static func start_selected_wave_three(game: Node2D) -> void:
	var entry: String = game.flush.wave_three_launch
	var ride: RefCounted = game.flush.ride
	ride.start_wave_three(game,0,false,entry != "ride-wave-three")
	if entry in ["ride-boss-entrance","ride-last-supper"]:
		# Enter on the final safe tick so the shortcut exercises the ordinary course transition.
		ride.encounter_scroll = float(ride.definition.world_finish)-300
		ride.encounter_clock = ride.encounter_scroll/ride.scroll_speed
		ride.clock = ride.encounter_clock

static func summary(game: Node2D, options: Dictionary) -> Dictionary:
	if options.target.initializer == "residential":
		return {"target":options.target.id,"kind":"level","hero":game.employee.id,"difficulty":game.difficulty,
			"seed":game.run_seed,"player":[game.player.x,game.player.y],"health":game.health,"lives":game.lives,
			"weapon":game.weapon.id,"street_width":game.residential.layout.width}
	if options.target.initializer in CLOGFATHER_TARGETS:
		return {"target":options.target.id,"kind":options.target.kind,"hero":game.employee.id,
			"difficulty":game.difficulty,"seed":game.run_seed,"boss_state":game.clogfather.encounter.state,
			"boss_hp":game.clogfather.encounter.hp,"player":[game.player.x,game.player.y]}
	if options.target.initializer == "ride-boss-entrance":
		var ride = game.flush.ride
		return {"target":options.target.id,"kind":"level","hero":game.employee.id,"difficulty":game.difficulty,
			"seed":game.run_seed,"flush_state":game.flush.state,"ride_phase":ride.phase,
			"boss_state":ride.ayce.phase,"boss_hp":ride.ayce.max_hits-ride.ayce.hits}
	if options.target.initializer in ["three-screen-trial","section-one-two"]:
		return {"target":options.target.id,"kind":"level","hero":game.employee.id,
			"difficulty":game.difficulty,"seed":game.run_seed,"player":[game.player.x,game.player.y],
			"health":game.health,"lives":game.lives,"three_screen_trial":true,
			"dialogue":game.dialogue.active,"dispenser":game.dispenser.active}
	return {"target":options.target.id,"kind":options.target.kind,"hero":game.employee.id,
		"difficulty":game.difficulty,"seed":game.run_seed,"player":[game.player.x,game.player.y],
		"checkpoint":game.checkpoint_index,"respawn_origin":game.respawn_origin,
		"boss_state":game.skitterling.encounter.state,"boss_hp":game.skitterling.encounter.hp,
		"weapon":game.weapon.id,"health":game.health,"lives":game.lives,
		"flush_state":game.flush.state,"flush_clock":game.flush.clock,
		"ride_encounter":game.flush.ride.encounter_index+1,"ride_phase":game.flush.ride.phase,
		"invincible":game.invincible,
		"screenshot_mode":game.has_node("ScreenshotFreeze"),
		"camera_test":game.get_script().resource_path == "res://scripts/camera_test_game.gd",
		"landing_checkpoint":false,"dialogue":game.dialogue.active,"dispenser":game.dispenser.active}
