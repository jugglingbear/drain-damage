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
var witnesses := []
var seed_for := {}
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)
func _initialize() -> void:
	for seed_value in range(1,2000):
		var boss := Boss.new()
		boss.begin(seed_value)
		if not seed_for.has(boss.attack): seed_for[boss.attack] = seed_value
		if seed_for.size() == 7: break
	check(seed_for.size() == 7,"Not all seven attacks selectable")
	for attack in Boss.ATTACKS:
		for hz in [30,60,120,144]:
			for anchor: float in [180,300,650]:
				for bank: float in [265,330,395]: run_witness(attack,hz,anchor,bank)
	# Exercise every initial sushi count/layout through later volleys and the next attack.
	for seed_value in [1,2,4,8,9,11]:
		for hz in [30,60,120,144]:
			for anchor: float in [180,300,650]:
				for bank: float in [265,330,395]:
					run_witness("sushi-buffet",hz,anchor,bank,seed_value)
	contact_checks()
	selection_checks()
	intake_lifecycle_checks()
	print(JSON.stringify({"checks":checks,"failures":failures,"witnesses":witnesses,
		"limits":"Model witnesses use hazard information; visual jaw registration and human reaction acceptance require native review. Projected jaw contact is owned by native presentation QA."}))
	quit(0 if failures.is_empty() else 1)
func run_witness(attack: String, hz: int, anchor: float, bank: float, sushi_seed := -1) -> void:
	var host := Host.new()
	var ride := Ride.new()
	ride.position = Vector2(anchor,bank)
	ride.boss_entrance.phase = "ready"
	ride.ayce.begin(seed_for[attack])
	if sushi_seed >= 0: ride.ayce.sushi_rng.seed = sushi_seed ^ 0x53555348
	var start_sequence: int = ride.ayce.sequence
	var hits := []
	var jumps := 0
	var jump_events := []
	var jump_hold := .8
	var seen_hazards := {}
	var previous_phase := ""
	var recovery_seen := false
	for frame in hz*24:
		var boss = ride.ayce
		var suit = ride.boss_entrance
		var point: Vector2 = ride.position+suit.flight_offset
		var goal_bank := point.y
		var steering := Vector2.ZERO
		var press := false
		var short_jump := false
		var sushi_front := INF
		var sushi_lane := ""
		var nearest_short_hole := INF
		var hole_bank := 330.0
		match boss.attack:
			"rear-end-buffet": steering.x = 1 if point.x < 500 else 0
			"sushi-buffet": goal_bank = 395 if boss.bank < 330 else 265
			"tongue-tripwire": goal_bank = 290 if boss.bank < 330 else 370
			"industrial-inhalation":
				steering.x = -1
				goal_bank = 330
		for hazard in boss.hazards:
			var rect: Rect2 = hazard.rect
			var gap := rect.position.x-point.x
			if hazard.kind == "sushi" and rect.end.x >= point.x-45 and rect.position.x < sushi_front:
				sushi_front = rect.position.x
				sushi_lane = hazard.sushi_lane
			if hazard.kind == "debris":
				if rect.position.x < point.x+45 and point.x-rect.end.x < 150 and absf(rect.get_center().y-point.y) < 55:
					press = true
				continue
			if hazard.kind == "nose":
				goal_bank = 395 if rect.get_center().y < 330 else 265
			if rect.end.x < point.x-45: continue
			if hazard.kind == "hole" and rect.size.x < 200 and gap < 700:
				if rect.position.x < nearest_short_hole:
					nearest_short_hole = rect.position.x
					hole_bank = rect.get_center().y
				continue
			if hazard.kind == "hole" and hazard.velocity.x < 0 and gap < 100 and gap > -rect.size.x:
				press = true
				short_jump = rect.size.x < 200
			elif hazard.kind == "tongue" and gap < 230 and gap > -rect.size.x:
				press = true
			elif hazard.kind == "nose" and absf(gap) < 170:
				press = true
		if sushi_lane != "":
			goal_bank = {"far":395.0,"near":265.0,"split":330.0,"full":330.0}[sushi_lane]
			if sushi_lane == "full" and sushi_front-point.x < 190: press = true
		if is_finite(nearest_short_hole): goal_bank = 395 if hole_bank < 330 else 265
		if absf(goal_bank-point.y) > .5: steering.y = clampf((goal_bank-point.y)/(25.0 if sushi_lane != "" else 60.0),-1,1)
		var barrage: bool = boss.attack == "taste-your-fear"
		for h in boss.hazards:
			if h.has("barrage_mask"): barrage = true
		if barrage:
			var route := barrage_controls(boss,point,suit)
			steering = route.steering
			press = route.press
		press = press and suit.jump_age < 0
		if press:
			jumps += 1
			jump_hold = .70 if barrage else (.35 if short_jump else .8)
			jump_events.append({"at":float(frame)/hz,"hazards":boss.hazards.duplicate(true)})
		host.holding = press or (suit.jump_age >= 0 and suit.jump_age < jump_hold and not suit.falling)
		suit.tick(ride,host,1.0/hz,steering,press,false)
		boss.advance(ride,1.0/hz)
		for hazard in boss.hazards:
			if hazard.owner == start_sequence: seen_hazards[hazard.id] = hazard.kind
		var contact: String = boss.contact(ride.position+suit.flight_offset,suit.jump_height,suit.jump_age >= 0)
		if not contact.is_empty() and hits.size() < 3:
			hits.append({"at":float(frame+1)/hz,"phase":boss.phase,"attack":boss.attack,"contact":contact,
				"point":ride.position+suit.flight_offset,"height":suit.jump_height,"jump_age":suit.jump_age,"queued":suit.queued_jump,"hazards":boss.hazards.duplicate(true)})
		if boss.phase == "recover" and previous_phase != "recover":
			recovery_seen = true
			check(not boss.mouth_open,"Recovery retained damage window")
			for h in boss.hazards:
				if h.owner == boss.sequence and h.kind == "nose": check(h.velocity.x > 0,"Nose did not withdraw")
				if h.owner == boss.sequence and boss.attack == "rear-end-buffet": check(h.velocity.x < 0,"Rear pit did not retreat")
		previous_phase = boss.phase
		if boss.sequence > start_sequence and boss.phase == "active": break
	check(recovery_seen,"Attack never recovered: "+attack)
	check(hits.is_empty(),"Escape route contacted hazard: %s %dHz anchor=%s bank=%s" % [attack,hz,anchor,bank])
	check(seen_hazards.size() > 0,"Vacuous witness: no hazards for "+attack)
	if attack == "industrial-inhalation": check(seen_hazards.size() == 6,"Suction witness did not see all six debris")
	witnesses.append({"attack":attack,"sushi_seed":sushi_seed,"hz":hz,"anchor":anchor,"bank":bank,"jumps":jumps,"contacts":hits,"hazards_seen":seen_hazards.size(),"jump_events":jump_events if not hits.is_empty() else []})
	host.free()
