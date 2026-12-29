# Глава 2. Перенос пюре с тарелки, две порции и проба перед открытием дневника.
extends "res://tests/chapter_ui.gd"

const Load := preload("res://ui/props.gd")
const TABLE := Vector2(195,425)
const MENTOR := Vector2(109,228)

class DessertSlot extends Slot:
	var fail_mirror := false
	func _copy(source: String, dest: String, expected: Dictionary) -> bool:
		if fail_mirror and dest==_path+".bak" and expected.chapters.pear_dessert.page.get("task")=="pear":
			fail_mirror = false
			return false
		return super._copy(source,dest,expected)

func touch_at(app, position: Vector2) -> void:
	finger(app,position,true)
	finger(app,position,false)

func art(app, key: String) -> void:
	inspect(app)
	check(app.hud.art_zones.has(key),"missing art "+key)
	if app.hud.art_zones.has(key):
		touch_at(app,app.hud.art_zones[key].get_center())
		app._process(.8)

func stroke(app, i: int, mode: String) -> void:
	var key := "pour_"+str(i)
	check(app.hud.art_zones.has(key),"missing "+key)
	if not app.hud.art_zones.has(key):
		return
	var rect: Rect2 = app.hud.art_zones[key]
	var mid := rect.get_center()
	var dx := Vector2(36 if i==0 else -36,0)
	var start := mid-dx
	var end := mid+dx
	if mode=="short":
		end = start+dx*.5
	if mode=="miss":
		start.y = rect.position.y-2
	if mode=="off_axis":
		end = mid+Vector2(-dx.x,20)
	var before: Dictionary = app.store.profile.duplicate(true)
	finger(app,start,true)
	drag(app,mid)
	if mode=="outside":
		drag(app,mid+Vector2(0,100))
	drag(app,end)
	check(app.store.profile==before,"no early pour")
	match mode:
		"pause":
			var dims: Vector2 = app.hud.size
			var factor: float = app.hud.factor
			app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
			app.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
			app.layout(dims,factor)
		"resize": app.layout(app.hud.size,app.hud.factor)
		"second":
			finger(app,mid,true,1)
			finger(app,mid,false,1)
	finger(app,end,false,0,mode=="cancel")
	if mode!="full":
		check(app.store.profile==before,"ignored "+mode)
	app._process(.8)

func carry(app, i: int, from: Vector2, mode: String) -> void:
	var before: Dictionary = app.store.profile.duplicate(true)
	var mid: Vector2 = app.hud.size*Vector2(.27 if i==0 else .73,.55)
	var step := Vector2(36 if i==0 else -36,0)
	var gap := Vector2(from.x,app.hud.size.y*.43)
	var end := mid+step
	finger(app,from,true)
	drag(app,gap)
	check(app.pear_play.held!="" and app.pear_play.pointer.is_equal_approx(gap),"B2 spoon follows through gap "+mode)
	drag(app,mid-step)
	drag(app,mid)
	if mode=="short":
		end = mid-step*.5
	if mode=="outside":
		end.y += 100
	drag(app,end)
	check(app.store.profile==before,"B2 no early change "+mode)
	if mode=="second":
		finger(app,mid,true,1)
		finger(app,mid,false,1)
	if mode=="overshoot":
		end += step.normalized()*(app.hud.art_zones["pour_"+str(i)].size.x*.5-26)
	finger(app,end,false,0,mode=="cancel")
	if mode not in ["full","overshoot"]:
		check(app.store.profile==before,"B2/B3 preserved "+mode)
	app._process(.8)

