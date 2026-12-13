extends Node
## Device presentation only: never changes a binding or consumes an input event.
signal changed
const Bindings = preload("res://scripts/input_bindings.gd")
const GLYPH_ASCENT := 23.0
const FAMILIES := ["auto","playstation","xbox","neutral"]
const BUTTON_IDS := {0:"south",1:"east",2:"west",3:"north",4:"back",5:"guide",6:"start",
	7:"left-stick",8:"right-stick",9:"left-shoulder",10:"right-shoulder",
	11:"dpad-up",12:"dpad-down",13:"dpad-left",14:"dpad-right"}
const NEUTRAL := {"south":"South button","east":"East button","west":"West button","north":"North button",
	"back":"Center-left","start":"Center-right","guide":"Center","left-stick":"Left stick",
	"right-stick":"Right stick","left-shoulder":"Left shoulder","right-shoulder":"Right shoulder",
	"left-trigger":"Left trigger","right-trigger":"Right trigger",
	"dpad-up":"D-pad up","dpad-down":"D-pad down","dpad-left":"D-pad left","dpad-right":"D-pad right"}
const PS := {"south":"Cross","east":"Circle","west":"Square","north":"Triangle","back":"Create",
	"start":"Options","guide":"PS","left-shoulder":"L1","right-shoulder":"R1",
	"left-trigger":"L2","right-trigger":"R2","left-stick":"L3","right-stick":"R3"}
const XBOX := {"south":"A","east":"B","west":"X","north":"Y","back":"View","start":"Menu",
	"guide":"Xbox","left-shoulder":"LB","right-shoulder":"RB","left-trigger":"LT","right-trigger":"RT",
	"left-stick":"LS","right-stick":"RS"}
static var shared: Node
var devices: Dictionary = {}
var active_device := -1
var keyboard := true
var overrides: Dictionary = {}
var axis_latches: Dictionary = {}
var sequence := 0
var deliberate_order: Dictionary = {}
const GLYPH_MANIFEST := "res://assets/controls/input-glyphs-v1/manifest.json"
var glyphs: Dictionary = {}
var glyph_textures: Dictionary = {}
var diagram: Texture2D
var diagram_anchors: Dictionary = {}

static func ensure(host: Node) -> Node:
	Bindings.ensure()
	if not is_instance_valid(shared):
		shared = load("res://scripts/input_prompts.gd").new()
		shared.name = "InputPrompts"
		host.get_tree().root.add_child.call_deferred(shared)
		shared.refresh()
	return shared

static func current() -> Node:
	return shared if is_instance_valid(shared) else null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(connection_changed)
	refresh()
	prepare_glyphs()

func _exit_tree() -> void:
	if shared == self: shared = null

func refresh() -> void:
	var found := {}
	for device in Input.get_connected_joypads():
		found[device] = {"name":Input.get_joy_name(device),"guid":Input.get_joy_guid(device)}
	sync_devices(found)

func connection_changed(_device: int, _connected: bool) -> void:
	refresh()

func sync_devices(found: Dictionary) -> void:
	var before := [devices.duplicate(true),active_device,keyboard]
	for device in devices:
		if not found.has(device):
			deliberate_order.erase(device)
			for token in axis_latches.keys():
				if token.begins_with(str(device)+":"): axis_latches.erase(token)
	var was_empty := devices.is_empty()
	devices = found.duplicate(true)
	if not devices.has(active_device):
		active_device = -1
		var newest := -1
		for device in devices:
			if int(deliberate_order.get(device,0)) > newest:
				active_device = device
				newest = int(deliberate_order.get(device,0))
		if active_device < 0: keyboard = true
		elif was_empty: keyboard = false
	if before != [devices,active_device,keyboard]: changed.emit()

static func detect(name: String) -> String:
	var value := name.to_lower()
	for token in ["dualsense","dualshock","playstation","ps4","ps5","sony"]:
		if token in value: return "playstation"
	for token in ["xbox","xinput","x-box"]:
		if token in value: return "xbox"
	return "neutral"

func family() -> String:
	if active_device < 0: return "neutral"
	var override := str(overrides.get(device_key(),"auto"))
	return detect(str(devices[active_device].name)) if override == "auto" else override

func device_key() -> String:
	if not devices.has(active_device): return ""
	var info: Dictionary = devices[active_device]
	return str(info.get("guid",""))+":"+str(info.name)

func cycle_profile() -> void:
	if active_device < 0: return
	var key := device_key()
	overrides[key] = FAMILIES[(FAMILIES.find(str(overrides.get(key,"auto")))+1)%FAMILIES.size()]
	changed.emit()

func profile_label() -> String:
	return str(overrides.get(device_key(),"auto")).capitalize()+" / "+family().capitalize()

func _input(event: InputEvent) -> void:
	observe(event)

