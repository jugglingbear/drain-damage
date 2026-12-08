extends SceneTree
## Closing the menu during a cold script load must join its worker before the scene disappears.

func _initialize() -> void:
	call_deferred("check_exit")

func check_exit() -> void:
	var title = load("res://main.tscn").instantiate()
	root.add_child(title)
	title.starting = true
	title.start_game()
	var worker: Thread = title.script_loader
	for frame in 120:
		if worker.is_started(): break
		await process_frame
	assert(worker.is_started(), "Expected an active loading worker")
	title.queue_free()
	await process_frame
	await process_frame
	assert(not worker.is_started(), "Removing the title must join the worker")
	await create_timer(0.5).timeout
	print("PASS: closed during script loading and joined worker")
	quit()
