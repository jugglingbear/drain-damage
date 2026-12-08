extends SceneTree
const Boss = preload("res://scripts/ride_ayce.gd")
const Suit = preload("res://scripts/ride_boss_entrance.gd")
class Ride extends RefCounted:
	const TRACK_MAX := Vector2(650,400)
	const TRACK_MIN := Vector2(180,260)
	var bank_speed := 297.5
	var clock := 0.0
	var encounter_scroll := 0.0
	var audio := RefCounted.new()
	func sync_hero(_host: Node2D) -> void: pass
	var scroll_speed := 560.0
	var x_speed := 340.0
	var position := Vector2(300,330)
	var boss_entrance := Suit.new()
class Host extends Node2D:
	var paused := false
	var life_state := "alive"
	var grounded := true
var failures := []
var checks := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)
func volley(seed_value: int) -> RefCounted:
	var boss := Boss.new()
	boss.begin(seed_value)
	boss.attack = "sushi-buffet"
	boss.phase = "active"
	boss.length = 99
	boss.pulse(Ride.new())
	boss.next_spawn = 99
	return boss
func _initialize() -> void:
	var examples := {}
	for seed_value in range(1,201):
		var boss := volley(seed_value)
		var replay := volley(seed_value)
		var previous := ""
		for wave in 12:
			var lane: String = boss.hazards[0].sushi_lane
			var count: int = boss.hazards.size()
			check(count in [2,3],"Invalid volley count")
			check(lane != previous,"Consecutive repeated layout")
			check(boss.hazards == replay.hazards,"Seeded sushi replay changed")
			var key := lane+str(count)
			if wave == 0 and not examples.has(key): examples[key] = seed_value
			for food in boss.hazards:
				check(food.sushi_lane == lane,"Mixed layout labels")
				check(food.rect == Rect2(754,312,56,36),"Wrong mouth spawn or footprint")
			previous = lane
			boss.hazards.clear()
			replay.hazards.clear()
			boss.spit_sushi()
			replay.spit_sushi()
	check(examples.size() == 6,"Missing count/layout combinations")
	for seed_value in examples.values():
		for hz in [30,60,120,144]:
			for anchor: float in [180,300,650]:
				for offset: float in [-.05,0,.05]: run_case(seed_value,hz,anchor,offset)
	var boss := volley(1)
	var h: Dictionary = boss.hazards[0]
	check(boss.contact(h.rect.get_center(),0,false) == "","Mouth blend dealt damage")
	boss.advance(Ride.new(),.25)
	check(h.rect.get_center().x == 782,"Track travel started during mouth blend")
	boss.advance(Ride.new(),.22)
	check(boss.contact(h.rect.get_center(),31,false) == "hit","Food-top boundary lost contact")
	check(boss.contact(h.rect.get_center(),31.1,true) == "","Cleared food still hit")
	print(JSON.stringify({"checks":checks,"failures":failures,"layout_examples":examples}))
	quit(0 if failures.is_empty() else 1)
func run_case(seed_value: int, hz: int, anchor: float, offset: float) -> void:
	var boss := volley(seed_value)
	var ride := Ride.new()
	var suit := Suit.new()
	var lane: String = boss.hazards[0].sushi_lane
	var safe_bank: float = {"far":395.0,"near":265.0,"split":330.0,"full":330.0}[lane]
	var target_bank: float = boss.hazards[0].bank_target
	var trigger_time := maxf(0,.26+(782-anchor-190)/220.0+offset)
	var elapsed := 0.0
	var jumped := false
	var unjumped_hit := false
	for frame in hz*5:
		var dt: float = 1.0/hz
		var press := not jumped and elapsed >= trigger_time-.000001
		if press: jumped = true
		suit.advance_jump(dt,press,true)
		boss.advance(ride,dt)
		elapsed += dt
		if lane != "full":
			check(boss.contact(Vector2(anchor,safe_bank),0,false) == "","Advertised safe bank blocked")
		if boss.contact(Vector2(anchor,target_bank),0,false) == "hit": unjumped_hit = true
		check(boss.contact(Vector2(anchor,target_bank),suit.jump_height,suit.jump_age >= 0) == "",
			"Jump collision "+str([lane,hz,anchor,offset,elapsed]))
		for food in boss.hazards:
			if food.flight_age >= .46:
				check(absf(food.rect.get_center().y-food.bank_target) < .01,"Fan missed target")
	check(unjumped_hit,"Witness never crossed dangerous projectile")
