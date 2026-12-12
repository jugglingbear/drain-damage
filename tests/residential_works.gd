extends SceneTree

const Game = preload("res://scripts/integrated_first_call.gd")
const Street = preload("res://scripts/residential_street.gd")
const Works = preload("res://scripts/residential_works.gd")
var failures: Array[String] = []
var label := ""
var checks := 0

func _initialize() -> void: call_deferred("run")

func check(result: bool, detail: String) -> void:
	checks += 1
	if not result: failures.append(label+" "+detail)

func place(g, center: float) -> void:
	for action in ["right","left","shoot","jump"]: Input.action_release(action)
	g.residential.start(g,true)
	g.player.x = center-13
	g.camera_x = center-320
	g.intro_input_release = false
	g.dispenser.actions_locked = false
	g.restart_guard_device = -1

func exercise(g, hz: int) -> void:
	var dt := 1.0/hz
	var street = g.residential
	var works = street.works
	var geo: Dictionary = street.layout.geometry
	label = str(g.employee.id)+"/"+str(hz)
	check(not Works.over_gap(geo,790,26) and Works.over_gap(geo,791,26),"65% rim")
	check(street.move(Vector2(720,410),Vector2(300,0),Vector2(26,46),1).falling,"swept trench")
	check(not Works.over_gap(geo,888,26) and Works.over_gap(geo,887,26),"65% far rim")
	for facing in [-1,1]:
		for dropping in [false,true]:
			place(g,852-(44 if dropping else 102)*facing)
			g.lives = 3
			var lives: int = g.lives
			if dropping:
				g.player.y -= 6
				g.grounded = false
				g.velocity.y = 350
				g.invulnerable = 1
			else:
				Input.action_press("right" if facing == 1 else "left")
			var previous := INF
			var centered := false
			var inward := true
			var paused_once := false
			for i in hz*2:
				g._physics_process(dt)
				if g.paused: break
				if not g.pit_falling: continue
				if not paused_once:
					var frozen: Vector2 = g.player
					g.set_paused(true)
					g._physics_process(.25)
					g.set_paused(false)
					check(frozen == g.player and not g.grounded and g.invulnerable == 0,"pause and fall visibility")
					paused_once = true
				var gap := absf(g.player.x+13-852)
				inward = inward and gap <= previous and gap < 52
				previous = gap
				if g.player.y+46 >= 520 and g.player.y < 540 and gap < 1: centered = true
			check(inward and centered,"fall centers inside the shaft")
			check(g.pit_falling and g.lives == lives-1 and g.life_state == "death_popup","trench fall")
			g.set_paused(false)
			g.respawn_after_death()
			check(not g.pit_falling and g.grounded and g.player.x == 167,"retry after trench")
	for facing in [-1,1]:
		place(g,700 if facing == 1 else 1004)
		Input.action_press("right" if facing == 1 else "left")
		var jumped := false
		for i in hz*2:
			if not jumped and (g.player.x+13-852)*facing >= -86:
				g.jump_buffer = .12
				jumped = true
			g._physics_process(dt)
			if jumped and g.grounded: break
		check(jumped and g.grounded and not g.pit_falling and (g.player.x+13-852)*facing > 52,"clear trench")
	for x in geo.buckles:
		var slope := atan2(18,96)
		for radius in [17.25,23.0]:
			for offset in [-24,48,96,144,216]:
				var expected := -slope if offset == 48 else (slope if offset == 144 else 0.0)
				check(is_equal_approx(Works.slab_angle(geo,x+offset,radius),expected),"shadow grade")
		for facing in [-1,1]:
			place(g,x+96-126*facing)
			Input.action_press("right" if facing == 1 else "left")
			var top := 456.0
			var supported := true
			for i in hz*2:
				g.step_player(dt)
				var center: float = g.player.x+13
				top = minf(top,g.player.y+46)
				var expected := 456.0-18*maxf(0,1-absf(center-x-96)/96)
				supported = supported and g.grounded and absf(g.player.y+46-expected)<.01
				if (center-x-96)*facing > 110: break
			check(supported and top < 440 and g.player.y == 410,"continuous slab support")
	for deck in geo.one_way:
		for jump in [true,false]:
			place(g,deck[0]-80)
			Input.action_press("right")
			var landed := false
			for i in hz*3:
				if jump and not landed and g.grounded and g.player.x+13 >= deck[0]-38: g.jump_buffer = .1
				g.step_player(dt)
				if g.grounded and g.player.y == 346: landed = true
				if g.player.x > deck[0]+270 and g.grounded: break
			check(landed == jump and g.grounded and g.player.y == 410,"deck or underpass")
	for facing in [-1,1]:
		place(g,geo.car_x-80 if facing == 1 else geo.car_x+Works.CAR_WIDTH+80)
		Input.action_press("right" if facing == 1 else "left")
		for i in hz/2: g.step_player(dt)
		check(g.velocity.x == 0,"solid car")
		g.jump_buffer = .12
		var on_roof := false
		var direction := "right" if facing == 1 else "left"
		for i in hz*2:
			# Tony can clear the roof at speed. Brake in the air to exercise actual roof support.
			if not on_roof and (g.player.x+13-geo.car_x-Works.CAR_WIDTH*.5)*facing >= -25:
				Input.action_release(direction)
			elif on_roof: Input.action_press(direction)
			g.step_player(dt)
			if g.grounded and g.player.y < 360:
				on_roof = true
				check(absf(g.player.y+46+works.car_height(street.layout,g.player.x+13)-456)<.01,"roof fit")
		check(on_roof and (g.player.x+13-geo.car_x-Works.CAR_WIDTH*.5)*facing > Works.CAR_WIDTH*.5 and g.grounded,"intact traversal")
	place(g,geo.car_x-135)
	Input.action_press("shoot")
	var landed_hits := 0
	for i in hz*4:
		g._physics_process(dt)
		if works.hits == landed_hits: continue
		landed_hits += 1
		check(works.hits == landed_hits and works.damage_stage() == floori(landed_hits*.5),"damage progression")
		if works.destroyed: break
		check(not street.encounters.car_destroyed and not works.car_parts(street.layout).is_empty(),"still solid")
		check(not works.burns(street.layout,Rect2(geo.car_x+110,410,26,46)),"harmless advance sparks")
		if landed_hits == 5:
			var before: float = works.arc_age
			g.set_paused(true)
			g._physics_process(.5)
			check(works.arc_age == before and works.hits == 5,"pause during arcing")
			g.set_paused(false)
	print(label," ignition hits=",landed_hits)
	Input.action_release("shoot")
	check(works.destroyed and street.encounters.car_destroyed and works.elapsed == 0 and landed_hits == 9,"ninth starter impact")
	g.set_paused(true)
	g._physics_process(.5)
	check(works.elapsed == 0,"paused fire")
	g.set_paused(false)
	var hp: int = g.health
	g.player.x = geo.car_x-40
	Input.action_press("right")
	g.jump_buffer = .12
	var airborne_hit := false
	for i in 7*hz-1:
		g._physics_process(dt)
		if g.health < hp:
			airborne_hit = airborne_hit or not g.grounded
			Input.action_release("right")
			g.player.x = geo.car_x-160
	check(airborne_hit,"jump through fire")
	check(works.burns(street.layout,Rect2(geo.car_x+100,410,26,46)),"fire still dangerous")
	g._physics_process(dt)
	check(not works.burns(street.layout,Rect2(geo.car_x+100,410,26,46)),"seven second expiry")
	Input.action_press("right")
	var after: int = g.health
	for i in hz*2: g._physics_process(dt)
	check(g.player.x > geo.car_x+Works.CAR_WIDTH and g.health == after,"safe wreck crossing")
	place(g,180)
	check(not works.destroyed and not street.encounters.car_destroyed and works.hits == 0 and works.arc_age == 0,"reset intact")
	print(label," checks=",checks," failures=",failures.size())

func run() -> void:
	var g = Game.new()
	g.hide()
	root.add_child(g)
	while not g.startup_complete: await process_frame
	g.set_physics_process(false)
	g.set_process(false)
	for employee in g.Crew.EMPLOYEES:
		for hz in [30,60,120]:
			g.residential = null
			g.employee = employee
			g.reset_game()
			g.residential = Street.new()
			if not g.residential.configure(g):
				print(g.residential.encounters.configuration_error)
				quit(1)
				return
			exercise(g,hz)
	g.queue_free()
	await process_frame
	print(JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
