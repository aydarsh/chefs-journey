extends RefCounted

const MINT := Color("e6f6ed")
const TEAL := Color("007568")
const INK := Color("123942")
const CREAM := Color("fff7df")
const WHITE := Color.WHITE

static func tint(h, c: Color) -> void:
	if not h.measuring:
		h.draw_rect(Rect2(Vector2.ZERO,h.size),c)

static func first_hint(attempt: Dictionary) -> String:
	if attempt.get("bowls",[]).size()==3 and attempt.get("tray",[]).is_empty():
		return "Возьми поднос"
	if attempt.get("step","") in ["handoff"] or attempt.get("tray",[]):
		return "Передай поднос"
	if attempt.get("step","")=="board":
		return "Продолжи нарезку"
	if attempt.get("collection",[]).size()==3:
		return "Вернись к столу"
	if attempt.get("branch",""):
		return "Собери овощи"
	return "Поговори с наставником"

static func list_chapters(h) -> void:
	var w: float = h.size.x
	var height: float = h.size.y
	var list = h.chapter_list
	var chapters: Dictionary = h.profile.get("chapters",{})
	var ids := ["cold_kitchen","pear_dessert","carrot","spoon","label"]
	var pages := []
	var attempts := []
	var strides := []
	var total := 12.0
	for i in ids.size():
		var record: Dictionary = chapters.get(ids[i],{})
		var attempt: Dictionary = record.get("attempt",h.state if i==0 and h.state.get("attempt_id","")!="" else {})
		attempts.append(attempt)
		pages.append(not record.get("page",{}).is_empty() or (i==0 and not h.state.get("diary",{}).is_empty()))
		var stride := 212.0 + (60 if i<3 and not attempt.is_empty() else 0)
		strides.append(stride)
		total += stride
	list.measure(total,height)
	tint(h,MINT)
	var y: float = list.HEADER+12-list.offset
	for i in ids.size():
		var stride: float = strides[i]
		var top := y
		y += stride
		if y<=list.HEADER or top>=height:
			continue
		var attempt: Dictionary = attempts[i]
		var active := not attempt.is_empty()
		var page: bool = pages[i]
		var locked: bool = i>0 and not pages[i-1]
		h.box(Rect2(12,top,w-28,stride-12),WHITE,20)
		if not h.measuring:
			var area := Rect2(24,top+14,56,48)
			if i==4:
				h.morning.art.parcel(h,area,false)
			else:
				preload("res://ui/props.gd").prop(h,area,["carrot","pear","full","sauce"][i])
		var chapter_title: String = ["Где морковь?","Одна груша на двоих",h.when_panels.TITLE,h.trace_panels.TITLE,h.morning.TITLE][i]
		h.words("%02d  ·  %s" % [i+1,chapter_title],Rect2(86,top+4,w-112,68),INK,17,true)
		if locked:
			var tip: String = ["","Сначала найди морковь","Сначала приготовь десерты","Сначала покажи порцию моркови","Сначала передай соус"][i]
			h.words(tip,Rect2(26,top+84,w-56,86),INK)
			continue
		var detail: String = first_hint(attempt) if i==0 and active else "Овощи для супа"
		if i==2:
			detail = {"intro":"Поговори с наставником","work":"Сравни миски","stopped":"Закончи отмерять морковь"}.get(attempt.get("stage"),"Морковь для борща")
		elif i==3:
			detail = h.trace_panels.detail(attempt.get("stage",""))
		elif i==4:
			detail = h.morning.detail(attempt.get("stage",""))
		elif i==1:
			detail = {"intro":"Поговори с наставником","mash":"Разомни грушу","choice":"Выбери подачу",
				"puree":"Раздели пюре","apples":"Разложи яблоки","ready":"Позови наставника","taste":"Попробуйте десерты"}.get(attempt.get("stage"),"Два десерта к перерыву")
		h.words(detail,Rect2(26,top+70,w-56,60),TEAL)
		var title := "Продолжить" if active else ("Повторить" if page else "Начать")
		var action: String = [("continue" if active else ("replay" if page else "start")),"dessert","carrot","spoon","label"][i]
		var width := w-52
		var half := (width-8)/2
		h.button(action,title,Rect2(24,top+134,half if page else width,52))
		if page:
			h.button(["diary","dessert_page","carrot_diary","spoon_page","label_page"][i],"Дневник",Rect2(32+half,top+134,half,52),CREAM)
		if active and i<3:
			h.button(["exit","reset_dessert","reset_carrot"][i],"Сбросить попытку",Rect2(24,top+194,width,52),INK)
	var viewport := Rect2(0,list.HEADER,w,height-list.HEADER)
	for key in h.zones.keys():
		var visible: Rect2 = viewport.intersection(h.zones[key])
		if visible.size.y<48:
			h.zones.erase(key)
		else:
			h.zones[key] = visible
	if not h.measuring:
		h.draw_rect(Rect2(0,0,w,list.HEADER),INK)
		if list.limit>0:
			var track := viewport.size.y-16
			var thumb := track*viewport.size.y/total
			var start: float = list.HEADER+8+(track-thumb)*list.offset/list.limit
			h.draw_rect(Rect2(w-9,start,4,thumb),TEAL)
	h.words("Задания",Rect2(0,0,w,list.HEADER),WHITE,22)
	h.info_button(Rect2(w-60,4,50,50))

static func exit_panel(h) -> void:
	var w: float=h.size.x
	var y: float=(h.size.y-425)/2
	var reset: bool=h.modal=="reset"
	var third: bool=h.state.get("chapter")=="carrot"
	if (third or h.state.get("chapter") in ["spoon","label"]) and reset:
		y=maxf(8,y-142)
	h.box(Rect2(14,y,w-28,425),WHITE)
	var title: String = {"pear":"Одна груша на двоих","when":h.when_panels.TITLE,"trace":h.trace_panels.TITLE,"morning":h.morning.TITLE}.get(h.state.get("task",""),"Где морковь?")
	h.words(title,Rect2(26,y+12,w-52,68),TEAL,18)
	if reset:
		h.words("Сбросить попытку?",Rect2(30,y+82,w-60,68),INK,17)
		h.words("Дневник и другие главы сохранятся.",Rect2(32,y+147,w-64,110))
		h.button("stay","Отмена",Rect2(30,y+274,w-60,56))
		h.button("leave","Сбросить",Rect2(30,y+344,w-60,56),INK)
	else:
		h.words("Можно вернуться к заданию позже. Прогресс сохранится.",Rect2(30,y+82,w-60,110))
		h.button("stay","Остаться",Rect2(30,y+204,w-60,56))
		h.button("leave","К заданиям",Rect2(30,y+274,w-60,56),INK)
		h.button("reset","Сбросить попытку",Rect2(30,y+344,w-60,56),CREAM)
