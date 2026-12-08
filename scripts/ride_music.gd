extends RefCounted
## One player owns both scores. Music mute leaves hazard voices audible.
var voice: AudioStreamPlayer
var ride_score: AudioStreamOggVorbis
var boss_score: AudioStreamOggVorbis
var gain_db := -8.0
var boss_gain_db := 0.0
var starts := 0

func attach(host: Node, definition: Dictionary) -> void:
	voice = AudioStreamPlayer.new()
	host.add_child(voice)
	ride_score = load("res://"+str(definition.path)).duplicate()
	ride_score.loop = true
	voice.stream = ride_score
	gain_db = float(definition.gain_db)
	voice.volume_db = gain_db
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ayce-audio.json"))
	boss_score = load("res://"+str(data.music.path)).duplicate()
	boss_score.loop = true
	boss_score.loop_offset = float(data.music.loop_offset_seconds)
	boss_gain_db = float(data.music.gain_db)

func advance(time: float, paused: bool, active: bool, muted: bool, boss := false) -> void:
	if not active or AudioServer.is_bus_mute(0):
		stop()
		return
	var score := boss_score if boss else ride_score
	if voice.stream != score:
		stop()
		voice.stream = score
	voice.volume_db = -80.0 if muted else (boss_gain_db if boss else gain_db)
	voice.stream_paused = paused
	if paused or voice.playing: return
	# Restore the fight's position after master mute without replaying a one-time lead-in.
	var length := score.get_length()
	if time >= length:
		time = score.loop_offset+fposmod(time-score.loop_offset,length-score.loop_offset)
	voice.play(time)
	starts += 1

func stop() -> void:
	if voice == null: return
	voice.stop()
	voice.stream_paused = false

func dispose() -> void:
	stop()
	if voice != null: voice.stream = null
	ride_score = null
	boss_score = null
