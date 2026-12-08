extends SceneTree
const Suit = preload("res://scripts/ride_boss_entrance.gd")
const Boss = preload("res://scripts/ride_ayce.gd")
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
	var employee := {"id":"tony"}
	var paused := false
	var life_state := "alive"
	var grounded := true
	var held := true
	func rocket_jump_held() -> bool: return held
var failures := []
var checks := 0
var crossings := []
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)
func _initialize() -> void:
	for hz in [30,60,120,144]:
		for lead: float in [.121,.12,.119,.06,.001]: buffer_case(hz,lead)
		for hero in ["tony","sean"]:
			for anchor: float in [180,300,650]:
				for timing: float in [-.05,0,.05]: gap_case(hero,hz,anchor,timing,true)
				gap_case(hero,hz,anchor,0,false)
	print(JSON.stringify({"checks":checks,"failures":failures,"crossings":crossings}))
	quit(0 if failures.is_empty() else 1)
func buffer_case(hz: int, lead: float) -> void:
	var dt := 1.0/hz
	var jump := Suit.new()
	jump.jump_age = 1
	jump.falling = true
	jump.jump_height = 250*lead*lead
	jump.fall_speed = 0
	jump.advance_jump(dt,true,false)
	var landed := jump.jump_age < 0
	for frame in hz:
		if landed: break
		jump.advance_jump(dt,false,false)
		landed = jump.jump_age < 0
	check(landed and jump.jump_height == 0,"Landing support step was skipped")
	var pit := Boss.new()
	pit.emit_hazard("hole",Rect2(0,205,640,250),Vector2.ZERO)
	check(pit.contact(Vector2(300,330),jump.jump_height,jump.jump_age >= 0) == "fall",
		"Queued jump bypassed unsupported landing contact")
	jump.advance_jump(dt,false,false)
	check((jump.jump_age >= 0) == (lead <= .12),"Buffer boundary failed "+str([hz,lead]))
	if lead <= .12:
		var apex := jump.jump_height
		for frame in hz:
			jump.advance_jump(dt,false,false)
			apex = maxf(apex,jump.jump_height)
		check(apex > 38 and apex < 40,"Released buffered tap was not a meaningful hop")
		check(jump.jump_age < 0,"Buffered tap repeated")
	jump.reset()
	for frame in hz*3: jump.advance_jump(dt,frame == 0,true)
	check(jump.jump_age < 0,"Held input automatically repeated")
	jump.advance_jump(dt,true,true)
	check(jump.jump_age >= 0,"Fresh grounded press ignored")
	var paused_host := Host.new()
	var paused_ride := Ride.new()
	paused_ride.boss_entrance = jump
	jump.phase = "ready"
	paused_host.paused = true
	var flight_before := [jump.jump_height,jump.jump_age,jump.queued_jump]
	jump.tick(paused_ride,paused_host,.5,Vector2.ZERO,true,false)
	check(flight_before == [jump.jump_height,jump.jump_age,jump.queued_jump],"Paused airborne input changed jump")
	paused_host.free()
	jump.queued_jump = true
	jump.reset()
	check(not jump.queued_jump,"Reset retained queued jump")
func gap_case(hero: String, hz: int, anchor: float, timing: float, jumping: bool) -> void:
	var host := Host.new()
	host.employee.id = hero
	var ride := Ride.new()
	ride.position.x = anchor
	var jump = ride.boss_entrance
	jump.phase = "ready"
	var boss = ride.ayce
	boss.attack = "head-on-hunger"
	boss.phase = "active"
	boss.length = 99
	boss.age = 4.8
	boss.pulse(ride)
	boss.next_spawn = 99
	check(boss.hazards.size() == 1 and boss.hazards[0].rect.size.x == 640,"Not actual Head-on gap")
	var initial: Rect2 = boss.hazards[0].rect
	var trigger := (initial.position.x-anchor-100)/560.0+timing
	var pressed := false
	var hit := false
	var danger_frames := 0
	var landed := false
	for frame in hz*4:
		var dt := 1.0/hz
		var press := jumping and not pressed and float(frame)/hz >= trigger
		if press: pressed = true
		var was_airborne: bool = jump.jump_age >= 0
		host.held = jumping
		ride.boss_entrance.tick(ride,host,dt,Vector2.ZERO,press,false)
		boss.advance(ride,dt)
		var collision: String = boss.contact(ride.position,jump.jump_height,jump.jump_age >= 0)
		if collision != "": hit = true
		if boss.contact(ride.position,0,false) == "fall": danger_frames += 1
		if was_airborne and jump.jump_age < 0: landed = true
	check(danger_frames > 0,"Gap witness never encountered opening")
	check(hit != jumping,"Head-on clearance failed "+str([hero,hz,anchor,timing,jumping]))
	if jumping: check(landed and jump.jump_height == 0,"Hover landing not restored")
	var before := [jump.jump_height,jump.jump_age,ride.encounter_scroll]
	host.paused = true
	jump.tick(ride,host,.5,Vector2.RIGHT,true,false)
	check(before == [jump.jump_height,jump.jump_age,ride.encounter_scroll],"Pause advanced jump/travel")
	crossings.append({"hero":hero,"hz":hz,"anchor":anchor,"timing":timing,"jump":jumping,"hit":hit})
	host.free()
