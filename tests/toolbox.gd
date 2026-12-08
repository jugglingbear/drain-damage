extends SceneTree

func _initialize() -> void:
	var box := preload("res://scripts/toolbox.gd").new()
	var crew = preload("res://scripts/crew.gd")
	for hero in crew.EMPLOYEES:
		for level in [1,3,5]:
			assert(box.begin(hero.id,level) and box.items.size() == 1)
			assert(box.equipped(hero).weapon_id == hero.weapon_id)
		assert(not box.begin(hero.id,2))
	box.catalog.level_overrides = {"2":true,"3":false}
	assert(box.begin("tony",2) and not box.begin("tony",3))
	for i in 9:
		box.catalog.items.append({"hero":"tony","id":str(i),"label":"Fixture","aim":"fixture","levels":[1]})
	assert(box.begin("tony",5) and box.items.size() == 1)
	assert(box.begin("tony",1) and box.items.size() == 10)
	box.move(Vector2i.RIGHT)
	box.move(Vector2i.DOWN)
	box.move(Vector2i.DOWN)
	assert(box.index == 9)
	var chosen := box.equipped(crew.TONY)
	assert(chosen.weapon_id == "8" and chosen.aim == "fixture" and crew.TONY.weapon_id == "pressure-gun")
	box.move(Vector2i.LEFT)
	box.move(Vector2i.UP)
	assert(box.index == 4)
	print("PASS: ownership, level exceptions, paging, directions and isolated selection")
	quit()
