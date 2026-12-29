extends RefCounted

const First := preload("res://chapters/01-carrot/rules.gd")
const POTATO_HALF := preload("res://assets/ingredients/potato_half.png")
const Actor := preload("res://characters/kitchen_actor.gd")
const Load := preload("res://ui/props.gd")
const Board := preload("res://chapters/01-carrot/cutting_board.gd")
const Dialogue := preload("res://ui/dialogue.gd")
const COLLEAGUE := "Сотрудница кухни"
const REMARKS := {
	"pear":[
		["Ух, как яблоками пахнет! Скоро перерыв?", "Сейчас спрошу!"],
		["У вас сегодня десерт? А я по запаху угадала!", "А грушу учуяли?"]
	],
	"when":[
		["Видал? Сегодня морковь на виду!", "Издалека видно!"],
		["Борщ сегодня? Вот и славно. Я его и на завтрак могу!", "А я со сметаной люблю!"]
	],
	"morning":[
		["Заканчиваешь смену?", "Спрошу, что ещё осталось"],
		["Утром я все свёртки перебрала, пока нашла свой", "Хорошо бы сразу видеть, где что"]
	],
	"trace":[
		["Я тут помидоры перебираю. Ты к наставнику?", "Да, он меня ждёт"],
		["Даже сюда чесноком пахнет! Это вы соус готовите?", "Да, чесночный!"]
	]
}

static func kitchen(h) -> void:
	var w: float = h.size.x
	# The clear strip between the fridge and mat is shorter than a touch target.
	var bar := Rect2(12,h.size.y*.884,w-24,h.size.y*.048)
	var s: Dictionary = h.state
	if s.branch!="":
		h.button("call_mentor","Позвать наставника",Rect2(62,0,w-126,48),h.WHITE)
		bar.size.x -= 128
		var note := Rect2(w-132,bar.position.y,120,bar.size.y)
		h.button("open","Записка",note)
		h.zones.open = note.grow_individual(0,(48-note.size.y)*.5,0,(48-note.size.y)*.5)
	if h.walking:
		h.button("stop","Стоп",bar,h.INK)
		h.zones.stop = bar.grow_individual(0,(48-bar.size.y)*.5,0,(48-bar.size.y)*.5)
		return
	var prompt := "Осмотри кухню" if s.collection.size()<3 else "Коснись стола"
	if s.branch=="":
		prompt = h.hint if h.hint!="" else "Поговори с наставником"
	elif not s.tray.is_empty():
		prompt = "Сдай поднос"
	h.box(bar,h.WHITE if s.branch=="" else h.PAPER,20)
	h.words(prompt,bar.grow_individual(-4,0,-4,0))

static func show(h) -> bool:
	var s: Dictionary = h.state
	if h.modal in ["old_diary","diary"]:
		diary(h)
		return true
	if h.modal!="" or s.step in ["intro","note"]:
		return false
	match s.step:
		"kitchen":
			kitchen(h)
		"shelf","table":
			if s.step=="table" and s.bowls.size()==3:
				tray(h)
			else:
				search(h)
		"board":
			if s.bowls.size()==3:
				tray(h)
			else:
				board(h)
		"handoff","complete":
			tray(h)
		_:
			dialog(h)
	return true

static func colleague(h) -> void:
	var lines: Array = REMARKS[h.state.task][0 if h.state.stage=="intro" else 1]
	_dialog_card(h,COLLEAGUE,"colleague",lines[0],[["back",lines[1]]])

static func dialog(h) -> void:
	var s: Dictionary = h.state
	var line := ""
	var actions := []
	var name := "Наставник"
	var role := "mentor"
	match s.step:
		"question":
			if s.branch=="":
				line = "Я оставил корзинку. Соберёшь овощи на суп? Морковь в нижнем ящике холодильника."
				actions = [["a","А как нарезать?"],["b","Взять корзинку"]]
			else:
				line = "Миски готовы. Захвати поднос!" if s.bowls.size()==3 else "Что подсказать?"
				actions = [["help_onion","Где лук?"],["help_potato","Где картофель?"],["open","Сверить записку"]]
		"answer":
			line = "Нарежь лук кольцами, картофель дольками, морковь кружочками. В записке есть рисунки."
			actions = [["open","Взять корзинку и записку"]]
		"help_onion":
			line = "На верхней полке стеллажа. Загляни в корзину слева от помидоров."
		"help_potato":
			line = "Под столом есть ящик. Потяни за ручку под столешницей."
		"colleague":
			role = "colleague"
			name = COLLEAGUE
			line = "Ищешь морковь? А в нижнем ящике холодильника смотрел?"
			if s.branch=="":
				line = "Привет! Наставник ждёт тебя."
			elif "carrot" in s.collection:
				line = "Вот кто у меня в укропе прятался!"
			elif First.can_check(s):
				line = "В ящике пусто? Давай посмотрим вместе."
				actions = [["check_together","Проверить вместе"]]
			else:
				line = "Морковь там, за укропом. Доставай!"
		"fridge":
			name = "Холодильник"
			match First.fridge_stage(s.first):
				"unseen":
					line = "Морковь должна быть в нижнем ящике."
					actions = [["open_drawer","Открыть нижний ящик"]]
				"empty":
					line = "Пусто. Хорошее начало. Одну вещь сказали запомнить…"
					actions = [["inspect_fridge","Осмотреть холодильник"]]
				"note":
					line = "Записка внутри ящика\n«Морковь переложила на полку к зелени»"
	_dialog_card(h,name,role,line,actions)

