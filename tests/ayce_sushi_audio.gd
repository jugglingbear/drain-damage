extends SceneTree
const Audio = preload("res://scripts/level_two_ride_audio.gd")
func _initialize() -> void: call_deferred("checks")
func checks() -> void:
	var host := Node.new()
	root.add_child(host)
	var audio := Audio.new()
	audio.attach(host, [])
	audio.play_ayce_attack("sushi-buffet")
	assert(not audio.voices.ayce_action.playing)
	for i in range(6):
		audio.play_ayce_sushi_volley()
		assert(audio.voices.ayce_sushi.stream == audio.sushi_variants[i % 3].stream)
		assert(audio.voices.ayce_sushi.stream.get_length() <= 1.11)
	assert(audio.starts.ayce_sushi == 6)
	audio.stop_ayce_sushi()
	audio.advance_entrance(true)
	assert(audio.voices.ayce_sushi.stream_paused)
	await create_timer(.1).timeout
	assert(audio.voices.ayce_sushi.stream_paused and not audio.sushi_fade.is_running())
	assert(audio.voices.ayce_sushi.volume_db == -3)
	audio.advance_entrance(false)
	await create_timer(.12).timeout
	assert(not audio.voices.ayce_sushi.playing and audio.sushi_index == 0)
	audio.play_ayce_sushi_volley()
	audio.stop_ayce_sushi()
	audio.play_ayce_sushi_volley()
	await create_timer(.12).timeout
	assert(audio.voices.ayce_sushi.playing, "Old fade must not stop new volley")
	audio.play_ayce_hit(true)
	assert(not audio.voices.ayce_sushi.playing)
	audio.play_ayce_sushi_volley()
	assert(audio.starts.ayce_sushi == 8)
	audio.stop()
	assert(audio.sushi_index == 0)
	audio.play_ayce_sushi_volley()
	AudioServer.set_bus_mute(0,true)
	audio.advance_entrance(false)
	assert(not audio.voices.ayce_sushi.playing)
	AudioServer.set_bus_mute(0,false)
	audio.advance_entrance(false)
	assert(not audio.voices.ayce_sushi.playing)
	audio.dispose()
	audio = null
	host.queue_free()
	await process_frame
	await create_timer(.1).timeout
	print("PASS: sushi rotation, onset suppression, bounded voice, fade/pause/race, death, mute, reset")
	quit()