func dessert(dims: Vector2, factor: float, top: bool, side: int, source := "") -> void:
	var slot := DessertSlot.new("user://pear-ui-%d.json"%Time.get_ticks_usec())
	check(slot.save(First._completion("original",12,true)),"seed")
	var app = launch(slot,dims,factor)
	check(app.hud.state.get("task")=="pear" and app.modal=="" and app.room.shared,"fresh pear kitchen")
	if failures:
		app.free()
		return
	kitchen(app,TABLE,"table")
	check(app.modal=="" and slot.chapter_attempt("pear_dessert").stage=="intro","A1 permission")
	kitchen(app,MENTOR,"mentor")
	for line in ["Сделай нам с тобой на перерыв два десерта из яблок и груши.","Я уже нарезал фрукты.","А груша одна. И совсем мягкая…","Разомни её ложкой. Пюре хватит на обе порции.","Сделаю"]:
		inspect(app,line)
	touch_at(app,dims*.5)
	check(app.modal=="pear_mentor" and slot.chapter_attempt("pear_dessert").stage=="intro","A1 illustration")
	action(app,"back")
	kitchen(app,MENTOR,"mentor")
	action(app,"accept")
	var start := slot.chapter_attempt("pear_dessert")
	for j in 2:
		action(app,"note")
		inspect(app,"Два яблочных десерта с грушей к перерыву")
		action(app,"close")
		check(app.modal=="" and slot.chapter_attempt("pear_dessert")==start,"A2 note return")
	kitchen(app,TABLE,"table")
	inspect(app,"Прижми ложкой кусочки груши")
	touch_at(app,Vector2(4,180))
	check(slot.chapter_attempt("pear_dessert").mashed==0,"A3 miss")
	if failures:
		app.free()
		return
	var p: Vector2 = app.hud.art_zones.mash_2.get_center()
	art(app,"mash_2")
	touch_at(app,p)
	check(slot.chapter_attempt("pear_dessert").mashed==4 and not app.hud.art_zones.has("mash_2"),"A3 duplicate")
	for j in [3,0,1]:
		check(not app.hud.zones.has("over"),"no early choice")
		art(app,"mash_"+str(j))
	check_controls(app.hud,["under","over"])
	var route := "over" if top else "under"
	action(app,route)
	if top:
		check(not app.hud.art_zones.has("scoop"),"B2 no early spoon")
		for i in [side,1-side]:
			art(app,"apple_"+str(i))
	else:
		check(not app.hud.art_zones.has("apple_0"),"B1 no early fan")
	var plate := dims*Vector2(.32,.29)
	var k := clampf(dims.x/360,.91,1.14)
	var tip := plate+Vector2(37,54)*k
	var handle := plate+Vector2(97,-2)*k
	if source!="plate":
		art(app,"scoop")
	if source!="":
		var source_point := plate if source=="plate" else (tip if source=="tip" else handle)
		carry(app,side,source_point,"cancel")
		if source!="plate":
			for mode in ["short","outside","second"]:
				carry(app,side,source_point,mode)
		carry(app,side,source_point,"full")
		check(slot.chapter_attempt("pear_dessert").puree==1<<side,"B2 from "+source+" to "+str(side))
		if failures:
			app.free()
			return
	elif top:
		art(app,"pour_"+str(side))
		check(slot.chapter_attempt("pear_dessert").loaded and slot.chapter_attempt("pear_dessert").puree==0,"B2 no tap")
		for mode in ["short","miss","outside","off_axis","pause","second","resize","cancel","full"]:
			stroke(app,side,mode)
	else:
		art(app,"pour_"+str(side))
	check(slot.chapter_attempt("pear_dessert").puree==1<<side and not slot.chapter_attempt("pear_dessert").loaded,"one portion")
	art(app,"scoop")
	var saved := slot.chapter_attempt("pear_dessert")
	if source!="":
		carry(app,side,handle,"repeat")
	elif top:
		art(app,"pour_"+str(side))
		check(slot.chapter_attempt("pear_dessert")==saved and app.message=="Стой, тогда кому-то одни яблоки!","B3 hovering over the same bowl")
		stroke(app,side,"full")
	else:
		art(app,"pour_"+str(side))
	inspect(app,"Стой, тогда кому-то одни яблоки!")
	check(slot.chapter_attempt("pear_dessert")==saved and saved.loaded,"B3 full spoon retained")
	check(not app.hud.zones.has("call"),"B4 no early call")
	app.free()
	slot = DessertSlot.new(slot._path)
	app = launch(slot,dims,factor)
	check(saved==slot.chapter_attempt("pear_dessert"),"C4 spoon restored")
	kitchen(app,TABLE,"table")
	if source!="":
		carry(app,1-side,tip,"overshoot")
	elif top:
		stroke(app,1-side,"full")
	else:
		art(app,"pour_"+str(1-side))
		for i in [side,1-side]:
			art(app,"apple_"+str(i))
	check(not app.hud.art_zones.has("scoop") and slot.chapter_attempt("pear_dessert").stage=="ready","no third spoon")
	inspect(app,"Позвать на перерыв")
	action(app,"call")
	inspect(app,"Ты ещё и мёд нашёл?" if top else "А груша куда делась?")
	inspect(app,"Попробуйте!" if top else "Копайте глубже!")
	check(slot.chapter_attempt("pear_dessert").stage=="taste" and slot.profile.chapters.pear_dessert.page.is_empty(),"no automatic taste")
	var spot: Vector2 = app.hud.zones.taste.get_center()
	var answer := "Груша! И правда хватило на двоих" if top else "А я уж думал, ты её съел!"
	var warning := source=="tip" and side==0
	slot.fail_mirror = warning
	action(app,"taste")
	if warning:
		check(app.hud.modal=="warning","B6 mirror warning")
		app.delivery_guard_until = 0
		press(app,"ack")
		app._process(.8)
	var probe := Probe.new()
	probe.size = dims
	probe.state = app.hud.state
	probe.modal = app.modal
	probe.measuring = true
	app.hud.pear_panels.draw(probe)
	check(answer not in probe.labels and not app.hud.zones.has("open_two"),"B5/B6 no result during taste "+route)
	probe.free()
	# Check the interval after the generic 400 ms double-tap guard expires.
	app.delivery_guard_until = 0
	touch_at(app,spot)
	check(app.modal=="pear_done","B5/B6 no early diary "+route)
	app._process(.36 if top else .89)
	check(app.hud.hit(spot)=="open_two","B5/B6 diary available after taste "+route)
	inspect(app,answer)
	var page: Dictionary = slot.profile.chapters.pear_dessert.page
	check(app.modal=="pear_done" and page.get("route")==route,"B5/B6 correct result")
	if failures==0:
		action(app,"open_two")
		inspect(app,page.result)
		action(app,"replay_two")
		check(slot.profile.chapters.pear_dessert.page==page and slot.chapter_attempt("pear_dessert").stage=="intro","C5 replay")
	app.free()

