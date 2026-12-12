extends SceneTree
const Game = preload("res://scripts/integrated_first_call.gd")
var failures: Array[String] = []
var baseline := false
var results: Array[Dictionary] = []

class ObservedStreet extends "res://scripts/residential_street.gd":
	var events: Array[Dictionary] = []
	var audible_hits := 0
	var serial := 0
	var target_id := ""
	func advance_shots(host: Node2D, delta: float) -> void:
		var pending: Array[Dictionary] = []
		for shot: Dictionary in host.shots:
			if not shot.has("probe_id"):
				serial += 1
				shot.probe_id = serial
			var direction: Vector2 = host.shot_direction(shot)
			var distance := minf(shot.speed*delta,shot.range-shot.distance)
			var end: Vector2 = shot.pos+direction*distance
			for actor in encounters.actors:
				if actor.id != target_id: continue
				if actor.get_script().resource_path != "res://scripts/plug_ugly.gd": continue
				if actor.dead: continue
				var crossing: float = host.projectile_hit(shot.pos,end,actor.footprint_rect(),direction)
				if crossing < 0 or crossing > 1: continue
				pending.append({"shot":shot,"actor":actor,"before":actor.hp,"active":actor.active,
					"state":actor.state,"body":actor.footprint_rect(),"crossing":crossing})
		var gates: Dictionary = get("next_hit") if "next_hit" in self else {}
		var previous_gate: float = gates.get(target_id,-1)
		super.advance_shots(host,delta)
		if gates.get(target_id,-1) != previous_gate: audible_hits += 1
		for record in pending:
			events.append({"shot":record.shot.probe_id,"active":record.active,"state":record.state,
				"hp_before":record.before,"hp_after":record.actor.hp,"damage":record.shot.damage,
				"consumed":not host.shots.has(record.shot),"body":str(record.body),"crossing":record.crossing})

func _initialize() -> void: call_deferred("run")
func require(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)

func exercise(game: Node2D, mode: String, moving: bool) -> void:
	for action in ["left","right","shoot","jump","move_up","move_down"]: Input.action_release(action)
	game.residential = null
	game.difficulty = mode
	game.reset_game()
	var street := ObservedStreet.new()
	require(street.configure(game),"Street configure")
	game.residential = street
	street.start(game)
	street.age = street.LID_CLOSED
	game.dialogue.finish()
	game.dialogue.awaiting_release = false
	game.restart_guard_device = -1
	game.dispenser.actions_locked = false
	game.player = Vector2(620-13,street.layout.floor_y-game.PLAYER_SIZE.y)
	game._physics_process(1.0/120)
	require(street.encounters.actors.size() == 1,"Initial Plug admission")
	if street.encounters.actors.size() != 1: return
	var actor = street.encounters.actors[0]
	street.target_id = actor.id
	if not moving: game.player.x = actor.feet.x-240-13
	var label: String = game.employee.id+"/"+mode+("/run" if moving else "/stationary")
	Input.action_press("shoot")
	if moving: Input.action_press("right")
	for frame in 120*6:
		if moving and game.grounded and game.player.x+13 >= 766 and game.player.x+13 < 800:
			game.jump_buffer = .12
		game._physics_process(1.0/120)
		if actor.dead or game.life_state != "alive": break
	Input.action_release("shoot")
	Input.action_release("right")
	var pre := {}
	var missed := {}
	var consumed := {}
	var damaged := {}
	for event in street.events:
		if not event.active:
			pre[event.shot] = true
			if event.consumed: consumed[event.shot] = true
			if event.hp_after < event.hp_before: damaged[event.shot] = true
			if not event.consumed or event.hp_after >= event.hp_before: missed[event.shot] = true
		if not baseline:
			require(event.consumed and event.hp_after < event.hp_before,label+" geometric hit ignored: "+JSON.stringify(event))
	require(pre.size() > 0,label+" no preactivation geometric hit witness")
	if baseline: require(missed.size() > 0,label+" did not reproduce baseline miss")
	else:
		require(missed.is_empty(),label+" preactivation shots missed")
		var nonlethal := street.events.filter(func(event): return event.hp_after > 0).size()
		require(street.audible_hits == nonlethal,label+" unexpected number of hit cues")
	var result := {"case":label,"preactivation_shots":pre.size(),"consumed":consumed.size(),
		"damaged":damaged.size(),"missed":missed.size(),"final_hp":actor.hp,"events":street.events}
	results.append(result)
	print(JSON.stringify(result))

func run() -> void:
	baseline = "--observe-baseline" in OS.get_cmdline_user_args()
	var game = Game.new()
	game.seed_override = 42
	root.add_child(game)
	while not game.startup_complete: await process_frame
	game.hide()
	game.set_process(false)
	game.set_physics_process(false)
	for employee in game.Crew.EMPLOYEES:
		game.employee = employee
		for mode in ["easy","normal","hard"]:
			for moving in [false,true]: exercise(game,mode,moving)
	game.queue_free()
	await create_timer(.5).timeout
	print(JSON.stringify({"cases":results.size(),"baseline":baseline,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
