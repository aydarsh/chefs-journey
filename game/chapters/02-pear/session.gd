extends "res://core/chapter_session.gd"

const Pear = preload("res://chapters/02-pear/rules.gd")

func _init() -> void:
	chapter = "pear_dessert"
	rules = Pear.new()

func choose(h, action: String) -> void:
	open(h,action=="dessert_page",action=="reset_dessert")

func view(h) -> Dictionary:
	var data := super.view(h)
	if reading:
		data.merge({"mashed":15,"puree":3,"apples":3,"loaded":false})
	return data

func page_action(h, panel: String, action: String) -> void:
	if action in ["tasks","back"]:
		menu(h)
	elif action=="open_two" and panel=="pear_done":
		h.modal = "pear_diary"
	elif action=="replay_two" and panel=="pear_diary" and h.store.chapter_attempt(chapter).is_empty():
		choose(h,"dessert")

func chapter_action(h, panel: String, action: String) -> void:
	var s: Dictionary = rules.state
	if panel=="" and action=="mentor" and s.stage!="intro":
		h.modal = "pear_mentor"
		return
	if panel!=("pear_mentor" if action=="accept" else "pear_table"):
		return
	if action=="taste" and s.stage=="taste":
		write(h,{},"pear_done","finish")
	elif Pear.repeated_bowl(s,action):
		h.message = "Стой, тогда кому-то одни яблоки!"
	else:
		write(h,Pear.candidate(s,action),"" if action=="accept" else panel)
