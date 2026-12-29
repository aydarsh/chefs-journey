# Глава 1. Жесты от сдвига укропа до передачи подноса, повтор и сброс попытки.
extends "res://tests/ui_support.gd"

class Slot extends "res://platform/local_save.gd":
	var fail := ""
	func save(data: Dictionary) -> bool:
		if fail=="before":
			fail = ""
			return false
		var ok := super.save(data)
		if fail=="after":
			fail = ""
			return false
		return ok

func start_game(slot, dims: Vector2):
	var app = Scene.instantiate()
	app.store = slot
	root.add_child(app)
	app.set_anchors_preset(Control.PRESET_TOP_LEFT)
	app.size = dims
	app.layout(dims,1.3)
	return app

func reload_game(app):
	var slot = app.store
	var dims: Vector2 = app.size
	var previous: Dictionary = app.rules.state
	app.free()
	app = start_game(slot,dims)
	app.act("continue")
	check(previous==app.rules.state,"resume "+previous.step)
	return app

func touch_room(app, target: String) -> void:
	var p: Vector2
	match target:
		"mentor","colleague":
			p = app.room.npc_center(target)
		"sign":
			p = Vector2(176,211)
		_:
			p = app.room.OBJECTS[target].get_center()
	var spot: Vector2 = p*app.hud.size/app.room.ART
	check(app.hud.hit(spot)=="","uncovered "+target)
	check(app.room.target(p)==("mentor" if target=="sign" else target),"object "+target)
	finger(app,spot,true)
	finger(app,spot,false)

func check_free_room(app) -> void:
	check(not app.hud.zones.has("mentor") and not app.hud.zones.has("table"),"no first travel buttons")
	check(app.hud.hit(Vector2(app.hud.size.x*.25,app.hud.size.y-44))=="","former table button")

func exercise(app, actions: String) -> bool:
	for action in actions.split(" "):
		if action in ["shelf","colleague","fridge","table","mentor","sign"]:
			check_free_room(app)
			touch_room(app,action)
		elif app.hud.zones.has(action):
			press(app,action)
		else:
			check(false,"Missing %s in %s %s %s" % [action,app.rules.state.step,app.modal,app.hud.zones.keys()])
			return false
		app._process(10)
		app._process(1)
		app._process(1)
		var probe := Probe.new()
		probe.live = true
		probe.size = app.size
		probe.factor = 1.3
		probe.sample = app.hud.sample
		probe.show_state(app.hud.state,app.modal,false,"",false)
		for issue in probe.clipped:
			check(false,action+" "+issue)
		check_controls(probe,[])
		probe.free()
	return true

func check_intro(dims: Vector2) -> void:
	var app = start_game(Slot.new("user://intro-%s.json"%Time.get_ticks_usec()),dims)
	press(app,"start")
	check_free_room(app)
	check(app.hud.hit(Vector2(dims.x*.5,36))=="","former mentor button")
	touch_room(app,"colleague")
	check(app.motion.moving,"AC1.1 approach during opening")
	app.act("back")
	app._process(30)
	check(app.rules.state.step=="kitchen" and app.rules.state.branch=="","AC1.7 wait and cancel")
	check(app.room.target(Vector2(195,122))!="mentor","no service window")
	exercise(app,"sign b")
	touch_room(app,"table")
	app._process(.05)
	touch_room(app,"shelf")
	app._process(10)
	app._process(.1)
	check(app.rules.state.step=="shelf","shelf replaces table")
	var dill: Vector2 = app.hud.art_zones.move_dill.get_center()
	finger(app,dill,true)
	finger(app,dill+Vector2(0,40),false)
	check(not app.rules.state.drawer_open,"S1 crossing dill vertically")
	if not app.rules.state.drawer_open:
		exercise(app,"move_dill")
	check_controls(app.hud,["grab","release_dill","take_onion"])
	if app.hud.zones.has("release_dill"):
		exercise(app,"release_dill move_dill")
		var grab: Vector2 = app.hud.zones.grab.get_center()
		press(app,"grab")
		finger(app,grab,true)
		finger(app,grab,false)
		check(app.rules.state.collection==["carrot"],"S1 repeat carrot must not take onion")
		if app.hud.zones.has("take_onion"):
			press(app,"take_onion")
		check(app.rules.state.collection==["carrot","onion"] and not app.hud.zones.has("grab"),"S2 carrot before onion")
	app.free()