static func _dialog_card(h, name: String, role: String, line: String, actions: Array) -> void:
	var s: Dictionary = h.state
	var w: float = h.size.x
	var height: float = h.size.y
	if actions.is_empty():
		actions = [["back","На кухню"]]
	Dialogue.backdrop(h,name,actions[0][0]!="back")
	var y: float = height-70*actions.size()-12
	# A second tap at the same spot must not read the transfer note.
	if actions[0][0]=="open_drawer":
		y -= 70
	var side := minf(w-40,y-264)
	var frame := Rect2((w-side)/2,74,side,side)
	if s.step=="fridge":
		fridge(h,frame,First.fridge_stage(s.first))
	else:
		Actor.portrait(h,role,frame)
		if s.step=="question" and s.branch=="" and not h.measuring:
			Load.basket(h,Rect2(frame.position+side*Vector2(.29,.77),side*Vector2(.42,.23)),[])
	h.box(Rect2(14,86+side,w-28,y-100-side),h.PAPER)
	h.words(line,Rect2(26,88+side,w-52,y-104-side))
	for i in actions.size():
		h.button(actions[i][0],actions[i][1],Rect2(18,y+i*70,w-36,60),h.WHITE if actions.size()>1 else h.TEAL)

static func fridge(h, frame: Rect2, stage: String) -> void:
	# The lower drawer is below the illustrated note in the original interior.
	var drawer := Rect2(frame.position+frame.size*Vector2(.08,.26),frame.size*Vector2(.84,.5))
	if stage=="unseen":
		h.art_zones.open_drawer = drawer
	if h.measuring:
		return
	var src := Load.FRIDGE_DRAWER
	if stage=="unseen":
		h.draw_texture_rect_region(Load.KITCHEN,drawer,src)
	else:
		var opened := Rect2(frame.position+frame.size*Vector2(0,.19),frame.size*Vector2(1,.63))
		h.draw_texture_rect_region(Load.KITCHEN,opened,src)
		if stage=="note":
			Load.prop(h,Rect2(frame.position+frame.size*Vector2(.36,.20),frame.size*.31),"note")

static func shelf(h, area: Rect2) -> void:
	var s: Dictionary = h.state
	var onion: bool = "onion" in s.collection
	var carrot: bool = "carrot" in s.collection
	var help: bool = s.first.hint=="colleague" and s.drawer_open and not carrot
	var rack := area
	if help:
		rack.size.x *= .72
		rack.size.y *= .80
		rack.position.y += area.size.y*.16
	var upper := Rect2(rack.position,rack.size*Vector2(1,.44))
	var lower := Rect2(Vector2(rack.position.x,upper.end.y),Vector2(rack.size.x,rack.size.y-upper.size.y))
	if not h.measuring:
		Load.rack(h,rack,s.collection,s.drawer_open,help)
		if help:
			var t: float = h.get_meta("lift_dill",1.0)
			var actor := Actor.new("colleague")
			var scale := area.size.y/146.0
			var feet := area.position+area.size*Vector2(.87,1)
			actor.lift_dill = t
			actor.draw(h,feet,-1,scale)
			var palm := feet+Vector2(-35,-32-32*t)*scale
			Load.prop(h,Rect2(palm-Vector2(28,36)*scale,Vector2(48,48)*scale),"dill")
	if not onion:
		h.zones.take_onion = Rect2(upper.position,upper.size*Vector2(.84,1))
	if not carrot:
		if s.drawer_open:
			h.zones.grab = Rect2(rack.position+rack.size*Vector2(.12,.46),rack.size*Vector2(.46,.45))
		else:
			h.zones.move_dill = lower

