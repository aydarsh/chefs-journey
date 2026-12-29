# Глава 5. Упаковка, поиск видимой надписи и возврат к полке.
extends "res://tests/test_trace_ui.gd"

const Morning = preload("res://chapters/05-label/rules.gd")
const Fridge := Vector2(49,624)

class MorningSlot extends Slot:
	var fault := ""
	var attempts := 0

	func finish(id: String) -> bool:
		attempts += 1
		if fault=="deny":
			return false
		var ok := super.finish(id)
		return ok and fault!="lost"

	func load_profile() -> Dictionary:
		if fault=="lost":
			unreadable = true
			return {}
		return super.load_profile()

func fourth_page() -> MorningSlot:
	var data := Fixtures.completed(4)
	var slot := MorningSlot.new("user://morning-ui-%d.json"%Time.get_ticks_usec())
	check(slot._stage(data) and slot._publish(data),"chapter 4 page")
	slot.load_profile()
	return slot

func listed(slot: Slot, dims: Vector2):
	var app = Scene.instantiate()
	app.store = slot
	root.add_child(app)
	app.hud.scale = Vector2.ONE*2
	app.hud.position = Vector2(0,68)
	app.layout(dims,1.3)
	for i in 2:
		var low := dims-Vector2(45,34)
		finger(app,low,true)
		drag(app,Vector2(low.x,64))
		finger(app,Vector2(low.x,64),false)
	check(app.modal in ["tasks","continue"],"swipe did not launch a chapter")
	return app

func inspect(app, expected := "") -> void:
	var h = app.hud
	var probe := Probe.new()
	probe.size = h.size
	probe.factor = h.factor
	probe.profile = h.profile
	probe.problem = h.problem
	probe.morning.play = app.finale.morning_play
	probe.chapter_list.offset = h.chapter_list.offset
	probe.show_state(h.state,h.modal,h.walking,h.hint,false)
	if expected!="":
		check(expected in probe.labels,"%s missing in %s" % [expected,probe.labels])
	if h.state.get("task")=="morning":
		for message in probe.clipped:
			check(false,message+" "+str(h.size))
		check(probe.zones==h.zones,"stale HUD "+h.modal)
	check_controls(h,[])
	probe.free()

func action(app, key: String) -> void:
	inspect(app)
	app.delivery_guard_until = 0
	if key in app.hud.art_zones:
		var p: Vector2 = app.hud.art_zones[key].get_center()
		check(app.hud.hit(p)==key,"art "+key)
		finger(app,p,true)
		finger(app,p,false)
	else:
		press(app,key)
	if app.finale.morning_play.busy():
		app._process(.24)
		check(app.hud.art_zones.is_empty() and not app.hud.zones.has("finish") and
			not app.hud.zones.has("call") and not app.hud.zones.has("label") and not app.hud.zones.has("open_morning"),"locked during "+key)
	app._process(1.2)

func start_walk(app, target: Vector2) -> void:
	app.delivery_guard_until = 0
	var p: Vector2 = target*app.hud.size/app.room.ART
	finger(app,p,true)
	finger(app,p,false)
	app._process(.05)
	check(app.motion.moving,"walking to "+str(target))

func assignment(app, chat: bool) -> void:
	inspect(app,"05  ·  Чтобы утром нашли")
	action(app,"label")
	check(app.finale.playing_morning() and app.room.shared and app.hud.state.stage=="intro","new assignment")
	if failures:
		return
	kitchen(app,TABLE,"table")
	check(app.modal=="" and app.hud.state.stage=="intro" and not app.hud.zones.has("seal"),"no work before acceptance")
	if chat:
		kitchen(app,app.room.npc_center("colleague"),"colleague")
		inspect(app,"Заканчиваешь смену?")
		action(app,"back")
	kitchen(app,app.room.npc_center("mentor"),"mentor")
	check(not app.hud.zones.has("ask"),"direct answer")
	action(app,"accept")
	check(app.modal=="" and app.hud.state.stage=="wrap","agreement")
	if chat:
		kitchen(app,app.room.npc_center("colleague"),"colleague")
		inspect(app,"Утром я все свёртки перебрала, пока нашла свой")
		action(app,"back")
		check(app.modal=="" and app.hud.state.stage=="wrap","conversation keeps assignment")
	start_walk(app,TABLE)
	action(app,"note")
	check(app.modal=="morning_note" and not app.motion.moving,"interruption")
	action(app,"back")
	check(app.modal=="" and not app.motion.moving,"canceled arrival")
	kitchen(app,TABLE,"table")
	check(app.modal=="morning_table" and app.music.current=="work","table")
	check(not app.hud.art_zones.has("verify") and not app.hud.art_zones.has("verify2"),"no redundant check")
	action(app,"seal")
	action(app,"label")
	check(app.room.has_load() and app.modal=="" and app.hud.state.stage=="parcel","one parcel")
	inspect(app,"Коснись холодильника")
	start_walk(app,Fridge)
	check(app.motion.approaching("fridge"),"fridge target")
	action(app,"stop")
	check(app.modal=="" and not app.motion.moving and app.room.has_load(),"stopped with package")
	start_walk(app,Fridge)
	app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	app._process(.8)
	check(app.modal=="" and not app.motion.moving and app.room.has_load(),"pause cancels arrival")
	kitchen(app,Fridge,"fridge")
	check(app.modal=="morning_shelf" and app.motion.position==Vector2(136,666),"door")

