extends RefCounted
## One synchronized cinematic voice; the host stops combat and music before starting it.
const PATH := "res://assets/audio/sfx/clogfather-defeat-v1/defeat.wav"
const DURATION := 15.0
var voice: AudioStreamPlayer
var begun := false
var paused := false
var starts := 0

func attach(host: Node) -> void:
	if is_instance_valid(voice): dispose()
	voice = AudioStreamPlayer.new()
	host.add_child(voice)
	var stream: AudioStreamWAV = load(PATH).duplicate()
	stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	voice.stream = stream
	voice.volume_db = 0.0

func set_paused(value: bool) -> void:
	paused = value
	if is_instance_valid(voice):
		voice.stream_paused = value
		if AudioServer.is_bus_mute(0): voice.stop()

func advance(previous: float, elapsed: float, is_paused := false) -> void:
	if not is_instance_valid(voice): return
	set_paused(is_paused)
	if paused: return
	if previous < 0 and not begun:
		begun = true
		if elapsed < DURATION and not AudioServer.is_bus_mute(0):
			voice.play(maxf(0, elapsed))
			starts += 1
	# Muting consumes the one-shot; unmuting never restarts an old cinematic beat.
	if elapsed >= DURATION or AudioServer.is_bus_mute(0): voice.stop()

func stop() -> void:
	begun = false
	paused = false
	if is_instance_valid(voice):
		voice.stop()
		voice.stream_paused = false

func dispose() -> void:
	stop()
	if is_instance_valid(voice):
		voice.stream = null
		voice.queue_free()
	voice = null