static func search(h) -> void:
	var s: Dictionary = h.state
	var f: Dictionary = s.first
	var w: float = h.size.x
	var height: float = h.size.y
	var line := ""
	var is_shelf: bool = s.step=="shelf"
	var buttons := []
	Dialogue.backdrop(h,"Две полки" if is_shelf else "У стола",not is_shelf and f.placed)
	var top: float = maxf(76,height*.11)
	if is_shelf:
		var area := Rect2(12,top,w-24,minf((w-24)*.67,height-378-top))
		shelf(h,area)
		if "onion" not in s.collection:
			buttons.append(["take_onion","Взять лук"])
		if "carrot" not in s.collection:
			if s.drawer_open:
				buttons.append(["release_dill","Отпустить укроп"])
				buttons.append(["grab","Взять морковь"])
			else:
				buttons.append(["move_dill","Сдвинуть укроп"])
		line = "Сдвинь укроп вправо или коснись его."
		if s.drawer_open:
			line = "Вот она, за зеленью!" if "carrot" not in s.collection else "Под укропом больше ничего нет."
		if s.first.hint=="colleague" and s.drawer_open and "carrot" not in s.collection:
			line = "Я её сюда переложила! Держу укроп, бери."
		if buttons.is_empty():
			line = "Обе полки осмотрены."
	elif f.placed:
		unload(h)
		return
	else:
		var side := minf(w-32,height-456)
		var area := Rect2((w-side)/2,78,side,side)
		if s.collection.size()==3:
			if not h.measuring:
				Load.basket(h,area,s.collection)
			line = "Все три на месте!"
			buttons.append(["place","Поставить корзинку"])
		elif f.drawer:
			if not h.measuring:
				Load.potato_drawer(h,area,true,true)
			h.zones.take_potato = Rect2(area.position+area.size*Vector2(.14,.33),area.size*Vector2(.73,.33))
			line = "В глубине ящика картошка."
			buttons = [["take_potato","Взять картофелину"],["drawer","Закрыть ящик"]]
		else:
			if not h.measuring:
				Load.potato_drawer(h,area,false,true)
			line = "Картошка уже в корзинке."
			if "potato" not in s.collection:
				line = "Потяни ручку или коснись её."
				h.zones.drawer = Rect2(area.position+area.size*Vector2(.10,.36),area.size*Vector2(.84,.24))
				buttons.append(["drawer","Открыть ящик"])
	var base: float = height-206
	h.words(line,Rect2(16,base-76,w-32,70))
	if not h.measuring and (is_shelf or s.collection.size()<3):
		Load.basket(h,Rect2((w-142)/2,base-166,142,84),s.collection)
	var pickup_width := (w-44)/2
	if is_shelf and s.drawer_open:
		if "onion" in s.collection:
			h.words("Лук в корзинке",Rect2(16,base,pickup_width,60))
		if "carrot" in s.collection:
			h.words("Морковь в корзинке",Rect2(w-16-pickup_width,base,pickup_width,60))
	for i in buttons.size():
		var pair: Array = buttons[i]
		var key: String = pair[0]
		var rect := Rect2(16,base+66*i,w-32,56)
		# Keep the dill control in its own slot even when an onion disappears.
		if key in ["move_dill","release_dill"]:
			rect.position.y = base+66
		elif key in ["take_onion","grab"] and s.drawer_open:
			rect = Rect2(w-16-pickup_width if key=="grab" else 16,base,pickup_width,60)
		if h.zones.has(key):
			h.art_zones[key] = h.zones[key]
		h.button(key,pair[1],rect,h.WHITE)
	h.button("back","На кухню",Rect2(16,height-70,w-32,56),h.INK)

static func unload(h) -> void:
	var s: Dictionary = h.state
	var left := []
	var w: float = h.size.x
	var height: float = h.size.y
	var side := (w-44)/3
	for i in 3:
		var id: String = Board.IDS[i]
		var x := 14+i*(side+8)
		if id not in s.first.unloaded:
			left.append(id)
		elif not h.measuring:
			if id in s.bowls:
				Load.soup_bowl(h,Rect2(x,90,side,side),i)
			else:
				Load.vegetable(h,Rect2(x,90,side,side),id)
	if not h.measuring:
		Load.basket(h,Rect2(w*.25,height*.31,w*.5,w*.28),left)
	if left.is_empty():
		h.words("Все три овоща у доски.",Rect2(18,height*.55,w-36,80))
		h.button("board","Начать нарезку",Rect2(16,height-90,w-32,60))
	else:
		h.words("Выложи овощи по одному",Rect2(18,height-287,w-36,68))
		for i in 3:
			var id: String = Board.IDS[i]
			if id in left:
				h.button("unload_"+id,"Выложить "+Board.LABELS[i].to_lower(),Rect2(16,height-210+i*66,w-32,58),h.WHITE)

