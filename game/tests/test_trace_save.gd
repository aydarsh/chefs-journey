# Глава 4. Продолжение сравнения после паузы и однократная запись результата.
extends "res://tests/save_support.gd"

const Trace = preload("res://chapters/04-sauce/rules.gd")
const TEXT := {
	"gradual":"Добавлял кефир понемногу. Чесночный соус стал таким же густым, как образец.",
	"corrected":"Исправил пробу соусом из своей порции. Подобрал долю кефира для чесночного соуса."
}

func load_again(h, prior: Dictionary, label: String) -> void:
	var reader := reopen(h, prior, label)
	var session := preload("res://core/sauce_label_session.gd").new()
	session.restore_attempt(reader.chapter_attempt("spoon"))
	check(session.rules.state==h.finale.rules.state and h.hud.state==session.rules.state,label+" restored screen")
	h.store = reader

func enter_table(h) -> void:
	var initial: Dictionary = h.store.profile.duplicate(true)
	h.act("spoon")
	check(h.finale.playing_trace() and h.room.shared and not h.shared.active,"A1 new task")
	check(not h.room.live and not h.hud.live and h.hud.state.stage=="intro","A1 kitchen")
	load_again(h,initial,"start")
	visit(h, "mentor")
	var prior: Dictionary = h.store.profile.duplicate(true)
	h.act("accept")
	check(h.modal=="" and h.hud.state.stage=="original" and h.hud.state.marks==0,"A1 accept")
	load_again(h,prior,"accept")
	# Смена цели на ходу не должна открыть старый стол.
	h.walk(Vector2.ZERO,"table")
	h._process(.05)
	h.walk(Vector2.ZERO,"mentor")
	h.finale.arrive(h,"table")
	check(h.motion.approaching("mentor") and h.modal=="","A1 reject stale arrival")
	visit(h,"mentor")
	check(h.modal=="trace_mentor" and not h.hud.zones.has("accept"),"A1 no repeated accept")
	h.act("back")
	visit(h,"table")
	check(h.modal=="trace_table" and h.motion.position==Vector2(194,620),"A1 table from below")

# Ошибочные ответы и повтор сравнения проверяет test_trace_ui.
func compare(h, key: String, prior: Dictionary, interrupt: bool) -> void:
	var answer: String = {"sample":"guess_right", "more":"guess_right", "thicken":"guess_left", "apply":"guess_equal"}[key]
	h._process(4)
	h.act(answer)
	if interrupt:
		h.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		h.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		h.act(key)
		check(h.store.profile == prior and h.finale.trace_play.comparing(h.hud.state), "После паузы нужно сравнить снова")
		h._process(4)
		h.act(answer)
	check(h.hud.zones.has(key) and h.store.profile == prior, "Ответ не меняет пробу " + key)

func prepare(h, route: String, interrupt: bool) -> void:
	enter_table(h)
	var small := route=="gradual"
	var actions := ["right","left","sample","small" if small else "large","left","right",
		"more" if small else "thicken","right","left","apply"]
	for key in actions:
		var prior: Dictionary = h.store.profile.duplicate(true)
		if key == "apply":
			check(not h.store.finish("spoon"), "Нельзя сдавать до применения пробы")
		if key in ["sample","more","thicken","apply"]:
			compare(h, key, prior, interrupt and key == "sample")
		h.act(key)
		var s: Dictionary = h.store.chapter_attempt("spoon")
		check(h.modal=="trace_table" and h.store.profile.revision==prior.revision+1,"B1 one action "+key)
		check(s.revision == prior.chapters.spoon.attempt.revision + 1, "Запись шага " + key)
		if key in ["sample", "small", "large", "more", "thicken", "apply"]:
			h._process(5)
			check(h.store.chapter_attempt("spoon") == s, "Анимация не меняет сохранение " + key)
		if key in ["right", "small", "large", "apply"]:
			check(not h.store.save_chapter("spoon", prior.chapters.spoon.attempt), "Откат " + key)
			load_again(h, prior, key)
	check(h.hud.zones.has("give") and not h.room.has_load(),"C1 ready on table")
	var forged: Dictionary = h.store.chapter_attempt("spoon")
	forged.route = "corrected" if small else "gradual"
	forged.revision += 1
	check(h.store.candidate_chapter("spoon",forged).is_empty(),"B1 route locked")

