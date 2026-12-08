extends SceneTree
const Cannon = preload("res://scripts/ride_bfp.gd")
const BossEntrance = preload("res://scripts/ride_boss_entrance.gd")

class Audio extends RefCounted:
	func bfp_charge_start() -> void: pass
	func bfp_release(_charged: bool) -> void: pass
	func bfp_stop() -> void: pass

class Ride extends RefCounted:
	const TRACK_MIN := Vector2(-1000,-1000)
	const TRACK_MAX := Vector2(1000,1000)
	var clock := 0.0
	var encounter_scroll := 0.0
	var scroll_speed := 560.0
	var x_speed := 340.0
	var bank_speed := 297.5
	var position := Vector2.ZERO
	var audio := Audio.new()
	func sync_hero(_host: Node2D) -> void: pass

const CannonView = preload("res://scripts/ride_bfp_view.gd")
var failures: Array[String] = []
var checks := 0
func require(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)
func _initialize() -> void: call_deferred("run_checks")
func clear_inputs() -> void:
	for action in ["left","right","move_up","move_down","aim_left","aim_right","aim_up","aim_down","shoot","plant_aim","aim_up_left_stationary","aim_up_right_stationary"]:
		Input.action_release(action)
func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
func run_checks() -> void:
	var game = load("res://scripts/game.gd").new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	clear_inputs()
	key(KEY_W,true)
	require(game.movement_input().is_equal_approx(Vector2.UP),"W did not move up")
	require(game.independent_aim_input() == Vector2.ZERO,"W changed aim")
	key(KEY_W,false)
	key(KEY_LEFT,true)
	require(game.movement_input() == Vector2.ZERO,"Arrow key moved hero")
	require(game.independent_aim_input().is_equal_approx(Vector2.LEFT),"Left arrow did not aim left")
	key(KEY_LEFT,false)
	for action in ["aim_left","aim_right","aim_up","aim_down"]:
		var axes := []
		for event in InputMap.action_get_events(action):
			if event is InputEventJoypadMotion: axes.append(event.axis)
		require(axes.size() == 1 and axes[0] in [JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y],"Aim action uses wrong stick: "+action)
	for person in game.Crew.EMPLOYEES:
		game.employee = person
		game.reset_game()
		game.player = Vector2(800,394)
		game.grounded = true
		clear_inputs()
		Input.action_press("right")
		Input.action_press("aim_left")
		game.step_player(0.02)
		require(game.velocity.x > 0 and game.facing == 1 and game.current_aim == Vector2.RIGHT,"Right stick changed Level1 movement aim: "+person.id)
		Input.action_press("aim_up")
		game.step_player(0)
		require(game.current_aim == Vector2.RIGHT,"Right-stick diagonal affected Level1")
		clear_inputs()
		Input.action_press("right",0.8)
		Input.action_press("move_up",0.4)
		game.step_player(0)
		require(game.current_aim.is_equal_approx(Vector2(1,-1).normalized()),"Movement aim must use discrete sectors")
		clear_inputs()
		game.step_player(0)
		require(game.current_aim == Vector2.RIGHT,"Neutral Level1 input must return forward")
		Input.action_press("aim_up_left_stationary")
		Input.action_press("right")
		game.step_player(0.02)
		require(game.velocity.x == 0 and game.current_aim.is_equal_approx(Vector2(-1,-1).normalized()),"Bumper must override moving stick")
		clear_inputs()
		game.step_player(0)
		require(game.current_aim == Vector2.LEFT,"Released left bumper must face forward left")
		var entrance := BossEntrance.new()
		entrance.phase = "ready"
		var ride := Ride.new()
		game.paused = false
		game.life_state = "alive"
		Input.action_press("right")
		Input.action_press("aim_left",0.8)
		Input.action_press("aim_up",0.4)
		var expected := Vector2(1,-1).normalized()
		entrance.tick(ride,game,1.0/60,game.movement_input(),false,false)
		require(entrance.cannon.direction.y < 0 and entrance.cannon.direction.angle() > -PI/4,"Boss aim must begin turning without snapping")
		for frame in 59: entrance.tick(ride,game,1.0/60,game.movement_input(),false,false)
		require(entrance.cannon.direction.is_equal_approx(expected),"Boss right-stick input must settle at cone edge")
		require(entrance.flight_offset.x > 0,"Boss movement must remain independent from opposite aim")
		Input.action_release("aim_left")
		Input.action_release("aim_up")
		entrance.tick(ride,game,1.0/60,game.movement_input(),false,false)
		for frame in 59: entrance.tick(ride,game,1.0/60,game.movement_input(),false,false)
		require(entrance.cannon.direction == Vector2.RIGHT,"Boss neutral aim must settle horizontal")
		Input.action_press("aim_right",0.8)
		Input.action_press("aim_up",0.4)
		for frame in 181: entrance.tick(ride,game,1.0/60,game.movement_input(),false,true)
		require(entrance.cannon.charge == 3 and entrance.cannon.direction.is_equal_approx(Vector2(.8,-.4).normalized()),"Charging must preserve valid analog angle")
		Input.action_release("aim_right")
		entrance.tick(ride,game,1.0/60,game.movement_input(),false,false)
		require(entrance.cannon.effect == "beam" and absf(entrance.cannon.direction.angle()) <= PI/4,"Fired beam must remain inside cone")
		for frame in 45: entrance.tick(ride,game,1.0/60,game.movement_input(),false,false)
		require(entrance.cannon.direction.is_equal_approx(expected),"Live beam must turn to upper cone edge")
		Input.action_release("aim_up")
		entrance.tick(ride,game,1.0/60,game.movement_input(),false,false)
		for frame in 59: entrance.tick(ride,game,1.0/60,game.movement_input(),false,false)
		require(entrance.cannon.effect == "beam" and entrance.cannon.direction == Vector2.RIGHT,"Released aim must smoothly center live beam")
	clear_inputs()
	var gun := Cannon.new()
	var bounds := Rect2(0,0,960,540)
	for aim in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN,Vector2(-1,-1).normalized(),Vector2(1,1).normalized()]:
		gun.aim(aim)
		gun.aim(Vector2.ZERO)
		require(gun.direction == Vector2.RIGHT,"BFP neutral must default forward")
		var start := Vector2(480,270)
		var reach := CannonView.viewport_reach(start,aim,bounds)
		var end: Vector2 = start+aim*reach
		require(reach > 0 and is_finite(reach),"Invalid BFP reach")
		require(is_equal_approx(end.x,0) or is_equal_approx(end.x,960) or is_equal_approx(end.y,0) or is_equal_approx(end.y,540),"BFP did not reach viewport edge")
	gun.reset()
	require(gun.direction == Vector2.RIGHT,"Reset retained old BFP aim")
	game.queue_free()
	await process_frame
	print(JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
