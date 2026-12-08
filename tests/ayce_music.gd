extends SceneTree
const Music = preload("res://scripts/ride_music.gd")

func _initialize() -> void:
	call_deferred("checks")

func checks() -> void:
	var music := Music.new()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/level-two-ride.json"))
	music.attach(root,data.music)
	var voice := music.voice
	assert(music.boss_score.loop and music.boss_score.loop_offset == 2.0)
	assert(absf(music.boss_score.get_length()-72.0) < .01)
	music.advance(0,false,true,false)
	assert(voice.stream == music.ride_score)
	music.advance(71.7,false,true,false,true)
	await create_timer(.85).timeout
	var wrapped := voice.get_playback_position()
	assert(voice.playing and wrapped >= 2 and wrapped < 4,"Did not loop into Cathedral at two seconds")
	music.advance(72.55,true,true,false,true)
	assert(voice.stream_paused)
	music.advance(72.55,false,true,true,true)
	assert(not voice.stream_paused and voice.volume_db == -80)
	music.advance(73,false,true,false,true)
	assert(voice.volume_db == music.boss_gain_db and music.starts == 2)
	AudioServer.set_bus_mute(0,true)
	music.advance(73,false,true,false,true)
	assert(not voice.playing)
	AudioServer.set_bus_mute(0,false)
	music.advance(143,false,true,false,true)
	await create_timer(.15).timeout
	assert(absf(voice.get_playback_position()-3.15) < .35)
	music.advance(0,false,true,false)
	assert(voice.stream == music.ride_score and voice.volume_db == music.gain_db)
	music.dispose()
	assert(not voice.playing and voice.stream == null)
	voice.queue_free()
	await process_frame
	print("PASS Cathedral loop, pause, mute, restore, ride return and disposal. Wrapped position ",wrapped)
	quit()
