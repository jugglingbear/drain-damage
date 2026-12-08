extends SceneTree
## Exercise the real loading card and selected music with --level=city.
func _initialize() -> void: call_deferred("run")

func run() -> void:
	# Exercise the same picker the title uses without changing the selected gameplay seed.
	var card = preload("res://scripts/level_loading_card.gd").new()
	seed(42)
	for family in ["residential","level1","flush","ride"]:
		var count := 4 if family == "residential" else 6
		var seen := {}
		for attempt in 128:
			card.begin(family)
			assert(card.illustration != null)
			seen[card.illustration.resource_path] = true
			if seen.size() == count: break
		assert(seen.size() == count)
		for index in range(1,count+1):
			assert(seen.has(card.ART_ROOT+family+"-"+str(index)+".webp"))
	var title = load("res://main.tscn").instantiate()
	root.add_child(title)
	for i in 15000:
		if title.toolbox_visible:
			assert(title.toolbox.level == 3)
			var equip := InputEventKey.new()
			equip.physical_keycode = KEY_ENTER
			equip.pressed = true
			title._unhandled_input(equip)
		if title.card_ready: break
		await process_frame
	assert(title.card_ready and title.game == null and title.loading_card.illustration != null)
	for i in 8: await process_frame
	assert(title.card_ready and title.game == null,"Card must wait for Jump")
	var press := InputEventKey.new()
	press.physical_keycode = KEY_SPACE
	press.pressed = true
	title._unhandled_input(press)
	var game = title.game
	assert(game != null and game.residential != null and not game.flush.active)
	assert(game.employee.id == "sean" and game.difficulty == "hard" and game.run_seed == 0)
	await create_timer(.7).timeout
	assert(title.music_director.current == "residential")
	game.set_paused(true)
	var age: float = game.residential.age
	await create_timer(.25).timeout
	assert(game.residential.age == age and title.music_director.player.stream_paused)
	game.set_paused(false)
	title.return_to_title()
	await create_timer(.7).timeout
	assert(title.game == null and title.music_director.current == "title")
	print("PASS: Residential loading card, Jump, selected hero, music, pause and title cleanup")
	title.request_quit()
