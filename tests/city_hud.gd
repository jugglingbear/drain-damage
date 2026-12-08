extends SceneTree
## Exercise City layout across live costume bindings and synthetic counter states.
const Game = preload("res://scripts/integrated_first_call.gd")
var checks := 0

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var game = Game.new()
	game.hide()
	root.add_child(game)
	while not game.startup_complete: await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	for hero in game.Crew.EMPLOYEES:
		for mode in ["easy","normal","hard"]:
			game.employee = hero
			game.difficulty = mode
			game.reset_game()
			game.specials.configure(hero.id,"residential")
			var fixed := Rect2()
			for hp in range(hero.max_health+1):
				for lives in range(4):
					for charges in range(3):
						game.health = hp
						game.lives = lives
						game.specials.budgets["residential:"+hero.id] = charges
						var items = game.city_hud.commands(game,Vector2.ZERO)
						var count := {}
						var active := {}
						for item in items:
							assert(Rect2(0,0,200,56).encloses(item.rect))
							assert(item.texture != null)
							count[item.kind] = count.get(item.kind,0)+1
							if item.get("filled",false): active[item.kind] = active.get(item.kind,0)+1
							if item.kind == "weapon":
								if not fixed.has_area(): fixed = item.rect
								assert(item.rect == fixed)
							if item.kind == "portrait": assert(item.hero == hero.id)
						assert(count.weapon == 1 and count.health == hero.max_health)
						assert(active.get("health",0) == hp and count.get("portrait",0) == lives)
						assert(count.charge == 2 and active.get("charge",0) == charges)
						checks += 1
	print("PASS City counter states ",checks)
	game.queue_free()
	await process_frame
	quit()