# Сверяем итоговую область рисунка с непрозрачной частью керамики.
class Bowl:
	var flowers: Array[Rect2] = []
	func draw_texture_rect_region(sheet, dest, _src):
		if sheet == Load.TULIP:
			flowers.append(dest)

func check_bowls() -> void:
	var image := Load.PROPS.get_image()
	for name in ["bowl", "half", "full", "deep", "shallow", "sauce"]:
		var cell: Rect2 = Load.CELLS[name]
		var bowl := Bowl.new()
		Load.prop(bowl, Rect2(Vector2.ZERO, cell.size), name)
		check(bowl.flowers.size() == 1, name + " — один цветок")
		if bowl.flowers.size() != 1:
			continue
		var flower := Rect2i(bowl.flowers[0]).grow(3)
		check(Rect2i(Vector2i.ZERO, cell.size).encloses(flower), name + " — цветок внутри миски")
		if failures:
			return
		for x in range(flower.position.x, flower.end.x):
			for y in range(flower.position.y, flower.end.y):
				if image.get_pixelv(Vector2i(cell.position) + Vector2i(x,y)).a8 < 252:
					check(false, name + " — цветок выступает за край")
					return

# Inspect source cells during the move, including the frame before landing.
class Portions:
	const Art := preload("res://chapters/02-pear/art.gd")
	var state := {"stage":"intro","mashed":0,"loaded":false,"apples":0,"puree":0,"route":""}
	var size := Vector2(320,640)
	var measuring := false
	var art_zones := {}
	var cells := []
	var fans := []
	func draw_set_transform(_pos,_angle=0,_scale=Vector2.ONE): pass
	func draw_texture_rect(_sheet,_dest,_tile): pass
	func draw_texture_rect_region(sheet,dest,src):
		if sheet==Art.DESSERT:
			var id := int(src.position.y/512)*3+int(src.position.x/512)
			cells.append(id)
			if id==Art.Food.FAN:
				fans.append(dest)
	func capture(t: float, effect: String):
		cells.clear()
		fans.clear()
		Art.table(self,t,effect)

func portions() -> void:
	var frame := Portions.new()
	var art := preload("res://chapters/02-pear/art.gd")
	art.kitchen(frame,frame.state)
	check(frame.cells.count(art.Food.PIECE)==4 and frame.fans.size()==2,"prepared fruit before assignment")
	for route in ["under", "over"]:
		frame.state.merge({"stage":"apples", "route":route, "mashed":15, "puree":3 if route=="under" else 0}, true)
		frame.state.apples = 0
		frame.capture(1, "")
		check(frame.fans.size() == 2, "Две порции на доске")
		if frame.fans.size() != 2:
			return
		var left: Rect2 = frame.fans[0]
		var right: Rect2 = frame.fans[1]
		check(left.size == right.size and right.get_center().x - left.get_center().x > left.size.x / 2,
			"На доске видны две отдельные порции одинакового размера")
		for i in 2:
			frame.state.apples |= 1 << i
			for t in [0.0, .5, .9, 1.0]:
				frame.capture(t, "apples" + str(i))
				check(frame.fans.size() == 2 and art.Food.SLICE not in frame.cells, "Перенос порций " + route)

func run() -> void:
	check_bowls()
	portions()
	# Пюре под яблоками и поверх них. Первая миска справа или слева.
	dessert(Vector2(320,640), 1.3, false, 1)
	dessert(Vector2(412,866), 1.0, true, 0)
	# Три способа захвата ложки. Первый заодно проверяет отказ резервной записи.
	dessert(Vector2(360,780), 1.3, true, 0, "tip")
	dessert(Vector2(360,694), 1.3, true, 1, "handle")
	dessert(Vector2(320,640), 1.3, true, 1, "plate")
	print("Pear UI failures ",failures)
	quit(failures)
