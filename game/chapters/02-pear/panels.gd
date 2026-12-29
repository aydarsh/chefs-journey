extends RefCounted

const Dialogue := preload("res://ui/dialogue.gd")
const Art := preload("res://chapters/02-pear/art.gd")
const INTRO := [
	"Сделай нам с тобой на перерыв два десерта из яблок и груши.",
	"А груша одна. И совсем мягкая…",
	"Разомни её ложкой. Пюре хватит на обе порции."
]
const PREPARED := "Я уже нарезал фрукты."
const TITLE := "Одна груша на двоих"
const GOAL := "Два яблочных десерта с грушей к перерыву"
var effect := ""
var progress := 1.0

func transition(h, data: Dictionary, dialog: String) -> void:
	var old: Dictionary = h.state
	if h.has_meta("pear_play") and (h.modal!=dialog or old.get("revision")!=data.get("revision")):
		h.get_meta("pear_play").cancel(h)
	if data.get("task")!="pear" or dialog not in ["pear_table","pear_done"]:
		effect = ""
		progress = 1
		return
	if h.modal==dialog and old==data:
		return
	effect = ""
	if h.modal in ["pear_table","error","warning"] and dialog=="pear_done":
		effect = "taste"
	elif h.modal=="pear_table" and old.get("attempt_id")==data.get("attempt_id"):
		for field in ["mashed","apples","puree"]:
			var bit := int(data[field]) ^ int(old[field])
			if bit!=0:
				effect = field+str([1,2,4,8].find(bit))
		if data.loaded and not old.loaded:
			effect = "scoop"
		if data.stage=="taste" and old.stage=="ready":
			effect = "walk"
	elif dialog=="pear_table" and data.stage=="mash" and data.mashed==0:
		effect = "prepare"
	progress = 1.0 if effect=="" else 0.0

func advance(h, delta: float) -> void:
	if progress<1:
		var duration := .56
		if effect=="walk":
			duration = .92
		elif effect=="taste":
			duration = 1.68 if h.state.route=="under" else 1.15
		progress = minf(1,progress+delta/duration)
		if effect=="taste" and progress==1:
			# Rebuild the hit zones on the same frame as the answer.
			h.show_state(h.state,h.modal,h.walking,h.hint,h.backup)
		else:
			h.queue_redraw()

func draw(h) -> void:
	match h.modal:
		"": preload("res://ui/kitchen_actions.gd").draw(h)
		"pear_note","pear_mentor": _dialog(h)
		"pear_table":
			if h.state.stage=="taste":
				_break(h,false)
			else:
				_table(h)
		"pear_done": _break(h,true)
		"pear_diary": _diary(h)

func _action(h, key: String, title: String, row := 0) -> void:
	h.button(key,title,Rect2(16,h.size.y-78-row*68,h.size.x-32,60))

func _card(h, top: float, bottom: float, text: String) -> void:
	var rect := Rect2(14,top,h.size.x-28,bottom-top)
	h.box(rect,h.PAPER)
	h.words(text,rect.grow_individual(-10,0,-10,0))

# Reserve the actual wrapped height at the supported screen densities.
# Portraits take only the remaining space and never lose their shoes.
func _height(h, line: String, width: float) -> float:
	var result := 0.0
	for k in [1.0,2.0,2.625,3.0,h.scale.x]:
		var extent: Vector2 = h.font.get_multiline_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,width*k,ceili(16*h.factor*k))
		result = maxf(result,ceilf(extent.y/k))
	return result+1

