extends RefCounted

const Dialogue := preload("res://ui/dialogue.gd")
const Art := preload("res://chapters/03-portion/art.gd")
const TITLE := "Скажи, когда"
const When := preload("res://chapters/03-portion/rules.gd")
const GOAL := "Отмерь для борща столько же моркови, сколько в образце. Скажи наставнику, когда хватит."
const INTRO := [
	"Отмерь морковь для борща. Слева образец.",
	"Мне набрать столько же?",
	"Да. Я шинкую, ты клади в правую миску. Скажи, когда хватит."
]
const PRAISE := {
	"early":"Молодец, что заметил разницу и добавил моркови!",
	"exact":"Отличный глазомер! Обе порции одинаковые.",
	"extra":"Правильно, что отложил лишнее. Пригодится для следующей порции."
}
var progress := 1.0

func transition(h, data: Dictionary, dialog: String) -> void:
	if dialog==h.modal and data==h.state:
		return
	if h.modal=="when_table" and h.has_meta("when_play"):
		h.get_meta("when_play").cancel()
	progress = 1.0
	if dialog=="when_done" and h.modal in ["when_table","error","warning"]:
		progress = 0.0
		return
	if h.modal!="when_table" or data.get("task")!="when":
		return
	if dialog=="when_table" and h.state.attempt_id==data.attempt_id and data.board>h.state.board:
		progress = 0.0

func advance(h, delta: float) -> void:
	if progress<1:
		progress = minf(1,progress+delta/(2.0 if h.modal=="when_done" else .74))
		if progress==1.0:
			h.show_state(h.state,h.modal,h.walking,h.hint,h.backup)
		else:
			h.queue_redraw()

func draw(h) -> void:
	match h.modal:
		"": preload("res://ui/kitchen_actions.gd").draw(h)
		"when_mentor","when_note": _dialog(h)
		"when_table": _table(h)
		"when_done","when_diary": _result(h)

func _action(h, key: String, text: String, row := 0) -> void:
	h.button(key,text,Rect2(14,h.size.y-78-row*68,h.size.x-28,60))

func _card(h, top: float, bottom: float, line: String) -> void:
	var box := Rect2(14,top,h.size.x-28,bottom-top)
	h.box(box,h.PAPER)
	h.words(line,box.grow_individual(-12,0,-12,0))

func _instruction(s: Dictionary, mentor := false) -> String:
	if s.stage=="work":
		if s.board+s.bowl==3:
			return "Скажи «Хватит». На доске уже есть запас."
		if s.bowl==2:
			return "Моркови поровну. Скажи «Хватит»."
		if mentor:
			return "Сравни свою порцию с образцом слева. Когда моркови будет поровну, скажи «Хватит»."
		if s.board>0:
			return "Коснись нарезанной моркови на доске или перетащи её в правую миску."
		return "Сравни миски. Если моркови мало, попроси наставника нарезать ещё."
	if s.bowl<2:
		if mentor:
			return "Переложи одну кучку с доски в правую миску." if s.board>0 else "Моркови пока недостаточно. Попроси меня нарезать ещё."
		if s.board>0:
			return "Наставник остановился. Переложи одну кучку с доски в правую миску."
		return "Наставник остановился. Моркови пока недостаточно. Попроси ещё."
	if s.board>0:
		return "Моркови поровну. Отложи лишнюю кучку на край доски."
	if mentor:
		return "Покажи мне порцию для борща."
	if s.route=="extra":
		return "Запас на краю доски. Покажи наставнику порцию для борща."
	return "Моркови поровну. Покажи наставнику порцию для борща."

func _dialog(h) -> void:
	var note: bool = h.modal=="when_note"
	var intro: bool = not note and h.state.stage=="intro"
	Dialogue.backdrop(h,"Записка" if note else TITLE,not note)
	var width: float = h.size.x-48
	var bottom: float = h.size.y-94
	if note:
		var y := bottom*.60
		if not h.measuring:
			Art.Load.prop(h,Rect2(36,84,h.size.x-72,y-106),"full")
		_card(h,y,bottom,GOAL)
		_action(h,"back","Закрыть")
		return
	var lines := INTRO if intro else [_instruction(h.state,true)]
	var name_height: float = h.pear_panels._height(h,"Практикант",width)
	var height := 18.0
	var gap := 5 if h.factor>1.15 or h.size.y<750 else 10
	for text in lines:
		height += name_height+h.pear_panels._height(h,text,width)+gap
	var top := bottom-height
	if not h.measuring:
		Dialogue.pair(h,Rect2(14,72,h.size.x-28,top-83))
	h.box(Rect2(14,top,h.size.x-28,height),h.PAPER)
	var y := top+9
	for i in lines.size():
		h.align_right = i==1
		h.words("Практикант" if i==1 else "Наставник",Rect2(24,y,width,name_height),
			Color("91401e") if i==1 else h.TEAL,16,true)
		y += name_height
		var extent: float = h.pear_panels._height(h,lines[i],width)
		h.words(lines[i],Rect2(24,y,width,extent),h.INK,16,true)
		y += extent+gap
		h.align_right = false
	_action(h,"accept" if intro else "close","Договорились!" if intro else "Понятно")

func _table(h) -> void:
	var s: Dictionary = h.state
	Dialogue.backdrop(h,TITLE)
	Art.table(h,progress)
	if progress<1:
		_card(h,Art.card_top(h),h.size.y-18,"Наставник шинкует морковь.")
		return
	var bottom: float = h.size.y-93
	if s.stage=="work":
		if s.board+s.bowl==3:
			_action(h,"enough","Хватит")
		else:
			var half: float = (h.size.x-38)*.5
			h.button("more","Ещё",Rect2(14,h.size.y-78,half,60))
			h.button("enough","Хватит",Rect2(24+half,h.size.y-78,half,60))
	elif s.bowl<2 and s.board>0:
		bottom = h.size.y-18
	elif s.bowl<2:
		_action(h,"little","Ещё немного")
	elif s.board>0:
		_action(h,"aside","Отложить")
	elif When.ready(s):
		_action(h,"mix","Показать порцию")
	_card(h,Art.card_top(h),bottom,h.hint if h.hint!="" else _instruction(s))

func _result(h) -> void:
	var diary: bool = h.modal=="when_diary"
	Dialogue.backdrop(h,"Мой дневник" if diary else TITLE,false)
	var bottom: float = h.size.y-(162 if diary and not h.state.in_progress else 94)
	var top := bottom*.66
	if diary:
		h.words(TITLE,Rect2(16,74,h.size.x-32,54),h.INK,19)
		if not h.measuring:
			Art.Load.prop(h,Rect2(32,132,h.size.x-64,top-148),"full")
		_card(h,top,bottom,h.state.result)
		if not h.state.in_progress:
			_action(h,"replay","Повторить с поручения",1)
		_action(h,"menu","К заданиям")
	else:
		if not h.measuring:
			Dialogue.pair(h,Rect2(14,74,h.size.x-28,top*.57-76))
		Art.presentation(h,top,progress)
		h.box(Rect2(14,top,h.size.x-28,bottom-top),h.PAPER)
		if progress<1:
			h.words("Практикант",Rect2(24,top+14,h.size.x-48,34),Color("91401e"))
			h.words("Вот моя порция для борща.",Rect2(24,top+48,h.size.x-48,bottom-top-62))
			return
		h.words("Наставник",Rect2(24,top+14,h.size.x-48,34),h.TEAL)
		h.words(PRAISE[h.state.route],Rect2(24,top+48,h.size.x-48,bottom-top-62))
		_action(h,"open_when","Открыть дневник")
