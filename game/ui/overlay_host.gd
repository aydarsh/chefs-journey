extends Control

const Menu = preload("res://ui/chapter_menu.gd")
var morning := preload("res://chapters/05-label/panels.gd").new()
var trace_panels := preload("res://chapters/04-sauce/panels.gd").new()
var when_panels := preload("res://chapters/03-portion/panels.gd").new()
var pear_panels := preload("res://chapters/02-pear/panels.gd").new()
var about := preload("res://ui/about.gd").new()
var chapter_list := preload("res://ui/chapter_list.gd").new()
var profile: Dictionary = {}
var problem := ""
const Board = preload("res://chapters/01-carrot/cutting_board.gd")
const Catalog = preload("res://chapters/01-carrot/catalog.gd")
const INK := Color("123942")
const TEAL := Color("007568")
const WHITE := Color.WHITE
const PAPER := Color("fff9e6")
var factor := 1.0
var live := false
var sound_on := true
var slicing := preload("res://chapters/01-carrot/slicing.gd").new()
var sample := -1
var state: Dictionary
var modal: String
var walking: bool
var hint: String
var backup: bool
var art_zones := {}
var zones := {}
var measuring := false
var align_right := false
var exit_drawn := false
var font := FontVariation.new()

func _init() -> void:
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 0.44

func show_state(data: Dictionary, dialog: String, moving: bool, message: String, recovered: bool) -> void:
	if not live or data.get("step")!="note" or dialog!="" or state.get("attempt_id")!=data.get("attempt_id"):
		sample = -1
	if not live or data.get("step")!="board" or state.get("active")!=data.get("active") or state.get("attempt_id")!=data.get("attempt_id"):
		slicing.reset()
	pear_panels.transition(self,data,dialog)
	when_panels.transition(self,data,dialog)
	if has_meta("trace_play"):
		get_meta("trace_play").transition(self,data,dialog)
	state = data
	clip_contents = dialog in ["tasks","continue"]
	if dialog != modal:
		chapter_list.cancel()
		exit_drawn = false
	modal = dialog
	walking = moving
	hint = message
	backup = recovered
	art_zones.clear()
	zones.clear()
	measuring = true
	compose()
	measuring = false
	queue_redraw()

func hit(point: Vector2) -> String:
	for key: String in zones:
		if key == "leave" and not exit_drawn:
			continue
		if zones[key].has_point(point):
			return "back" if key=="return_room" else key
	for key: String in art_zones:
		if art_zones[key].has_point(point):
			return key
	return ""

func box(rect: Rect2, color: Color, radius: int = 18) -> void:
	if measuring:
		return
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(0.04,0.22,0.22,0.26)
	style.shadow_offset = Vector2(0,4)
	style.shadow_size = 1
	draw_style_box(style,rect)

func words(value: String, r: Rect2, color: Color=INK, sp: int=16, left: bool=false) -> void:
	if measuring:
		return
	# Rasterize glyphs at device resolution, keep hit regions in dp.
	var density := scale.x
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE/density)
	r = Rect2(r.position*density,r.size*density)
	var px := ceili(sp*factor*density)
	var align := HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_CENTER
	if align_right:
		align = HORIZONTAL_ALIGNMENT_RIGHT
	var bounds := font.get_multiline_string_size(value,align,r.size.x,px)
	var start := r.position+Vector2(0,(r.size.y-bounds.y)/2+font.get_ascent(px))
	draw_multiline_string(font,start,value,align,r.size.x,px,-1,color)
	draw_set_transform(Vector2.ZERO)
	if OS.is_debug_build() and bounds.y>r.size.y+2:
		push_warning("Overflow "+value+" "+str(bounds)+" / "+str(r.size))

func button(key: String, title: String, rect: Rect2, bg: Color=TEAL) -> void:
	zones[key] = rect
	if title in ["×","←"]:
		box(rect,bg,int(rect.size.y/2))
		if not measuring:
			var c := rect.get_center()
			if title=="←":
				icon_line(c+Vector2(-10,0),c+Vector2(10,0))
				icon_line(c+Vector2(-10,0),c+Vector2(-1,-9))
				icon_line(c+Vector2(-10,0),c+Vector2(-1,9))
			else:
				icon_line(c-Vector2(8,8),c+Vector2(8,8))
				icon_line(c-Vector2(8,-8),c+Vector2(8,-8))
		return
	box(rect,bg,mini(24,int(rect.size.y/2)))
	words(title,rect.grow_individual(-5,0,-5,0),INK if bg.srgb_to_linear().get_luminance()>0.35 else WHITE)

