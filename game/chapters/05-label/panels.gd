extends RefCounted

const Dialogue := preload("res://ui/dialogue.gd")
const TITLE := "Чтобы утром нашли"
const REQUEST := "Упакуй говяжью лопатку и убери в холодильник. Утром мне нужно сразу её найти."
const THANKS := "Вот она, говяжья лопатка!\nСпасибо, что оставил\nнадпись на виду."
const STUDENT := "Практикант"
const MENTOR := "Наставник"
const MOVING := {
	"seal":"Заворачиваю лопатку.",
	"label":"Клею одну сбоку, вторую беру про запас.",
	"narrow":"Кладу между свёртками.",
	"wide":"Кладу с краю.",
	"turn":"Поворачиваю надписью к проходу.",
	"copy":"Клею запасную наклейку на торец."
}
var art := preload("res://chapters/05-label/art.gd").new()
var play := preload("res://chapters/05-label/play.gd").new()

func detail(stage: String) -> String:
	match stage:
		"": return "Говяжья лопатка"
		"intro": return "Поговори с наставником"
		"wrap","sealed": return "Упакуй лопатку"
		"found": return "Сохрани результат"
	return "Проверь надпись"

func draw(h) -> void:
	match h.modal:
		"": preload("res://ui/kitchen_actions.gd").draw(h)
		"morning_mentor": _mentor(h)
		"morning_note","morning_diary": _page(h)
		"morning_table": _table(h)
		"morning_shelf","morning_done": _shelf(h)

func _reminder(s: Dictionary) -> String:
	match s.stage:
		"wrap","sealed": return "На столе говяжья лопатка. Упакуй её и подпиши."
		"parcel": return "Положи свёрток на полку холодильника."
		"found": return "Лопатка на виду. Сохрани результат у холодильника."
		"blocked": return "Покажи мне надпись на свёртке у холодильника."
	return "Проверь, видно ли название из прохода. Позови меня к холодильнику."

func _mentor(h) -> void:
	var intro: bool = h.state.stage=="intro"
	var action := ["accept","Позову вас проверить!"] if intro else ["close","Понятно"]
	var area := _scene(h,REQUEST if intro else _reminder(h.state),MENTOR,[action],206)
	art.intro(h,area)

func _heading(h, title: String, back: bool) -> void:
	if not h.measuring:
		h.draw_rect(Rect2(Vector2.ZERO,h.size),Dialogue.ART)
	if back:
		h.button("back","←",Rect2(13,11,50,50),h.INK)
	var compact: bool = h.factor>1.1 or h.size.x<360
	h.words(title,Rect2(64,4,h.size.x-128,64),h.TEAL,17 if compact else 20)

func _height(h, line: String, width: float, sp: int) -> float:
	var result := 0.0
	for k in [1.0,2.0,2.625,3.0,h.scale.x]:
		var extent: Vector2 = h.font.get_multiline_string_size(line,HORIZONTAL_ALIGNMENT_CENTER,width*k,ceili(sp*h.factor*k))
		result = maxf(result,ceilf(extent.y/k))
	return result

func _buttons(h, actions: Array) -> float:
	var w: float = h.size.x-28
	var y: float = h.size.y-18
	var split: bool = actions.size()>1 and actions[0][0]!="narrow"
	if split:
		var half := (w-10)*.5
		var left := maxf(half,150) if h.factor>1.15 else half
		var right := w-left-10
		var height := maxf(62,6+maxf(_height(h,actions[0][1],left-10,16),_height(h,actions[1][1],right-10,16)))
		y -= height
		if not play.busy():
			h.button(actions[0][0],actions[0][1],Rect2(14,y,left,height))
			h.button(actions[1][0],actions[1][1],Rect2(24+left,y,right,height))
	for i in range(actions.size()-1,1 if split else -1,-1):
		if split or i<actions.size()-1:
			y -= 11
		y -= 62
		if not play.busy():
			var bg: Color = h.INK if actions[i][0]=="call" and split else h.TEAL
			h.button(actions[i][0],actions[i][1],Rect2(14,y,w,62),bg)
	return y

