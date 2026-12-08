extends SceneTree
const Ayce = preload("res://scripts/ride_ayce.gd")
const Mouth = preload("res://scripts/ayce_mouth.gd")
class Sound extends RefCounted:
	func bfp_charge_start() -> void: pass
	func bfp_release(_charged: bool) -> void: pass
	func bfp_stop() -> void: pass
class Suit extends RefCounted:
	var jump_age := -1.0
	var jump_duration := 1.5
	var flight_offset := Vector2.ZERO
class Ride extends RefCounted:
	const TRACK_MAX := Vector2(650,400)
	var scroll_speed := 560.0
	var x_speed := 340.0
	var position := Vector2(300,330)
	var boss_entrance := Suit.new()
var results := []
func _initialize() -> void:
	var original := FileAccess.get_file_as_string("res://scripts/ride_bfp.gd")
	for seconds: float in [2.0,2.5,3.0]:
		# Change only this isolated candidate's charge constant; never edit the live weapon.
		var script := GDScript.new()
		script.source_code = original.replace("const CHARGE_SECONDS := 2.0","const CHARGE_SECONDS := "+str(seconds))
		assert(script.reload() == OK)
		for reaction: float in [.25,.5,.75,1.0,1.25]:
			for hz in [30,60,120,144]: run_case(script,seconds,reaction,hz)
	print(JSON.stringify({"results":results,"live_charge_seconds":preload("res://scripts/ride_bfp.gd").CHARGE_SECONDS,"scope":"Actual attack-loop and beam travel timing; synthetic fixed muzzle and perfect target tracking, not native movement/dodge acceptance"}))
	quit()
func run_case(script: GDScript, seconds: float, reaction: float, hz: int) -> void:
	var totals := {}
	for seed_value in [1,7,42,99]:
		var encounter := Ayce.new()
		var ride := Ride.new()
		var gun = script.new()
		var sound := Sound.new()
		encounter.begin(seed_value)
		var previous_window := false
		var window_age := 0.0
		var fired := false
		var counted := false
		for frame in hz*130:
			var dt: float = 1.0/hz
			encounter.advance(ride,dt)
			if encounter.mouth_open and not previous_window:
				window_age = 0
				fired = false
				counted = false
				gun.reset()
				if not totals.has(encounter.attack): totals[encounter.attack] = {"windows":0,"hits":0,"minimum_margin":INF}
				totals[encounter.attack].windows += 1
			if encounter.mouth_open:
				window_age += dt
				var hold: bool = window_age >= reaction and not fired and gun.charge < seconds-.000001
				if gun.held and not hold: fired = true
				gun.tick(dt,hold,sound)
				var target: Vector2 = encounter.head_rect.position+Vector2(300,725)/Mouth.SOURCE_SIZE*encounter.head_rect.size
				var muzzle := Vector2(300,330)
				# Isolate charging/travel from tracking skill; native steering/jump follow separately.
				var direction := (target-muzzle).normalized()
				var reach: float = (960.0-muzzle.x)/direction.x*gun.reach()
				if gun.effect == "beam" and not counted and not Mouth.entry(muzzle,muzzle+direction*reach,encounter.head_rect).is_empty():
					counted = true
					totals[encounter.attack].hits += 1
					var end := 4.1 if encounter.attack == "head-on-hunger" else 5.4
					totals[encounter.attack].minimum_margin = minf(totals[encounter.attack].minimum_margin,end-encounter.age)
			previous_window = encounter.mouth_open
			if frame >= hz*120 and not encounter.mouth_open: break
	for row in totals.values():
		if is_inf(row.minimum_margin): row.minimum_margin = null
	results.append({"charge":seconds,"reaction":reaction,"hz":hz,"attacks":totals})
