extends SceneTree
const Entrance = preload("res://scripts/ride_boss_entrance.gd")
var failures := []
var checks := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)
func _initialize() -> void:
	var samples := []
	for hz in [30,60,120,144]:
		for hold: float in [.03,.2,.5,.75,.8,1.2]:
			var jump := Entrance.new()
			var elapsed := 0.0
			var apex := 0.0
			while elapsed < 2.0:
				var dt: float = 1.0/hz
				if elapsed < hold: dt = minf(dt,hold-elapsed)
				jump.advance_jump(dt,elapsed == 0,elapsed < hold)
				elapsed += dt
				apex = maxf(apex,jump.jump_height)
				if jump.falling and jump.jump_age >= 0:
					check(jump.jet_boost == 0 and jump.jet_exhaust == 0,"Propellant persisted during descent")
				if jump.jump_age < 0: break
			var thrust := clampf(hold,.18,.8)
			var height := 240*thrust-112.5*thrust*thrust
			var expected := thrust+sqrt(2*height/500)
			check(absf(apex-height) < .1,"Hold did not control height")
			check(absf(elapsed-expected) <= 1.0/hz+.00001,"Hold duration changed across frame rates")
			check(jump.jump_height == 0 and jump.jump_age < 0,"Failed to land")
			for frame in hz: jump.advance_jump(1.0/hz,false,true)
			check(jump.jump_age < 0,"Held jump relaunched after cap")
			check(jump.jet_exhaust == 1,"Hover jets did not restart")
			jump.reset()
			check(jump.jump_height == 0 and jump.jet_exhaust == 1 and not jump.falling,"Reset retained flight state")
			samples.append({"hz":hz,"hold":hold,"apex":apex,"airtime":elapsed,"old_airtime":minf(hold,.8)+sqrt(2*150*minf(hold,.8)/500)})
	print(JSON.stringify({"checks":checks,"failures":failures,"samples":samples}))
	quit(0 if failures.is_empty() else 1)