func check_dill(app, dill: Vector2) -> void:
	var visible: bool = app.hud.zones.has("release_dill")
	check(visible,"AC2.2 release action missing")
	exercise(app,"exit stay")
	check(app.rules.state.drawer_open,"AC8.1 pause preserves reveal")
	if not visible:
		return
	exercise(app,"release_dill")
	check(not app.rules.state.drawer_open and app.rules.state.collection==["onion"],"release keeps onion")
	for delta in [Vector2(-45,0),Vector2(0,40)]:
		finger(app,dill,true)
		drag(app,dill+delta)
		finger(app,dill+delta,false)
		check(not app.rules.state.drawer_open,"S1 direction "+str(delta))
	exercise(app,"move_dill")
	finger(app,dill,true)
	drag(app,dill+Vector2(58,0))
	finger(app,dill,false)
	check(app.rules.state.collection==["onion"],"S1 repeated drag cannot take carrot")

func check_line(app, point: Vector2) -> void:
	var miss := point+Vector2(70,0)
	finger(app,miss,true)
	finger(app,miss,false)
	check(app.rules.state.cuts.potato==0,"C2 miss")
	finger(app,point,true)
	drag(app,point+Vector2(0,35))
	finger(app,point,false,0,true)
	check(app.rules.state.cuts.potato==0,"C2 cancelled stroke")
	finger(app,point,true)
	app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	finger(app,point,false)
	check(app.rules.state.cuts.potato==0,"C2 focus lost")
	var rev: int = app.rules.state.revision
	finger(app,point-Vector2(0,52),true)
	drag(app,point)
	finger(app,point+Vector2(0,52),false)
	finger(app,point+Vector2(0,52),false)
	check(app.rules.state.revision==rev+1 and app.rules.state.cuts.potato==3,"C2 one cut one write")
	var bowl: Vector2 = app.hud.size*Vector2(.48,.77)
	app._process(.6)
	var probe := Probe.new()
	probe.size = app.hud.size
	probe.state = app.hud.state
	probe.slicing = app.hud.slicing
	probe.measuring = true
	var panels := preload("res://chapters/01-carrot/panels.gd")
	panels.board(probe)
	var tip := "Порция готова. Переложи её в миску."
	check("Режу…" in probe.labels and tip not in probe.labels,"C2 no early bowl hint")
	finger(app,bowl,true)
	finger(app,bowl,false)
	check(app.hud.hit(bowl)=="" and app.rules.state.bowls.is_empty(),"C2 no early transfer")
	app._process(.31)
	probe.labels.clear()
	panels.board(probe)
	check("Выбери миску" in probe.labels and tip in probe.labels and app.hud.hit(bowl)=="bowl_potato","C2 hint and target together")
	probe.free()

func check_portion(app) -> void:
	var initial: Rect2 = app.hud.zones.portions
	for key in ["bowl_onion","bowl_onion","bowl_carrot","exit stay"]:
		exercise(app,key)
		var area: Rect2 = app.hud.zones.portions
		check(area.get_center().y>initial.get_center().y+28 and area.end.y<app.hud.zones.bowl_onion.position.y,"AC5.2 visible portion at edge")
		check(app.rules.state.first.wrong and app.rules.state.bowls.is_empty(),"AC5.3 no transfer on error")

func check_call(app) -> void:
	press(app,"call_mentor")
	app._process(.25)
	check(not app.motion.moving and app.rules.state.step=="kitchen" and not app.hud.zones.has("submit"),"AC6.3 premature handoff")
	if app.rules.state.step!="kitchen":
		return
	check(app.room.mentor_turn>0 and app.room.mentor_turn<1,"AC6.3 turning")
	app.act("back")
	app._process(1)
	check(app.rules.state.step=="kitchen" and app.room.mentor_turn<0,"D2 cancel")
	press(app,"call_mentor")
	app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	app._process(1)
	check(app.rules.state.step=="kitchen" and app.room.mentor_turn<0,"D2 focus loss")
	press(app,"call_mentor")
	app._process(.4)
	app.act("call_mentor")
	app._process(.25)
	check(app.rules.state.step=="handoff" and app.hud.zones.has("submit"),"AC6.3 explicit handoff")

