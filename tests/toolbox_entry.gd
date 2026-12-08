extends SceneTree

func _initialize() -> void: call_deferred("run")

func key(title: Node,code: Key) -> void:
	var e = InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	title._unhandled_input(e)
	e.pressed = false
	title._unhandled_input(e)

func run() -> void:
	var title = load("res://main.tscn").instantiate()
	root.add_child(title)
	await process_frame
	var city = title.toolbox_visible
	if not city:
		title.selecting = true
		title.choosing_difficulty = true
		title.selection_guard = 0
		title.request_start()
		await process_frame
		assert(title.toolbox_visible)
		key(title,KEY_ESCAPE)
		assert(title.choosing_difficulty and not title.toolbox_visible)
		title.request_start()
		await process_frame
	assert(title.toolbox_visible)
	var hero = title.toolbox.items[0].hero
	key(title,KEY_ENTER)
	for i in 20000:
		if title.card_ready: break
		await process_frame
	assert(title.card_ready)
	key(title,KEY_SPACE)
	var g = title.game
	assert(g.employee.id == hero and g.employee.aim == hero)
	var equipped = g.weapon.duplicate(true)
	assert(equipped.owner == hero and equipped.damage == g.trial_data.balance.weapons[g.employee.weapon_id].damage)
	assert((g.residential != null) == city)
	g.reset_game()
	assert(g.employee.aim == hero and g.weapon == equipped)
	assert(not title.offer_campaign_toolbox(2))
	title.toolbox.catalog.level_overrides["2"] = true
	assert(title.offer_campaign_toolbox(2))
	assert(not g.visible and title.toolbox_visible)
	key(title,KEY_ESCAPE)
	assert(title.game == null)
	print("PASS equipment retention ",hero," city=",city)
	title.request_quit()
