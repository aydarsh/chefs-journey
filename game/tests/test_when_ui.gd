# Глава 3. Перенос моркови в миску и остановка наставника до или после переноса.
extends "res://tests/chapter_ui.gd"

const TABLE := Vector2(195,425)
const MENTOR := Vector2(109,228)
const FULL := "Миска полна. Отложи лишнюю морковь."
const RESULTS := {
	"early":"Попросил ещё моркови и отмерил порцию для борща.",
	"exact":"Вовремя остановил наставника и отмерил морковь для борща.",
	"extra":"Отмерил морковь для борща и отложил лишнее."
}

func check(ok: bool, message: String) -> void:
	if failures==0:
		super.check(ok,message)

func check_saved(app, step: String) -> void:
	var slot = app.store
	check(slot._read(slot._path) == slot.profile, "Расхождение с сохранением " + step)

func seed_when() -> Slot:
	var slot := Slot.new("user://when-ui-%d.json"%Time.get_ticks_usec())
	var base := Fixtures.completed(2)
	check(slot._stage(base) and slot._publish(base),"initial profile")
	return slot

func open_third(slot: Slot, dims: Vector2, factor: float):
	var app = Scene.instantiate()
	app.store = slot
	root.add_child(app)
	app.hud.scale = Vector2.ONE*2
	app.hud.position = Vector2(0,68)
	app.layout(dims,factor)
	app.hud.chapter_list.scroll(app.hud,420)
	var probe := Probe.new()
	probe.size = dims
	probe.factor = factor
	probe.profile = slot.profile
	probe.chapter_list.offset = app.hud.chapter_list.offset
	probe.show_state(app.hud.state,app.modal,false,"",false)
	if slot.chapter_attempt("carrot").is_empty():
		check("Морковь для борща" in probe.labels and "Сначала покажи порцию моркови" in probe.labels,"A1 list and lock")
	elif slot.chapter_attempt("carrot").stage=="stopped":
		check("Закончи отмерять морковь" in probe.labels,"A1 return to portion")
	probe.free()
	press(app,"carrot")
	check(app.modal=="" and app.room.shared and app.hud.state.get("task")=="when","A1 new attempt")
	return app

func tap(app, p: Vector2) -> void:
	finger(app,p,true)
	finger(app,p,false)

func start_work(app) -> void:
	var h = app.hud
	check_saved(app, "intro")
	var mentor: Vector2 = MENTOR*h.size/Vector2(390,844)
	tap(app,mentor)
	app._process(.05)
	action(app,"stop")
	app._process(2)
	check(app.modal=="" and not app.motion.moving,"A1 canceled approach")
	tap(app,mentor)
	app._process(.05)
	kitchen(app,TABLE,"table")
	check(app.modal=="" and h.state.stage=="intro","A1 changed destination, table before agreement")
	kitchen(app,MENTOR,"mentor")
	inspect(app,"Договорились!")
	action(app,"back")
	check(app.modal=="" and h.state.stage=="intro","A1 decline")
	kitchen(app,MENTOR,"mentor")
	action(app,"accept")
	check_saved(app, "accept")
	if failures:
		return
	var before: Dictionary = app.store.profile.duplicate(true)
	action(app,"note")
	inspect(app,"Записка")
	action(app,"back")
	check(app.modal=="" and before==app.store.profile,"A1 note")
	kitchen(app,TABLE,"table")
	check_saved(app, "table")
	action(app,"back")
	kitchen(app,TABLE,"table")
	check_saved(app, "return")
	inspect(app,"Моя миска")
	inspect(app,"Образец")
	check(h.state.board==1 and h.state.bowl==0 and h.art_zones.size()==3,"A1 starting portions")
	check_controls(h,["more","enough","back"])

func gesture(app, mode: String) -> void:
	var h = app.hud
	var before: Dictionary = app.store.profile.duplicate(true)
	var initial: Dictionary = app.store.chapter_attempt("carrot")
	var pile: Rect2 = h.art_zones.pile_0
	var p := pile.get_center()
	var dest: Vector2 = h.art_zones.bowl.get_center()
	var target: Vector2 = dest
	var dims: Vector2 = h.size
	var factor: float = h.factor
	match mode:
		"edge": target = p+Vector2(-64,20)*dims/Vector2(360,800)
		"miss": target = h.art_zones.bowl.end+Vector2.ONE
		"sample": target = h.art_zones.sample.get_center()
		"outside": p = pile.position-Vector2.ONE
		"tap","return": target = p
	finger(app,p,true)
	if mode!="tap":
		drag(app,p.lerp(dest,.5))
		if mode!="outside":
			check(app.third.play.pointer.is_equal_approx(p.lerp(dest,.5)),"B2 pile follows finger")
		drag(app,target)
	check(before==app.store.profile,"B2 no early transfer")
	match mode:
		"pause":
			app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
			app.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
			app.layout(dims,factor)
		"resize": app.layout(dims,factor)
		"second":
			finger(app,target,true,1)
			finger(app,target,false,1)
		"window":
			app.act("note")
			app.act("back")
		"revision","attempt_id":
			h.state = h.state.duplicate()
			h.state[mode] = 999 if mode=="revision" else "stale"
	finger(app,target,false,0,mode=="cancel")
	finger(app,target,false)
	if mode in ["revision","attempt_id"]:
		app.refresh()
	var current: Dictionary = app.store.chapter_attempt("carrot")
	if mode in ["tap","move"]:
		check(current.board==initial.board-1 and current.bowl==initial.bowl+1 and current.revision==initial.revision+1,"B2 one portion "+mode)
	else:
		check(before==app.store.profile,"B2 ignored "+mode)
	if mode=="edge":
		inspect(app,"Миска полна. Нажми «Отложить».")
		check(current==initial and h.zones.has("aside") and not h.zones.has("mix"),"B2 reserve still on board")
	if mode=="full":
		inspect(app,FULL)
	if mode in ["miss","sample","return"]:
		inspect(app,"Переложи морковь в правую миску.")
	check(app.third.play.held=="","B2 release "+mode)
	inspect(app)
	check_saved(app, mode)

