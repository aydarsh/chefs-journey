# Глава 4. Следы от ложек, сравнение густоты и исправление пробы.
extends "res://tests/chapter_ui.gd"

const Art := preload("res://chapters/04-sauce/art.gd")
const GUESSES := ["guess_left","guess_right","guess_equal"]
const EXPLANATIONS := {
	"guess_left":"Слева след держался дольше. Попробуй ещё раз.",
	"guess_right":"Справа след держался дольше. Попробуй ещё раз.",
	"guess_equal":"Следы исчезли вместе. Попробуй ещё раз."
}
const TABLE := Vector2(195,425)
const MENTOR := Vector2(109,228)

func seed_trace() -> Slot:
	var slot := Slot.new("user://trace-ui-%d.json"%Time.get_ticks_usec())
	var base := Fixtures.completed(3)
	check(slot._stage(base) and slot._publish(base),"initial profile")
	return slot

func open_fourth(slot: Slot, dims: Vector2, factor: float):
	var app = Scene.instantiate()
	app.store = slot
	root.add_child(app)
	app.hud.scale = Vector2.ONE*2
	app.hud.position = Vector2(0,68)
	app.layout(dims,factor)
	app.hud.chapter_list.scroll(app.hud,app.hud.chapter_list.limit)
	press(app,"spoon")
	check(app.modal=="" and app.room.shared and app.hud.state.get("task")=="trace","A1 new attempt")
	return app

func inspect(app, expected := "") -> void:
	var h = app.hud
	var probe := Probe.new()
	probe.size = h.size
	probe.factor = h.factor
	probe.profile = app.store.profile
	probe.state = h.state
	probe.modal = h.modal
	probe.set_meta("trace_play",app.finale.trace_play)
	probe.show_state(h.state,h.modal,h.walking,h.hint,false)
	for message in probe.clipped:
		check(false,message+" "+str(h.size))
	if expected!="":
		check(probe.labels.count(expected)==1,"missing %s in %s" % [expected,probe.labels])
	check_controls(h,[])
	var play = app.finale.trace_play
	var guides := {}
	if h.modal in ["trace_table","trace_done"]:
		check(probe.zones==h.zones,"B2 stale action zones "+point)
		if play.busy():
			check(h.zones.keys()==["back"] and probe.art_zones.is_empty() and h.art_zones.is_empty(),"busy targets "+point)
		elif h.state.stage in ["choice","thick","thin","match_sample"]:
			var ratio: float = probe.art_zones.bowl_right.size.x/probe.art_zones.bowl_left.size.x
			check(absf(ratio-.55)<.01 and probe.art_zones.right.size.y>=48,"small sample with usable target")
		for side in ([] if play.busy() else ["left","right"]):
			var bowl: Rect2 = probe.art_zones["bowl_"+side]
			var spoon: Rect2 = probe.art_zones["spoon_"+side]
			var line := Art.guide(h.state,play,side,bowl)
			if not line.is_empty():
				guides[side] = [line[0],line[1]]
			if h.state.stage in ["original","thick","thin","match_sample"]:
				if play.held=="":
					check(not spoon.intersects(bowl),"B1 spoon clear of bowl "+side+" "+point+" "+str(h.size))
				if h.state.marks==3:
					check(line.is_empty(),"B2 no more gestures "+point)
				else:
					check(minf(spoon.size.x,spoon.size.y)>=48,"B1 spoon size "+side)
		if play.held!="" and play.entered:
			var pose: Rect2 = probe.art_zones["spoon_"+play.held]
			check((pose.position+pose.size*Vector2(.27,.73)).is_equal_approx(play.pointer),"B1 spoon tip follows finger")
			check(not guides.has(play.held),"B1 guide over active stroke")
		if h.modal=="trace_done":
			check(not h.zones.has("compare_again") and not play.asking(h.state),"B2 no fourth question")
	check(app.store._read(app.store._path) == app.store.profile, "Сохранение " + point)
	probe.free()

var point := ""