static func board(h) -> void:
	var s: Dictionary = h.state
	var f: Dictionary = s.first
	var w: float = h.size.x
	var height: float = h.size.y
	var item := Board.IDS.find(s.active)
	var count: int = s.cuts.get(s.active,0)
	var busy: bool = h.slicing.busy()
	var choosing: bool = item>=0 and count==0 and f.shape!=Board.SHAPE_KEYS[item]
	var title := "Выбери овощ"
	var tip := "Коснись овоща или перенеси его на доску."
	if choosing:
		title = "Как нарезать?"
		tip = "Сверься с запиской и выбери форму."
		if f.shape!="":
			tip = "Посмотри на образец. Нужны %s." % Board.SHAPES[item].to_lower()
	elif count==3:
		title = "Режу…" if busy else "Выбери миску"
		tip = "Порция готова. Переложи её в миску."
		if f.wrong:
			tip = "Не та миска. Проверь подпись и попробуй ещё раз."
	elif item>=0:
		title = Board.SHAPES[item]
		tip = "Проведи по линии или коснись её."
	Dialogue.backdrop(h,title)
	var bounds := [10.,w*.28,w*.68,w-10]
	for i in 3:
		var id: String = Board.IDS[i]
		var x: float = bounds[i]+2
		var width: float = bounds[i+1]-x-2
		var done: bool = id in s.bowls
		var r := Rect2(x,75,width,height*.16)
		if not done and item<0:
			h.zones["pick_"+id] = r
			h.box(r,h.WHITE)
			var side := minf(width-8,r.size.y-38)
			if not h.measuring and h.slicing.held!="pick_"+id:
				Load.vegetable(h,Rect2(r.get_center().x-side/2,80,side,side),id)
			h.words(Board.LABELS[i],Rect2(x,r.end.y-33,width,32))
		var b := Rect2(x,height*.694,width,height*.155)
		if count==3 and not busy:
			h.zones["bowl_"+id] = b
		h.box(b,h.WHITE)
		var size := minf(width-8,b.size.y-38)
		var area := Rect2(b.get_center().x-size*.5,b.position.y+4,size,size)
		if not h.measuring:
			if done:
				Load.soup_bowl(h,area,i)
			else:
				Load.prop(h,area,"bowl")
		h.words(Board.LABELS[i],Rect2(x,b.end.y-32,width,32))
	var surface := Rect2(12,height*.31,w-24,height*.35)
	var c := surface.get_center()
	var ready: bool = count==3 and (not busy or h.slicing.elapsed>.46)
	if not h.measuring and not choosing:
		Load.prop(h,surface,"board")
	if item<0:
		h.zones.board_drop = surface
		var status := Rect2(24,c.y-34,w-48,68)
		h.box(status,h.PAPER)
		h.words("Мисок готово — %d из 3" % s.bowls.size(),status)
		if h.slicing.held.begins_with("pick_") and not h.measuring:
			Load.vegetable(h,Rect2(h.slicing.pointer-Vector2(45,34),Vector2(90,68)),h.slicing.held.trim_prefix("pick_"))
	else:
		var side := minf(height*.31-114,136)
		if count==0 and not choosing:
			h.button("change_shape","Сменить форму",Rect2(18,76,w-36,54),h.PAPER)
			h.words(Board.LABELS[item],Rect2(12,138,w-24,48))
		else:
			if count==3:
				h.words(Board.LABELS[item]+" · "+Board.SHAPES[item].to_lower(),Rect2(12,80,w-24,64))
			else:
				if not h.measuring:
					var example := Rect2((w-side)/2,72,side,side)
					if choosing and f.shape!="":
						Load.portion(h,example,item)
					else:
						Load.vegetable(h,example,s.active)
				h.words(Board.LABELS[item],Rect2(12,72+side,w-24,36))
		if choosing:
			var dy := (surface.size.y-24)/3
			for i in 3:
				h.button(Board.SHAPE_KEYS[i],Board.SHAPES[i],Rect2(26,surface.position.y+12+i*dy,w-52,dy-6),h.WHITE)
		elif ready:
			var extent := Vector2(1,.75)*minf(w*.68,height*.31)
			var center := c
			if f.wrong:
				center.y = surface.end.y-extent.y*.5-10
			if not busy:
				h.zones.portions = Rect2(center-extent*.5,extent)
			if h.slicing.held=="portions":
				center = h.slicing.pointer
			if not h.measuring:
				Load.portion(h,Rect2(center-extent*.5,extent),item)
		else:
			if not h.measuring:
				if item==1:
					var k := minf(1,height/800)
					if busy and h.slicing.elapsed>=.23:
						var gap := 5.0+10.0*smoothstep(.23,.45,h.slicing.elapsed)
						var half_size := Vector2(82,123)*k
						for direction in [-1,1]:
							var offset := Vector2(direction*(half_size.x*.5+gap),0)
							h.draw_texture_rect(POTATO_HALF,Rect2(c+offset-half_size*.5,half_size),false)
					else:
						var size := Vector2(188,168)*k
						Load.vegetable(h,Rect2(c-size*.5,size),"potato")
				else:
					h.draw_set_transform(c,-PI/2 if item==0 else 0.0)
					var size := (Vector2(130,150) if item==0 else Vector2(w*.71,w*.33))*minf(1,height/800)
					Load.vegetable(h,Rect2(-size*.5,size),s.active)
					h.draw_set_transform(Vector2.ZERO)
				if busy:
					var progress: float = h.slicing.elapsed/.46
					var length := height*.19
					h.draw_set_transform(c-Vector2(0,absf(cos(progress*PI))*34),-PI/4)
					Load.prop(h,Rect2(Vector2.ONE*(-length*.5),Vector2.ONE*length),"knife")
					h.draw_set_transform(Vector2.ZERO)
				else:
					Board._guide(h,c,height*.1,0)
			if not busy:
				h.zones.cut = Rect2(c.x-28,c.y-height*.1-34,56,height*.2+40)
	if not busy:
		h.words(tip,Rect2(14,height*.855,w-28,height*.138))