func finish_task(app, turn: bool) -> void:
	action(app,"narrow_spot" if turn else "wide")
	check(not app.room.has_load() and app.hud.state.route=="","parcel set down")
	if turn:
		check(not app.hud.zones.has("turn"),"no room to turn")
		action(app,"call")
		check(app.hud.state.stage=="blocked" and app.hud.state.slot=="narrow","invisible")
		action(app,"wide")
		check(app.hud.state.stage=="blocked" and not app.hud.zones.has("call"),"mentor stays")
		action(app,"back")
		check(app.room.npc_feet("mentor").distance_to(app.motion.position)<110,"mentor waits at fridge")
		kitchen(app,Fridge,"fridge")
		check(app.hud.state.stage=="blocked" and not app.hud.zones.has("call"),"no second call after return")
	else:
		action(app,"copy_spot")
		check(app.hud.state.route=="copy" and app.hud.state.stage=="shelf","visible label")
	var method := "turn" if turn else "copy"
	var slot = app.store
	var previous: Dictionary = slot.profile.duplicate(true)
	var key := "turn" if turn else "call"
	if not app.hud.zones.has(key):
		check(false,"missing "+key)
		return
	var p: Vector2 = app.hud.zones[key].get_center()
	app.delivery_guard_until = 0
	for i in 2:
		finger(app,p,true)
		finger(app,p,false)
	if turn:
		check(app.finale.morning_play.motion=="turn" and app.finale.morning_play.previous=="blocked","turn while mentor watches")
		check(not app.hud.zones.has("open_morning"),"wait until visible")
	app._process(1.5)
	check(slot.attempts==1 and slot.profile.revision==previous.revision+2,"one checkpoint and publication")
	check(app.hud.state.get("slot")=="wide" and app.hud.state.route==method,"same shelf after recognition")
	check(app.modal=="morning_done" and app.music.current=="diary","done")
	if failures:
		return
	action(app,"open_morning")
	var page: Dictionary = slot.profile.chapters.label.page
	check(app.modal=="morning_diary" and app.hud.state.route==method and page.result==Morning.RESULTS[method],"diary")
	action(app,"menu")
	action(app,"label_page")
	check(app.modal=="morning_diary" and app.hud.state.key==page.key,"same page")
	action(app,"replay_final")
	check(app.hud.state.stage=="intro" and slot.profile.chapters.label.page==page,"replay preserves page")
	action(app,"exit")
	action(app,"reset")
	action(app,"stay")
	action(app,"stay")
	check(app.modal=="" and app.hud.state.stage=="intro","cancel reset")

func resumed(stage: String, mode: String) -> void:
	var slot := fourth_page()
	var data := Slot.Profile.select(slot.profile,"label")
	var record: Dictionary = data.chapters.label
	record.last_operation = "label:09abcdef1234567809abcdef12345678:21:deliver:turn"
	record.page = {"task":"morning","task_version":1,"key":record.last_operation,"route":"turn","result":Morning.RESULTS.turn}
	record.attempt = Morning.new().start()
	record.attempt.merge({"stage":stage,"slot":"narrow","route":"" if stage=="blocked" else "copy","revision":15},true)
	check(slot._stage(data) and slot._publish(data),"resume replay")
	var app = listed(slot,Vector2(360,800))
	action(app,"label_page")
	inspect(app,Morning.RESULTS.turn)
	check(not app.hud.zones.has("replay_final") and slot.profile==data,"replay diary unchanged")
	action(app,"menu")
	action(app,"label")
	kitchen(app,Fridge,"fridge")
	check(app.hud.state.stage==stage and not app.hud.zones.has("call") and slot.attempts==0,"mentor still present "+stage)
	slot.fault = mode
	action(app,"copy" if stage=="blocked" else "finish")
	if mode=="deny":
		check(app.modal=="error" and not app.verifying and slot.profile.chapters.label.page==record.page,"known refusal")
		action(app,"back")
		check(app.modal=="morning_shelf" and app.hud.zones.has("finish") and app.hud.state.route=="copy","keep correction")
		slot.fault = ""
		action(app,"finish")
	elif mode=="lost":
		check(app.verifying and app.modal=="error" and not app.hud.zones.has("back"),"unknown publication blocks changes")
		slot.fault = ""
		action(app,"retry")
	check(slot.attempts==(2 if mode=="deny" else 1) and app.modal=="morning_done","single result "+mode)
	check(app.hud.state.get("slot")=="narrow" and app.hud.state.get("result")==Morning.RESULTS.copy,"narrow copy")
	app.free()

class Portraits:
	var measuring := false
	var images := {}
	func draw_texture_rect(texture, dest, _tile):
		images[texture] = dest

func check_intro() -> void:
	var art := preload("res://chapters/05-label/art.gd").new()
	var frame := Portraits.new()
	var area := Rect2(12, 72, 296, 206)
	art.intro(frame, area)
	for portrait in [art.MENTOR, art.STUDENT]:
		var rect: Rect2 = frame.images.get(portrait, Rect2())
		check(rect.has_area() and area.encloses(rect), "Портрет в пределах сцены " + portrait.resource_path)

func run() -> void:
	check_intro()
	var locked = listed(seed_trace(),Vector2(360,800))
	check(not locked.hud.zones.has("label"),"locked without chapter 4")
	locked.free()
	for turn in [true,false]:
		var app = listed(fourth_page(),Vector2(320,640) if turn else Vector2(390,844))
		assignment(app,turn)
		if not failures:
			finish_task(app,turn)
		app.free()
		if failures:
			break
	if not failures:
		resumed("blocked","deny")
		resumed("blocked","")
		resumed("found","lost")
	print("Morning UI failures ",failures)
	quit(failures)
