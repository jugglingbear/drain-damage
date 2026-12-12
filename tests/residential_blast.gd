extends SceneTree

const Works = preload("res://scripts/residential_works.gd")

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var works := Works.new()
	var host := Node.new()
	root.add_child(host)
	var muted := AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0,false)
	works.sound = load("res://assets/audio/sfx/city-car-v1/blast.wav")
	var ok := absf(works.sound.get_length()-7)<.001
	works.ignite(host)
	works.advance(1)
	works.ignite(host)
	ok = ok and host.get_child_count()==1 and works.elapsed==1 and works.voice.playing
	var layout := {"geometry":{"car_x":0},"floor_y":456}
	ok = ok and not works.burns(layout,Rect2(15,322,26,25))
	ok = ok and works.burns(layout,Rect2(84,322,26,25))
	works.set_paused(true)
	ok = ok and works.voice.stream_paused
	works.set_paused(false)
	ok = ok and not works.voice.stream_paused
	AudioServer.set_bus_mute(0,true)
	works.set_paused(false)
	ok = ok and not works.voice.playing
	works.reset()
	works.ignite(host)
	AudioServer.set_bus_mute(0,false)
	works.ignite(host)
	ok = ok and not works.voice.playing
	works.reset()
	works.ignite(host)
	ok = ok and works.voice.playing
	works.advance(7)
	ok = ok and not works.voice.playing
	works.dispose()
	host.queue_free()
	AudioServer.set_bus_mute(0,muted)
	works.sound = null
	await create_timer(.5).timeout
	print("City battery fire audio and damage checks ",ok)
	quit(0 if ok else 1)
