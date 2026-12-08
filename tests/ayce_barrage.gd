extends SceneTree
const Boss = preload("res://scripts/ride_ayce.gd")
const Suit = preload("res://scripts/ride_boss_entrance.gd")
class Ride extends RefCounted:
	const TRACK_MIN := Vector2(180,260)
	const TRACK_MAX := Vector2(650,400)
	var position := Vector2(300,330)
	var clock := 0.0
	var encounter_scroll := 0.0
	var scroll_speed := 560.0
	var x_speed := 340.0
	var bank_speed := 297.5
	var audio := RefCounted.new()
	var boss_entrance := Suit.new()
	var ayce := Boss.new()
	func sync_hero(_host: Node2D) -> void: pass
class Host extends Node2D:
	var paused := false
	var life_state := "alive"
	var grounded := true
	var holding := false
	func rocket_jump_held() -> bool: return holding
var checks := 0
var failures := []
var routes := []
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)
static func controls(boss: RefCounted, point: Vector2, jump: RefCounted) -> Dictionary:
	var nearest := INF
	var mask := 0
	for h in boss.hazards:
		if not h.has("barrage_mask") or not h.heavy or h.rect.end.x < point.x-45: continue
		if h.rect.position.x < nearest:
			nearest = h.rect.position.x
			mask = int(h.barrage_mask)
		elif is_equal_approx(h.rect.position.x,nearest): mask |= int(h.barrage_mask)
	# Fixed-bank witness: a deliberate held jump clears each heavy/light pair.
	var press := mask != 0 and nearest-point.x < 120
	if mask == 0:
		for h in boss.hazards:
			if h.kind == "float" and h.rect.end.x >= point.x-45 and h.rect.position.x-point.x < 120:
				if absf(h.rect.get_center().y-point.y) < 35: press = true
	press = press and jump.jump_age < 0
	return {"steering":Vector2.ZERO,"press":press,
		"hold":press or (jump.jump_age >= 0 and jump.thrust_age < .70 and not jump.falling)}
func _initialize() -> void:
	for seed_value in [1,7,42,99,321,158]:
		for hz in [30,60,120,144]:
			for anchor: float in [180,300,650]:
				for bank: float in [265,330,395]:
					for airborne in [false,true]: run_route(seed_value,hz,anchor,bank,airborne)
	schedule_checks()
	print(JSON.stringify({"checks":checks,"failures":failures,"routes":routes}))
	quit(0 if failures.is_empty() else 1)
func run_route(seed_value: int, hz: int, anchor: float, bank: float, airborne: bool) -> void:
	var ride := Ride.new()
	var host := Host.new()
	ride.position = Vector2(anchor,bank)
	var boss = ride.ayce
	boss.begin(seed_value)
	# Select through the real seeded attack scheduler so pattern initialization is exercised.
	for attempt in 100:
		if boss.attack == "taste-your-fear": break
		boss.select_attack()
	var jump = ride.boss_entrance
	jump.phase = "ready"
	if airborne:
		boss.phase = "active"
		boss.age = 0
		boss.length = 10
		jump.advance_jump(.05,true,true)
	var first_sequence: int = boss.sequence
	var masks := {}
	var seen := {}
	var hit := ""
	var jumps := 0
	for frame in hz*24:
		var input := controls(boss,ride.position+jump.flight_offset,jump)
		host.holding = input.hold
		if input.press: jumps += 1
		jump.tick(ride,host,1.0/hz,input.steering,input.press,false)
		boss.advance(ride,1.0/hz)
		for h in boss.hazards:
			if h.owner != first_sequence or not h.has("barrage_mask"): continue
			seen[h.id] = true
			if h.heavy:
				var column_mask := int(h.barrage_mask)
				for sibling in boss.hazards:
					if sibling.has("barrage_mask") and sibling.heavy and is_equal_approx(sibling.flight_age,h.flight_age):
						column_mask |= int(sibling.barrage_mask)
				masks[column_mask] = true
		var contact: String = boss.contact(ride.position+jump.flight_offset,jump.jump_height,jump.jump_age >= 0)
		if contact != "" and hit == "": hit = str([frame/float(hz),contact,ride.position+jump.flight_offset,jump.jump_height])
		if boss.sequence != first_sequence: break
	check(boss.barrage_impacts == 14,"Barrage did not land all fourteen columns")
	check(masks.size() == 7,"Missing seven patterns "+str([seed_value,masks.keys()]))
	check(seen.size() >= 14,"Vacuous barrage witness")
	check(jumps > 0,"Full-width column bypassed without jump")
	check(hit == "","Route contact "+str([seed_value,hz,anchor,bank,hit]))
	routes.append({"seed":seed_value,"airborne":airborne,"hz":hz,"anchor":anchor,"bank":bank,"hit":hit,"jumps":jumps})
	host.free()

func schedule_checks() -> void:
	var barrage := preload("res://scripts/ayce_barrage.gd")
	for seed_value in range(1,201):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var sequence: Array[int] = barrage.schedule(rng)
		check(sequence.size() == 14,"Wrong barrage column count")
		var heavy := []
		for i in range(0,14,2):
			heavy.append(sequence[i])
			check(sequence[i+1] in [1,2,4],"Light column is not a single bank")
			for neighbor in [i,i+2]:
				if neighbor < 14 and (7 ^ sequence[neighbor]) in [1,2,4]:
					check(sequence[i+1] != (7 ^ sequence[neighbor]),"Light blocks sole heavy escape lane")
		heavy.sort()
		check(heavy == [1,2,3,4,5,6,7],"Heavy patterns missing or repeated")
	for mask in range(1,8):
		var boss := Boss.new()
		boss.barrage_columns = [mask]
		boss.spawned = 0
		barrage.launch(boss)
		for h in boss.hazards:
			check(boss.contact(h.rect.get_center(),0,false) == "","Incoming marker has contact")
			barrage.advance(boss,h,560,.65)
			check(h.kind == "hole","Heavy impact failed to make hole")
			check(boss.contact(h.rect.get_center(),0,false) == "fall","Grounded heavy impact harmless")
			check(boss.contact(h.rect.get_center(),120,true) == "","Jump cannot clear heavy impact")
			var x: float = h.rect.position.x
			barrage.advance(boss,h,560,.1)
			check(is_equal_approx(h.rect.position.x,x-56),"Impacted hole did not follow track")
	for mask in [1,2,4]:
		var boss := Boss.new()
		boss.barrage_columns = [7,mask]
		boss.spawned = 1
		barrage.launch(boss)
		var h: Dictionary = boss.hazards[0]
		check(boss.contact(h.rect.get_center(),0,false) == "","Incoming light has contact")
		barrage.advance(boss,h,560,.65)
		check(h.kind == "float","Light impact made a hole")
		check(boss.contact(h.rect.get_center(),0,false) == "hit","Light contact not ordinary damage")
		check(boss.contact(h.rect.get_center(),18,true) == "hit","Light clearance boundary changed")
		check(boss.contact(h.rect.get_center(),18.1,true) == "","Jump did not clear light object")
