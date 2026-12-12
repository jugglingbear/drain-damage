extends RefCounted

const ROOT := "res://assets/ui/toolbox/"
const COLUMNS := 4
const PAGE := 8
const OK_RECT := Rect2(822,474,116,48)
const Prompts = preload("res://scripts/input_prompts.gd")
var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/toolbox.json"))
var textures: Dictionary = {}
var items: Array = []
var index := 0
var level := 1

func begin(hero: String, number: int) -> bool:
	level = number
	index = 0
	items.clear()
	if not catalog.level_overrides.get(str(level),level%2 == 1): return false
	for item in catalog.items:
		if item.hero == hero and level in item.get("levels",[level]): items.append(item)
	return not items.is_empty()

func move(direction: Vector2i) -> void:
	var next := index + direction.x + COLUMNS*direction.y
	if direction.y > 0 and (index/COLUMNS+1)*COLUMNS < items.size():
		next = mini(next,items.size()-1)
	if next >= 0 and next < items.size(): index = next

func equipped(hero: Dictionary) -> Dictionary:
	var result := hero.duplicate(true)
	var item: Dictionary = items[index]
	result.weapon_id = item.id
	result.weapon = item.label.to_upper()
	result.aim = item.aim
	return result

func slot(i: int) -> Rect2:
	if items.size() == 1: return Rect2(345,143,270,244)
	return Rect2(100+193*(i%COLUMNS),130+139*((i%PAGE)/COLUMNS),181,130)

func line(canvas: Node2D, value: String, y: int, size: int) -> void:
	canvas.draw_string(ThemeDB.fallback_font,Vector2(0,y),value,HORIZONTAL_ALIGNMENT_CENTER,960,size)

func texture(file: String) -> Texture2D:
	if not textures.has(file): textures[file] = load(ROOT+file)
	return textures[file]

func draw(canvas: Node2D) -> void:
	canvas.draw_texture_rect(texture("background.webp"),Rect2(0,0,960,540),false)
	canvas.draw_rect(Rect2(0,0,960,108),Color(0,0,0,.8))
	line(canvas,"CHOOSE YOUR TOOL",49,32)
	line(canvas,"%s    /    LEVEL %d" % [items[index].hero.to_upper(),level],86,20)
	var first := index-index%PAGE
	for i in range(first,mini(first+PAGE,items.size())):
		var rect := slot(i)
		canvas.draw_rect(rect,Color(0,0,0,.67))
		var side := rect.size.y-30
		var origin := rect.position+Vector2((rect.size.x-side)/2,2)
		canvas.draw_texture_rect(texture(items[i].id+".png"),Rect2(origin,Vector2.ONE*side),false)
		canvas.draw_string(ThemeDB.fallback_font,rect.position+Vector2(0,rect.size.y-11),items[i].label,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,16)
		if i == index: canvas.draw_rect(rect,Color("ffca48"),false,4)
	var prompts = Prompts.current()
	canvas.draw_style_box(prompts.keycap_style(),OK_RECT)
	prompts.draw_prompt(canvas,"dialogue_next","OK",OK_RECT.get_center()+Vector2(-30,7))