func _scene(h, text: String, who: String, actions: Array, target_height: int) -> Rect2:
	_heading(h,TITLE,h.modal!="morning_done")
	var w: float = h.size.x-28
	var bottom := _buttons(h,actions)-(15 if actions.size()>1 and actions[0][0]=="narrow" else 19)
	if play.busy() and who!=MENTOR:
		text = MOVING[play.motion]
	var sp := 16 if h.factor>1.1 or h.size.x<360 else 18
	var height := _height(h,text,w-32,sp)
	var card_height := maxf(height+52,minf(1,h.size.y/844)*target_height)
	var top := bottom-card_height
	h.box(Rect2(14,top,w,card_height),h.PAPER,20)
	h.words(who,Rect2(24,top+10,w-20,32),h.TEAL if who==MENTOR else Color("91401e"),sp)
	h.words(text,Rect2(30,top+43,w-32,card_height-50),h.INK,sp)
	return Rect2(0,78,h.size.x,top-78)

func _table(h) -> void:
	var meat: bool = h.state.stage =="wrap"
	var line := "Заверну лопатку в бумагу.\nПотом подпишу свёрток." if meat else "Одну наклею сбоку, вторую возьму про запас."
	var action := ["seal","Завернуть"] if meat else ["label","Наклеить и взять"]
	var area := _scene(h,line,STUDENT,[action],168)
	art.work(h,area.grow_individual(-9,-5,-9,-19),play)

func _shelf(h) -> void:
	var s: Dictionary = h.state
	var who := STUDENT
	var line := "Куда положить свёрток?"
	var call := ["call","Позвать наставника"]
	var actions := [["narrow","Положить между свёртками"],["wide","Положить с краю"]]
	var height := 96
	# Keep the mentor's last line and layout until the parcel stops moving.
	var waiting: bool = play.busy() and play.previous=="blocked"
	if not waiting and s.stage in ["done","found"]:
		who = MENTOR
		line = THANKS
		actions = [["open_morning","Открыть дневник"]] if s.stage=="done" else [["finish","Сохранить результат"]]
		height = 157
	elif not waiting and s.route!="":
		line = "Теперь надпись видна из прохода."
		actions = [call]
		height = 151
	elif s.stage!="parcel":
		var narrow: bool = s.slot=="narrow" or (waiting and play.motion=="wide")
		line = "Здесь тесно.\nВидны только торцы." if narrow else "С краю места больше.\nТеперь свёрток можно повернуть."
		actions = [["wide","Переложить\nна край"] if narrow else ["turn","Повернуть\nсвёрток"],["copy","Наклеить\nна торец"]]
		if waiting or s.stage=="blocked":
			who = MENTOR
			if narrow:
				line = "Вижу три свёртка.\nА где лопатка?"
			height = 151
		else:
			actions.append(call)
			height = 103
	art.shelf(h,_scene(h,line,who,actions,height),play)

func _page(h) -> void:
	var diary: bool = h.modal=="morning_diary"
	_heading(h,"Мой дневник" if diary else "Задание",false)
	var replay: bool = diary and not h.state.in_progress
	var text: String = h.state.result if diary else _reminder(h.state)
	var sp := 16 if h.factor>1.1 or h.size.x<360 else 18
	var bottom: float = h.size.y-(182 if replay else 113)
	var height := maxf(_height(h,text,h.size.x-60,sp)+20,157*minf(1,h.size.y/844))
	var top := bottom-height
	var title := Rect2(14,top-78,h.size.x-28,62)
	art.page(h,Rect2(0,92,h.size.x,title.position.y-116))
	h.words(TITLE,title,h.TEAL,18 if sp==16 else 24)
	var card := Rect2(14,top,h.size.x-28,height)
	h.box(card,h.PAPER)
	h.words(text,card.grow_individual(-16,0,-16,0),h.INK,sp)
	if replay:
		h.button("replay_final","Повторить поручение",Rect2(14,h.size.y-153,h.size.x-28,62),Color("d6eee7"))
	h.button("menu" if diary else "back","К заданиям" if diary else "Закрыть",Rect2(14,h.size.y-80,h.size.x-28,62))
