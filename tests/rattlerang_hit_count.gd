extends SceneTree
## Actual starter-shot creation and Residential collision, isolated from aim and AI timing.
const Game = preload("res://scripts/integrated_first_call.gd")
const Street = preload("res://scripts/residential_street.gd")
const Actor = preload("res://scripts/residential_air_actor.gd")
var failures: Array[String] = []
var cases := 0
var checks := 0
var expected_hp := 96

func _initialize() -> void: call_deferred("run")
func require(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)

func exercise(game: Node2D, mode: String, spec: Dictionary) -> void:
	for action in ["left","right","move_up","move_down","jump","shoot"]: Input.action_release(action)
	game.residential = null
	game.difficulty = mode
	game.reset_game()
	var street = Street.new()
	require(street.configure(game),"Street configure")
	game.residential = street
	street.start(game)
	street.age = street.LID_CLOSED
	game.dialogue.finish()
	game.dialogue.awaiting_release = false
	game.restart_guard_device = -1
	game.dispenser.actions_locked = false
	var actor = Actor.new(spec)
	street.encounters.actors.append(actor)
	var label: String = game.employee.id+"/"+mode
	var damage: int = game.weapon.damage
	var required_hits := (8 if game.employee.id == "tony" else 6) if expected_hp == 96 else \
		(4 if game.employee.id == "tony" else 3)
	require(actor.hp == expected_hp and actor.max_hp == expected_hp,label+" expected HP "+str(expected_hp))
	require(damage > 0 and ceili(float(expected_hp)/maxi(1,damage)) == required_hits,
		label+" starter damage does not produce expected hit count: "+str(damage))
	var center: Vector2 = actor.body_rect().get_center()
	var initial_kills: int = game.kills
	for hit in range(1,required_hits+1):
		# The actor's clock stays still. Reposition the hero, not the emitted projectile.
		game.player = center-Vector2(200,20)
		game.velocity = Vector2.ZERO
		game.grounded = false
		game.facing = 1
		game.current_aim = Vector2.RIGHT
		game.animation_state = "idle"
		var muzzle: Vector2 = game.world_art.hero_aim_art.muzzle(game)
		game.player.y += center.y-muzzle.y
		game.fire_timer = 0 # Hit-count test deliberately excludes fire-rate waiting.
		Input.action_press("shoot")
		game.step_player(1.0/120)
		Input.action_release("shoot")
		require(game.shots.size() == 1,label+" actual shot not emitted "+str(hit))
		if game.shots.size() != 1: break
		require(int(game.shots[0].damage) == damage,label+" emitted damage mismatch")
		for frame in 240:
			street.advance_shots(game,1.0/120)
			if game.shots.is_empty(): break
		require(game.shots.is_empty(),label+" landed shot not consumed")
		require(actor.hp == maxi(0,expected_hp-hit*damage),label+" incorrect HP after landed hit "+str(hit))
		require(actor.dead == (hit == required_hits),label+" wrong lethal hit "+str(hit))
		require(game.kills == initial_kills+(1 if hit == required_hits else 0),label+" incorrect kill credit")
	require(actor.dead and not actor.body_rect().has_area(),label+" final hit did not leave harmless corpse")
	cases += 1
	print(label," landed_hits=",required_hits," damage=",damage," hp=",actor.hp)

func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--expected-hp="): expected_hp = argument.trim_prefix("--expected-hp=").to_int()
	if expected_hp not in [48,96]:
		push_error("Expected HP must be48 or96; this argument does not modify actor health")
		quit(1)
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/residential.json"))
	var spec: Dictionary = {}
	for entry: Dictionary in data.encounters:
		if entry.species == "rattlerang": spec = entry
	require(not spec.is_empty(),"Missing authored Rattlerang")
	if spec.is_empty():
		quit(1)
		return
	var game = Game.new()
	game.seed_override = 42
	root.add_child(game)
	while not game.startup_complete: await process_frame
	game.hide()
	game.set_process(false)
	game.set_physics_process(false)
	for employee in game.Crew.EMPLOYEES:
		game.employee = employee
		for mode in ["easy","normal","hard"]: exercise(game,mode,spec)
	game.queue_free()
	await create_timer(.5).timeout
	print(JSON.stringify({"cases":cases,"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
