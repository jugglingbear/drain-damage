extends SceneTree
func _initialize() -> void:
	var base := "/Users/sfoley/repos/drain_damage/assets/controls/input-glyphs-v1/"
	for family in ["playstation","xbox","neutral","keyboard"]:
		for file in DirAccess.get_files_at(base+family):
			if not file.ends_with(".svg"): continue
			var pixels := Image.new()
			var error := pixels.load_svg_from_string(FileAccess.get_file_as_string(base+family+"/"+file), 2.0)
			if error != OK:
				push_error(file)
				quit(1)
				return
			pixels.resize(64,64,Image.INTERPOLATE_LANCZOS)
			pixels.save_png(base+family+"/"+file.replace(".svg",".png"))
	quit()
