extends SceneTree
const Weapon = preload("res://scripts/ride_bfp.gd")
var errors: Array[String] = []
var checks := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: errors.append(message)
func _initialize() -> void:
	var samples := []
	for hz in [30,60,120,144]:
		var gun := Weapon.new()
		var dt: float = 1.0/hz
		var checkpoints := []
		for target in [Vector2.UP,Vector2.DOWN,Vector2.ZERO]:
			gun.aim(target)
			for frame in hz:
				var old := gun.direction.angle()
				gun.advance_aim(dt)
				check(absf(gun.direction.angle()-old) <= deg_to_rad(120)*dt+.00001,"Frame exceeded speed cap")
				check(absf(gun.direction.angle()) <= PI/4+.000001,"Momentum escaped cone")
				if frame == hz/2-1: checkpoints.append(gun.direction.angle())
			var expected := -PI/4 if target == Vector2.UP else PI/4 if target == Vector2.DOWN else 0.0
			check(is_equal_approx(gun.direction.angle(),expected),"Sweep did not settle within one second")
		# Alternate every frame: unlike instantaneous aiming, the beam cannot fan across the cone.
		for frame in hz*2:
			gun.aim(Vector2.UP if frame%2 == 0 else Vector2.DOWN)
			var old := gun.direction.angle()
			gun.advance_aim(dt)
			check(absf(gun.direction.angle()-old) <= deg_to_rad(120)*dt+.00001,"Rapid reversal snapped")
		gun.reset()
		check(gun.direction == Vector2.RIGHT and gun.angular_velocity == 0 and gun.target_angle == 0,"Reset retained momentum")
		gun.aim(Vector2.UP)
		gun.advance_aim(.1)
		var old_speed := gun.angular_velocity
		gun.aim(Vector2.DOWN)
		gun.advance_aim(dt)
		check(gun.angular_velocity < 0 and gun.angular_velocity > old_speed,"Reversal should brake existing momentum first")
		var old_direction := gun.direction
		gun.advance_aim(0)
		check(gun.direction == old_direction,"Zero delta advanced aim")
		samples.append(checkpoints)
	for row in samples:
		for i in row.size(): check(absf(row[i]-samples[0][i]) < .0001,"Frame-rate-dependent trajectory")
	print(JSON.stringify({"checks":checks,"failures":errors,"half_second_angles":samples}))
	quit(0 if errors.is_empty() else 1)
