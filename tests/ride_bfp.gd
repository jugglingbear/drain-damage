extends SceneTree
const Weapon = preload("res://scripts/ride_bfp.gd")

class Audio extends RefCounted:
	var releases: Array[bool] = []
	var stops := 0
	var starts := 0
	func bfp_charge_start() -> void: starts += 1
	func bfp_release(charged: bool) -> void: releases.append(charged)
	func bfp_stop() -> void: stops += 1

var errors: Array[String] = []
func check(ok: bool, message: String) -> void:
	if not ok: errors.append(message)

func _initialize() -> void:
	var aim_gun := Weapon.new()
	for degrees in range(-180,181):
		var input := Vector2.from_angle(deg_to_rad(degrees))
		aim_gun.aim(input)
		aim_gun.advance_aim(2.0)
		check(aim_gun.direction.x > 0 and absf(aim_gun.direction.angle()) <= PI/4+.000001,"Aim escaped forward cone")
		check(is_equal_approx(aim_gun.direction.length(),1.0),"Aim lost normalization")
		if abs(degrees) <= 45: check(aim_gun.direction.is_equal_approx(input),"Valid analog angle changed")
	for pair in [[Vector2.UP,Vector2(1,-1)],[Vector2.DOWN,Vector2(1,1)],
		[Vector2.LEFT,Vector2.RIGHT],[Vector2(-1,-1),Vector2(1,-1)],[Vector2(-1,1),Vector2(1,1)],
		[Vector2.ZERO,Vector2.RIGHT]]:
		aim_gun.aim(pair[0])
		aim_gun.advance_aim(2.0)
		check(aim_gun.direction.is_equal_approx(pair[1].normalized()),"Boundary/default direction wrong")
	for hz in [30,60,120]:
		var gun := Weapon.new()
		var audio := Audio.new()
		var dt: float = 1.0/hz
		gun.wait_for_release = true
		gun.tick(5,true,audio)
		gun.tick(dt,false,audio)
		check(audio.releases.is_empty() and audio.starts == 0 and gun.charge == 0,"Held cinematic input fired")
		for i in 3*hz-1: gun.tick(dt,true,audio)
		gun.tick(dt,false,audio)
		check(gun.effect == "puff" and audio.releases == [false],"Early release failed")
		for i in hz-1: gun.tick(dt,true,audio)
		check(gun.effect == "puff","Puff ended early")
		gun.tick(dt,true,audio)
		check(gun.effect == "" and audio.stops == 0,"Puff did not end")
		for i in 4*hz: gun.tick(dt,true,audio)
		check(audio.starts == 2 and audio.releases == [false] and gun.charge == 3,"Restarted charge or fired before release")
		gun.tick(dt,false,audio)
		check(gun.effect == "beam" and audio.releases == [false,true],"Threshold release failed")
		gun.aim(Vector2.UP)
		check(gun.direction == Vector2.RIGHT and gun.target_angle == -PI/4 and gun.effect == "beam","Live beam target must not snap its direction")
		gun.tick(.075,false,audio)
		check(is_equal_approx(gun.reach(),.5),"Wrong extension rate")
		gun.aim(Vector2.LEFT)
		gun.aim(Vector2.ZERO)
		check(gun.target_angle == 0,"Neutral beam target did not return forward")
		gun.tick(.075,false,audio)
		gun.tick(2,false,audio)
		check(gun.reach() == 1 and gun.thickness() == 1,"Shortened full-reach interval")
		gun.tick(.125,false,audio)
		check(is_equal_approx(gun.thickness(),.5),"Collapse lost symmetry timing")
		gun.tick(.125,false,audio)
		check(gun.effect == "" and audio.stops == 1,"Beam did not end")
		gun.tick(4,true,audio)
		gun.reset()
		check(gun.direction == Vector2.RIGHT,"Reset retained BFP aim")
		gun.tick(dt,false,audio)
		check(audio.releases.size() == 2,"Reset leaked a charged release")
	print(JSON.stringify({"frequencies":[30,60,120],"failures":errors}))
	quit(0 if errors.is_empty() else 1)