func _dialog(h) -> void:
	var note: bool = h.modal=="pear_note"
	Dialogue.backdrop(h,"Записка" if note else TITLE)
	var width: float = h.size.x
	var bottom: float = h.size.y-98
	var compact: bool = h.size.y<750 or h.factor>1.15
	var margin := 24 if compact else 32
	var span: float = width-margin*2
	var intro: bool = h.state.stage=="intro" and not note
	var lines := INTRO if intro else [GOAL if note else _hint(h.state)]
	var name_height := _height(h,"Практикант",span)
	var gap := 5 if compact else 11
	var height := 18.0
	for text in lines:
		height += _height(h,text,span)+gap+(0 if note else name_height)
	var prep := _height(h,PREPARED,span) if intro else 0.0
	height += prep
	var props := minf(span*226/750,bottom-height-138)
	# At large text sizes on short screens, share the top row with the portraits.
	var beside := props<64
	if beside:
		props = 0.0
	var top := bottom-height-props
	h.box(Rect2(14,top,width-28,bottom-top),h.PAPER)
	if not h.measuring:
		var pair := Rect2(14,74,width-28,top-88)
		var recipe := Rect2(margin,top+7,span,props)
		if beside:
			pair.size.x = width*.30
			recipe = Rect2(pair.end.x+6,pair.position.y,width-pair.end.x-20,pair.size.y)
		Dialogue.pair(h,pair)
		Art.ingredients(h,recipe,h.state)
	var y := top+props+9
	for i in lines.size():
		h.align_right = i==1
		if not note:
			h.words("Практикант" if i==1 else "Наставник",Rect2(margin,y,span,name_height),
				Color("91401e") if i==1 else h.TEAL,16,true)
			y += name_height
		var extent := _height(h,lines[i],span)
		h.words(lines[i],Rect2(margin,y,span,extent),h.INK,16,not note)
		y += extent+gap
		if intro and i==0:
			h.words(PREPARED,Rect2(margin,y-gap,span,prep),h.INK,16,true)
			y += prep
		h.align_right = false
	_action(h,"accept" if intro else "close","Сделаю" if intro else ("Закрыть" if note else "Понятно"))

func _hint(s: Dictionary) -> String:
	match s.stage:
		"mash": return "Прижми ложкой кусочки груши"
		"choice": return "Как бы её подать?"
		"apples": return "Коснись миски, чтобы переложить веер яблок"
		"puree":
			if s.route=="over":
				if not s.loaded:
					return "Набери пюре и веди ложку поперёк яблок"
				return "Тяни ложку к миске и проведи поперёк яблок"
			if not s.loaded:
				return "Набери пюре с тарелки"
			return "Коснись миски, чтобы положить пюре"
		"taste": return "Покажи мне, где груша!"
	return "Обе порции готовы!"

func _table(h) -> void:
	var s: Dictionary = h.state
	Dialogue.backdrop(h,TITLE)
	var height: float = h.size.y
	var bottom := height-22
	if s.stage=="choice":
		_action(h,"under","Спрячу под яблоками",1)
		_action(h,"over","Полью сверху")
		bottom -= 134
	elif s.stage=="ready":
		_action(h,"call","Позвать на перерыв")
		bottom -= 72
	Art.table(h,progress,effect)
	var top := maxf(height*.706,bottom-116)
	_card(h,top,bottom,h.hint if h.hint!="" else _hint(s))

func _break(h, done: bool) -> void:
	Dialogue.backdrop(h,"Перерыв",not done)
	var under: bool = h.state.route=="under"
	var y: float = h.size.y-98
	var line := "А груша куда делась?" if under else "Ты ещё и мёд нашёл?"
	if done:
		line = "А я уж думал, ты её съел!" if under else "Груша! И правда хватило на двоих"
	var height := 46+_height(h,line,h.size.x-54)
	var top := y-height
	if not h.measuring:
		Art.tasting(h,Rect2(12,82,h.size.x-24,top-98),effect,progress)
	if done and progress<1:
		return
	h.box(Rect2(14,top,h.size.x-28,height),h.PAPER)
	h.words("Наставник",Rect2(27,top+4,h.size.x-54,32),h.TEAL)
	h.words(line,Rect2(27,top+34,h.size.x-54,height-40))
	if done:
		_action(h,"open_two","Открыть дневник")
	else:
		_action(h,"taste","Копайте глубже!" if under else "Попробуйте!")

func _diary(h) -> void:
	Dialogue.backdrop(h,"Мой дневник",false)
	var bottom: float = h.size.y-164
	var mid: float = bottom*.53
	h.words(TITLE,Rect2(14,74,h.size.x-28,64),h.INK,19)
	if not h.measuring:
		Art.servings(h,Rect2(16,144,h.size.x-32,mid-112))
	_card(h,mid+48,bottom,h.state.result)
	if not h.state.in_progress:
		_action(h,"replay_two","Повторить с поручения",1)
	_action(h,"tasks","К заданиям")
