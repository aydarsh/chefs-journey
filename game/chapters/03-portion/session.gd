extends "res://core/chapter_session.gd"

const When = preload("res://chapters/03-portion/rules.gd")
var play := preload("res://chapters/03-portion/play.gd").new()

func _init() -> void:
	chapter = "carrot"
	rules = When.new()

func playing_when() -> bool:
	return active and not reading

func choose(h, action: String) -> void:
	open(h,action=="carrot_diary",action=="reset_carrot")

func view(h) -> Dictionary:
	var data := super.view(h)
	if reading:
		data.merge({"board":0,"bowl":2})
	return data

func menu(h) -> void:
	play.cancel()
	super.menu(h)

func act(h, action: String) -> void:
	play.cancel()
	super.act(h,action)

func page_action(h, panel: String, action: String) -> void:
	if action in ["menu","back"]:
		menu(h)
	elif panel=="when_done" and action=="open_when" and h.hud.zones.has("open_when"):
		h.modal = "when_diary"
	elif panel=="when_diary" and action=="replay" and h.store.chapter_attempt(chapter).is_empty():
		choose(h,"carrot")

func chapter_action(h, panel: String, action: String) -> void:
	var s: Dictionary = rules.state
	if action=="accept" and panel=="when_mentor":
		write(h,When.candidate(s,action),"")
	elif panel=="when_table" and action!="accept":
		if h.hud.when_panels.progress<1:
			return
		if action=="mix" and When.ready(s):
			write(h,{},"when_done","finish")
		elif action=="move" and s.bowl==2 and s.board>0:
			h.message = "В миске уже достаточно моркови. Скажи «Хватит»." if s.stage=="work" else "Миска полна. Отложи лишнюю морковь."
		else:
			write(h,When.candidate(s,action),panel)
