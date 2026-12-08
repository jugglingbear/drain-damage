extends SceneTree
class Ride extends "res://scripts/level_two_ride.gd":
	# This suite isolates movement/cinematic lifecycle; encounter damage has separate integration tests.
	func advance_ayce(_host: Node2D, _dt: float) -> void: pass
class TestAudio extends "res://scripts/level_two_ride_audio.gd":
	func bfp_charge_start() -> void: pass
	func bfp_release(_charged: bool) -> void: pass
	func bfp_stop() -> void: pass
class Host extends Node2D:
	var employee := {"id":"tony","max_health":4}
	var difficulty := "normal"
	var run_seed := 42
	var paused := false
	var life_state := "alive"
	var won := false
	var player := Vector2.ZERO
	var grounded := true
	var velocity := Vector2.ZERO
	var current_aim := Vector2.RIGHT
	var jump_held := true
	func rocket_jump_held() -> bool: return jump_held
	func independent_aim_input() -> Vector2: return Vector2.UP
var failures := []
var checks := 0
var distances := []
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)
func _initialize() -> void:
	for hero in ["tony","sean"]:
		for hz in [30,60,120,144]:
			for anchor in [180.0,300.0,650.0]:
				for forward in [false,true]: run_case(hero,hz,anchor,forward)
	print(JSON.stringify({"checks":checks,"failures":failures,"world_distances":distances}))
	quit(0 if failures.is_empty() else 1)
func run_case(hero: String, hz: int, anchor: float, forward: bool) -> void:
	var host := Host.new()
	host.employee.id = hero
	var ride := Ride.new()
	ride.audio = TestAudio.new()
	ride.start_wave_three(host,0,false,true)
	ride.boss_entrance.stage(ride,host)
	var jump = ride.boss_entrance
	jump.phase = "ready"
	ride.position = Vector2(anchor,330)
	var initial: float = ride.encounter_scroll+anchor
	var gap := 960.0 if forward and anchor <= 300 else 640.0
	# Thirty units of intact track after the entire90px footprint at takeoff.
	var near_rim := initial+75.0
	var far_rim := near_rim+gap
	var max_height := 0.0
	for frame in int(hz*1.5):
		ride.tick(host,1.0/hz,Vector2.RIGHT if forward else Vector2.ZERO,frame == 0 or frame == hz/2,frame < hz)
		var center: float = ride.encounter_scroll+ride.position.x+jump.flight_offset.x
		var overlap := maxf(0.0,minf(center+45,far_rim)-maxf(center-45,near_rim))/90.0
		if overlap >= .65: check(jump.jump_height > 5.0,"Unsafe gap crossing: "+str([hero,hz,anchor,forward,frame]))
		if jump.jump_age >= 0:
			check(jump.jet_boost == (0.0 if jump.falling else 1.0),"Wrong thrust flare")
			check(jump.jet_exhaust == (0.0 if jump.falling else 1.0),"Descent did not cut propellant")
		max_height = maxf(max_height,jump.jump_height)
		if frame == hz/2:
			var before := [jump.jump_age,jump.jump_height,ride.clock,ride.encounter_scroll,jump.cannon.age]
			host.paused = true
			ride.tick(host,1.0,Vector2.RIGHT,true,true)
			check(before == [jump.jump_age,jump.jump_height,ride.clock,ride.encounter_scroll,jump.cannon.age],"Pause advanced jump/scroll/weapon")
			host.paused = false
	var end: float = ride.encounter_scroll+ride.position.x+jump.flight_offset.x
	check(end-45 >= far_rim+20,"Landing lacked whole-footprint support and20px margin")
	check(jump.jump_age < 0 and jump.jump_height == 0 and jump.jet_boost == 0 and host.grounded,"Did not return to hover")
	check(absf(max_height-120) < .1,"Wrong apex")
	check(absf(ride.encounter_scroll-initial+anchor-840) < .01,"Wrong track travel")
	check(jump.cannon.direction.y < 0,"Jump blocked independent aiming")
	if not forward: check(end-initial < 960+90,"Neutral jump unexpectedly certified three blocks")
	distances.append({"hero":hero,"hz":hz,"anchor":anchor,"forward":forward,"distance":end-initial,"gap":gap})
	jump.reset()
	check(jump.jump_age < 0 and jump.jump_height == 0 and jump.jet_boost == 0,"Reset retained boost")
	host.free()