func check_path(dims: Vector2, factor: float, route: String, stop_after_transfer: bool) -> void:
	var slot := seed_when()
	var app = open_third(slot,dims,factor)
	if not failures:
		start_work(app)
	if failures:
		app.free()
		return
	var untouched := slot.profile.duplicate(true)
	app._process(30)
	app.act("mix")
	check(slot.profile==untouched and not app.hud.zones.has("mix"),"B1 no timeout or early mix")
	if route=="early":
		for mode in ["outside","sample","miss","return","cancel","second","pause","resize","window","revision","attempt_id"]:
			gesture(app,mode)
			if failures:
				app.free()
				return
	for i in (0 if route=="early" else (1 if route=="exact" else 2)):
		app.delivery_guard_until = 0
		press(app,"more")
		app._process(.24)
		check(app.hud.when_panels.progress>0 and app.hud.when_panels.progress<1,"B1 knife moves")
		app._process(.7)
		check_saved(app, "more")
		inspect(app)
	if route=="extra":
		check(not app.hud.zones.has("more"),"B1 no fourth")
	if stop_after_transfer:
		gesture(app,"tap")
		if route!="early":
			gesture(app,"move")
		check(not app.hud.zones.has("mix") and app.hud.zones.has("enough"),"B1 explicit stop")
	action(app,"enough")
	check_saved(app, "enough")
	check(slot.chapter_attempt("carrot").route==route and not app.hud.zones.has("more"),"B1 route "+route)
	if failures:
		app.free()
		return
	if not stop_after_transfer:
		gesture(app,"move")
		if route!="early":
			gesture(app,"tap")
	if route=="early":
		inspect(app,"Ещё немного")
		action(app,"little")
		check_saved(app, "little")
		check(not app.hud.zones.has("little") and not app.hud.zones.has("mix"),"B1 only one addition")
		gesture(app,"move")
	elif route=="extra":
		gesture(app,"edge")
		gesture(app,"full")
		inspect(app,"Отложить")
		action(app,"aside")
		check_saved(app, "aside")
		check(not app.hud.art_zones.has("pile_0"),"B1 reserve is separate")
	if failures:
		app.free()
		return
	inspect(app,"Запас на краю доски. Покажи наставнику порцию для борща." if route=="extra" else "Моркови поровну. Покажи наставнику порцию для борща.")
	var saved := slot.chapter_attempt("carrot")
	app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	app.free()
	slot = Slot.new(slot._path)
	app = open_third(slot,dims,factor)
	check(saved==slot.chapter_attempt("carrot"),"C1 restored")
	check_saved(app, "restored")
	kitchen(app,TABLE,"table")
	check_saved(app, "ready")
	inspect(app,"Показать порцию")
	if failures:
		app.free()
		return
	var revision: int = slot.profile.revision
	var mix: Vector2 = app.hud.zones.mix.get_center()
	app.delivery_guard_until = 0
	tap(app,mix)
	tap(app,mix)
	check(app.modal=="when_done" and slot.profile.revision==revision+1,"C1 one delivery")
	check(not app.hud.zones.has("open_when"),"C1 wait for bowl")
	app._process(2.1)
	check_saved(app, "repeat_mix")
	inspect(app,"Наставник")
	action(app,"open_when")
	check_saved(app, "diary")
	inspect(app,RESULTS[route])
	action(app,"replay")
	check_saved(app, "replay")
	check(slot.profile.chapters.carrot.page.route==route and app.hud.state.stage=="intro","C1 replay keeps page")
	action(app,"exit")
	action(app,"reset")
	action(app,"stay")
	action(app,"stay")
	check(app.modal=="" and app.third.active,"C1 cancel reset")
	app.free()

func run() -> void:
	# Сказать «Хватит» до или после перекладывания. Другой порядок есть в тесте диалогов.
	check_path(Vector2(320,640), 1.3, "early", false)
	check_path(Vector2(412,866), 1.0, "exact", false)
	check_path(Vector2(360,694), 1.3, "extra", true)
	print("When UI failures ",failures)
	quit(failures)
