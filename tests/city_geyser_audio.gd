extends SceneTree

const Game = preload("res://scripts/integrated_first_call.gd")
const Launch = preload("res://scripts/playtest_launch.gd")
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	if not condition: failures.append(label)

func run() -> void:
	var game := Game.new()
	root.add_child(game)
	while not game.startup_complete: await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	if not await game.prepare_residential():
		quit(1)
		return
	var street = game.residential
	var previous_mute := AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0,false)
	Launch.initialize(game,Launch.parse(["--level=city"]).target)
	street.tick(game,street.BREAK_SURFACE - 0.01)
	check(street.geyser_voice == null,"quiet until water breaks surface")
	street.tick(game,0.02)
	var voice: AudioStreamPlayer = street.geyser_voice
	check(voice.playing,"eruption starts")
	check(absf(voice.stream.get_length()-(street.DRY-street.BREAK_SURFACE)) < 0.001,"pressure envelope duration")
	game.set_paused(true)
	var age: float = street.age
	street.tick(game,0.5)
	check(voice.stream_paused and street.age == age,"pause holds sound and water")
	game.set_paused(false)
	check(voice.playing and not voice.stream_paused,"resume")
	AudioServer.set_bus_mute(0,true)
	street.set_audio_paused(false)
	AudioServer.set_bus_mute(0,false)
	street.tick(game,0.01)
	check(not voice.playing,"unmute does not replay")
	game.reset_game()
	check(not voice.playing and street.age == 0,"fresh reset clears old playback")
	street.tick(game,street.BREAK_SURFACE)
	check(street.geyser_voice == voice and voice.playing,"fresh entry reuses voice")
	street.start(game,true)
	street.tick(game,0.02)
	check(not voice.playing and street.age == street.LID_CLOSED,"street retry skips fountain")
	street.start(game)
	AudioServer.set_bus_mute(0,true)
	street.tick(game,street.BREAK_SURFACE)
	AudioServer.set_bus_mute(0,false)
	street.tick(game,0.01)
	check(not voice.playing,"muted onset is consumed")
	street.start(game)
	street.tick(game,street.BREAK_SURFACE)
	street.age = street.DRY - 0.01
	street.tick(game,0.02)
	check(not voice.playing,"dry before lid closes")
	AudioServer.set_bus_mute(0,previous_mute)
	game.queue_free()
	await process_frame
	print("City geyser failures: ",failures)
	quit(0 if failures.is_empty() else 1)