func icon_line(a: Vector2, b: Vector2) -> void:
	draw_line(a,b,WHITE,4,true)
	draw_circle(a,2,WHITE,true,-1,true)
	draw_circle(b,2,WHITE,true,-1,true)

func _draw() -> void:
	compose()
	exit_drawn = modal in ["exit","reset"]

func compose() -> void:
	if about.visible:
		about.draw(self)
		return
	render_screen()
	if state.is_empty():
		return
	if modal in ["tasks","continue"] or (modal=="" and state.get("step","") in ["intro","kitchen"]):
		music_button()

func music_button() -> void:
	var r := Rect2(10,4 if modal in ["tasks","continue"] else 10,50,50)
	zones.music = r
	box(r,INK,25)
	if measuring:
		return
	var c := r.get_center()
	var speaker := PackedVector2Array([c+Vector2(-13,-5),c+Vector2(-8,-5),c+Vector2(-1,-11),
		c+Vector2(-1,11),c+Vector2(-8,5),c+Vector2(-13,5)])
	draw_colored_polygon(speaker,WHITE)
	if sound_on:
		for radius in [8,14]:
			draw_arc(c+Vector2(-1,0),radius,-0.83,0.83,16,WHITE,2.7,true)
	else:
		icon_line(c+Vector2(5,-4),c+Vector2(13,4))
		icon_line(c+Vector2(5,4),c+Vector2(13,-4))

func render_screen() -> void:
	if state.is_empty():
		return
	if modal=="warning":
		var y := (size.y-344)/2
		if not measuring:
			draw_rect(Rect2(Vector2.ZERO,size),Color("112e3ab8"))
		box(Rect2(16,y,size.x-32,344),WHITE)
		var title := "Резервная копия"
		var body := "Прогресс сохранён. Не удалось обновить резервную копию."
		if problem=="archive":
			title = "Только просмотр"
			body = "Не удалось создать архив. Прогресс можно посмотреть, но изменения не сохранятся."
		elif problem=="delivery_recovered":
			body = "Результат передачи восстановлен из резервной копии."
		words(title,Rect2(28,y+9,size.x-56,66),TEAL,19)
		words(body,Rect2(30,y+75,size.x-60,174))
		button("ack","Понятно",Rect2(32,y+266,size.x-64,56))
		return
	if modal in ["tasks","continue"]:
		Menu.list_chapters(self)
		return
	if modal in ["exit","reset"]:
		if not measuring:
			draw_rect(Rect2(Vector2.ZERO,size),Color("112e3ab8"))
		if live and modal=="exit" and state.has("first"):
			var y := (size.y-398)/2
			box(Rect2(14,y,size.x-28,398),WHITE)
			words("Перерыв",Rect2(24,y+10,size.x-48,54),TEAL,19)
			words("Можно вернуться к заданию позже. Прогресс сохранится.",Rect2(26,y+68,size.x-52,102))
			button("stay","Вернуться к работе",Rect2(28,y+184,size.x-56,58))
			button("leave","К заданиям",Rect2(28,y+252,size.x-56,58),INK)
			button("reset","Сбросить попытку",Rect2(28,y+320,size.x-56,58),PAPER)
		else:
			Menu.exit_panel(self)
		return
	if modal=="colleague" and state.get("task") in ["pear","when","trace","morning"]:
		preload("res://chapters/01-carrot/panels.gd").colleague(self)
		return
	if state.get("task")=="morning" and modal!="error":
		morning.draw(self)
		return
	if state.get("task")=="trace" and modal!="error":
		trace_panels.draw(self)
		return
	if state.get("task")=="when" and modal!="error":
		when_panels.draw(self)
		return
	if state.get("task")=="pear" and modal!="error":
		pear_panels.draw(self)
		return
	compose_panel()
	# Shared safe-area anchor, including panels that cover the kitchen.
	if sample<0 and state.step!="complete" and modal=="":
		button("exit","×",Rect2(size.x-62,10,52,52),INK)

func compose_panel() -> void:
	if live and preload("res://chapters/01-carrot/panels.gd").show(self):
		return
	var w := size.x
	var h := size.y
	if modal!="" or state.step=="note":
		if not measuring:
			draw_rect(Rect2(Vector2.ZERO,size),Color(0.03,0.16,0.19,0.48))
		if modal=="":
			note((h-396)/2)
		else:
			prompt()
		return
	if state.step=="intro":
		# The employee's shoes end at 42% and the student's hat starts at 69%.
		var y := h*.446
		var height := minf(188,h*.229)
		box(Rect2(16,y,w-32,height),WHITE)
		words("ПРАКТИКАНТ",Rect2(32,y+7,w-64,34),TEAL,16,true)
		var welcome := "Привет! Я учусь на повара. Сегодня у меня практика в холодном цехе."
		if h<730:
			welcome = "Я учусь на повара. Сегодня у меня практика в холодном цехе."
		words(welcome,Rect2(32,y+41,w-64,height-48),INK,15 if h<730 else 17,true)
		button("start","Начать",Rect2(24,h-80,w-112,58))
		info_button(Rect2(w-76,h-77,52,52))