func contact_checks() -> void:
	var boss := Boss.new()
	for kind in ["hole","sushi","tongue","nose","debris"]:
		boss.hazards.clear()
		boss.emit_hazard(kind,Rect2(280,310,80,40),Vector2.ZERO,28)
		if kind in ["sushi","debris"]: boss.hazards[0].flight_age = 1
		check(boss.contact(Vector2(320,330),0,false) != "","Missing ground contact: "+kind)
		check(boss.contact(Vector2(320,330),120,true) == "","Full-height jump could not clear: "+kind)
		check(boss.contact(Vector2(500,395),0,false) == "","Remote contact: "+kind)
	boss.hazards.clear()
	boss.emit_hazard("tongue",Rect2(280,330,100,80),Vector2.ZERO,86)
	check(boss.contact(Vector2(320,370),120,true) == "hit","High tongue no longer requires low-bank route")
	check(boss.contact(Vector2(320,290),120,true) == "","Low-bank route crossed high tongue")
func selection_checks() -> void:
	for seed_value in [1,7,42,99,321]:
		var boss := Boss.new()
		var replay := Boss.new()
		boss.begin(seed_value)
		replay.begin(seed_value)
		var previous := ""
		var closed := 0
		for i in 100:
			check(boss.attack == replay.attack,"Seeded replay changed")
			check(boss.attack != previous,"Immediate repeat attack")
			closed = 0 if boss.attack in Boss.WINDOWS else closed+1
			check(closed <= 2,"Unbounded gap between damage opportunities")
			previous = boss.attack
			boss.select_attack()
			replay.select_attack()

func intake_lifecycle_checks() -> void:
	for hz in [30,60,120,144]:
		var ride := Ride.new()
		var boss = ride.ayce
		boss.begin(seed_for["industrial-inhalation"])
		boss.advance(ride,1.2)
		var seen := {}
		var swallowed := {}
		var removed := {}
		var previous := {}
		for frame in hz*6:
			boss.advance(ride,1.0/hz)
			var current := {}
			for h in boss.hazards:
				if h.kind != "debris": continue
				current[h.id] = float(h.flight_age)
				if not seen.has(h.id):
					check(h.flight_age <= 1.0/hz+.00001,"Debris appeared late instead of entering from offscreen")
				seen[h.id] = true
				if h.flight_age >= Boss.INTAKE_RUN:
					swallowed[h.id] = true
					check(boss.contact(h.rect.get_center(),0,false) == "","Mouth-transit debris still dangerous")
			for id in previous:
				if not current.has(id):
					removed[id] = true
					check(previous[id] >= Boss.INTAKE_RUN+Boss.INTAKE_SWALLOW-1.0/hz-.00001,"Debris culled before completing transit")
			previous = current
		check(seen.size() == 6 and swallowed.size() == 6 and removed.size() == 6,
			"Incomplete suction lifecycle "+str([hz,seen.size(),swallowed.size(),removed.size()]))

# Kept local so this audit can run against exports that exclude test resources.
func barrage_controls(boss: RefCounted, point: Vector2, jump: RefCounted) -> Dictionary:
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
