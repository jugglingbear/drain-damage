extends SceneTree
class Ride extends "res://scripts/level_two_ride.gd":
	# This suite isolates movement/cinematic lifecycle; encounter damage has separate integration tests.
	func advance_ayce(_host: Node2D, _dt: float) -> void: pass
const Entrance = preload("res://scripts/ride_boss_entrance.gd")
class TestAudio extends "res://scripts/level_two_ride_audio.gd":
	var howls := 0
	func play_boss_howl() -> void: howls += 1
	func play(_event: String) -> void: pass
	func stop() -> void: pass
class Host extends Node2D:
	var employee := {"id":"sean","max_health":6}
	var difficulty := "normal"
	var health := 6
	var lives := 3
	var run_seed := 42
	var invulnerable := 0.0
	var paused := false
	var life_state := "alive"
	var won := false
	var player := Vector2.ZERO
	var grounded := true
	var velocity := Vector2.ZERO
	var current_aim := Vector2.RIGHT
	func play_tone(_pitch: float, _seconds: float) -> void: pass
	func hurt_player(_fatal := false) -> void: health -= 1
var failures: Array = []
var cases := 0
func _initialize() -> void: call_deferred("checks")
func require(value: bool, message: String) -> void:
	if not value: failures.append(message)
func snapshot(ride: RefCounted) -> Array:
	return [ride.clock,ride.encounter_scroll,ride.position,ride.jump_age,ride.render_height,
		ride.boss_entrance.phase,ride.boss_entrance.age,ride.boss_entrance.total_age]
func run_case(hero: String, hz: int, anchor: float) -> void:
	var host := Host.new()
	host.employee.id = hero
	var ride := Ride.new()
	var sound := TestAudio.new()
	ride.audio = sound
	ride.start_wave_three(host,0,false,true)
	ride.position.x = anchor
	ride.encounter_scroll = float(ride.definition.world_finish)-300
	ride.clock = ride.encounter_scroll/ride.scroll_speed
	ride.encounter_clock = ride.clock
	ride.tick(host,1.0/hz,Vector2.ZERO,false)
	require(ride.boss_entrance.phase == "clear" and not host.won and not ride.complete,"Full-wave finish did not enter clear travel")
	var start_scroll: float = ride.encounter_scroll
	var start_position: Vector2 = ride.position
	for frame in hz*3-1:
		ride.tick(host,1.0/hz,Vector2(-0.2,0.5),frame == 0)
	require(ride.boss_entrance.phase == "clear" and sound.howls == 0,"Howl started before three full seconds")
	require(ride.position != start_position and ride.events.has("jump"),"Clear travel lost steering or jump")
	ride.tick(host,1.0/hz,Vector2.ZERO,false)
	require(ride.boss_entrance.phase == "howl" and sound.howls == 1,"Three-second boundary did not start exactly one howl")
	require(absf(ride.encounter_scroll-start_scroll-1680) < 0.01,"Clear travel did not cover three full seconds")
	for wanted in ["howl","zoom","crawl","reveal","ready"]:
		require(ride.boss_entrance.phase == wanted,"Wrong entrance phase: "+wanted)
		var before := snapshot(ride)
		host.paused = true
		ride.tick(host,0.5,Vector2.ONE,true)
		require(snapshot(ride) == before,"Pause advanced "+wanted)
		host.paused = false
		var simulation: Array = snapshot(ride).slice(0,5)
		var duration: float = 0.5 if wanted == "ready" else ride.boss_entrance.duration()
		for frame in ceili(duration*hz): ride.tick(host,1.0/hz,Vector2.ONE,true)
		if wanted not in ["howl","ready"]: require(snapshot(ride).slice(0,5) == simulation,"Frozen gameplay moved during "+wanted)
	require(ride.boss_entrance.hover_intent.is_equal_approx(Vector2.ONE.normalized()),"Hover did not follow diagonal input")
	var flight: Vector2 = ride.boss_entrance.flight_offset
	require(flight.length_squared() > 0 or ride.position.is_equal_approx(ride.TRACK_MAX),"Diagonal input stalled inside track")
	host.paused = true
	ride.tick(host,.5,Vector2.LEFT,false)
	require(ride.boss_entrance.flight_offset == flight,"Paused flyer moved")
	require(ride.boss_entrance.hover_intent.is_equal_approx(Vector2.ONE.normalized()),"Pause changed hover direction")
	host.paused = false
	for direction in [Vector2.ONE,-Vector2.ONE,Vector2(1,-1),Vector2(-1,1)]:
		for frame in 6*hz: ride.tick(host,1.0/hz,direction,false)
		var corner := Vector2(650 if direction.x > 0 else 180,400 if direction.y > 0 else 260)
		require((ride.position+ride.boss_entrance.flight_offset).is_equal_approx(corner),"Flyer missed board corner")
	for frame in hz: ride.tick(host,1.0/hz,Vector2.ZERO,false)
	var stopped: Vector2 = ride.boss_entrance.flight_offset
	ride.tick(host,.5,Vector2.ZERO,false)
	require(ride.boss_entrance.flight_offset == stopped,"Released flyer drifted")
	require(sound.howls == 1 and host.health == 6 and host.lives == 3 and host.run_seed == 42,"Entrance changed stock/seed or repeated howl")
	require(not host.won and not ride.complete,"Entrance incorrectly completed the level")
	ride.start_wave_three(host,0,false,true)
	require(ride.boss_entrance.flight_offset == Vector2.ZERO,"Fresh wave retained flight offset")
	require(ride.boss_entrance.phase == "" and not ride.boss_entrance.howl_played and ride.boss_entrance.hover_intent == Vector2.ZERO,"Fresh wave retained entrance")
	cases += 1
	host.free()
