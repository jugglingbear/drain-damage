extends SceneTree
const Cannon = preload("res://scripts/ride_bfp.gd")
class Sound extends RefCounted:
	var starts := 0
	var releases := []
	func bfp_charge_start() -> void: starts += 1
	func bfp_release(charged: bool) -> void: releases.append(charged)
	func bfp_stop() -> void: pass
var checks := 0
var failures := []
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)
func _initialize() -> void:
	check(Cannon.CHARGE_SECONDS == 2.0,"Charge trial must take two seconds")
	for hz in [30,60,120,144]:
		for duration: float in [0.05,1.0,1.999,2.0,2.001,3.0]:
			var gun := Cannon.new()
			var sound := Sound.new()
			var elapsed := 0.0
			while elapsed < duration-.0000001:
				var step := minf(1.0/hz,duration-elapsed)
				gun.tick(step,true,sound)
				elapsed += step
			check(gun.effect == "" and gun.release_id == 0,"Holding fired before release")
			check(is_equal_approx(gun.charge,minf(duration,2.0)),"Glow progress disagrees with charge")
			gun.tick(1.0/hz,false,sound)
			var charged := duration >= 2.0
			check(gun.effect == ("beam" if charged else "puff"),"Wrong release boundary "+str([hz,duration]))
			check(gun.release_id == (1 if charged else 0),"Wrong charged release count")
			check(sound.starts == 1 and sound.releases == [charged],"Audio event disagrees with charge")
			if charged:
				for frame in hz*3: gun.tick(1.0/hz,false,sound)
				check(gun.release_id == 1 and gun.effect == "","Beam duration or deduplication changed")
			gun.reset()
			check(gun.charge == 0 and gun.effect == "" and gun.release_id == 0,"Reset retained charge")
	print(JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
