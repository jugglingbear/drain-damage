extends SceneTree
## Check the actual imported streams, playback objects and independent attack lifecycles.
const Flight = preload("res://scripts/flying_cobra_audio.gd")
const Cobra = preload("res://scripts/flying_cobra.gd")
var failures := []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok: failures.append(message)

func run() -> void:
	var previous := AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0,false)
	var host := Node.new()
	root.add_child(host)
	var flight := Flight.new()
	print("Rotor ",Flight.ROTOR.loop_mode," ",Flight.ROTOR.loop_begin," ",Flight.ROTOR.loop_end," ",Flight.ROTOR.get_length())
	check(Flight.ROTOR.loop_mode == AudioStreamWAV.LOOP_FORWARD and Flight.ROTOR.loop_end == 176400,"loop bounds")
	check(Flight.HISS.loop_mode == AudioStreamWAV.LOOP_DISABLED and Flight.HISS.get_length() == 1.75,"hiss length")
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/residential.json"))
	var spec: Dictionary = layout.encounters.filter(func(item): return item.species == "flying-cobra")[0]
	var a := Cobra.new(spec)
	var b := Cobra.new(spec)
	b.id += "-other"
	var pair := [a,b]
	var camera := a.source.x-400
	var target := a.home-Vector2(100,23)
	var bounds := Vector2(spec.patrol[0],spec.patrol[1])
	flight.observe(host,pair,camera)
	check(host.get_child_count()==0,"entry silent")
	for actor in pair: actor.step(1,target,bounds,camera)
	flight.observe(host,pair,camera)
	var rotor := flight.rotor
	check(rotor.playing and host.get_child_count()==1 and rotor.volume_db == -3,"shared loop")
	a.step(.2,target,bounds,camera)
	flight.observe(host,pair,camera)
	a.step(.65,target,bounds,camera)
	flight.observe(host,pair,camera)
	var first: AudioStreamPlayer = flight.voices[a.id]
	check(first.playing and rotor.volume_db == -12 and first.volume_db == 0,"duck")
	b.step(.2,target,bounds,camera)
	flight.observe(host,pair,camera)
	var second: AudioStreamPlayer = flight.voices[b.id]
	check(first.playing and second.playing and first.volume_db < -6 and host.get_child_count()==3,"overlap")
	flight.set_paused(true)
	check(first.stream_paused and second.stream_paused and rotor.stream_paused,"pause")
	flight.set_paused(false)
	check(first.playing and not first.stream_paused and not rotor.stream_paused,"resume")
	a.step(.25,target,bounds,camera)
	flight.observe(host,pair,camera)
	check(a.state=="volley" and first.playing,"continued through launch")
	check(flight.spits[a.id].playing and flight.releases[a.id]==1,"first spit")
	flight.set_paused(true)
	check(flight.spits[a.id].stream_paused,"pause spit")
	flight.set_paused(false)
	b.set_suspended(true)
	flight.observe(host,pair,camera)
	check(first.playing and first.volume_db == 0 and not second.playing,"cancel only one")
	for number in [2,3]:
		a.step(.26,target,bounds,camera)
		flight.observe(host,pair,camera)
		check(flight.spits[a.id].playing and flight.releases[a.id]==number,"spit "+str(number))
		flight.spits[a.id].stop()
		flight.observe(host,pair,camera)
		check(not flight.spits[a.id].playing,"no duplicate")
	a.step(.13,target,bounds,camera)
	flight.observe(host,pair,camera)
	check(a.state=="recoil" and first.playing,"sustain into recoil")
	a.step(.21,target,bounds,camera)
	flight.observe(host,pair,camera)
	check(not first.playing and rotor.playing and rotor.volume_db == -3,"restore")
	flight.observe(host,pair,camera+1200)
	check(not rotor.playing,"offscreen")
	a.step(.56,target,bounds,camera)
	for i in 60:
		a.step(.016,target,bounds,camera)
		if a.state=="brace": break
	flight.observe(host,pair,camera)
	check(first.playing and rotor == flight.rotor,"fresh attack")
	AudioServer.set_bus_mute(0,true)
	flight.set_paused(true)
	AudioServer.set_bus_mute(0,false)
	flight.set_paused(false)
	flight.observe(host,pair,camera)
	check(not first.playing and rotor.playing,"no delayed hiss on unmute")
	flight.stop()
	check(not rotor.playing and flight.warnings.is_empty(),"retry")
	var fresh := Cobra.new(spec)
	fresh.step(1,target,bounds,camera)
	fresh.step(.2,target,bounds,camera)
	flight.observe(host,[fresh],camera)
	check(first.playing,"new actor same ID")
	fresh.take_hit(72)
	flight.observe(host,[fresh],camera)
	check(not first.playing and not rotor.playing,"death")
	flight.dispose()
	await process_frame
	check(host.get_child_count()==0,"cleanup")
	host.queue_free()
	await create_timer(.3).timeout
	AudioServer.set_bus_mute(0,previous)
	print("Flight audio failures ",failures)
	quit(0 if failures.is_empty() else 1)
