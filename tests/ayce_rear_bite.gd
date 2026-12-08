extends SceneTree
const Ride = preload("res://scripts/level_two_ride.gd")
const Boss = preload("res://scripts/ride_ayce.gd")
const TIMES := [.45,1.20,1.95,2.70]
const EDGES := [80.0,170.0,260.0,350.0]
class Sound extends "res://scripts/level_two_ride_audio.gd":
	var crunches := 0
	func play_ayce_crunch() -> void: crunches += 1
	func play_ayce_attack(_attack: String) -> void: pass
	func stop_ayce_sushi() -> void: pass
	func bfp_stop() -> void: pass
class Host extends Node2D:
	var employee := {"id":"tony","max_health":6}
	var difficulty := "normal"
	var health := 6
	var lives := 3
	var run_seed := 1
	var invulnerable := 0.0
	var paused := false
	var life_state := "alive"
	var won := false
	var player := Vector2.ZERO
	var grounded := true
	var velocity := Vector2.ZERO
	var current_aim := Vector2.RIGHT
	func hurt_player(fatal := false) -> void:
		health -= 1
		if fatal or health <= 0: life_state = "dying"
	func play_tone(_pitch: float, _seconds: float) -> void: pass
var failures := []
var checks := 0
var rear_seed := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)
func fixture(hero: String, anchor: float) -> Dictionary:
	var host := Host.new()
	host.employee.id = hero
	host.run_seed = rear_seed
	var ride := Ride.new()
	ride.audio = Sound.new()
	ride.start_wave_three(host,0,false,true)
	ride.position = Vector2(anchor,330)
	ride.boss_entrance.phase = "ready"
	ride.ayce.begin(rear_seed)
	ride.tick(host,1.2,Vector2.ZERO,false)
	check(ride.ayce.attack == "rear-end-buffet" and ride.ayce.phase == "active","Wrong seeded attack entry")
	check(ride.ayce.hazards.is_empty(),"Rear pit existed before first bite")
	return {"host":host,"ride":ride}
func snapshot(ride: RefCounted) -> Array:
	return [ride.ayce.age,ride.ayce.spawned,ride.ayce.hazards.duplicate(true),
		ride.clock,ride.encounter_scroll,ride.boss_entrance.flight_offset,ride.audio.crunches]
func _initialize() -> void:
	for candidate in range(1,1000):
		var boss := Boss.new()
		boss.begin(candidate)
		if boss.attack == "rear-end-buffet":
			rear_seed = candidate
			break
	check(rear_seed != 0,"No rear attack seed found")
	for hero in ["tony","sean"]:
		for hz in [30,60,120,144]:
			timing_case(hero,hz)
			escape_case(hero,hz)
			stationary_case(hero,hz,180,2)
			stationary_case(hero,hz,300,3)
	pause_retry_case()
	print(JSON.stringify({"checks":checks,"failures":failures,"seed":rear_seed}))
	quit(0 if failures.is_empty() else 1)
