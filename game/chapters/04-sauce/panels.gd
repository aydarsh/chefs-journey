extends RefCounted

const Dialogue := preload("res://ui/dialogue.gd")
const Art := preload("res://chapters/04-sauce/art.gd")
const Play := preload("res://chapters/04-sauce/play.gd")
const TITLE := "След от ложки"
const GOAL := "Подгони чесночный соус по густоте к образцу. Кефир сделает соус жиже."
const INTRO := [
	"Подгони чесночный соус по густоте. Слева мой образец.",
	"Так они же одинаковые!",
	"Проведи ложкой по каждому. Кефир сделает соус жиже."
]
const RULE := "Где след держится дольше, там соус гуще."
const START := "Возьми ложку и проведи по соусу в каждой миске."
const OTHER := "Теперь проведи в другой миске."
const STUDENT := "Практикант"
const RESULTS := {
	"original":["Мой гуще! Возьму немного на пробу.","sample","Взять пробу"],
	"thick":["Проба ещё густая.","more","Долить кефира в пробу"],
	"thin":["Перелил! В порции соус гуще.","thicken","Добавить соус из порции"],
	"match_sample":["Густота совпала. Повторю пропорцию.","apply","Добавить кефир в порцию"],
	"carry":["Сравним с образцом?","give","Проверить вместе"],
	"done":["Вот теперь одинаковые!","open_trace","Открыть дневник"]
}
const TRANSFERS := {
	"sample":"Беру ложку соуса из своей порции.",
	"small":"Наливаю немного кефира в пробу.",
	"large":"Наливаю побольше кефира в пробу.",
	"more":"Доливаю ещё немного кефира в пробу.",
	"thicken":"Беру ложку густого соуса из своей порции.",
	"apply":"В порцию нужно больше кефира. Доля такая же, как в пробе."
}
const CAPTIONS := {
	"thick":"В пробе немного кефира",
	"thin":"В пробе больше кефира",
	"carry":"Кефир добавлен в порцию"
}

func detail(stage: String) -> String:
	match stage:
		"": return "Чесночный соус"
		"intro": return "Поговори с наставником"
		"choice": return "Выбери количество кефира"
		"carry": return "Проверь соус с наставником"
	return "Сравни густоту"

func draw(h) -> void:
	match h.modal:
		"": preload("res://ui/kitchen_actions.gd").draw(h)
		"trace_mentor": _mentor(h)
		"trace_note","trace_diary": _page(h)
		"trace_table","trace_done": _table(h)

func _reminder(s: Dictionary) -> String:
	match s.stage:
		"carry": return "Сравним твою порцию с образцом за столом?"
		"choice": return "Выбери, сколько кефира налить в пробу."
	if s.marks==3:
		return "Сравни следы за столом. Где след держится дольше, там соус гуще."
	if s.marks!=0:
		return OTHER
	return "Проведи ложкой по каждому. Слева мой образец." if s.stage=="original" else "Сравни густоту пробы с моим образцом."

func _mentor(h) -> void:
	Dialogue.backdrop(h,TITLE)
	var intro: bool = h.state.stage=="intro"
	var lines := INTRO if intro else [_reminder(h.state)]
	var width: float = h.size.x-48
	var bottom: float = h.size.y-94
	var name_height: float = h.pear_panels._height(h,"Практикант",width)
	var gap := 5 if h.factor>1.15 or h.size.y<750 else 10
	var height := 18.0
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
	h.when_panels._action(h,"accept" if intro else "close","Сейчас проверю!" if intro else "Понятно")

func _page(h) -> void:
	var diary: bool = h.modal=="trace_diary"
	Dialogue.backdrop(h,"Мой дневник" if diary else "Записка",false)
	var replay: bool = diary and not h.state.in_progress
	var bottom: float = h.size.y-(162 if replay else 94)
	var top := bottom*.60
	var start := 84
	if diary:
		h.words(TITLE,Rect2(16,74,h.size.x-32,54),h.INK,19)
		start = 132
	if not h.measuring:
		Art.Load.prop(h,Rect2(32,start,h.size.x-64,top-start-16),"sauce")
	h.when_panels._card(h,top,bottom,h.state.result if diary else GOAL)
	if replay:
		h.when_panels._action(h,"replay_final","Повторить с поручения",1)
	h.when_panels._action(h,"menu" if diary else "back","К заданиям" if diary else "Закрыть")

