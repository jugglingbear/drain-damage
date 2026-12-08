extends SceneTree
const Audio = preload("res://scripts/level_two_ride_audio.gd")
func _initialize() -> void: call_deferred("checks")
func checks() -> void:
	var host := Node.new()
	root.add_child(host)
	var audio := Audio.new()
	audio.attach(host, [])
	for i in range(4):
		audio.play_ayce_crunch()
		audio.play_ayce_crunch()
		assert(audio.starts.ayce_crunch == i + 1)
		assert(audio.voices.ayce_crunch.stream.loop_mode == AudioStreamWAV.LOOP_DISABLED)
		assert(audio.voices.ayce_crunch.volume_db == 2)
		await create_timer(.75).timeout
	audio.play_ayce_crunch()
	audio.advance_entrance(true)
	assert(audio.voices.ayce_crunch.stream_paused)
	audio.advance_entrance(false)
	audio.play_ayce_hit(true)
	assert(not audio.voices.ayce_crunch.playing)
	audio.play_ayce_crunch()
	assert(audio.starts.ayce_crunch == 5)
	audio.stop()
	AudioServer.set_bus_mute(0, true)
	audio.play_ayce_crunch()
	assert(audio.starts.ayce_crunch == 5)
	AudioServer.set_bus_mute(0, false)
	audio.play_ayce_crunch()
	assert(audio.starts.ayce_crunch == 6)
	audio.stop()
	assert(not audio.voices.ayce_crunch.playing)
	audio.dispose()
	audio = null
	host.queue_free()
	await process_frame
	await create_timer(.1).timeout
	print("PASS: four0.75s crunch contacts, duplicate suppression, pause/death/mute/reset")
	quit()