func run() -> void:
	for dims in [Vector2(360,694), Vector2(412,915)]:
		check_intro(dims)
		var slot := Slot.new("user://first-%s.json"%Time.get_ticks_usec())
		var app = start_game(slot,dims)
		if not exercise(app,"start mentor a open sample:onion back sample:potato back sample:carrot back close colleague back fridge open_drawer inspect_fridge back shelf take_onion"):
			app.free()
			continue
		var dill: Vector2 = app.hud.art_zones.move_dill.get_center()
		finger(app,dill,true)
		drag(app,dill+Vector2(74,0))
		finger(app,dill+Vector2(74,0),false)
		check(app.rules.state.drawer_open and app.rules.state.collection==["onion"],"reveal not collect")
		check_dill(app,dill)
		app = reload_game(app)
		if not exercise(app,"grab back call_mentor help_potato back table drawer drawer"):
			app.free()
			continue
		var handle: Vector2 = app.hud.art_zones.drawer.get_center()
		finger(app,handle,true)
		finger(app,handle+Vector2(35,0),false)
		check(not app.rules.state.first.drawer,"S3 horizontal drag")
		if app.rules.state.first.drawer:
			press(app,"drawer")
		finger(app,handle,true)
		finger(app,handle+Vector2(0,65),false)
		check(app.rules.state.first.drawer,"opened")
		exercise(app,"exit stay")
		check(app.rules.state.first.drawer and app.modal=="","drawer after pause")
		app = reload_game(app)
		if not exercise(app,"take_potato unload_potato unload_carrot unload_onion board pick_potato shape_rounds shape_wedges change_shape shape_wedges"):
			app.free()
			continue
		var point: Vector2 = app.hud.zones.cut.get_center()
		check_line(app,point)
		check_portion(app)
		app = reload_game(app)
		var portion: Vector2 = app.hud.zones.portions.get_center()
		finger(app,portion,true)
		drag(app,app.hud.zones.bowl_potato.get_center())
		finger(app,app.hud.zones.bowl_potato.get_center(),false)
		check(app.rules.state.bowls==["potato"],"B3 drag from edge")
		if not exercise(app,"pick_onion shape_rings cut bowl_onion pick_carrot shape_rounds cut bowl_carrot take_tray"):
			app.free()
			continue
		check_free_room(app)
		touch_room(app,"table")
		press(app,"stop")
		check(not app.motion.moving and app.rules.state.step=="kitchen","stop with tray")
		touch_room(app,"mentor")
		app._process(.23)
		if dims.x==360:
			check_call(app)
		else:
			app._process(10)
			app._process(1)
		app = reload_game(app)
		app._process(60)
		check(app.rules.state.tray.size()==3 and app.rules.state.step=="handoff","D2 waiting retains tray")
		slot.fail = "before"
		press(app,"submit")
		check(app.modal=="submit_error" and slot.load_profile().tray.size()==3,"retry keeps tray")
		slot.fail = "after"
		if exercise(app,"retry diary replay"):
			check(app.rules.state.branch!="" and app.rules.state.collection==[] and app.rules.state.first.hint=="","fresh basket")
			var previous: Dictionary = slot.load_profile().diary
			check("холодильника" in previous.cold_kitchen,"previous page")
			exercise(app,"colleague back fridge")
			check(not app.rules.state.hinted and not app.hud.zones.has("inspect_fridge"),"no hint on entry")
			slot.fail = "before"
			press(app,"open_drawer")
			check(app.modal=="error" and slot.load_profile().first.fridge_stage=="unseen","drawer rollback")
			slot.fail = "after"
			exercise(app,"retry")
			app = reload_game(app)
			check(app.rules.state.first.get("fridge_stage")=="empty" and not app.rules.state.hinted,"persist empty")
			exercise(app,"back colleague")
			slot.fail = "before"
			press(app,"check_together")
			check(app.modal=="error" and slot.load_profile().step=="colleague","retry help")
			slot.fail = "after"
			exercise(app,"retry")
			app = reload_game(app)
			check(app.rules.state.step=="shelf" and app.hud.zones.has("grab") and app.rules.state.collection.is_empty(),"help persists before grab")
			exercise(app,"back fridge inspect_fridge back shelf grab back")
			app = reload_game(app)
			check(app.rules.state.first.hint=="colleague" and app.rules.state.collection==["carrot"],"confirmed pickup after help")
			app.act("exit")
			app.act("leave")
			check(app.modal=="continue","leave to chapter list")
			app.act("diary")
			check(app.modal=="old_diary" and app.hud.state.diary==previous,"old page while replaying")
			app.act("back")
			app.act("continue")
			app.act("exit")
			app.act("reset")
			app.act("stay")
			app.act("stay")
			check(app.rules.state.first.hint=="colleague" and app.modal=="","cancel reset")
			app.act("exit")
			app.act("reset")
			app.act("leave")
			check(app.modal=="tasks" and slot.load_profile().attempt_id=="","reset")
			app.free()
			app = start_game(slot,dims)
			app.act("diary")
			check(app.modal=="diary" and app.hud.state.diary==previous,"old page after reset and reboot")
			press(app,"restart_first")
			check(app.rules.state.branch=="" and app.rules.state.diary==previous,"start before the task")
		app.free()
	print("First chapter touch tests, failures ",failures)
	quit(failures)
