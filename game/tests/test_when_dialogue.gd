# Глава 3. Кто говорит, какая подсказка видна и сколько моркови на доске.
extends "res://tests/test_when_ui.gd"

const PRAISE := {
	"early":"Молодец, что заметил разницу и добавил моркови!",
	"exact":"Отличный глазомер! Обе порции одинаковые.",
	"extra":"Правильно, что отложил лишнее. Пригодится для следующей порции."
}
const TRANSFER := "Коснись нарезанной моркови на доске или перетащи её в правую миску."
const COMPARE := "Сравни миски. Если моркови мало, попроси наставника нарезать ещё."
const STOP := "Моркови поровну. Скажи «Хватит»."
const LIMIT := "Скажи «Хватит». На доске уже есть запас."
const MOVE := "Наставник остановился. Переложи одну кучку с доски в правую миску."
const LITTLE := "Наставник остановился. Моркови пока недостаточно. Попроси ещё."
const EXTRA := "Моркови поровну. Отложи лишнюю кучку на край доски."
const READY := "Моркови поровну. Покажи наставнику порцию для борща."

# Inspect the actual atlas cells and portrait positions. Probe checks text separately.
class Portraits:
	const Load := preload("res://ui/props.gd")
	var hud
	var art_zones := {}
	var board := Rect2()
	var half := Rect2()
	var align_right := false
	var images := []
	var rects := []
	var bowls := []
	var piles := []
	func draw_set_transform(_position,_rotation=0,_scale=Vector2.ONE): pass
	func draw_texture_rect_region(sheet,r,region):
		if sheet!=Load.PROPS:
			return
		if region==Load.CELLS.full:
			bowls.append(r)
		elif region==Load.CELLS.half:
			half = r
		elif region==Load.CELLS.pile:
			piles.append(r)
		elif region==Load.CELLS.board:
			board = r
	func _get(key): return hud.get(key)
	func draw_rect(_r,_color): pass
	func box(_r,_color): pass
	func words(_text,_r,_color=null,_sp=16,_left=false): pass
	func button(_key,_title,_r,_bg=null): pass
	func draw_texture_rect(texture,r,_tile):
		if texture.resource_path.ends_with("worktop.svg"):
			return
		images.append(texture.resource_path)
		rects.append(r)

	func capture(h):
		hud = h
		images.clear()
		rects.clear()
		bowls.clear()
		piles.clear()
		art_zones.clear()
		board = Rect2()
		half = Rect2()
		h.when_panels.draw(self)

func finish(app, intro: Portraits) -> void:
	app.delivery_guard_until = 0
	press(app,"mix")
	var frame := Portraits.new()
	var initial := []
	var progress := []
	var ok := intro.images==["res://characters/sprites/talk_mentor.png","res://characters/sprites/talk_student.png"]
	var path := []
	app.act("open_when")
	expect_text(app,"C1",["↑ Моя миска","Практикант","Вот моя порция для борща."])
	for delta in [0.0,.25,.25,.25,.25,.5,.5,.5]:
		app._process(delta)
		progress.append(app.hud.when_panels.progress)
		ok = ok and app.modal=="when_done" and app.hud.zones.has("open_when")==(progress.back()==1.0)
		frame.capture(app.hud)
		if initial.is_empty():
			initial = frame.rects.duplicate()
		ok = ok and frame.images==intro.images and frame.rects==initial and frame.bowls.size()==2
		ok = ok and frame.piles.size()==int(app.hud.state.route=="extra")
		if frame.piles.size()==1:
			ok = ok and frame.board.encloses(frame.piles[0])
		if frame.bowls.size()==2:
			path.append(frame.bowls.duplicate())
	check(ok and not path.is_empty() and path.count(path[0]) == path.size(), "Позы собеседников и миски при сдаче")
	check(progress.front() == 0 and progress.back() == 1, "Завершение показа порции")

