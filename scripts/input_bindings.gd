extends RefCounted
## Defaults shared by the early controls menu and gameplay. Existing mappings always win.
static var existing: Dictionary = {}

static func ensure() -> void:
	existing.clear()
	for action in InputMap.get_actions(): existing[action] = true
	add_action("left", [KEY_A])
	add_action("right", [KEY_D])
	add_action("jump", [KEY_SPACE])
	add_action("move_up", [KEY_W])
	add_action("move_down", [KEY_S])
	add_action("aim_left", [KEY_LEFT])
	add_action("aim_right", [KEY_RIGHT])
	add_action("aim_up", [KEY_UP])
	add_action("aim_down", [KEY_DOWN])
	add_action("shoot", [KEY_ENTER, KEY_KP_ENTER, KEY_J, KEY_X])
	add_action("special", [KEY_K])
	add_action("aim_up_left_stationary", [KEY_Z])
	add_action("aim_up_right_stationary", [KEY_V])
	add_action("dialogue_next", [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE])
	add_action("dialogue_skip", [KEY_TAB])
	add_action("return_title", [KEY_Q])
	add_action("pause_game", [KEY_ESCAPE])
	add_pad_button("left", JOY_BUTTON_DPAD_LEFT)
	add_pad_button("right", JOY_BUTTON_DPAD_RIGHT)
	add_pad_button("aim_up_left_stationary", JOY_BUTTON_LEFT_SHOULDER)
	add_pad_button("aim_up_right_stationary", JOY_BUTTON_RIGHT_SHOULDER)
	add_pad_button("jump", JOY_BUTTON_A)
	add_pad_button("move_up", JOY_BUTTON_DPAD_UP)
	add_pad_button("move_down", JOY_BUTTON_DPAD_DOWN)
	add_pad_button("shoot", JOY_BUTTON_X)
	add_pad_button("special", JOY_BUTTON_B)
	add_action("plant_aim", [])
	add_pad_axis("plant_aim", JOY_AXIS_TRIGGER_LEFT, 1.0)
	set_deadzone("plant_aim", 0.25)
	add_pad_button("pause_game", JOY_BUTTON_START)
	add_pad_button("dialogue_next", JOY_BUTTON_A)
	add_pad_button("dialogue_skip", JOY_BUTTON_B)
	add_pad_axis("left", JOY_AXIS_LEFT_X, -1.0)
	add_pad_axis("right", JOY_AXIS_LEFT_X, 1.0)
	add_pad_axis("shoot", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	add_pad_axis("move_up", JOY_AXIS_LEFT_Y, -1.0)
	add_pad_axis("aim_left", JOY_AXIS_RIGHT_X, -1.0)
	add_pad_axis("aim_right", JOY_AXIS_RIGHT_X, 1.0)
	add_pad_axis("aim_up", JOY_AXIS_RIGHT_Y, -1.0)
	add_pad_axis("move_down", JOY_AXIS_LEFT_Y, 1.0)
	add_pad_axis("aim_down", JOY_AXIS_RIGHT_Y, 1.0)
	for action in ["move_up","move_down","aim_left","aim_right"]:
		set_deadzone(action,0.25)
	set_deadzone("aim_up", 0.25)
	set_deadzone("aim_down", 0.25)
	set_deadzone("left", 0.25)
	set_deadzone("right", 0.25)
	set_deadzone("shoot", 0.25)

static func add_action(action: String, keys: Array) -> void:
	if existing.has(action): return
	InputMap.add_action(action)
	for key: int in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(action,event)

static func add_pad_button(action: String, button: JoyButton) -> void:
	if existing.has(action): return
	var event := InputEventJoypadButton.new()
	event.device = -1
	event.button_index = button
	InputMap.action_add_event(action,event)

static func add_pad_axis(action: String, axis: JoyAxis, value: float) -> void:
	if existing.has(action): return
	var event := InputEventJoypadMotion.new()
	event.device = -1
	event.axis = axis
	event.axis_value = value
	InputMap.action_add_event(action,event)

static func set_deadzone(action: String, value: float) -> void:
	if not existing.has(action): InputMap.action_set_deadzone(action,value)
