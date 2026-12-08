extends SceneTree
## Construction must be drawable even if native resize redraws inside _ready.
func _initialize() -> void: call_deferred("checks")

func checks() -> void:
	var title = load("res://main.tscn").instantiate()
	assert(title.starting_picture != null,"Startup resize can draw a null picture before _ready")
	root.add_child(title)
	assert(title.starting_picture == title.StartingPicture.for_session(),"Ready lost the selected session picture")
	if "--level=2-last-supper" in OS.get_cmdline_user_args():
		for frame in 12000:
			if title.card_ready: break
			await process_frame
		assert(title.card_ready,"Last Supper preparation did not complete")
		var press := InputEventKey.new()
		press.physical_keycode = KEY_SPACE
		press.pressed = true
		title._unhandled_input(press)
		assert(title.game != null and title.game.employee.id == "sean" and title.game.run_seed == 0)
		assert(title.game.flush.wave_three_launch == "ride-last-supper")
	else:
		assert(title.game == null and not title.starting,"Normal startup bypassed title")
		for frame in 5: await process_frame
	print("PASS: initialized startup picture, selected session artwork and requested launch")
	title.queue_free()
	await create_timer(0.5).timeout
	quit()