func _instruction(h, top: float, bottom: float, hint: String) -> void:
	var card := Rect2(14,top,h.size.x-28,bottom-top)
	h.box(card,h.PAPER)
	var width := card.size.x-24
	var rule_height: float = h.pear_panels._height(h,RULE,width)
	var hint_height: float = h.pear_panels._height(h,hint,width)
	var y := card.get_center().y-(rule_height+12+hint_height)*.5
	h.words(RULE,Rect2(26,y,width,rule_height),Color("006458"))
	h.words(hint,Rect2(26,y+rule_height+12,width,hint_height))

func _question(h, top: float, bottom: float, feedback: String, compact: bool) -> void:
	var half: float = (h.size.x-38)*.5
	var extra := maxf(0,148-half) if h.factor>1.15 else 0.0
	var upper := 48 if compact else 60
	var lower := 60 if compact else 62
	var y := bottom-lower-10-upper
	var text := "Где соус гуще?" if feedback.is_empty() else feedback
	h.when_panels._card(h,top,y-(10 if compact else 14),text)
	h.button("guess_left","Слева",Rect2(14,y,half,upper))
	h.button("guess_right","Справа",Rect2(24+half,y,half,upper))
	h.button("guess_equal","Одинаково",Rect2(14,bottom-lower,half-extra,lower))
	h.button("compare_again","Посмотреть ещё раз",Rect2(24+half-extra,bottom-lower,half+extra,lower),h.INK)

func _speech(h, top: float, bottom: float, mentor: bool, line: String) -> void:
	var card := Rect2(14,top,h.size.x-28,bottom-top)
	h.box(card,h.PAPER)
	var width := card.size.x-20
	var height: float = h.pear_panels._height(h,line,width)
	var y := card.get_center().y-(height+34)*.5
	h.words("Наставник" if mentor else STUDENT,Rect2(24,y,width,30),h.TEAL if mentor else Color("91401e"))
	h.words(line,Rect2(24,y+34,width,height))

func _transfer(play) -> String:
	if play.stirring():
		return "Перемешиваю соус в своей порции." if play.motion=="apply" else "Перемешиваю пробу."
	if play.motion=="sample" and play.elapsed>=.86:
		return "Кладу соус в маленькую миску для пробы."
	if play.motion=="thicken" and play.elapsed>=.86:
		return "Добавляю густой соус в пробу."
	return TRANSFERS[play.motion]

func _caption(s: Dictionary, play) -> String:
	if play.busy() and not play.stirring():
		return ""
	if s.stage=="match_sample":
		if play.stirring():
			return "В пробу долит кефир" if s.route=="gradual" else "В пробу добавлен соус из порции"
		return "Проверь густоту пробы" if s.marks!=3 else ""
	return CAPTIONS.get(s.stage,"") if s.marks!=3 else ""

func _table(h) -> void:
	var s: Dictionary = h.state
	Dialogue.backdrop(h,TITLE,h.modal=="trace_table")
	var play = h.get_meta("trace_play") if h.has_meta("trace_play") else Play.new()
	var compact: bool = play.asking(s) and h.size.y<790
	var top: float = h.size.y*(.615 if compact else .69)
	var bottom: float = h.size.y-18
	var caption := _caption(s,play)
	var extra := 0.0
	if not caption.is_empty():
		extra = maxf(0,h.pear_panels._height(h,caption,h.size.x-36)+3-32)
	Art.table(h,play,top-12,caption,extra)
	top += extra
	if play.busy():
		_speech(h,top,bottom,false,_transfer(play))
	elif play.comparing(s):
		h.when_panels._card(h,top,bottom,"Сравни, как исчезают следы.")
	elif play.asking(s):
		_question(h,top,bottom,play.feedback,compact)
	elif s.stage=="choice":
		h.when_panels._card(h,top,bottom-74,"Сколько кефира из кувшина налить в пробу?")
		var half: float = (h.size.x-38)*.5
		h.button("small","Немного",Rect2(14,h.size.y-78,half,60))
		h.button("large","Побольше",Rect2(24+half,h.size.y-78,half,60))
	elif play.answered(s) or s.stage in ["carry","done"]:
		var result: Array = RESULTS[s.stage]
		_speech(h,top,bottom-74,s.stage in ["carry","done"],result[0])
		h.when_panels._action(h,result[1],result[2])
	else:
		var hint: String = START if s.marks==0 else OTHER
		_instruction(h,top,bottom,hint if play.feedback.is_empty() else play.feedback)
