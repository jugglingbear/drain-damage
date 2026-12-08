extends SceneTree
const Encounter = preload("res://scripts/ride_ayce.gd")

class Flight extends RefCounted:
	var flight_offset := Vector2.ZERO
	var jump_age := -1.0
	var jump_duration := 1.5

class Ride extends RefCounted:
	const TRACK_MAX := Vector2(650,400)
	var boss_entrance := Flight.new()
	var position := Vector2(300,330)
	var scroll_speed := 560.0
	var x_speed := 300.0

func _initialize() -> void:
	var all_attacks := {}
	var openings := {}
	var sushi := {}
	for seed_value in 24:
		var ride := Ride.new()
		var encounter := Encounter.new()
		var retry := Encounter.new()
		encounter.begin(seed_value)
		retry.begin(seed_value)
		openings[encounter.attack] = true
		var previous := ""
		var dry := 0
		for frame in 5400:
			encounter.advance(ride,1.0/30)
			retry.advance(ride,1.0/30)
			assert(encounter.attack == retry.attack and encounter.bank == retry.bank)
			if encounter.attack != previous:
				all_attacks[encounter.attack] = true
				dry = 0 if encounter.attack in Encounter.WINDOWS else dry+1
				assert(dry <= 2)
				previous = encounter.attack
			for h in encounter.hazards:
				if h.kind == "sushi": sushi[h.variant] = true
			assert(encounter.hazards.size() <= 14)
	assert(all_attacks.size() == 7 and openings.size() > 1 and sushi.size() == 6)
	var gate := Encounter.new()
	gate.emit_hazard("hole",Rect2(300,200,640,250),Vector2.ZERO)
	assert(gate.contact(Vector2(300,330),0,false) == "")
	assert(gate.contact(Vector2(330,330),0,false) == "fall")
	assert(gate.contact(Vector2(330,330),25,true) == "")
	assert(not gate.record_shot(1))
	gate.mouth_open = true
	assert(gate.record_shot(1) and not gate.record_shot(1))
	assert(gate.max_hits == 12)
	for shot in range(2,13):
		assert(gate.record_shot(shot) and not gate.record_shot(shot))
		assert(gate.hits == shot)
	assert(not gate.record_shot(13))
	for airborne in [false,true]:
		var ride := Ride.new()
		ride.boss_entrance.jump_age = 0.01 if airborne else -1.0
		var bite := Encounter.new()
		bite.attack = "head-on-hunger"
		bite.age = 4.81
		bite.pulse(ride)
		var opening: Rect2 = bite.hazards.front().rect
		assert(opening.size.x == 640.0 and opening.position.y < 260 and opening.end.y > 400)
		if airborne:
			assert(opening.position.x > ride.TRACK_MAX.x+ride.scroll_speed*1.5+45)
	var wire := Encounter.new()
	wire.attack = "tongue-tripwire"
	wire.bank = 275
	wire.age = 2.5
	wire.pulse(Ride.new())
	assert(wire.contact(Vector2(1000,280),0,false) == "hit")
	assert(wire.contact(Vector2(1000,280),85,true) == "")
	assert(wire.contact(Vector2(1000,380),85,true) == "hit")
	print("PASS: 24 retry seeds, seven attacks, bounded mouth windows, six sushi, gap support, distinct releases")
	quit()