func begin_work(app) -> void:
	point = "A1"
	kitchen(app,TABLE,"table")
	check(app.modal=="" and app.hud.state.stage=="intro","A1 permission")
	kitchen(app,MENTOR,"mentor")
	inspect(app,"Сейчас проверю!")
	inspect(app,"Практикант")
	inspect(app,"Проведи ложкой по каждому. Кефир сделает соус жиже.")
	action(app,"back")
	check(app.modal=="" and app.hud.state.stage=="intro","A1 decline")
	kitchen(app,MENTOR,"mentor")
	action(app,"accept")
	var p: Vector2 = TABLE*app.hud.size/Vector2(390,844)
	finger(app,p,true)
	finger(app,p,false)
	app._process(.05)
	check(app.motion.moving,"A1 approaching")
	action(app,"note")
	inspect(app,"Подгони чесночный соус по густоте к образцу. Кефир сделает соус жиже.")
	action(app,"back")
	app._process(3)
	check(app.modal=="" and not app.motion.moving,"A1 canceled approach")
	kitchen(app,TABLE,"table")
	inspect(app,"Моя порция")
	inspect(app,"Образец")
	inspect(app,"Кефир")
	inspect(app,"Для пробы")
	inspect(app,"Где след держится дольше, там соус гуще.")
	inspect(app,"Возьми ложку и проведи по соусу в каждой миске.")
	var art: Dictionary = app.hud.art_zones
	check(art.has("left") and art.has("right") and art.bowl_left.size==art.bowl_right.size and
		art.spoon_left.size==art.spoon_right.size and not art.bowl_left.intersects(art.bowl_right),"A1 matched bowls")

