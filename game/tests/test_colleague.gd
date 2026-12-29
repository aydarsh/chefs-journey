extends "res://tests/test_trace_ui.gd"

func first_chapter() -> void:
	var app = Scene.instantiate()
	app.store = Slot.new("user://colleague-%d.json"%Time.get_ticks_usec())
	root.add_child(app)
	app.layout(Vector2(360,800),1.3)
	press(app,"start")
	kitchen(app,app.room.npc_center("colleague"),"colleague")
	var probe := Probe.new()
	probe.live = true
	probe.size = app.hud.size
	probe.show_state(app.hud.state,app.modal,false,"",false)
	check("Сотрудница кухни" in probe.labels and "На кухню" in probe.labels,"chapter 1 greeting")
	press(app,"back")
	check(app.hud.state.step=="kitchen","chapter 1 return")
	var rules = preload("res://chapters/01-carrot/rules.gd")
	var recorded: String = rules.RESULT+rules.ENDINGS.colleague
	var data: Dictionary = app.hud.state.duplicate(true)
	data.diary.cold_kitchen = recorded
	probe.show_state(data,"old_diary",false,"",false)
	check(rules.RESULT+"Сотрудница кухни подсказала про укроп." in probe.labels and data.diary.cold_kitchen==recorded,"display saved page")
	probe.free()
	app.free()

func visit(chapter: String) -> void:
	var app = Scene.instantiate()
	app.store = seed_trace()
	root.add_child(app)
	app.layout(Vector2(320,640),1.3)
	if chapter!="dessert":
		app.hud.chapter_list.scroll(app.hud,app.hud.chapter_list.limit)
	press(app,chapter)
	var room = app.room
	var initial: Vector2 = room.npc_feet("colleague")
	for i in 45:
		app._process(.025)
	check(room.npc_feet("colleague").x>initial.x and room.staff.sorting(app.motion),"sorting tomatoes "+chapter)
	check(room.target(Vector2(42,330))=="","empty sink "+chapter)
	if chapter=="dessert":
		var tap: Vector2 = room.npc_center("colleague")*app.hud.size/room.ART
		finger(app,tap,true)
		finger(app,tap,false)
		app._process(.15)
		check(app.motion.approaching("colleague") and not room.staff.sorting(app.motion),"turn toward student")
		kitchen(app,Vector2(185,365),"")
		check(app.modal=="","retargeted floor tap cancels chat")
	kitchen(app,room.npc_center("colleague"),"colleague")
	check(app.modal=="colleague" and app.hud.state.stage=="intro","greeting "+chapter+" "+app.message)
	if not failures:
		inspect(app,"Сотрудница кухни")
		inspect(app,{"dessert":"Сейчас спрошу!", "carrot":"Издалека видно!", "spoon":"Да, он меня ждёт"}[chapter])
		action(app,"back")
		kitchen(app,MENTOR,"mentor")
		action(app,"accept")
		var stage: String = app.hud.state.stage
		kitchen(app,room.npc_center("colleague"),"colleague")
		inspect(app,"Сотрудница кухни")
		inspect(app,{"dessert":"А грушу учуяли?", "carrot":"А я со сметаной люблю!", "spoon":"Да, чесночный!"}[chapter])
		action(app,"back")
		kitchen(app,TABLE,"table")
		check(stage!="intro" and app.hud.state.stage==stage and app.modal.ends_with("_table"),"resume work "+chapter)
	app.free()

func run() -> void:
	first_chapter()
	for chapter in ["dessert","carrot","spoon"]:
		visit(chapter)
	print("Colleague failures ",failures)
	quit(failures)
