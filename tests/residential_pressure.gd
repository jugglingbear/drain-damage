extends SceneTree
## Run real City inputs against the complete authored layout, including the car and door.
const Game = preload("res://scripts/integrated_first_call.gd")
const Street = preload("res://scripts/residential_street.gd")
const DT := 1.0/60

func _initialize() -> void: call_deferred("run")

static func drive(g, deck: bool, fight := false) -> void:
	var x: float = g.player.x+13
	Input.action_press("right")
	if x > 930 and x < 1000 and g.kills == 0: Input.action_release("right")
	# Plant for a second kill with the full wave already closing in.
	if fight and g.kills < 2:
		var stop := 1490 if g.employee.id == "tony" else 1165
		if x >= stop and x <= stop+60: Input.action_release("right")
	if x < 5580: Input.action_press("shoot")
	else: Input.action_release("shoot")
	if g.employee.id == "tony":
		for a in g.residential.encounters.actors:
			if "rattlerang" in a.id and not a.dead and (a.state=="warning" or (a.state=="outbound" and a.age < .55)):
				if a.source.x-x <= 65 or a.source.x-x >= 170: continue
				Input.action_release("right")
	if g.grounded:
		var edges := [766,3461,5320,6825] if g.employee.id=="tony" else [766,1313,2748,3496,4126,4507,5388,6825]
		if deck: edges.append_array([3862,4862])
		for edge in edges:
			if x >= edge and x <= edge+25: g.jump_buffer = .12
	if absf(x-7440) <= 8: Input.action_press("move_up")
	else: Input.action_release("move_up")

func run() -> void:
	var g = Game.new()
	g.seed_override = 42
	g.hide()
	root.add_child(g)
	while not g.startup_complete: await process_frame
	g.set_process(false)
	g.set_physics_process(false)
	var passed := 0
	for hero in g.Crew.EMPLOYEES:
		for mode in ["normal","easy","hard"]:
			for route in ["deck","street","fight"]:
				var deck: bool = route != "street"
				var fight: bool = route == "fight"
				for key in ["right","shoot","move_up"]: Input.action_release(key)
				g.residential = null
				g.employee = hero
				g.difficulty = mode
				g.reset_game()
				var s = Street.new()
				if not s.configure(g):
					quit(1)
					return
				g.residential = s
				s.start(g)
				var hp: int = g.health
				var losses := []
				var decks := {}
				var mixed := 0
				var targets := {}
				var contested := {}
				for i in 3600:
					drive(g,deck,fight)
					g._physics_process(DT)
					if g.grounded and g.player.y == 346: decks[int(g.player.x/1000+.2)] = true
					if g.health < hp:
						losses.append(int(g.player.x))
						hp = g.health
					var kinds := {}
					for a in s.encounters.actors:
						if a.active and a.feet.x >= g.camera_x and a.feet.x < g.camera_x+960:
							kinds[a.id.left(-3)] = true
					if kinds.size() >= 2: mixed += 1
					for a in s.encounters.actors:
						if a.hp < targets.get(a.id,a.max_hp) and kinds.size() >= 2:
							contested[a.id] = true
						targets[a.id] = a.hp
					if g.won or g.life_state != "alive": break
				s.dispose_audio()
				print(hero.id,mode,route," contested=",contested.keys()," won=",g.won," x=",int(g.player.x)," damage=",losses," decks=",decks.size(),
					" mixed=",mixed," kills=",g.kills," admitted=",s.encounters.actors.size()," missed=",s.encounters.ledger.keys().filter(func(k): return s.encounters.ledger[k]=="expired"))
				var clear: bool = g.won and g.kills > 0 and mixed > 300 and s.encounters.actors.size() == 36
				if fight: clear = clear and g.kills >= 2 and contested.size() >= 2
				if clear and decks.size() == (2 if deck else 0): passed += 1
	g.queue_free()
	await create_timer(.5).timeout
	print("PASS ",passed,"/18")
	quit(0 if passed == 18 else 1)
