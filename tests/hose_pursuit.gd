extends SceneTree
const Scheduler = preload("res://scripts/residential_encounters.gd")
var failures: Array[String] = []

func exercise(direction: int, hz: int, baseline: bool) -> void:
	var layout = JSON.parse_string(FileAccess.get_file_as_string("res://data/residential.json"))
	var spec = layout.encounters[3]
	layout.encounters = [spec]
	var scheduler = Scheduler.new()
	if not scheduler.configure(layout,"normal",42):
		failures.append("configuration")
		return
	var dt := 1.0/hz
	var x := 3180.0
	var rolls := 0
	var previous := ""
	var warning := 0.0
	var a
	for tick in hz*24:
		if tick == hz:
			x = 3580+direction*150
		if tick > hz and rolls < 4:
			x = a.feet.x+direction*150
		var camera := clampf(x-320,0,layout.width-960)
		scheduler.tick(dt,Rect2(x-13,410,26,46),camera)
		a = scheduler.actors[0]
		if a.state == "brace": warning += dt
		if a.state == "attack" and previous != "attack":
			if warning+dt < 1.2 or a.facing != direction: failures.append("direction or warning")
			rolls += 1
		if a.state != "brace": warning = 0
		previous = a.state
		if rolls >= 4 and a.state == "recover": break
	print("direction=",direction," hz=",hz," rolls=",rolls," feet=",a.feet.x," hero=",x)
	if baseline:
		if rolls >= 4: failures.append("baseline failed to reproduce")
		return
	if rolls != 4 or (a.feet.x-3580)*direction < 1200: failures.append("tether")
	var before: Vector2 = a.feet
	var target := before.x-direction*1550
	var observer := Rect2(target-13,410,26,46)
	var camera := clampf(target-320,0,layout.width-960)
	scheduler.tick(1,observer,camera,true)
	if a.feet != before: failures.append("pause")
	var returned := false
	for tick in hz*25:
		scheduler.tick(dt,observer,camera)
		if a.state == "brace" and absf(a.feet.x-camera-480)>416: failures.append("clipped burnout")
		if a.state == "attack" and a.facing == -direction:
			returned = true
			break
	if not returned: failures.append("failed to close offscreen gap")
	a.take_hit(144)
	scheduler.tick(1,observer,camera)
	if not a.dead or a.hurts(observer): failures.append("death")
	scheduler.reset()
	if not scheduler.actors.is_empty(): failures.append("reset")

func _initialize() -> void:
	for hz in [30,60,120]:
		for side in [-1,1]: exercise(side,hz,"--baseline" in OS.get_cmdline_user_args())
	print(JSON.stringify({"failures":failures}))
	quit(0 if failures.is_empty() else 1)
