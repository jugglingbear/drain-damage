extends SceneTree
## Isolate one authored encounter at a time. Stage the approach before the first lock,
## then use the real City controller, shot sweeps, damage and recovery through the whole action.
const Game = preload("res://scripts/integrated_first_call.gd")
var failures: Array[String] = []
var cases := 0
var expected := 0
var label := ""

class Probe extends "res://scripts/residential_street.gd":
	var impacts := 0
	var incorrect := 0

	func advance_shots(host: Node2D, delta: float) -> void:
		var crossings := []
		for shot in host.shots:
			var direction: Vector2 = host.shot_direction(shot)
			var end: Vector2 = shot.pos+direction*minf(shot.speed*delta,shot.range-shot.distance)
			for actor in encounters.actors:
				for part in actor.shot_rects():
					var t: float = host.projectile_hit(shot.pos,end,part,direction)
					if t >= 0 and t <= 1:
						crossings.append([actor,actor.hp,shot])
						break
		super.advance_shots(host,delta)
		for hit in crossings:
			impacts += 1
			if host.shots.has(hit[2]) or hit[0].hp != maxi(0,hit[1]-hit[2].damage): incorrect += 1

func _initialize() -> void: call_deferred("run")

func check(ok: bool, reason: String) -> void:
	if not ok and label+" "+reason not in failures: failures.append(label+" "+reason)

func release() -> void:
	for action in ["left","right","move_up","shoot"]: Input.action_release(action)

func stage(game, street, spec: Dictionary, dt: float):
	release()
	var layout: Dictionary = street.layout.duplicate(true)
	layout.encounters = [spec]
	check(street.encounters.configure(layout,game.difficulty,42),"configuration")
	street.start(game,true)
	game.player.x = spec.trigger+10-13
	game._physics_process(dt)
	if street.encounters.actors.size() != 1:
		check(false,"admission")
		return null
	var actor = street.encounters.actors[0]
	check(actor.feet.y <= 0 and not actor.active,"entry started in view")
	for frame in ceili(1.0/dt):
		if actor.active: break
		check(not actor.hurts(actor.footprint_rect()),"entry contact")
		game._physics_process(dt)
	check(actor.state == "hover" and actor.active,"hover after entry")
	return actor

func dodge(game, street, spec: Dictionary, hz: int, side: int, delay: float, floor_y: float) -> void:
	var dt := 1.0/hz
	label = str([game.employee.id,game.difficulty,hz,spec.id,side,delay,floor_y])
	var actor = stage(game,street,spec,dt)
	if actor == null: return
	# Establish the test side and support before the monster has targeted the player.
	var start_x: float = actor.source.x+side*48
	game.player = Vector2(start_x-13,floor_y-46)
	var hp: int = game.health
	for frame in hz*2:
		game._physics_process(dt)
		if actor.state == "brace": break
	check(actor.state == "brace" and actor.facing == side,"facing at lock")
	var lock: Vector2 = actor.locked_target
	check(lock.is_equal_approx(game.player+game.PLAYER_SIZE*.5),"target at windup")
	var left := "left" if side < 0 else "right"
	var moved := false
	var fired := false
	var recovered := false
	var warning_frames := 0
	for frame in hz*4:
		if actor.state == "brace":
			warning_frames += 1
			if delay >= 0 and actor.age >= delay:
				Input.action_press(left)
				moved = true
		if absf(game.player.x+13-start_x) >= 75: Input.action_release(left)
		if actor.state == "volley": fired = true
		if actor.state in ["brace","volley"]:
			check(actor.locked_target == lock and actor.facing == side,"retargeted")
		if fired and actor.state == "hover":
			recovered = true
			break
		game._physics_process(dt)
	release()
	check(absf(warning_frames*dt-.9) <= dt+.0001 and fired and recovered,"warning/volley/recovery")
	if delay < 0:
		check(game.health < hp,"standing target escaped")
	else:
		check(moved and absf(game.player.x+13-start_x) >= 70 and game.grounded and game.health == hp,
			"sidestep through recovery")
	cases += 1

func fire(game,street,spec: Dictionary,hz: int,side: int) -> void:
	var dt := 1.0/hz
	label = str([game.employee.id,game.difficulty,hz,spec.id,"shoot",side])
	var actor = stage(game,street,spec,dt)
	if actor == null: return
	# The up-facing muzzle is offset from the hero's center. Line it up before firing.
	game.player.x = actor.source.x-13+side*6
	game.facing = side
	street.impacts = 0
	street.incorrect = 0
	Input.action_press("move_up")
	Input.action_press("shoot")
	for frame in hz*6:
		game._physics_process(dt)
		if actor.dead: break
	release()
	check(actor.dead and game.kills == 1 and game.player_kills == 1,"lethal credit")
	check(street.impacts == ceili(float(actor.max_hp)/game.weapon.damage) and street.incorrect == 0,
		"shot intersection, consumption or damage")
	for frame in hz: game._physics_process(dt)
	check(actor.state == "remains" and not actor.hurts(actor.footprint_rect()) and actor.shot_rects().is_empty(),
		"harmless remains")
	game.respawn_after_death()
	check(street.encounters.actors.is_empty() and street.encounters.ledger[spec.id] == "pending","retry reset")
	game.player.x = spec.trigger+10-13
	game._physics_process(dt)
	var actors: Array = street.encounters.actors
	check(actors.size() == 1 and actors[0] != actor and actors[0].hp == actor.max_hp and
		actors[0].state == "entry" and actors[0].locked_target == Vector2.ZERO,"fresh retry")
	cases += 1

func run() -> void:
	var game = Game.new()
	game.seed_override = 42
	root.add_child(game)
	while not game.startup_complete: await process_frame
	game.hide()
	game.set_process(false)
	game.set_physics_process(false)
	for employee in game.Crew.EMPLOYEES:
		for mode in ["easy","normal","hard"]:
			game.residential = null
			game.employee = employee
			game.difficulty = mode
			game.reset_game()
			var street := Probe.new()
			if not street.configure(game):
				push_error("City configuration failed")
				quit(1)
				return
			game.residential = street
			game.restart_guard_device = -1
			game.dispenser.actions_locked = false
			var cobras: Array = street.layout.encounters.filter(func(spec): return spec.species == "flying-cobra")
			check(cobras.size() == 8,"all eight placements")
			for spec in cobras:
				# Flush stopped audio players between batches of simulated fights.
				await process_frame
				var surfaces := [street.layout.floor_y]
				for deck in street.layout.geometry.one_way:
					if spec.arrival.source[0] >= deck[0] and spec.arrival.source[0] <= deck[0]+deck[2]:
						surfaces.append(deck[1])
				expected += (surfaces.size()*6+2)*3
				for hz in [30,60,120]:
					for surface in surfaces:
						for side in [-1,1]:
							for delay in [-1.0,.25,.85]: dodge(game,street,spec,hz,side,delay,surface)
					for side in [-1,1]: fire(game,street,spec,hz,side)
			street.dispose_audio()
	release()
	game.queue_free()
	await create_timer(.5).timeout
	print(JSON.stringify({"cases":cases,"failures":failures.size(),"examples":failures.slice(0,8)}))
	quit(0 if failures.is_empty() and cases == expected and expected > 0 else 1)