func expected_profile(before: Dictionary, route: String) -> Dictionary:
	var s: Dictionary = before.chapters.spoon.attempt
	var result := before.duplicate(true)
	result.revision += 1
	var record: Dictionary = result.chapters.spoon
	record.attempt = {}
	record.last_operation = "spoon:%s:%d:deliver:%s"%[s.attempt_id,s.revision,route]
	record.page = {"task":"trace","task_version":1,"route":route,"key":record.last_operation,"result":TEXT[route]}
	return result

func verify_page(h, goal: Dictionary, route: String) -> void:
	check(h.modal=="trace_done" and h.finale.reading and h.store.profile==goal,"C1 exact result "+route)
	check(h.room.shared and not h.verifying and not h.hud.zones.has("open_trace"),"C1 shared stroke")
	h.act("give")
	h.act("retry")
	h.act("open_trace")
	check(h.modal=="trace_done" and h.store.profile==goal and not h.store.finish("spoon"),"C1 no duplicate")
	h._process(4)
	check(h.hud.zones.has("open_trace") and not Profile.select(goal,"label").is_empty(),"C1 diary and access")
	h.act("open_trace")
	check(h.modal=="trace_diary" and h.hud.state.result==TEXT[route] and h.hud.state.route==route,"C1 diary "+route)
	h.act("menu")
	h.act("spoon_page")
	check(h.modal=="trace_diary" and h.store.profile==goal and h.hud.state.result==TEXT[route],"C1 direct page")
	check_bad_page(goal, "spoon")

func repeat_and_reset(h, goal: Dictionary) -> void:
	h.act("replay_final")
	check(h.hud.state.stage=="intro" and h.store.profile.chapters.spoon.page==goal.chapters.spoon.page,"keep previous")
	h.act("exit")
	h.act("leave")
	h.act("spoon_page")
	var snapshot: Dictionary = h.store.profile.duplicate(true)
	h.act("replay_final")
	check(h.modal=="trace_diary" and h.hud.state.in_progress and h.store.profile==snapshot,"no second replay")
	h.act("menu")
	h.act("spoon")
	h.act("exit")
	h.act("reset")
	snapshot = h.store.profile.duplicate(true)
	h.act("stay")
	check(h.modal=="exit" and h.store.profile==snapshot,"cancel reset")
	h.act("reset")
	h.act("leave")
	check(h.store.profile.chapters==goal.chapters and h.store._read(h.store._path+".bak")==h.store.profile,"reset keeps page and access")
	var duplicate := Trace.new().start()
	duplicate.attempt_id = goal.chapters.spoon.page.key.split(":")[1]
	check(not h.store.save_chapter("spoon",duplicate),"no duplicate id")
	var another := "gradual" if goal.chapters.spoon.page.route=="corrected" else "corrected"
	prepare(h,another,false)
	var expected := expected_profile(h.store.profile,another)
	h.act("give")
	verify_page(h,expected,another)