func expect_text(app, id: String, expected: Array) -> void:
	if app.modal=="when_table":
		var frame := Portraits.new()
		frame.capture(app.hud)
		var s: Dictionary = app.hud.state
		var reserve: bool = s.route=="extra" and s.board==0
		check(frame.bowls.size()==1+int(s.bowl==2),"B1 full bowl count")
		check(frame.piles.size()==s.board+int(s.bowl==1)+int(reserve),"B1 board and bowl quantities")
		if s.bowl==1 and not frame.piles.is_empty():
			var layer: Rect2 = frame.piles[0]
			check(frame.half.encloses(layer) and is_equal_approx(layer.size.x/frame.half.size.x,88.0/155.0),"B1 half portion")
		if reserve and not frame.piles.is_empty():
			check(frame.board.encloses(frame.piles[0]) and frame.piles[0].get_center().x<frame.board.get_center().x,"B1 board edge")
		if s.board>0:
			check(is_equal_approx(frame.art_zones.pile_0.size.x/frame.art_zones.bowl.size.x,96.0/155.0),"B1 pile scale")
	var probe := Probe.new()
	probe.size = app.hud.size
	probe.factor = app.hud.factor
	probe.profile = app.store.profile
	probe.modal = app.modal
	probe.state = app.hud.state
	probe.when_panels.progress = app.hud.when_panels.progress
	probe.show_state(app.hud.state,app.modal,false,app.message,false)
	var disk: Dictionary = app.store._read(app.store._path)
	var index := 0
	for text in expected:
		index = probe.labels.find(text,index)
		if index<0:
			break
		index += 1
	check(index >= 0 and probe.clipped.is_empty(), id + " — ожидаемые реплики " + str(expected))
	check(disk == app.store.profile and not FileAccess.file_exists(app.store._path+".tmp"), id + " — сохранение")
	probe.free()

func revisit(app, reminder: String) -> void:
	var before: Dictionary = app.store.chapter_attempt("carrot")
	action(app,"back")
	kitchen(app,MENTOR,"mentor")
	expect_text(app,"A1",["Наставник",reminder,"Понятно"])
	action(app,"close")
	kitchen(app,TABLE,"table")
	var after: Dictionary = app.store.chapter_attempt("carrot")
	for key in ["attempt_id","board","bowl","stage","route"]:
		check(before[key]==after[key],"A1 reading changed "+key)

func prepared_pile(app) -> Array:
	var frame := Portraits.new()
	preload("res://chapters/03-portion/art.gd").kitchen(frame,app.hud.state)
	check(frame.piles.size()==1 and frame.board.encloses(frame.piles[0]),"A1 first pile already on board")
	return frame.piles

func cut(app, command: String) -> void:
	app.delivery_guard_until = 0
	press(app,command)
	var snapshot: Dictionary = app.store.profile.duplicate(true)
	var h = app.hud
	app._process(.24)
	var probe := Probe.new()
	probe.size = h.size
	probe.factor = h.factor
	probe.modal = h.modal
	probe.state = h.state
	probe.when_panels.progress = h.when_panels.progress
	probe.show_state(h.state,h.modal,false,"",false)
	var cutting := "Наставник шинкует морковь."
	check(cutting in probe.labels and MOVE not in probe.labels and probe.clipped.is_empty(),"B1 cutting hint "+command)
	check(h.zones.keys()==["back"] and h.art_zones.is_empty(),"B1 no actions during cut "+command)
	probe.free()
	var touch: Vector2 = h.size*Vector2(.5,.28)
	finger(app,touch,true)
	app._process(.56)
	finger(app,touch,false)
	check(h.art_zones.has("pile_0") and h.when_panels.progress==1.0,"B1 pile after cut")
	check(snapshot==app.store.profile,"B1 no automatic transfer")
	var last: int = h.state.board-1
	var fresh: Rect2 = h.art_zones["pile_"+str(last)]
	for i in last:
		check(not fresh.intersects(h.art_zones["pile_"+str(i)]),"B1 new pile clear of existing carrot")

