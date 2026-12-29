extends "res://tests/ui_support.gd"

func mouse(app, point: Vector2, button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = app.hud.get_global_transform()*point
	event.button_index = button
	event.pressed = down
	app._input(event)

func run() -> void:
	for dims in [Vector2(360,640),Vector2(360,800),Vector2(412,915)]:
		var slot := Storage.new("user://chapter-list-%d.json" % randi())
		var app = boot(slot,dims)
		press(app,"exit")
		var h = app.hud
		var list = h.chapter_list
		var before := slot.profile.duplicate(true)
		check(app.modal=="tasks" and h.zones.size()==2 and h.zones.has("start") and h.zones.has("music"),"only first chapter open")
		var p: Vector2 = h.zones.start.get_center()
		finger(app,p,true)
		check(app.modal=="tasks","defer selection")
		drag(app,p-Vector2(0,100))
		check(list.offset==100,"drag measured in dp")
		drag(app,p)
		finger(app,p,false)
		check(app.modal=="tasks" and list.offset==0,"drag back is not a tap")
		finger(app,p,true)
		finger(app,p,false,0,true)
		finger(app,p,true)
		app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		finger(app,p,false)
		check(app.modal=="tasks" and slot.profile==before,"cancel and focus loss")
		mouse(app,p,MOUSE_BUTTON_LEFT,true)
		mouse(app,p,MOUSE_BUTTON_WHEEL_DOWN,true)
		mouse(app,p,MOUSE_BUTTON_LEFT,false)
		check(list.offset>0 and app.modal=="tasks","wheel cancels click")
		for i in 12:
			mouse(app,p,MOUSE_BUTTON_WHEEL_DOWN,true)
		check(list.offset==list.limit and h.hit(p)=="" and h.zones.size()==1 and h.zones.has("music"),"locked end, no stale targets")
		for i in 12:
			mouse(app,p,MOUSE_BUTTON_WHEEL_UP,true)
		check(list.offset==0 and h.hit(p)=="start" and slot.profile==before,"wheel back")
		if dims.y==800:
			mouse(app,p,MOUSE_BUTTON_LEFT,true)
			mouse(app,p,MOUSE_BUTTON_LEFT,false)
		else:
			finger(app,p,true)
			finger(app,p+Vector2(0,4),false)
		check(app.modal=="" and app.rules.state.step=="kitchen","direct start")
		app.free()
	print("Chapter list failures ",failures)
	quit(failures)
