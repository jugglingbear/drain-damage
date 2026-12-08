extends SceneTree
const Prompts = preload("res://scripts/input_prompts.gd")
const Bindings = preload("res://scripts/input_bindings.gd")
const Dialogue = preload("res://scripts/dialogue.gd")
const Story = preload("res://scripts/story_dialogue.gd")
var failures: Array[String] = []
var checks := 0
func require(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)
func _initialize() -> void: call_deferred("run_checks")
func button(device: int, index: int, pressed := true) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = index
	event.pressed = pressed
	return event
func key(code: Key, pressed := true) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	return event
func motion(device: int, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = JOY_AXIS_RIGHT_X
	event.axis_value = value
	return event
func dispatch(event: InputEvent) -> void:
	Input.parse_input_event(event.duplicate())
	Input.flush_buffered_events()
func run_checks() -> void:
	# Exercise the normal application root, not a replacement control screen.
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var prompts = Prompts.current()
	var ps := {1:{"name":"Sony DualSense Wireless Controller","guid":"ps"}}
	var xbox := {2:{"name":"Xbox Wireless Controller","guid":"xb"}}
	var unknown := {3:{"name":"Mystery USB Pad","guid":"unknown"}}
	for device_set in [ps,xbox,unknown]:
		prompts.sync_devices({})
		prompts.sync_devices(device_set)
		scene.menu_index = 1
		scene.handle_menu(key(KEY_ENTER))
		require(scene.showing_controls and scene.controls_page == 1,"One pad must open its layout")
		var expected: String = "playstation" if device_set == ps else "xbox" if device_set == xbox else "neutral"
		require(prompts.family() == expected,"Incorrect family: "+expected)
		require(prompts.label("dialogue_skip") == {"playstation":"Circle","xbox":"B","neutral":"East button"}[expected],"Skip name wrong")
		require(prompts.label("dialogue_next") == {"playstation":"Cross","xbox":"A","neutral":"South button"}[expected],"Continue name wrong")
	prompts.sync_devices({})
	require(prompts.keyboard and scene.controls_page == 0,"Disconnect must restore keyboard")
	prompts.sync_devices(ps)
	var multiple := ps.duplicate(true)
	multiple.merge(xbox)
	prompts.sync_devices(multiple)
	require(prompts.active_device == 1,"Hot plug stole active device")
	prompts.observe(motion(2,0.2))
	require(prompts.active_device == 1,"Drift stole active device")
	prompts.observe(button(2,JOY_BUTTON_A))
	require(prompts.active_device == 2 and prompts.family() == "xbox","Deliberate second controller input ignored")
	prompts.observe(motion(1,0.8))
	require(prompts.active_device == 1,"Deliberate stick input ignored")
	prompts.observe(key(KEY_A))
	require(prompts.keyboard,"Keyboard did not take over")
	prompts.observe(motion(1,0.82))
	require(prompts.keyboard,"Held stick stole keyboard focus")
	prompts.observe(motion(1,0.0))
	prompts.observe(motion(1,-0.9))
	require(not prompts.keyboard,"Rearmed deliberate stick ignored")
	prompts.sync_devices(xbox)
	require(prompts.active_device == 2,"Disconnect did not select remaining pad")
	prompts.cycle_profile()
	require(prompts.family() == "playstation","Manual glyph override unavailable")
	require(prompts.label("dialogue_skip") == "Circle","Override did not change glyph family")
	prompts.cycle_profile()
	require(prompts.family() == "xbox","Override cycle wrong")
	prompts.cycle_profile()
	require(prompts.family() == "neutral","Neutral override unavailable")
	prompts.cycle_profile()
	require(prompts.family() == "xbox","Automatic override restore wrong")
	var original := InputMap.action_get_events("dialogue_skip")
	InputMap.action_erase_events("dialogue_skip")
	var replacement := key(KEY_R)
	InputMap.action_add_event("dialogue_skip",replacement)
	var pad_replacement := button(-1,JOY_BUTTON_Y)
	InputMap.action_add_event("dialogue_skip",pad_replacement)
	Bindings.ensure()
	require(InputMap.action_get_events("dialogue_skip").size() == 2,"Defaults overwrote remap")
	prompts.observe(key(KEY_R))
	require(prompts.label("dialogue_skip") == "R","Keyboard prompt ignored remap")
	prompts.observe(button(2,JOY_BUTTON_Y))
	require(prompts.label("dialogue_skip") == "Y","Pad prompt ignored remap")
	var dialogue := Dialogue.new()
	root.add_child(dialogue)
	for skip_event in [key(KEY_R),button(2,JOY_BUTTON_Y)]:
		dialogue.start(Story.OPENING)
		dialogue.release_guard = 0
		dispatch(skip_event)
		dialogue.tick(0.01,false)
		require(not dialogue.active,"Displayed remapped input did not skip")
		skip_event.pressed = false
		dispatch(skip_event)
		await process_frame
	InputMap.action_erase_events("dialogue_skip")
	for event in original: InputMap.action_add_event("dialogue_skip",event)
	for skip_event in [key(KEY_TAB),button(2,JOY_BUTTON_B)]:
		dialogue.start(Story.OPENING)
		dialogue.release_guard = 0
		dispatch(skip_event)
		dialogue.tick(0.01,false)
		require(not dialogue.active,"Default skip input failed")
		skip_event.pressed = false
		dispatch(skip_event)
		await process_frame
	dialogue.start(Story.OPENING)
	dialogue.release_guard = 0
	dispatch(key(KEY_SPACE))
	dialogue.tick(0.01,false)
	require(dialogue.active and dialogue.revealed == dialogue.current_text().length(),"Space must reveal, not skip")
	dispatch(key(KEY_SPACE,false))
	InputMap.action_erase_events("dialogue_skip")
	require(prompts.label("dialogue_skip") == "Unbound","Missing mapping invented a button")
	for event in original: InputMap.action_add_event("dialogue_skip",event)
	dialogue.queue_free()
	scene.queue_free()
	await process_frame
	print(JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