func timing_case(hero: String, hz: int) -> void:
	var f := fixture(hero,650)
	var ride: RefCounted = f.ride
	var host: Node2D = f.host
	var elapsed := 0.0
	var seen := 0
	var pit_id := ""
	var previous_edge := 0.0
	while ride.ayce.phase == "active" and elapsed < 6:
		ride.tick(host,1.0/hz,Vector2.ZERO,false)
		elapsed += 1.0/hz
		var count: int = ride.ayce.spawned
		check(count <= 4,"More than four bites")
		if count > 0:
			check(ride.ayce.hazards.size() == 1,"Rear bites created multiple pits")
			var pit: Dictionary = ride.ayce.hazards[0]
			var edge: float = pit.rect.end.x
			if seen == 0: pit_id = pit.id
			check(pit.id == pit_id,"Pit identity changed between bites")
			check(pit.rect.position.y <= 246 and pit.rect.end.y >= 414,"Pit did not span all banks/footprints")
			if count != seen:
				check(count == seen+1,"Skipped a bite at ordinary frame rate")
				check(absf(edge-EDGES[count-1]) < .01,"Wrong right edge at bite")
				check(elapsed >= TIMES[count-1]-.000001 and elapsed <= TIMES[count-1]+1.0/hz+.000001,"Bite outside timing tolerance")
			elif ride.ayce.phase == "active": check(edge == previous_edge,"Pit drifted between bites")
			if ride.ayce.phase == "active": check(pit.velocity == Vector2.ZERO,"Active pit was not stationary")
			previous_edge = edge
		seen = count
	check(seen == 4 and ride.audio.crunches == 4,"Missing bite or crunch event")
	check(host.life_state == "alive","Forward anchor was not safe")
	if ride.ayce.hazards.size() == 1:
		var edge: float = ride.ayce.hazards[0].rect.end.x
		ride.tick(host,.1,Vector2.ZERO,false)
		check(absf(ride.ayce.hazards[0].rect.end.x-(edge-56)) < .01,"Pit did not retreat on recovery")
	host.free()
func escape_case(hero: String, hz: int) -> void:
	var f := fixture(hero,180)
	for frame in hz*3:
		# React a quarter-second after bite two; no jump or damage immunity is used.
		var steering := Vector2.RIGHT if float(frame)/hz >= 1.45 else Vector2.ZERO
		f.ride.tick(f.host,1.0/hz,steering,false)
		check(f.host.life_state == "alive","Delayed forward escape failed")
	check(f.ride.position.x+f.ride.boss_entrance.flight_offset.x >= 395,"Escape did not reach full support")
	f.host.free()
func stationary_case(hero: String, hz: int, anchor: float, fatal_index: int) -> void:
	var f := fixture(hero,anchor)
	var elapsed := 0.0
	while f.host.life_state == "alive" and elapsed < 4:
		f.ride.tick(f.host,1.0/hz,Vector2.ZERO,false)
		elapsed += 1.0/hz
	check(f.host.life_state == "dying","Stationary rider escaped rear pit")
	check(absf(elapsed-TIMES[fatal_index]) <= 1.0/hz+.00001,"Stationary fall occurred on wrong bite")
	var before := snapshot(f.ride)
	f.ride.tick(f.host,1,Vector2.RIGHT,true)
	check(snapshot(f.ride) == before,"Death advanced rear bite")
	f.host.free()
func pause_retry_case() -> void:
	var f := fixture("sean",650)
	f.ride.tick(f.host,1.19,Vector2.ZERO,false)
	var before := snapshot(f.ride)
	f.host.paused = true
	f.ride.tick(f.host,5,Vector2.RIGHT,true)
	check(snapshot(f.ride) == before,"Pause advanced bite/track/audio")
	f.host.paused = false
	f.ride.tick(f.host,.02,Vector2.ZERO,false)
	check(f.ride.ayce.spawned == 2,"Resume lost second bite")
	f.ride.tick(f.host,1.6,Vector2.ZERO,false)
	var boss: RefCounted = f.ride.ayce
	if boss.hazards.size() == 1:
		var edge: float = boss.hazards[0].rect.end.x
		check(boss.contact(Vector2(edge-13.4,330),0,false) == "","Less than65% overlap caused fall")
		check(boss.contact(Vector2(edge-13.5,330),0,false) == "fall","65% overlap did not cause fall")
		check(boss.contact(Vector2(edge-13.5,330),6,true) == "","Airborne rider fell into pit")
		check(boss.contact(Vector2(edge+45,330),0,false) == "","Supported rim touch caused fall")
	f.ride.start_wave_three(f.host,0,false,true)
	check(f.ride.ayce.hazards.is_empty() and f.ride.ayce.spawned == 0,"Retry retained rear pit")
	f.ride.ayce.begin(f.host.run_seed)
	check(f.ride.ayce.attack == "rear-end-buffet" and f.host.run_seed == rear_seed,"Retry changed seeded selection")
	f.host.free()