func info_button(rect: Rect2) -> void:
	zones.about = rect
	box(rect,INK,26)
	words("i",rect,WHITE,23)

const FirstLoad = preload("res://ui/props.gd")

func sample_image(index: int, area: Rect2) -> void:
	if measuring:
		return
	FirstLoad.prop(self,area,"board")
	FirstLoad.portion(self,area.grow(-area.size.x*.16),index)

func note(y: float) -> void:
	if live and sample>=0:
		var side := minf(320,size.x-66)
		var upper := (size.y-side-150)*.5
		box(Rect2(16,upper,size.x-32,side+150),PAPER)
		words(Board.LABELS[sample]+" · "+Board.SHAPES[sample],Rect2(23,upper+4,size.x-46,56),INK,18)
		sample_image(sample,Rect2((size.x-side)*.5,upper+62,side,side))
		button("back","К записке",Rect2(30,upper+side+78,size.x-60,54))
		return
	var w := size.x
	box(Rect2(16,y,w-32,396),PAPER)
	box(Rect2(w/2-30,y-7,60,14),Color("eabb52"),7)
	words(Catalog.TITLE,Rect2(32,y+10,w-64,42),INK,19,true)
	words("Коснись рисунка для образца",Rect2(32,y+48,w-64,62),TEAL,16,true)
	var i := 0
	for item: String in Catalog.IDS:
		var top := y+116+i*63
		var id: String = Catalog.IDS[item]
		var compact := w<350
		var action_x := w-(118 if compact else 140)
		zones["sample:"+id] = Rect2(21,top,action_x-26,52)
		sample_image(i,Rect2(22,top,52,52))
		words(item,Rect2(78,top-4,action_x-80,30),INK,16,true)
		words(Board.SHAPES[i],Rect2(78,top+26,action_x-80,30),TEAL,16,true)
		var action_rect := Rect2(action_x,top,96 if compact else 111,52)
		words("В миске" if id in state.bowls else ("Собрано" if id in state.collection else "Не взято"),action_rect,TEAL)
		i += 1
	button("close","Закрыть записку",Rect2(30,y+321,w-60,55))

func prompt() -> void:
	var w := size.x
	var y := (size.y-344)/2
	box(Rect2(16,y,w-32,344),WHITE)
	var title := ""
	var info := ""
	var primary := []
	var secondary := []
	match modal:
		"submit_error":
			if problem=="pending":
				words("Проверка сдачи",Rect2(28,y+12,w-56,66),TEAL,19)
				words("Пока неизвестно, принят ли поднос. Проверь запись ещё раз.",Rect2(30,y+80,w-60,144))
				button("retry","Проверить снова",Rect2(32,y+255,w-64,56))
				return
			title = "Ошибка сохранения"
			info = "Поднос у тебя. Освободи место и повтори сохранение."
			primary = ["retry","Повторить сохранение"]
			secondary = ["cancel_submit","К подносу"]
		"error":
			if problem=="pending":
				words("Проверка записи",Rect2(28,y+12,w-56,66),TEAL,19)
				words("Пока не удалось узнать, сохранены ли изменения.",Rect2(30,y+80,w-60,144))
				button("retry","Проверить снова",Rect2(32,y+255,w-64,56))
				return
			title = "Не удалось сохранить"
			info = "Предыдущая запись сохранена. Освободи место и повтори."
			primary = ["retry","Повторить"]
			secondary = ["back","Назад"]
		"recovered":
			words("Резервная копия",Rect2(28,y+9,w-56,66),INK,19)
			words("Загрузили предыдущую версию. Последние действия могли не сохраниться.",Rect2(30,y+75,w-60,174))
			button("tasks","К заданиям",Rect2(32,y+266,w-64,56))
			return
		"damaged":
			title = "Прогресс недоступен"
			info = "Не удалось прочитать запись. Данные не удалены."
			primary = ["retry_read","Проверить снова"]
			secondary = ["back","Закрыть игру"]
	words(title,Rect2(28,y+9,w-56,66),INK,19)
	words(info,Rect2(30,y+75,w-60,108))
	button(primary[0],primary[1],Rect2(32,y+197,w-64,56))
	button(secondary[0],secondary[1],Rect2(32,y+266,w-64,56),INK)