func scenario(initial: Dictionary, route: String, mode: String) -> void:
	var h = launch(slot_for(initial))
	prepare(h,route,mode=="normal")
	var slot: Slot = h.store
	var before := slot.profile.duplicate(true)
	var goal := expected_profile(before,route)
	check(goal==slot.candidate_finish("spoon"),mode+" candidate")
	var replay: bool = not before.chapters.spoon.page.is_empty()
	slot.fault = mode
	slot.target = goal
	var reads := slot.reads
	h.act("give")
	var hits := slot.hits
	check(hits==int(mode!="normal"),mode+" one fault per run")
	slot.fault = ""
	if mode in ["before","lost"]:
		check(slot.reads==reads+1,"C3 must reload after "+mode)
	if mode in ["deny","before"]:
		check(h.modal=="error" and h.hud.modal=="error" and h.hud.zones.has("retry") and not h.verifying,mode+" refusal never shows success")
		check(slot.profile==before and not h.finale.reading,mode+" unchanged")
		check(slot._read(slot._path)==before and slot._read(slot._path+".bak")==before and slot._read(slot._path+".tmp")==goal,mode+" staged only")
		check(Profile.select(slot.profile,"label").is_empty()!=replay,mode+" access unchanged")
		if h.modal!="error":
			h.free()
			return
		if mode=="deny":
			h.free()
			slot = Slot.new(slot._path)
			h = launch(slot)
			check(slot.profile==before and slot.refused_delivery("spoon")==goal,"C2 refusal after reload")
			h.act("spoon")
			check(h.modal=="error" and h.finale.expected==goal,"C2 exact retry")
			if replay:
				h.act("back")
				check(h.modal=="trace_table" and h.hud.zones.has("give"),"C2 return to ready serving")
				h.act("give")
			else:
				h.act("retry")
		else:
			h.act("retry")
	elif mode=="mirror":
		check_receipt(slot, "spoon", before, goal)
		h.act("ack")
	elif mode=="lost":
		check(slot.profile==goal and h.modal=="trace_done","C3 commit before lost reply")
	if mode!="mirror":
		check(slot._read(slot._path+".bak")==goal,"mirror")
	check(not FileAccess.file_exists(slot._path+".tmp"),"no staged delivery")
	if mode=="mirror":
		put(slot._path,{"schema":1})
	var fresh := Slot.new(slot._path)
	fresh.load_profile()
	if mode=="mirror":
		check(fresh.recovered and fresh.profile==goal and fresh.repair() and fresh._read(slot._path)==goal,"repair from receipt")
	check(fresh.profile==goal and slot.profile==goal,mode+" persisted")
	h.store = fresh
	if h.modal!="trace_done":
		check(false,mode+" missing success "+mode)
		h.free()
		return
	verify_page(h,goal,route)
	if mode=="normal":
		repeat_and_reset(h,goal)
	elif mode=="lost":
		check_repair(slot, goal)
	h.free()

func unknown_reply(base: Dictionary) -> void:
	var h = launch(slot_for(base))
	prepare(h,"gradual",false)
	var slot: Slot = h.store
	var expected := slot.candidate_finish("spoon")
	var foreign := expected.duplicate(true)
	foreign.revision += 1
	put(slot._path+".tmp",foreign)
	check(slot.refused_delivery("spoon").is_empty(),"ignore foreign temp")
	slot.block_read = true
	slot.fault = "lost"
	h.act("give")
	check(h.verifying and h.modal=="error" and h.hud.zones.keys()==["retry"],"C3 reading blocked")
	slot.block_read = false
	put(slot._path,foreign)
	h.act("retry")
	h.act("back")
	h.act("give")
	check(h.verifying and h.modal=="error" and slot._read(slot._path)==foreign,"C3 same key but unrelated revision")
	put(slot._path,expected)
	put(slot._path+".bak",expected)
	h.act("retry")
	check(h.modal=="trace_done" and slot.profile==expected and slot.hits==1,"C3 verified once")
	h.free()

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var locked := Profile.select(Fixtures.completed(2),"carrot")
	var h = launch(slot_for(locked))
	h.act("spoon")
	check(not h.finale.active and not h.store.save_chapter("spoon",Trace.new().start()),"A1 locked before chapter 3")
	h.free()
	var base := Fixtures.completed(5)
	var start := Fixtures.completed(3)
	# Обе пробы, отказ до записи, потеря ответа после записи и сбой резервной копии.
	scenario(start, "gradual", "normal")
	scenario(start, "corrected", "deny")
	scenario(start, "gradual", "before")
	scenario(start, "corrected", "lost")
	scenario(start, "gradual", "mirror")
	scenario(base, "corrected", "deny")
	unknown_reply(base)
	print("Trace save failures ", failures)
	quit(1 if failures else 0)