func observe(event: InputEvent) -> void:
	var deliberate := false
	if event is InputEventJoypadButton:
		deliberate = event.pressed
	elif event is InputEventJoypadMotion:
		var token := "%d:%d" % [event.device,event.axis]
		var value := absf(event.axis_value)
		if value < 0.25: axis_latches[token] = false
		if value >= 0.65 and not axis_latches.get(token,false):
			axis_latches[token] = true
			deliberate = true
	elif (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventMouseButton and event.pressed):
		if not keyboard:
			keyboard = true
			changed.emit()
		return
	if deliberate and devices.has(event.device):
		sequence += 1
		deliberate_order[event.device] = sequence
		var different := keyboard or active_device != event.device
		keyboard = false
		active_device = event.device
		if different: changed.emit()

func button_label(id: String, style := "") -> String:
	if style.is_empty(): style = family()
	var names: Dictionary = PS if style == "playstation" else XBOX if style == "xbox" else {}
	return str(names.get(id,NEUTRAL.get(id,id)))

func event_label(event: InputEvent, style: String) -> Dictionary:
	if event is InputEventKey:
		var code: int = event.physical_keycode if event.physical_keycode else event.keycode
		var label := OS.get_keycode_string(code)
		if event.ctrl_pressed: label = "Ctrl+"+label
		if event.alt_pressed: label = "Alt+"+label
		if event.shift_pressed: label = "Shift+"+label
		if event.meta_pressed: label = "Cmd+"+label
		return {"label":label,"family":"keyboard","id":label.to_lower()}
	if event is InputEventJoypadButton:
		var id: String = BUTTON_IDS.get(event.button_index,"button-"+str(event.button_index))
		return {"label":button_label(id,style),"family":style,"id":id}
	if event is InputEventJoypadMotion:
		var id := "left-trigger" if event.axis == JOY_AXIS_TRIGGER_LEFT else "right-trigger"
		var label := button_label(id,style)
		if event.axis < JOY_AXIS_TRIGGER_LEFT:
			id = "left-stick" if event.axis < JOY_AXIS_RIGHT_X else "right-stick"
			label = "Left stick" if id == "left-stick" else "Right stick"
			label += (" left" if event.axis_value < 0 else " right") if event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_RIGHT_X] else (" up" if event.axis_value < 0 else " down")
		return {"label":label,"family":style,"id":id}
	if event is InputEventMouseButton:
		return {"label":"Mouse "+str(event.button_index),"family":"keyboard","id":"mouse"}
	return {"label":event.as_text(),"family":style,"id":""}

func binding(action: String, mode := "active") -> Dictionary:
	var use_keyboard := keyboard if mode == "active" else mode == "keyboard"
	var style := "keyboard" if use_keyboard else family()
	if InputMap.has_action(action):
		for event in InputMap.action_get_events(action):
			var is_key := event is InputEventKey or event is InputEventMouseButton
			if is_key != use_keyboard: continue
			if not is_key and event.device != -1 and event.device != active_device: continue
			return event_label(event,style)
	return {"label":"Unbound","family":style,"id":""}

func label(action: String, mode := "active") -> String:
	return str(binding(action,mode).label)

func labels(action: String, mode := "active") -> String:
	var use_keyboard := keyboard if mode == "active" else mode == "keyboard"
	var names := PackedStringArray()
	if InputMap.has_action(action):
		for event in InputMap.action_get_events(action):
			var is_key := event is InputEventKey or event is InputEventMouseButton
			if is_key != use_keyboard: continue
			if not is_key and event.device != -1 and event.device != active_device: continue
			var name: String = event_label(event,"keyboard" if use_keyboard else family()).label
			if name not in names: names.append(name)
	return " / ".join(names) if not names.is_empty() else "Unbound"

func prepare_glyphs() -> void:
	if not glyphs.is_empty(): return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GLYPH_MANIFEST))
	glyphs = data.glyphs
	diagram = load("res://"+str(data.neutral_diagram.path))
	diagram_anchors = data.neutral_diagram.anchors
	for id in glyphs:
		glyph_textures[id] = load("res://"+str(glyphs[id].path))

func glyph(spec: Dictionary) -> Texture2D:
	prepare_glyphs()
	var id := str(spec.id)
	if id.begins_with("dpad-"): id = "dpad"
	if id == "kp enter": id = "keypad-enter"
	return glyph_textures.get(str(spec.family)+"/"+id)

func draw_prompt(host: CanvasItem, action: String, verb: String, point: Vector2, mode := "active") -> void:
	draw_binding(host,binding(action,mode),verb,point)

func draw_binding(host: CanvasItem, spec: Dictionary, verb: String, point: Vector2) -> void:
	var icon := glyph(spec)
	var cursor := point
	if icon:
		host.draw_texture_rect(icon,Rect2(cursor-Vector2(0,GLYPH_ASCENT),Vector2(32,32)),false)
		cursor.x += 38
	else:
		# Unknown/remapped keys retain their complete name in a sized keycap.
		var width := maxf(28,ThemeDB.fallback_font.get_string_size(spec.label,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+12)
		host.draw_style_box(keycap_style(),Rect2(cursor-Vector2(0,20),Vector2(width,26)))
		host.draw_string(ThemeDB.fallback_font,cursor+Vector2(6,-1),spec.label,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("f1eee4"))
		cursor.x += width+8
	host.draw_string(ThemeDB.fallback_font,cursor,verb,HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("f1eee4"))

func keycap_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("20343d")
	style.border_color = Color("93dfc4")
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	return style
