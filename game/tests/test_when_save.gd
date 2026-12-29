# Глава 3. Восстановление порции и сохранение результата при сбое.
extends "res://tests/save_support.gd"

const When = preload("res://chapters/03-portion/rules.gd")
const PATHS := {
	"early":["enough","move","little","move"],
	"exact":["more","enough","move","move"],
	"extra":["move","more","move","more","enough","aside"]
}
const TEXT := {
	"early":"Попросил ещё моркови и отмерил порцию для борща.",
	"exact":"Вовремя остановил наставника и отмерил морковь для борща.",
	"extra":"Отмерил морковь для борща и отложил лишнее."
}

func load_again(h, prior: Dictionary, label: String) -> void:
	var reader := reopen(h, prior, label)
	check(reader.chapter_attempt("carrot")==h.third.rules.state,label+" attempt")
	var session := preload("res://chapters/03-portion/session.gd").new()
	session.restore_attempt(reader.chapter_attempt("carrot"))
	check(session.rules.state==h.third.rules.state,label+" session")
	h.store = reader

func prepare(h, route: String) -> void:
	var initial: Dictionary = h.store.profile.duplicate(true)
	h.act("carrot")
	check(h.third.playing_when() and h.room.shared and not h.shared.active,"new task")
	check(h.hud.state.stage=="intro" and h.hud.state.board==0 and h.hud.state.bowl==0,"empty start")
	load_again(h,initial,"start")
	visit(h,"mentor")
	var prior: Dictionary = h.store.profile.duplicate(true)
	h.act("accept")
	check(h.modal=="" and h.hud.state.board==1,"first pile")
	load_again(h,prior,"accept")
	visit(h,"table")
	check(h.modal=="when_table" and h.motion.position==Vector2(194,620),"table from below")
	for key in PATHS[route]:
		prior = h.store.profile.duplicate(true)
		if key == "enough":
			check(not h.store.finish("carrot"), "Нельзя сдать до остановки")
		h.act(key)
		check(h.modal=="when_table" and h.store.profile.revision==prior.revision+1,"one action "+key)
		if key in ["enough", "little", "aside"]:
			check(not h.store.save_chapter("carrot", prior.chapters.carrot.attempt), "Откат " + key)
			h.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
			h.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
			load_again(h, prior, key)
		if key in ["more","little"]:
			var committed: Dictionary = h.store.profile.duplicate(true)
			h.act("move")
			h.act("enough")
			h.act("more")
			check(h.store.profile==committed,"block commands while cutting "+key)
			h._process(.8)
	check(h.hud.state.route==route and h.hud.zones.has("mix"),"ready "+route)
	var forged: Dictionary = h.store.chapter_attempt("carrot")
	forged.route = "exact" if route=="early" else "early"
	forged.revision += 1
	check(h.store.candidate_chapter("carrot",forged).is_empty(),"route locked")

func verify_page(h, old: Dictionary, route: String) -> void:
	var s: Dictionary = old.chapters.carrot.attempt
	var result := old.duplicate(true)
	result.revision += 1
	var record: Dictionary = result.chapters.carrot
	record.attempt = {}
	record.last_operation = "carrot:%s:%d:deliver:%s"%[s.attempt_id,s.revision,route]
	record.page = {"task":"when","task_version":1,"route":route,"key":record.last_operation,"result":TEXT[route]}
	h._process(2.1)
	check(h.modal=="when_done" and h.hud.zones.has("open_when") and h.store.profile==result,"confirmed only "+route)
	check(h.room.shared and h.third.reading and not h.verifying,"finished")
	h.act("mix")
	h.act("retry")
	check(h.store.profile==result and not h.store.finish("carrot"),"no duplicate")
	check(not Profile.select(result,"spoon").is_empty(),"chapter four available")
	h.act("open_when")
	check(h.modal=="when_diary" and h.hud.state.result==TEXT[route] and h.hud.state.route==route,"diary "+route)
	h.act("menu")
	h.act("carrot_diary")
	check(h.modal=="when_diary" and h.store.profile==result,"independent page")
	check_bad_page(result, "carrot")