func checks() -> void:
	run_boundaries()
	for hero in ["sean","tony"]:
		for hz in [30,60,120]:
			for anchor in [180.0,300.0,650.0]: run_case(hero,hz,anchor)
	print(JSON.stringify({"cases":cases,"failures":failures}))
	quit(0 if failures.is_empty() else 1)

func run_boundaries() -> void:
	var host := Host.new()
	var ride := Ride.new()
	var sound := TestAudio.new()
	ride.audio = sound
	ride.start_wave_three(host,0,false,true)
	ride.boss_entrance.stage(ride,host)
	var before := snapshot(ride)
	host.paused = true
	ride.tick(host,5,Vector2.ONE,true,true)
	require(snapshot(ride) == before and sound.howls == 0,"Paused clear travel advanced")
	host.paused = false
	ride.tick(host,3,Vector2.ZERO,false)
	ride.tick(host,1.1,Vector2.ZERO,false)
	ride.tick(host,0.1,Vector2.ZERO,true,true)
	require(ride.boss_entrance.phase == "zoom" and ride.jump_age > 0,"Freeze did not retain airborne pose")
	var pose := snapshot(ride).slice(0,5)
	var effects: Array = ride.fidget.effects.duplicate(true)
	for frame in 180:
		ride.tick(host,1.0/60,Vector2.ONE,true,true)
		require(not ride.sample_super(host,true),"Held super escaped frozen input gate")
	require(snapshot(ride).slice(0,5) == pose and ride.fidget.effects == effects,"Frozen input moved pose or effects")
	host.life_state = "dying"
	before = snapshot(ride)
	ride.tick(host,5,Vector2.ONE,true,true)
	require(snapshot(ride) == before,"Death advanced entrance")
	host.life_state = "alive"
	ride.boss_entrance.reset()
	ride.boss_entrance.stage(ride,host)
	var clock_before: float = ride.clock
	ride.tick(host,20,Vector2.ZERO,false)
	require(ride.boss_entrance.phase == "ready" and sound.howls == 2,"Large delta lost phase transitions")
	require(absf(ride.clock-clock_before-13.8) < 0.001,"Large delta lost resumed ready travel")
	cases += 1
	host.free()
