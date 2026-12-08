extends SceneTree
func _initialize() -> void: call_deferred("checks")
func checks() -> void:
	var music = load("res://scripts/music_director.gd").new()
	root.add_child(music)
	music.play_track("residential")
	await create_timer(.3).timeout
	assert(music.current == "residential")
	assert(music.player.stream.loop and music.player.stream.loop_offset == 2.0)
	assert(absf(music.player.stream.get_length()-163.009)<.03)
	assert(music.player.volume_db == music.RESIDENTIAL_GAIN_DB)
	music.player.seek(162.9)
	await create_timer(.4).timeout
	assert(music.player.playing and music.player.get_playback_position()<3)
	music.set_paused(true)
	assert(music.player.stream_paused)
	music.set_paused(false)
	music.set_muted(true)
	assert(music.player.volume_db == -80)
	music.play_track("residential",true)
	await create_timer(.6).timeout
	assert(music.current == "residential" and music.player.volume_db == -80)
	assert(music.get_child_count() == 1)
	music.stop_music()
	assert(not music.player.playing)
	music.queue_free()
	await create_timer(.1).timeout
	print("PASS: Residential identity, full duration, actual wrap, pause, mute, retry, single voice and stop")
	quit()
