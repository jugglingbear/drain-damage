extends SceneTree

const View = preload("res://scripts/clogfather_unclogging_view.gd")

func _initialize() -> void:
	var view = View.new()
	view.prepare()
	for index in 5:
		var image: Image = view.bodies[index].get_image()
		var last := 0
		for y in range(image.get_height()-1,-1,-1):
			for x in image.get_width():
				if image.get_pixel(x,y).a > 0.39:
					last = y+1
					break
			if last: break
		var center: Vector2 = view.grounded_center(index,810,355)
		var foot := center.y+355*(float(last)/image.get_height()-.5)
		assert(absf(foot-View.FLOOR) <= 1,"Root detached from floor")
	var ribbon: Image = view.bodies[5].get_image()
	for frame in 181:
		var u := frame/180.0
		var height := 300*(1+.1*sin(u*PI))
		var travel := pow(u,3)*380
		if travel >= height: break
		var row := roundi(lerpf(16,479,1-travel/height))
		var inside := 0
		for x in ribbon.get_width():
			if ribbon.get_pixel(x,row).a <= .39: continue
			var contact: Vector2 = view.rope_point(1-travel/height,x,u,height,travel)
			assert(absf(contact.y-View.OUTLET.y)<.01)
			if absf(contact.x-View.OUTLET.x)<12: inside += 1
		assert(inside > 0,"Missing ribbon at the outlet")
	print("PASS: five painted root baselines and moving outlet contact")
	quit()