func dialogue(dims: Vector2, factor: float) -> void:
	var app = open_third(seed_when(),dims,factor)
	var lines := ["Наставник","Отмерь морковь для борща. Слева образец.",
		"Практикант","Мне набрать столько же?","Наставник",
		"Да. Я шинкую, ты клади в правую миску. Скажи, когда хватит.",
		"Договорились!"]
	var previous := {}
	for route in PRAISE:
		var prepared := prepared_pile(app)
		kitchen(app,MENTOR,"mentor")
		expect_text(app,"A1",lines)
		var intro := Portraits.new()
		intro.capture(app.hud)
		action(app,"back")
		check(app.store.chapter_attempt("carrot").stage=="intro","A1 declined")
		kitchen(app,MENTOR,"mentor")
		action(app,"accept")
		check(prepared==prepared_pile(app),"A1 same pile after agreement")
		var before: Dictionary = app.store.chapter_attempt("carrot")
		action(app,"note")
		expect_text(app,"A1",["Отмерь для борща столько же моркови, сколько в образце. Скажи наставнику, когда хватит."])
		action(app,"back")
		check(before==app.store.chapter_attempt("carrot") and before.board==1 and before.bowl==0,"A1 note")
		kitchen(app,TABLE,"table")
		expect_text(app,"B1",[TRANSFER])
		revisit(app,"Сравни свою порцию с образцом слева. Когда моркови будет поровну, скажи «Хватит».")
		if route=="early":
			gesture(app,"tap")
			expect_text(app,"B1",[COMPARE])
			action(app,"enough")
			expect_text(app,"B1",[LITTLE])
			revisit(app,"Моркови пока недостаточно. Попроси меня нарезать ещё.")
			cut(app,"little")
			expect_text(app,"B1",[MOVE])
			revisit(app,"Переложи одну кучку с доски в правую миску.")
			gesture(app,"move")
		elif route=="exact":
			gesture(app,"move")
			expect_text(app,"B1",[COMPARE])
			cut(app,"more")
			expect_text(app,"B1",[TRANSFER])
			gesture(app,"tap")
			expect_text(app,"B1",[STOP])
			revisit(app,STOP)
			action(app,"enough")
		else:
			cut(app,"more")
			expect_text(app,"B1",[TRANSFER])
			cut(app,"more")
			expect_text(app,"B1",[LIMIT])
			revisit(app,LIMIT)
			action(app,"enough")
			expect_text(app,"B1",[MOVE])
			gesture(app,"move")
			gesture(app,"tap")
			expect_text(app,"B1",[EXTRA])
			before = app.store.profile.duplicate(true)
			tap(app,app.hud.art_zones.pile_0.get_center())
			expect_text(app,"B1",["Миска полна. Отложи лишнюю морковь."])
			check(before==app.store.profile,"B1 full bowl")
			revisit(app,EXTRA)
			action(app,"aside")
		expect_text(app,"B1",["Показать порцию","Запас на краю доски. Покажи наставнику порцию для борща." if route=="extra" else READY])
		revisit(app,"Покажи мне порцию для борща.")
		var slot := Slot.new(app.store._path)
		app.free()
		app = open_third(slot,dims,factor)
		kitchen(app,TABLE,"table")
		check(slot.chapter_attempt("carrot").route==route and slot.profile.chapters.carrot.page==previous,"C1 restored")
		var revision: int = slot.profile.revision
		var neighbors: Dictionary = slot.profile.chapters.duplicate(true)
		neighbors.erase("carrot")
		finish(app,intro)
		expect_text(app,"C1",["Наставник",PRAISE[route],"Открыть дневник"])
		previous = slot.profile.chapters.carrot.page.duplicate(true)
		check(slot.profile.revision==revision+1 and slot.chapter_attempt("carrot").is_empty() and previous.route==route,"C1 saved")
		check(previous.key==slot.profile.chapters.carrot.last_operation,"C1 operation")
		for chapter in neighbors:
			check(neighbors[chapter]==slot.profile.chapters[chapter],"C1 changed "+chapter)
		action(app,"open_when")
		expect_text(app,"C1",[RESULTS[route]])
		action(app,"replay")
	app.free()

func run() -> void:
	# Три исхода подряд с повтором задания на самом тесном экране.
	dialogue(Vector2(320,640), 1.3)
	print("When dialogue failures ",failures)
	quit(1 if failures else 0)