static func tray(h) -> void:
	var s: Dictionary = h.state
	var w: float = h.size.x
	var height: float = h.size.y
	var done: bool = s.step=="complete"
	var title := "Три миски" if s.tray.is_empty() else "У наставника"
	Dialogue.backdrop(h,"Готово!" if done else title,false)
	var side := minf(w-32,height*.4)
	if not h.measuring:
		if done:
			Actor.receiving(h,Rect2((w-side)/2,80,side,side))
		else:
			Load.tray(h,Rect2((w-side)/2,100+side*.22,side,side*.6))
	var rect := Rect2(20,100+side,w-40,height-side-305)
	var action := Rect2(16,height-180,w-32,66)
	if done:
		h.words("Наставник принял поднос.\n«А я бы до обеда этот ящик открывал»",rect)
		h.button("diary","Открыть дневник",action)
	elif s.step=="handoff":
		var reply := "Морковь переехала на полку, за укроп!"
		if s.first.hint=="colleague":
			reply = "Я сначала постеснялся спросить. Мы вместе нашли морковь за укропом."
		h.words("Практикант\n«"+reply+"»",rect)
		h.button("submit","Передать поднос",action)
	elif s.tray.is_empty():
		h.words("Пора показать работу наставнику.",rect)
		h.button("take_tray","Взять поднос",action)
	else:
		h.words("Поднос уже у тебя в руках.",rect)
	if not done:
		h.button("back","На кухню",Rect2(16,height-86,w-32,58),h.INK)

static func diary(h) -> void:
	var w: float = h.size.x
	var height: float = h.size.y
	Dialogue.backdrop(h,"Мой дневник",false)
	var side := minf(w-56,height*.335)
	if not h.measuring:
		Load.tray(h,Rect2((w-side)/2,75,side,side*.6))
	var y := 90+side*.6
	h.box(Rect2(12,y,w-24,height-y-225),h.PAPER)
	# Saved pages are validated verbatim, including the former description.
	var page: String = h.state.diary[h.Catalog.CHAPTER]
	if page==First.RESULT+First.ENDINGS.colleague:
		page = First.RESULT+"Сотрудница кухни подсказала про укроп."
	h.words(page,Rect2(23,y+4,w-46,height-y-233))
	if h.modal=="old_diary":
		h.button("back","К заданиям",Rect2(16,height-82,w-32,58))
	else:
		h.button("replay","Повторить с поручения",Rect2(16,height-208,w-32,58))
		h.button("restart_first","К началу",Rect2(16,height-142,w-32,58),h.WHITE)
		h.button("tasks","К заданиям",Rect2(16,height-76,w-32,58),h.INK)