func gesture(app, side: String, mode: String) -> void:
	var h = app.hud
	var play = app.finale.trace_play
	var before: Dictionary = app.store.profile.duplicate(true)
	var initial: Dictionary = before.chapters.spoon.attempt
	var area: Rect2 = h.art_zones[side]
	var bowl: Rect2 = h.art_zones["bowl_"+side]
	var spoon: Rect2 = h.art_zones["spoon_"+side]
	var start := area.position+area.size*Vector2(.23,.75)
	var end := area.position+area.size*Vector2(.77,.25)
	var valid := mode in ["guide","reverse","horizontal","backward","up","down","spoon","select","outside","fast"]
	match mode:
		"guide","reverse","select":
			var line := Art.guide(h.state,play,side,bowl)
			check(line.size()==2,"B1 visible guide "+side)
			if line.size()!=2:
				return
			start = line[1] if mode=="reverse" else line[0]
			end = line[0] if mode=="reverse" else line[1]
		"horizontal","backward":
			var offset := area.size*Vector2(.48 if mode=="horizontal" else -.48,0)
			start = area.get_center()-offset
			end = area.get_center()+offset
		"up","down","spoon","outside","fast":
			var offset := area.size*Vector2(0,-.46 if mode=="up" else .46)
			start = area.get_center()-offset
			end = area.get_center()+offset
			if mode in ["outside","fast"]:
				end.y = h.size.y-50
		"miss": start = area.position+Vector2.ONE
		"tap": end = start
		"short": end = start+Vector2(10,0)
	var dims: Vector2 = h.size
	var factor: float = h.factor
	if mode in ["spoon","select"]:
		finger(app,spoon.get_center(),true)
		point = "B1 capture"
		inspect(app)
		check(play.held==side and play.selected==side,"B1 spoon capture "+side)
		if failures:
			return
		if mode=="select":
			finger(app,spoon.get_center(),false)
			check(play.held=="" and play.selected==side,"B1 selection stays")
			point = "B1 selected"
			inspect(app,"Проведи по соусу.")
			finger(app,start,true)
		else:
			drag(app,spoon.get_center().lerp(start,.5))
			check(play.pointer.is_equal_approx(spoon.get_center().lerp(start,.5)),"B1 moving over table")
			drag(app,start)
	else:
		finger(app,start,true)
	if mode not in ["tap","fast"]:
		drag(app,end)
	check(before==app.store.profile,"B1 no early change")
	if valid:
		point = "B1 held "+mode
		inspect(app)
		check(play.held==side and play.pointer.is_equal_approx(start if mode=="fast" else end),"B1 spoon follows "+mode)
	match mode:
		"pause","focus":
			app.notification(Node.NOTIFICATION_APPLICATION_PAUSED if mode=="pause" else Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			app.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
			app.layout(dims,factor)
		"resize": app.layout(dims,factor)
		"second":
			finger(app,end,true,1)
			finger(app,end,false,1)
		"window":
			app.act("note")
			app.act("back")
		"revision","attempt_id":
			h.state = h.state.duplicate()
			h.state[mode] = 999 if mode=="revision" else "stale"
	finger(app,end,false,0,mode=="cancel")
	finger(app,end,false)
	if mode in ["revision","attempt_id"]:
		app.refresh()
	var current: Dictionary = app.store.chapter_attempt("spoon")
	if valid:
		var bit := 1 if side=="left" else 2
		check(current.marks==(int(initial.marks)|bit) and current.revision==initial.revision+1,"B1 one mark "+mode)
	else:
		check(before==app.store.profile,"B1 ignored "+mode)
	check(play.held=="","B1 release "+mode)
	point = "B1 "+mode
	var feedback := {"miss":"Начни с ложки или с соуса.","tap":"Проведи по соусу.",
		"short":"Проведи по соусу.","repeat":"Теперь проведи в другой миске."}
	inspect(app,feedback.get(mode,""))

func question(app, next: String, saved: Dictionary) -> void:
	var h = app.hud
	var play = app.finale.trace_play
	var stage: String = h.state.stage
	var expected: String = {"original":"guess_right","thick":"guess_right","thin":"guess_left","match_sample":"guess_equal"}[stage]
	point = "B2 question"
	app._process(30)
	inspect(app,"Где соус гуще?")
	check_controls(h,GUESSES+["compare_again"])
	check(not h.zones.has(next) and saved==app.store.profile,"B2 wait for answer")
	var wrong := GUESSES.duplicate()
	wrong.erase(expected)
	for key in wrong:
		press(app,key)
		point = "B2 wrong"
		inspect(app)
		check(not h.zones.has(next) and not play.answered(h.state),"B2 wrong answer opened action "+stage)
		if failures:
			return
		inspect(app,EXPLANATIONS[expected])
		check_controls(h,GUESSES+["compare_again"])
		check(app.store.profile==saved,"B2 wrong answer wrote to disk")
		if key==wrong[0]:
			press(app,"compare_again")
			point = "B2 replay"
			inspect(app,"Сравни, как исчезают следы.")
			check(play.elapsed==0 and play.depth(h.state,"left")>0 and play.depth(h.state,"right")>0,"B2 rewind")
			check(h.zones.keys()==["back"] and play.feedback.is_empty() and saved==app.store.profile,"B2 replay hidden")
			app._process(3.1)
			inspect(app,"Где соус гуще?")
	press(app,expected)
	point = "B2 answered"
	app.refresh()
	inspect(app,"Практикант")
	inspect(app,{"sample":"Мой гуще! Возьму немного на пробу.","more":"Проба ещё густая.",
		"apply":"Густота совпала. Повторю пропорцию.","thicken":"Перелил! В порции соус гуще."}[next])
	inspect(app,{"sample":"Взять пробу","more":"Долить кефира в пробу",
		"apply":"Добавить кефир в порцию","thicken":"Добавить соус из порции"}[next])
	check(h.zones.has(next) and h.zones.size()==2 and saved==app.store.profile,"B2 one separate action "+next)
	app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	point = "B2 restored"
	inspect(app,"Сравни, как исчезают следы.")
	check(h.zones.keys()==["back"] and saved==app.store.profile,"B2 no stale action on return")
	app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	app._process(3.1)
	inspect(app,"Где соус гуще?")
	# Simulated comparison time does not advance the wall-clock double-tap guard.
	app.delivery_guard_until = 0
	press(app,expected)
	check(h.zones.has(next) and saved==app.store.profile,"B2 answer after return")
	point = "B2 action "+next
	action(app,next)
	check(h.state.marks==0 and h.state.revision==saved.chapters.spoon.attempt.revision+1,"B2 explicit action "+next)

func watch_transfer(app, command: String) -> void:
	var play = app.finale.trace_play
	var saved: Dictionary = app.store.profile.duplicate(true)
	var hidden := Vector2(app.hud.size.x*.5,app.hud.size.y-50)
	point = "B2 transfer "+command
	check(play.busy() and play.motion==command,"expected motion "+command)
	inspect(app,"Практикант")
	if failures:
		return
	for key in ["left","right","small","large","give",command]:
		app.act(key)
	app._process(play.stir_start()-.65)
	inspect(app)
	if command!="sample":
		check(play.stirring(),"mixing "+command)
		inspect(app,"Перемешиваю соус в своей порции." if command=="apply" else "Перемешиваю пробу.")
		if command in ["more","thicken"]:
			inspect(app,"В пробу долит кефир" if command=="more" else "В пробу добавлен соус из порции")
	finger(app,hidden,true)
	app._process(2)
	finger(app,hidden,false)
	check(not play.busy() and saved==app.store.profile,"no stale press "+command)
	point = "B2 ready "+command
	inspect(app,{"sample":"Сколько кефира из кувшина налить в пробу?","small":"В пробе немного кефира",
		"large":"В пробе больше кефира","more":"Проверь густоту пробы","thicken":"Проверь густоту пробы",
		"apply":"Кефир добавлен в порцию"}[command])

func compare_pair(app, first: String, mode: String, second_mode: String, next: String) -> void:
	var h = app.hud
	var play = app.finale.trace_play
	var stage: String = h.state.stage
	var second := "right" if first=="left" else "left"
	gesture(app,first,mode)
	if failures:
		return
	app._process(30)
	check(play.depth(h.state,first)>0 and play.depth(h.state,second)==0,"B1 first waits")
	point = "B1 wait"
	inspect(app,"Теперь проведи в другой миске.")
	check(Art.guide(h.state,play,first,h.art_zones["bowl_"+first]).is_empty() and
		not Art.guide(h.state,play,second,h.art_zones["bowl_"+second]).is_empty(),"B1 guide on other side")
	gesture(app,first,"repeat")
	gesture(app,second,second_mode)
	if failures:
		return
	check(h.zones.keys()==["back"] and play.depth(h.state,first)>0 and play.depth(h.state,second)>0,"B2 fresh pair")
	if stage=="thick":
		check(play.depth(h.state,"left")>play.depth(h.state,"right"),"B2 narrower")
	var saved: Dictionary = app.store.profile.duplicate(true)
	var hidden := Vector2(h.size.x*.5,h.size.y-50)
	finger(app,hidden,true)
	finger(app,hidden,false)
	check(saved==app.store.profile and not h.zones.has(next),"B2 hidden action")
	point = "B2 hidden"
	inspect(app,"Сравни, как исчезают следы.")
	app._process(.70)
	point = "B2 "+stage
	inspect(app)
	check(play.depth(h.state,"left")>0 and (play.depth(h.state,"right")==0)==(stage=="thin"),"B2 thin first")
	app._process(.95)
	inspect(app)
	check(play.depth(h.state,"left")==0 and (play.depth(h.state,"right")>0)==(stage in ["original","thick"]),"B2 sample time")
	check(h.zones.has("guess_left")== (stage in ["thin","match_sample"]),"B2 question after both")
	app._process(.9)
	check((play.depth(h.state,"right")>0)==(stage=="original"),"B2 thick time")
	app._process(.5)
	question(app,next,saved)
	if not failures:
		watch_transfer(app,next)

func route(dims: Vector2, factor: float, small: bool) -> void:
	var slot := seed_trace()
	var app = open_fourth(slot,dims,factor)
	begin_work(app)
	if failures:
		app.free()
		return
	if small:
		for mode in ["miss","tap","short","second","cancel","pause","focus","window","resize","revision","attempt_id"]:
			gesture(app,"left",mode)
	compare_pair(app,"left" if small else "right","select" if small else "spoon","outside" if small else "fast","sample")
	if failures:
		app.free()
		return
	inspect(app,"Моя проба")
	action(app,"small" if small else "large")
	watch_transfer(app,"small" if small else "large")
	if failures:
		app.free()
		return
	compare_pair(app,"right","up" if small else "down","horizontal" if small else "backward","more" if small else "thicken")
	if not failures:
		compare_pair(app,"left","spoon" if small else "reverse","guide" if small else "select","apply")
	if failures:
		app.free()
		return
	point = "B2 carry"
	app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	inspect(app,"Проверить вместе")
	check_controls(app.hud,["give"])
	inspect(app,"Моя порция")
	inspect(app,"Сравним с образцом?")
	check(not app.room.has_load(),"C1 no tray")
	if failures:
		app.free()
		return
	var before: int = slot.profile.revision
	app._process(30)
	check(slot.profile.revision==before,"C1 explicit delivery")
	app.delivery_guard_until = 0
	press(app,"give")
	var h = app.hud
	var play = app.finale.trace_play
	check(h.modal=="trace_done" and slot.profile.revision==before+1,"C1 saved")
	if failures:
		app.free()
		return
	point = "B2 done"
	var rest: Dictionary = h.art_zones.duplicate()
	app._process(.5)
	h.show_state(h.state,h.modal,false,"",false)
	inspect(app)
	for side in ["left","right"]:
		var spoon: Rect2 = h.art_zones["spoon_"+side]
		check(spoon!=rest["spoon_"+side] and spoon.intersects(rest[side]),"C1 shared stroke "+side)
	app._process(1.0)
	check(play.depth(h.state,"left")>0 and play.depth(h.state,"left")==play.depth(h.state,"right") and not h.zones.has("open_trace"),"C1 identical traces")
	inspect(app)
	app._process(1.2)
	inspect(app,"Вот теперь одинаковые!")
	check(play.depth(h.state,"left")==0 and play.depth(h.state,"right")==0,"C1 closed")
	point = "B2 diary"
	action(app,"open_trace")
	inspect(app,"Добавлял кефир понемногу. Чесночный соус стал таким же густым, как образец." if small else "Исправил пробу соусом из своей порции. Подобрал долю кефира для чесночного соуса.")
	action(app,"replay_final")
	check(app.hud.state.stage=="intro" and not slot.profile.chapters.spoon.page.is_empty(),"C1 replay")
	app.free()

func run() -> void:
	# Понемногу и с исправлением слишком жидкой пробы.
	route(Vector2(320,640), 1.3, true)
	route(Vector2(412,866), 1.0, false)
	print("Trace UI failures ",failures)
	quit(failures)
