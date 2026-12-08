extends RefCounted
## Release-triggered Shartplate cannon. Flight continues throughout every weapon phase.
const AIM_HALF_ANGLE := PI / 4.0
const AIM_MAX_SPEED := 2.0 * PI / 3.0
const AIM_ACCELERATION := 4.0 * PI
const AIM_STEP := 1.0 / 240.0
const CHARGE_SECONDS := 2.0
const PUFF_SECONDS := 1.0
const EXTEND_SECONDS := .15
const SUSTAIN_SECONDS := 2.0
const COLLAPSE_SECONDS := .25
const BEAM_SECONDS := EXTEND_SECONDS+SUSTAIN_SECONDS+COLLAPSE_SECONDS

var release_id := 0
var direction := Vector2.RIGHT
var target_angle := 0.0
var angular_velocity := 0.0
var charge := 0.0
var held := false
var wait_for_release := false
var effect := ""
var age := 0.0

func reset() -> void:
	release_id = 0
	direction = Vector2.RIGHT
	target_angle = 0.0
	angular_velocity = 0.0
	charge = 0
	held = false
	wait_for_release = false
	effect = ""
	age = 0

func tick(delta: float, pressed: bool, audio: RefCounted) -> void:
	advance_aim(delta)
	if effect != "":
		age += delta
		var duration := BEAM_SECONDS if effect == "beam" else PUFF_SECONDS
		if age >= duration-.000001:
			# A one-shot puff can finish while the next charge is already audible.
			if effect == "beam": audio.bfp_stop()
			effect = ""
	if wait_for_release or effect == "beam":
		wait_for_release = pressed
		return
	if pressed:
		if not held: audio.bfp_charge_start()
		held = true
		charge = minf(CHARGE_SECONDS,charge+delta)
	elif held:
		var armed := charge >= CHARGE_SECONDS-.000001
		if armed: release_id += 1
		effect = "beam" if armed else "puff"
		age = 0
		charge = 0
		held = false
		audio.bfp_release(armed)

func reach() -> float:
	return clampf(age/EXTEND_SECONDS,0,1)

func thickness() -> float:
	return 1.0-smoothstep(EXTEND_SECONDS+SUSTAIN_SECONDS,BEAM_SECONDS,age)

func aim(input: Vector2) -> void:
	# Input sets a target; the articulated arm and beam share the same gradual rotation.
	if input.is_zero_approx():
		target_angle = 0.0
		return
	target_angle = clampf(Vector2(maxf(input.x,0.0),input.y).angle(),-AIM_HALF_ANGLE,AIM_HALF_ANGLE)

func advance_aim(delta: float) -> void:
	var remaining := maxf(delta,0.0)
	# Small integration steps keep braking/reversals consistent across display frame rates.
	while remaining > 0.000001:
		var step := minf(remaining,AIM_STEP)
		var angle := direction.angle()
		var distance := target_angle-angle
		var desired := signf(distance)*minf(AIM_MAX_SPEED,sqrt(2.0*AIM_ACCELERATION*absf(distance)))
		var previous := angular_velocity
		angular_velocity = move_toward(angular_velocity,desired,AIM_ACCELERATION*step)
		var next := angle+(previous+angular_velocity)*0.5*step
		if absf(distance) < 0.000001 or distance*(target_angle-next) <= 0:
			next = target_angle
			angular_velocity = 0.0
		var bounded := clampf(next,-AIM_HALF_ANGLE,AIM_HALF_ANGLE)
		if bounded != next: angular_velocity = 0.0
		direction = Vector2.from_angle(bounded)
		remaining -= step