func exercise(initial: Dictionary, route: String, mode: String) -> void:
	var replay: bool = not initial.chapters.carrot.page.is_empty()
	var h = launch(slot_for(initial))
	prepare(h,route)
	var slot: Slot = h.store
	var before := slot.profile.duplicate(true)
	var goal := slot.candidate_finish("carrot")
	check(not goal.is_empty(),"valid candidate")
	slot.fault = mode
	slot.target = goal
	var reads := slot.reads
	h.act("mix")
	var hits := slot.hits
	check(hits==int(mode!="normal"),mode+" one fault per run")
	if mode=="deny":
		check(h.modal=="error" and h.hud.modal=="error" and h.hud.zones.has("retry") and not h.verifying,"C2 refusal never shows success")
		check(slot.profile==before and not h.third.reading,"C2 unchanged")
		check(slot._read(slot._path)==before and slot._read(slot._path+".bak")==before and slot._read(slot._path+".tmp")==goal,"C2 staged only")
		check(Profile.select(slot.profile,"spoon").is_empty()!=replay,"C2 access unchanged")
		if h.modal!="error":
			h.free()
			return
		h.free()
		slot = Slot.new(slot._path)
		h = launch(slot)
		check(slot.profile==before and slot.refused_delivery("carrot")==goal,"refusal after reload")
		h.act("carrot")
		check(h.modal=="error" and h.third.expected==goal,"C2 exact retry")
		h.act("retry")
	elif mode=="before":
		check(slot.reads==reads+1 and h.modal=="error" and not h.verifying,"C3 reload before commit")
		check(slot.profile==before and slot._read(slot._path)==before and slot._read(slot._path+".bak")==before
			and slot._read(slot._path+".tmp")==goal,"C3 unpublished candidate")
		slot.fault = ""
		h.act("retry")
	elif mode=="lost":
		check(slot.reads==reads+1,"C3 must reload after lost reply")
	elif mode=="mirror":
		check_receipt(slot, "carrot", before, goal)
		h.act("ack")
	if mode!="mirror":
		check(slot._read(slot._path+".bak")==goal,"mirror")
		check(not FileAccess.file_exists(slot._path+".tmp"),"no staged delivery")
	var fresh := Slot.new(slot._path)
	fresh.load_profile()
	check(fresh.profile==goal and fresh.profile==slot.profile,"persisted")
	h.store = fresh
	verify_page(h,before,route)
	if mode=="normal":
		repeat_and_reset(h,goal)
	elif mode=="mirror" or mode=="lost":
		check_repair(slot, goal)
	h.free()

func repeat_and_reset(h, goal: Dictionary) -> void:
	h.act("replay")
	check(h.hud.state.stage=="intro" and h.store.profile.chapters.carrot.page==goal.chapters.carrot.page,"keep previous")
	h.act("exit")
	h.act("leave")
	h.act("carrot_diary")
	var snapshot: Dictionary = h.store.profile.duplicate(true)
	h.act("replay")
	check(h.modal=="when_diary" and h.hud.state.in_progress and h.store.profile==snapshot,"no second replay")
	h.act("menu")
	h.act("reset_carrot")
	h.act("stay")
	check(h.store.profile==snapshot,"cancel reset")
	h.act("reset_carrot")
	h.act("leave")
	check(h.store.profile.chapters==goal.chapters and h.store._read(h.store._path+".bak")==h.store.profile,"reset keeps page and access")
	var duplicate := When.new().start()
	duplicate.attempt_id = goal.chapters.carrot.page.key.split(":")[1]
	check(not h.store.save_chapter("carrot",duplicate),"no duplicate id")
	var another := "early" if goal.chapters.carrot.page.route=="exact" else "exact"
	prepare(h,another)
	var before: Dictionary = h.store.profile.duplicate(true)
	h.act("mix")
	verify_page(h,before,another)

func unknown_reply() -> void:
	var h = launch(slot_for(Fixtures.completed(2)))
	prepare(h,"exact")
	var slot: Slot = h.store
	var expected := slot.candidate_finish("carrot")
	var foreign := expected.duplicate(true)
	foreign.selected_chapter_id = "pear_dessert"
	put(slot._path+".tmp",foreign)
	check(slot.refused_delivery("carrot").is_empty(),"ignore foreign temp")
	slot.block_read = true
	slot.fault = "lost"
	h.act("mix")
	check(h.verifying and h.modal=="error" and h.hud.zones.keys()==["retry"],"reading blocked")
	slot.block_read = false
	put(slot._path,foreign)
	h.act("retry")
	h.act("back")
	h.act("mix")
	check(h.verifying and h.modal=="error" and slot._read(slot._path)==foreign,"different chapter selection blocks retry")
	put(slot._path,expected)
	h.act("retry")
	check(h.modal=="when_done" and slot.profile==expected and slot.hits==1,"verified once")
	h.free()

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var locked := slot_for(Profile.initial(Rules._completion("one",12,false)))
	var h = launch(locked)
	h.act("carrot")
	check(not h.third.active and not locked.save_chapter("carrot",When.new().start()),"locked before chapter 2")
	h.free()
	var start := Fixtures.completed(2)
	# Каждый тип сбоя достаточно проверить один раз. Отказ при повторе защищает старую страницу.
	exercise(start, "exact", "normal")
	exercise(start, "early", "deny")
	exercise(start, "extra", "lost")
	exercise(start, "exact", "before")
	exercise(start, "early", "mirror")
	exercise(Fixtures.completed(5), "extra", "deny")
	unknown_reply()
	print("When save failures ", failures)
	quit(1 if failures else 0)
